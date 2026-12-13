"""OpenVINO GenAI wrapper.

Design rules from the brief, and how this file keeps them:
  * Never block the game: the model loads and warms up in a background thread;
    until then the service answers in scripted mode. Every generation has a hard
    deadline (the streamer stops it), and the caller stops waiting shortly after
    the deadline even if OpenVINO is still busy.
  * Share the CPU politely: thread count and P-core/E-core use are settings
    (INFERENCE_NUM_THREADS, SCHEDULING_CORE_TYPE), and only one generation runs
    at a time.
  * Honest numbers: device and speed come from real runs. The device is only
    reported once a generation on it has succeeded.
"""
import logging
import os
import threading
import time
from dataclasses import dataclass

log = logging.getLogger("cityai.llm")


@dataclass
class GenResult:
    text: str
    ttft_ms: float        # time to first token (first streamed text)
    total_ms: float       # whole reply
    n_tokens: int         # generated tokens, as counted by OpenVINO GenAI
    tokens_per_sec: float  # decode speed: (n_tokens - 1) / (total - ttft)
    timed_out: bool       # stopped at the deadline; text may be cut short


def decode_speed(n_tokens, ttft_s, total_s):
    """Tokens per second after the first token. The same formula is used by the
    service and both benchmark scripts, so all reported tokens/s compare."""
    if n_tokens >= 2 and total_s > ttft_s:
        return (n_tokens - 1) / (total_s - ttft_s)
    return 0.0


def device_properties(settings):
    """OpenVINO properties for the pipeline. Names checked against openvino 2026.5."""
    import openvino.properties as props
    import openvino.properties.hint as hints

    p = {hints.performance_mode(): hints.PerformanceMode.LATENCY}
    if settings.device == "CPU":
        if settings.threads and settings.threads > 0:
            # 1 thread crashed the CPU plugin in testing (see settings.py), so never below 2.
            p[props.inference_num_threads()] = max(2, int(settings.threads))
        p[hints.scheduling_core_type()] = getattr(hints.SchedulingCoreType, settings.core_type)
        if settings.hyper_threading != "auto":
            p[hints.enable_hyper_threading()] = settings.hyper_threading == "on"
    return p


class LLMEngine:
    """States: disabled -> (idle -> loading -> warming -> ready) or failed."""

    MAX_CONSECUTIVE_FAILURES = 3

    def __init__(self, settings, model_dir):
        self.settings = settings
        self.model_dir = model_dir
        self.model_name = model_dir.name if model_dir else "none"
        self.state = "idle" if (settings.llm and model_dir) else "disabled"
        self.error = None
        self.load_seconds = 0.0
        self.warmup = None
        self.forced_off = False
        self._pipe = None
        self._og = None
        self._has_template = False
        self._thinking_template = False
        self._lock = threading.Lock()
        self._failures = 0

    # ---- what the service reports -------------------------------------------------
    @property
    def ready(self):
        return self.state == "ready" and not self.forced_off

    def device_in_use(self):
        return self.settings.device if self.ready else "SCRIPTED"

    def model_in_use(self):
        return self.model_name if self.ready else "none"

    # ---- loading ------------------------------------------------------------------
    def start(self):
        """Load and warm up in the background; returns at once."""
        if self.state != "idle":
            return
        self.state = "loading"
        threading.Thread(target=self.load_blocking, name="llm-load", daemon=True).start()

    def load_blocking(self):
        try:
            os.environ["OPENVINO_TELEMETRY_OPTOUT"] = "1"  # OpenVINO reports usage by default; see README
            import openvino_genai as og

            self.state = "loading"
            t0 = time.perf_counter()
            props = device_properties(self.settings)
            self._pipe = og.LLMPipeline(str(self.model_dir), self.settings.device, **props)
            self._og = og
            self.load_seconds = time.perf_counter() - t0
            try:
                template = self._pipe.get_tokenizer().chat_template or ""
            except Exception:
                template = ""
            self._has_template = bool(template.strip())
            self._thinking_template = "enable_thinking" in template

            # The first generation is slower (memory allocation, caches). Do it now so
            # the player's first question isn't the slow one.
            self.state = "warming"
            self.warmup = self._generate_now(
                [{"role": "user", "content": "Say hello in five words."}],
                max_new_tokens=8, deadline=time.monotonic() + 120)
            self.state = "ready"
            log.info("model %s ready on %s: load %.1f s, warm-up %d ms, %.1f tokens/s (%s)",
                     self.model_name, self.settings.device, self.load_seconds,
                     self.warmup.total_ms, self.warmup.tokens_per_sec, props)
        except Exception as e:  # missing package, bad model folder, device not present...
            self.state = "failed"
            self.error = f"{type(e).__name__}: {e}"
            log.error("model failed to load, staying in scripted mode: %s", self.error)

    # ---- generation ---------------------------------------------------------------
    def build_prompt(self, messages):
        tok = self._pipe.get_tokenizer()
        if self._has_template:
            if self._thinking_template:  # e.g. Qwen3: ask for a direct answer, no <think>
                try:
                    return tok.apply_chat_template(messages, add_generation_prompt=True,
                                                   extra_context={"enable_thinking": False})
                except TypeError:
                    pass
            return tok.apply_chat_template(messages, add_generation_prompt=True)
        lines = [f"{m['role'].capitalize()}: {m['content']}" for m in messages]
        return "\n".join(lines) + "\nAssistant:"

    def _generate_now(self, messages, max_new_tokens, deadline, stop_strings=None,
                      temperature=None, min_new_tokens=0, ignore_eos=False):
        og = self._og
        prompt = self.build_prompt(messages)
        gc = self._pipe.get_generation_config()
        gc.max_new_tokens = int(max_new_tokens)
        gc.apply_chat_template = False  # we applied it ourselves, above
        temp = self.settings.temperature if temperature is None else temperature
        if temp and temp > 0:
            gc.do_sample, gc.temperature, gc.top_p = True, float(temp), 0.9
        else:
            gc.do_sample = False
        if stop_strings:
            gc.stop_strings = set(stop_strings)
            gc.include_stop_str_in_output = False
        if min_new_tokens:
            gc.min_new_tokens = int(min_new_tokens)
        if ignore_eos:
            gc.ignore_eos = True

        first = [None]
        timed_out = [False]

        def streamer(_text):
            if first[0] is None:
                first[0] = time.perf_counter()
            if time.monotonic() >= deadline:
                timed_out[0] = True
                return og.StreamingStatus.STOP
            return og.StreamingStatus.RUNNING

        t0 = time.perf_counter()
        res = self._pipe.generate([prompt], gc, streamer)
        t1 = time.perf_counter()
        n = int(res.perf_metrics.get_num_generated_tokens())
        ttft = (first[0] or t1) - t0
        return GenResult(text=res.texts[0], ttft_ms=ttft * 1000, total_ms=(t1 - t0) * 1000,
                         n_tokens=n, tokens_per_sec=decode_speed(n, ttft, t1 - t0),
                         timed_out=timed_out[0])

    def generate(self, messages, max_new_tokens, timeout_s, stop_strings=None, **kw):
        """A GenResult, or None if the model is not ready, busy, failed or too slow."""
        if not self.ready:
            return None
        deadline = time.monotonic() + timeout_s
        if not self._lock.acquire(timeout=min(timeout_s * 0.5, 2.0)):
            log.info("model busy, falling back")
            return None
        box, done = {}, threading.Event()

        def work():
            try:
                box["res"] = self._generate_now(messages, max_new_tokens, deadline, stop_strings, **kw)
            except Exception as e:
                box["err"] = e
            finally:
                self._lock.release()  # released by this thread, so a late finish frees it
                done.set()

        threading.Thread(target=work, name="llm-generate", daemon=True).start()
        if not done.wait(max(0.0, deadline - time.monotonic()) + 0.75):
            log.warning("generation overran its deadline (prompt processing too slow?)")
            return None
        if "err" in box:
            self._failures += 1
            log.error("generation failed (%d in a row): %s", self._failures, box["err"])
            if self._failures >= self.MAX_CONSECUTIVE_FAILURES:
                self.state, self.error = "failed", f"{type(box['err']).__name__}: {box['err']}"
                log.error("too many failures, switching to scripted mode")
            return None
        self._failures = 0
        return box["res"]
