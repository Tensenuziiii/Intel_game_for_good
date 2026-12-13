"""Step 8: the launcher ties the service to the game. These run real processes.

The Windows Job Object itself can only run on Windows; here we check its struct
layout matches the 64-bit Windows headers, and the cross-platform behaviour.
"""
import ctypes
import json
import socket
import subprocess
import sys
import time
import urllib.request

from conftest import AI_DIR

from cityai import winproc

LAUNCHER = str(AI_DIR / "launcher.py")


def free_port():
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


def health(port):
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    try:
        with opener.open(f"http://127.0.0.1:{port}/health", timeout=0.5) as r:
            return json.loads(r.read())
    except Exception:
        return None


def wait_for(cond, timeout=20):
    end = time.time() + timeout
    while time.time() < end:
        if cond():
            return True
        time.sleep(0.2)
    return False


def fake_game():
    return subprocess.Popen([sys.executable, "-c", "import time; time.sleep(120)"])


def test_job_object_struct_matches_windows_x64_layout():
    assert ctypes.sizeof(winproc.JOBOBJECT_BASIC_LIMIT_INFORMATION) == 64
    assert ctypes.sizeof(winproc.IO_COUNTERS) == 48
    assert ctypes.sizeof(winproc.JOBOBJECT_EXTENDED_LIMIT_INFORMATION) == 144


def test_process_alive():
    game = fake_game()
    assert winproc.process_alive(game.pid)
    game.kill()
    game.wait()
    assert not winproc.process_alive(game.pid)


def test_service_stops_when_the_game_exits(tmp_path):
    port, game = free_port(), fake_game()
    launcher = subprocess.Popen([sys.executable, LAUNCHER, "--parent-pid", str(game.pid), "--port", str(port),
                                 "--log-dir", str(tmp_path), "--no-llm"])
    try:
        assert wait_for(lambda: health(port) is not None), "service never came up"
        assert health(port)["mode"] == "scripted"
        game.kill()
        game.wait()
        assert wait_for(lambda: launcher.poll() is not None, 15), "launcher kept running"
        assert wait_for(lambda: health(port) is None, 10), "service outlived the game"
    finally:
        game.kill()
        launcher.kill()


def test_service_stops_when_the_launcher_is_killed(tmp_path):
    port, game = free_port(), fake_game()
    launcher = subprocess.Popen([sys.executable, LAUNCHER, "--parent-pid", str(game.pid), "--port", str(port),
                                 "--log-dir", str(tmp_path), "--no-llm"])
    try:
        assert wait_for(lambda: health(port) is not None)
        launcher.kill()  # like Task Manager "End task"
        launcher.wait()
        assert wait_for(lambda: health(port) is None, 10), "service outlived its launcher"
    finally:
        game.kill()


def test_port_taken_by_another_program_exits_4(tmp_path):
    port = free_port()
    blocker = socket.socket()
    blocker.bind(("127.0.0.1", port))
    blocker.listen(5)
    try:
        code = subprocess.call([sys.executable, LAUNCHER, "--port", str(port), "--log-dir", str(tmp_path)],
                               timeout=30)
        assert code == 4
    finally:
        blocker.close()


def test_already_running_service_is_reused(tmp_path):
    port = free_port()
    mock = subprocess.Popen([sys.executable, str(AI_DIR / "mock_server.py"), "--port", str(port)],
                            stdout=subprocess.DEVNULL)
    try:
        assert wait_for(lambda: health(port) is not None)
        code = subprocess.call([sys.executable, LAUNCHER, "--port", str(port), "--log-dir", str(tmp_path)],
                               timeout=30)
        assert code == 0 and health(port)["mode"] == "mock"
    finally:
        mock.kill()


def test_crash_loop_falls_back_to_scripted_then_gives_up(tmp_path):
    port = free_port()
    # A bad --threads value makes every server start fail, like a crash would.
    code = subprocess.call([sys.executable, LAUNCHER, "--port", str(port), "--log-dir", str(tmp_path),
                            "--threads", "not-a-number"], timeout=60)
    text = (tmp_path / "launcher.log").read_text(encoding="utf-8")
    assert "restarting in scripted-only mode" in text
    assert code == 1
