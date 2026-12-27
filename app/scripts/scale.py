"""Time the installed preview on a deterministic history without reading user data."""
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import time

out = Path(__file__).resolve().parents[1] / "out"
out.mkdir(exist_ok=True)
exe = Path(sys.argv[1]).resolve(strict=True) if len(sys.argv) > 1 else out / (
    "lizard.exe" if os.name == "nt" else "lizard")


def measure_launch(command, env):
    # Keep fixture generation and the separate scroll run out of peak RSS.
    start = time.perf_counter()
    with subprocess.Popen(command, env=env) as child:
        try:
            if child.wait(timeout=120):
                raise RuntimeError("First frame failed")
        except subprocess.TimeoutExpired:
            child.kill()
            raise
        elapsed = time.perf_counter() - start
        if os.name == "nt":
            import ctypes
            from ctypes import wintypes

            class Counters(ctypes.Structure):
                _fields_ = [("cb", wintypes.DWORD), ("faults", wintypes.DWORD),
                            ("peak", ctypes.c_size_t), ("other", ctypes.c_size_t * 7)]

            info = Counters()
            info.cb = ctypes.sizeof(info)
            handle = wintypes.HANDLE(int(child._handle))
            if not ctypes.windll.psapi.GetProcessMemoryInfo(handle, ctypes.byref(info), info.cb):
                raise ctypes.WinError()
            peak = info.peak
        else:
            import resource
            # This interpreter has spawned only the app. Fixture commands run
            # in the parent process, so they cannot set this high-water mark.
            peak = resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss
            if sys.platform != "darwin":
                peak *= 1024
    print(f"real {elapsed:.3f} seconds\n{peak} bytes maximum resident set size")


if len(sys.argv) > 2 and sys.argv[2] == "--first-frame":
    measure_launch([exe, "--read-only", "--render", sys.argv[3], sys.argv[4]], os.environ)
    sys.exit()

with tempfile.TemporaryDirectory(prefix="Blood scale ") as tmp:
    env = {**os.environ, "HOME": tmp, "USERPROFILE": tmp, "XDG_CONFIG_HOME": tmp,
           "GIT_CONFIG_GLOBAL": os.devnull, "GIT_CONFIG_NOSYSTEM": "1"}
    repo = Path(tmp) / "Orchard"
    repo.mkdir()

    def git(*args, data=None):
        return subprocess.check_output(["git", "-c", f"core.hooksPath={os.devnull}", *args],
                                       cwd=repo, env=env, input=data, timeout=180).strip()

    git("init", "-q", "-b", "main")
    history = bytearray()
    for i in range(100000):
        when = 1730000000 + i * 60
        message = f"Record measurement {i}"
        history.extend((f"commit refs/heads/main\ncommitter Test <test@example.invalid> {when} +0000\n"
                        f"data {len(message)}\n{message}\n\n").encode())
    git("fast-import", "--quiet", data=history + b"done\n")
    if git("rev-list", "--count", "HEAD") != b"100000":
        raise RuntimeError("Incomplete history")
    git("reset", "--mixed", "-q")
    tip = git("rev-parse", "HEAD").decode()
    refs = "".join(f"create refs/heads/team/{i} {tip}\n" for i in range(1900))
    git("update-ref", "--stdin", data=refs.encode())
    first = Path(tmp) / "scale.png"
    report = subprocess.check_output([sys.executable, __file__, exe, "--first-frame", first, repo],
                                     env=env, text=True, timeout=150)
    scroll = Path(tmp) / "scroll.png"
    frame = subprocess.run([exe, "--read-only", "--view", "scroll", "--render", scroll, repo],
                           env=env, check=True, stderr=subprocess.PIPE, text=True, timeout=240)
    metrics = re.search(r"Offscreen scroll +120 frames .* accessibility nodes (\d+)", frame.stderr)
    if not metrics or int(metrics[1]) == 0 or git("status", "--porcelain"):
        raise RuntimeError("Missing frame or accessibility data, or fixture changed")
    for image in (first, scroll):
        data = image.read_bytes()
        if not data.startswith(b"\x89PNG\r\n\x1a\n") or not data.endswith(b"IEND\xaeB\x60\x82"):
            raise RuntimeError("Incomplete screenshot")
        (out / image.name).write_bytes(data)
    report += metrics[0] + "\n"
    (out / "scale.txt").write_text(report)
    print(report, end="")
