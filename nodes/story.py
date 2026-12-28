#!/usr/bin/python3
"""Запись окна Spotify Story (NdStory.qml): story.py <имя файла без расширения>.

Находит окно через hyprctl, пишет его область gpu-screen-recorder со звуком вывода, курсора в кадре нет. В stdout:
«ready» — запись пошла, «saved <путь>» — готово, «error <что>». Остановка — SIGTERM или SIGINT.
"""
import json
import os
import re
import shutil
import signal
import subprocess
import sys
import time
from pathlib import Path

TITLE = "Spotify Story"
# по этому файлу NdTicks красит отметку стола в красный
MARK = Path(os.environ.get("XDG_RUNTIME_DIR") or "/tmp") / "omarchy-nodes-story-pid"


def say(*a):
    print(*a, flush=True)


def folder():
    d = os.environ.get("OMARCHY_SCREENRECORD_DIR")
    if not d:
        try:
            d = subprocess.run(["xdg-user-dir", "VIDEOS"], capture_output=True, text=True).stdout.strip()
        except OSError:
            d = ""
    d = Path(d) if d and Path(d) != Path.home() else Path.home() / "Videos"
    d.mkdir(parents=True, exist_ok=True)
    return d


def region():
    all_ = json.loads(subprocess.run(["hyprctl", "clients", "-j"], capture_output=True, text=True).stdout or "[]")
    for w in all_:
        if w["title"] == TITLE and w["mapped"] and not w["hidden"]:
            (x, y), (ww, hh) = w["at"], w["size"]
            # картинка 9:16 стоит посередине окна
            cw = min(ww, hh * 9 / 16)
            ch = cw * 16 / 9
            cw, ch = int(cw) // 2 * 2, int(ch) // 2 * 2
            return f"{cw}x{ch}+{round(x + (ww - cw) / 2)}+{round(y + (hh - ch) / 2)}"
    return None


def main():
    name = re.sub(r"[/\0\n]+", " ", sys.argv[1] if len(sys.argv) > 1 else "").strip(" .")[:80] or "story"
    if not shutil.which("gpu-screen-recorder"):
        return say("error recorder")
    r = region()
    if not r:
        return say("error window")
    out = folder() / f"{name} {time.strftime('%Y-%m-%d %H-%M-%S')}.mp4"
    # до запуска: иначе диктофон унаследует «SIGINT не слушать» и не остановится
    stop = []
    for s in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
        signal.signal(s, lambda *_: stop.append(1))
    rec = subprocess.Popen(["gpu-screen-recorder", "-w", "region", "-region", r, "-s", "1080x1920", "-k", "auto", "-f", "60", "-fm", "cfr",
                            "-fallback-cpu-encoding", "yes", "-cursor", "no", "-a", "default_output", "-ac", "aac", "-o", str(out)],
                           stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True, start_new_session=True)
    MARK.write_text(str(rec.pid))
    try:
        t0 = time.time()
        while rec.poll() is None and not out.exists() and not stop and time.time() - t0 < 12:
            time.sleep(0.05)
        if out.exists():
            say("ready")
            while rec.poll() is None and not stop and time.time() - t0 < 600:
                time.sleep(0.05)
        if rec.poll() is None:
            rec.send_signal(signal.SIGINT)
            try:
                rec.wait(20)
            except subprocess.TimeoutExpired:
                rec.kill()
                rec.wait()
    finally:
        MARK.unlink(missing_ok=True)
    if out.exists() and out.stat().st_size > 0:
        say("saved", out)
    else:
        say("error", ((rec.stderr.read() or "").strip().splitlines() or ["record"])[-1][:120])


main()
