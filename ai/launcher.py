#!/usr/bin/env python3
"""Starts the AI service for the game and makes sure it dies with the game.

The game runs this once at start-up (see ai/README.md for the GDScript):

    <python> ai/launcher.py --parent-pid <the game's process id>

What it does:
  1. If an AI service already answers on port 8765, it leaves it alone and exits 0.
     If some other program holds the port, it exits 4; the game uses scripted lines.
  2. Starts ai/server.py as a child: no console window, below-normal priority.
  3. On Windows, puts the child in a Job Object with "kill on job close", so if this
     launcher ends for any reason (normal exit, crash, Task Manager) Windows kills
     the service too.
  4. Watches the game's process. When the game exits or crashes, the launcher
     stops the service and exits.
  5. If the service crashes it is restarted; after two quick crashes in a row it is
     restarted with --no-llm (scripted lines only), because a native crash in the
     model would otherwise repeat forever. The game keeps a working service either way.

Any other flags are passed through to server.py (e.g. --model, --threads).
Logs go to the service log folder (default %LOCALAPPDATA%\\CityGame\\logs on Windows).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
os.environ["OPENVINO_TELEMETRY_OPTOUT"] = "1"

if sys.stdout is None:  # started with pythonw.exe
    sys.stdout = open(os.devnull, "w")
if sys.stderr is None:
    sys.stderr = open(os.devnull, "w")

import argparse  # noqa: E402
import logging  # noqa: E402
import signal  # noqa: E402
import subprocess  # noqa: E402
import time  # noqa: E402
from pathlib import Path  # noqa: E402

from cityai import winproc  # noqa: E402
from cityai.settings import default_log_dir  # noqa: E402

HERE = Path(__file__).resolve().parent
SERVER = HERE / "server.py"
EXIT_PORT_TAKEN = 4
QUICK_CRASH_S = 60
log = logging.getLogger("cityai.launcher")


def service_python():
    """pythonw.exe (no console) next to python.exe when there is one, else the same Python."""
    exe = Path(sys.executable)
    if winproc.IS_WINDOWS and exe.name.lower() == "python.exe":
        windowless = exe.with_name("pythonw.exe")
        if windowless.exists():
            return str(windowless)
    return str(exe)


def start_service(port, extra, job, log_dir):
    cmd = [service_python(), str(SERVER), "--port", str(port), "--parent-pid", str(os.getpid())] + extra
    log.info("starting: %s", " ".join(cmd))
    out = open(log_dir / "ai_service_stdout.log", "a", encoding="utf-8")
    proc = subprocess.Popen(cmd, cwd=str(HERE), stdout=out, stderr=subprocess.STDOUT,
                            stdin=subprocess.DEVNULL, creationflags=winproc.child_creation_flags())
    try:
        job.add(proc)
    except OSError as e:  # e.g. already in a job that forbids nesting; parent-pid watch still works
        log.warning("could not add the service to the job object: %s", e)
    return proc


def stop(proc):
    if proc and proc.poll() is None:
        proc.terminate()
        try:
            proc.wait(timeout=5)
        except subprocess.TimeoutExpired:
            proc.kill()


def main(argv=None):
    ap = argparse.ArgumentParser(description="Start the AI service tied to the game's lifetime")
    ap.add_argument("--parent-pid", type=int, default=0, help="the game's process id")
    ap.add_argument("--port", type=int, default=8765)
    ap.add_argument("--log-dir", type=Path, default=None)
    args, extra = ap.parse_known_args(argv)

    log_dir = args.log_dir or default_log_dir()
    log_dir.mkdir(parents=True, exist_ok=True)
    handlers = [logging.FileHandler(log_dir / "launcher.log", encoding="utf-8")]
    if sys.stderr:
        handlers.append(logging.StreamHandler())
    logging.basicConfig(level=logging.INFO, handlers=handlers,
                        format="%(asctime)s %(levelname)s launcher: %(message)s")
    extra = extra + ["--log-dir", str(log_dir)]

    import server  # for the port check helpers
    if server.port_in_use(args.port):
        who = server.probe_health(args.port)
        if who:
            log.info("AI service already running on port %d (%s); nothing to do", args.port, who)
            return 0
        log.error("port %d is used by another program; the game will use scripted lines", args.port)
        return EXIT_PORT_TAKEN

    job = winproc.KillOnCloseJob()
    stopping = {"now": False}

    def on_signal(*_):
        stopping["now"] = True
    for sig in (signal.SIGINT, signal.SIGTERM, getattr(signal, "SIGBREAK", None)):
        if sig is not None:
            signal.signal(sig, on_signal)

    scripted_only = False
    crashes = []
    proc = start_service(args.port, extra, job, log_dir)
    started = time.monotonic()
    try:
        while not stopping["now"]:
            if args.parent_pid and not winproc.process_alive(args.parent_pid):
                log.info("game process %d has exited; stopping the AI service", args.parent_pid)
                break
            code = proc.poll()
            if code is not None:
                if code == server.EXIT_ALREADY_RUNNING:
                    log.info("another AI service took the port; leaving it running")
                    return 0
                if code == server.EXIT_PORT_TAKEN:
                    return EXIT_PORT_TAKEN
                ran_for = time.monotonic() - started
                crashes = [t for t in crashes if time.monotonic() - t < QUICK_CRASH_S * 3]
                if ran_for < QUICK_CRASH_S:
                    crashes.append(time.monotonic())
                log.error("AI service exited with code %s after %.0f s", code, ran_for)
                if len(crashes) >= 2 and not scripted_only:
                    log.error("two quick crashes: restarting in scripted-only mode (--no-llm)")
                    scripted_only = True
                    extra = extra + ["--no-llm"]
                elif len(crashes) >= 4:
                    log.error("the service keeps crashing even without the model; giving up")
                    return 1
                time.sleep(1)
                proc = start_service(args.port, extra, job, log_dir)
                started = time.monotonic()
            time.sleep(0.5)
    finally:
        stop(proc)
    return 0


if __name__ == "__main__":
    sys.exit(main())
