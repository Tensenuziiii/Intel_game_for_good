"""Measured numbers only.

Everything here is filled from real calls. Before anything has been measured the
values are 0, never a guess (contracts/API.md, GET /telemetry).

"offline" is a check, not a promise. Two conditions must hold:
  1. A Python audit hook watches every outgoing socket connection the service makes.
     Any connection to a host that is not this machine flips offline to false.
  2. OPENVINO_TELEMETRY_OPTOUT=1 is set. In testing, OpenVINO GenAI counted every
     pipeline run in ~/intel/stats and contacted www.google-analytics.com unless this
     variable was set. That traffic comes from native code, which the hook in (1)
     cannot see, so the variable is the real guard. server.py sets it before import.
"""
import os
import collections
import ipaddress
import statistics
import sys
import threading
import time

_LOCAL_NAMES = {"localhost", "localhost.localdomain", "ip6-localhost", ""}


def _is_local(host):
    if isinstance(host, bytes):
        host = host.decode(errors="ignore")
    host = str(host).strip("[]").lower()
    if host in _LOCAL_NAMES:
        return True
    try:
        return ipaddress.ip_address(host).is_loopback
    except ValueError:
        return False


class NetworkWatch:
    """Installed once per process. Audit hooks cannot be removed, so keep it tiny."""

    _installed = False
    external_connections = []  # [(time, address)]

    @classmethod
    def install(cls):
        if cls._installed:
            return
        cls._installed = True

        def hook(event, args):
            if event != "socket.connect":
                return
            try:
                address = args[1]
                host = address[0] if isinstance(address, tuple) else address
                if isinstance(host, str) and host.startswith("/"):
                    return  # Unix socket, local by definition
                if not _is_local(host):
                    cls.external_connections.append((time.time(), str(address)))
            except Exception:
                pass

        sys.addaudithook(hook)

    @classmethod
    def offline(cls):
        return not cls.external_connections and os.environ.get("OPENVINO_TELEMETRY_OPTOUT") == "1"


class Telemetry:
    def __init__(self, history=500):
        self._lock = threading.Lock()
        self.last_latency_ms = 0
        self.last_tokens_per_sec = 0.0
        self.calls = collections.deque(maxlen=history)

    def record_request(self, endpoint, latency_ms, source, gen=None, note=None):
        """One finished request. gen is an llm.GenResult when the model ran."""
        with self._lock:
            self.last_latency_ms = int(latency_ms)
            if gen is not None and gen.tokens_per_sec > 0:
                self.last_tokens_per_sec = round(gen.tokens_per_sec, 1)
            self.calls.append({
                "t": round(time.time(), 3),
                "endpoint": endpoint,
                "latency_ms": int(latency_ms),
                "source": source,
                "ttft_ms": round(gen.ttft_ms, 1) if gen else None,
                "tokens": gen.n_tokens if gen else None,
                "tokens_per_sec": round(gen.tokens_per_sec, 1) if gen else None,
                "timed_out": gen.timed_out if gen else None,
                "note": note,
            })

    def contract_view(self, device, model):
        with self._lock:
            return {
                "device": device,
                "model": model,
                "last_latency_ms": self.last_latency_ms,
                "tokens_per_sec": self.last_tokens_per_sec,
                "offline": NetworkWatch.offline(),
            }

    def detail_view(self):
        """Extra numbers for benchmarks and debugging. Not part of the contract."""
        with self._lock:
            calls = list(self.calls)

        def med(key, endpoint=None, source=None):
            vals = [c[key] for c in calls if c.get(key) is not None
                    and (endpoint is None or c["endpoint"] == endpoint)
                    and (source is None or c["source"] == source)]
            return round(statistics.median(vals), 1) if vals else 0

        by_source = collections.Counter((c["endpoint"], c["source"]) for c in calls)
        return {
            "calls": len(calls),
            "by_endpoint_and_source": {f"{e} {s}": n for (e, s), n in sorted(by_source.items())},
            "median_chat_latency_ms_llm": med("latency_ms", "/npc/chat", "llm"),
            "median_ttft_ms": med("ttft_ms"),
            "median_tokens_per_sec": med("tokens_per_sec"),
            "external_connections": [a for _, a in NetworkWatch.external_connections[-5:]],
            "recent": calls[-10:],
        }
