"""Process helpers: tie the AI service's life to the game's, and keep it polite.

On Windows a child process normally outlives its parent. A Job Object with
JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE fixes that: when the last handle to the job
closes (the launcher exits, crashes or is killed), Windows kills every process in
it. The launcher also watches the game's process and exits when it goes, so a game
crash takes the service down with it.

Standard library only (ctypes). Struct layouts use fixed-size types so they match
the 64-bit Windows headers; tests/test_launcher.py checks the size (144 bytes).
"""
import ctypes
import os
import sys
import time

IS_WINDOWS = sys.platform == "win32"

# Windows constants (winnt.h / winbase.h)
JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE = 0x00002000
JOB_OBJECT_EXTENDED_LIMIT_INFORMATION_CLASS = 9
BELOW_NORMAL_PRIORITY_CLASS = 0x00004000
CREATE_NO_WINDOW = 0x08000000
SYNCHRONIZE = 0x00100000
PROCESS_QUERY_LIMITED_INFORMATION = 0x1000
WAIT_OBJECT_0 = 0x0
WAIT_TIMEOUT = 0x102


class IO_COUNTERS(ctypes.Structure):
    _fields_ = [(name, ctypes.c_uint64) for name in (
        "ReadOperationCount", "WriteOperationCount", "OtherOperationCount",
        "ReadTransferCount", "WriteTransferCount", "OtherTransferCount")]


class JOBOBJECT_BASIC_LIMIT_INFORMATION(ctypes.Structure):
    _fields_ = [
        ("PerProcessUserTimeLimit", ctypes.c_int64),   # LARGE_INTEGER
        ("PerJobUserTimeLimit", ctypes.c_int64),
        ("LimitFlags", ctypes.c_uint32),                # DWORD
        ("MinimumWorkingSetSize", ctypes.c_size_t),     # SIZE_T
        ("MaximumWorkingSetSize", ctypes.c_size_t),
        ("ActiveProcessLimit", ctypes.c_uint32),
        ("Affinity", ctypes.c_size_t),                  # ULONG_PTR
        ("PriorityClass", ctypes.c_uint32),
        ("SchedulingClass", ctypes.c_uint32),
    ]


class JOBOBJECT_EXTENDED_LIMIT_INFORMATION(ctypes.Structure):
    _fields_ = [
        ("BasicLimitInformation", JOBOBJECT_BASIC_LIMIT_INFORMATION),
        ("IoInfo", IO_COUNTERS),
        ("ProcessMemoryLimit", ctypes.c_size_t),
        ("JobMemoryLimit", ctypes.c_size_t),
        ("PeakProcessMemoryUsed", ctypes.c_size_t),
        ("PeakJobMemoryUsed", ctypes.c_size_t),
    ]


def _kernel32():
    k = ctypes.WinDLL("kernel32", use_last_error=True)
    HANDLE, BOOL, DWORD = ctypes.c_void_p, ctypes.c_int, ctypes.c_uint32
    k.CreateJobObjectW.restype = HANDLE
    k.CreateJobObjectW.argtypes = [ctypes.c_void_p, ctypes.c_wchar_p]
    k.SetInformationJobObject.restype = BOOL
    k.SetInformationJobObject.argtypes = [HANDLE, ctypes.c_int, ctypes.c_void_p, DWORD]
    k.AssignProcessToJobObject.restype = BOOL
    k.AssignProcessToJobObject.argtypes = [HANDLE, HANDLE]
    k.OpenProcess.restype = HANDLE
    k.OpenProcess.argtypes = [DWORD, BOOL, DWORD]
    k.WaitForSingleObject.restype = DWORD
    k.WaitForSingleObject.argtypes = [HANDLE, DWORD]
    k.CloseHandle.restype = BOOL
    k.CloseHandle.argtypes = [HANDLE]
    k.GetCurrentProcess.restype = HANDLE
    k.SetPriorityClass.restype = BOOL
    k.SetPriorityClass.argtypes = [HANDLE, DWORD]
    return k


class KillOnCloseJob:
    """A Job Object that kills its processes when this (the launcher) process ends."""

    def __init__(self):
        self.handle = None
        if not IS_WINDOWS:
            return
        k = _kernel32()
        handle = k.CreateJobObjectW(None, None)
        if not handle:
            raise OSError(ctypes.get_last_error(), "CreateJobObjectW failed")
        info = JOBOBJECT_EXTENDED_LIMIT_INFORMATION()
        info.BasicLimitInformation.LimitFlags = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE
        if not k.SetInformationJobObject(handle, JOB_OBJECT_EXTENDED_LIMIT_INFORMATION_CLASS,
                                         ctypes.byref(info), ctypes.sizeof(info)):
            raise OSError(ctypes.get_last_error(), "SetInformationJobObject failed")
        self.handle = handle  # deliberately never closed: process exit closes it

    def add(self, popen):
        if not IS_WINDOWS or not self.handle:
            return False
        k = _kernel32()
        if not k.AssignProcessToJobObject(self.handle, ctypes.c_void_p(int(popen._handle))):
            raise OSError(ctypes.get_last_error(), "AssignProcessToJobObject failed")
        return True


def process_alive(pid):
    if not pid or pid <= 0:
        return False
    if IS_WINDOWS:
        k = _kernel32()
        h = k.OpenProcess(SYNCHRONIZE | PROCESS_QUERY_LIMITED_INFORMATION, False, pid)
        if not h:
            return False
        try:
            return k.WaitForSingleObject(h, 0) == WAIT_TIMEOUT
        finally:
            k.CloseHandle(h)
    try:
        os.kill(pid, 0)
    except ProcessLookupError:
        return False
    except PermissionError:
        return True
    return True


def wait_for_exit(pid, poll_s=1.0, stop=None):
    """Block until the process is gone (or stop() returns True)."""
    while process_alive(pid):
        if stop and stop():
            return False
        time.sleep(poll_s)
    return True


def lower_own_priority():
    """Below-normal priority: when the CPU is busy, the game's threads go first."""
    try:
        if IS_WINDOWS:
            k = _kernel32()
            return bool(k.SetPriorityClass(k.GetCurrentProcess(), BELOW_NORMAL_PRIORITY_CLASS))
        os.nice(5)
        return True
    except Exception:
        return False


def child_creation_flags(hidden=True):
    """Popen creationflags for the service on Windows (no console window, low priority)."""
    if not IS_WINDOWS:
        return 0
    return BELOW_NORMAL_PRIORITY_CLASS | (CREATE_NO_WINDOW if hidden else 0)
