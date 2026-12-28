#!/usr/bin/python3 -I
"""Заметки Nodes (NdNote.qml).

  notes.py where ПАПКА   имя папки для подписи в окне
  notes.py save ПАПКА    stdin — {title, text, today}; печатает, куда записано
  notes.py list ПАПКА    JSON [{name, path, day, head}], новые сверху: сама папка и ежедневные заметки, без вложенных

Папка по умолчанию — ~/Notes. Новая заметка — всегда новый файл: занятое имя получает номер. «Сегодня» дописывает в конец
заметки дня (ГГГГ-ММ-ДД.md); если папка лежит в хранилище Obsidian — в ту, что задана в его ежедневных заметках.
"""
import json
import os
import re
import sys
import time


def base(arg):
    return os.path.realpath(os.path.expanduser(arg.strip() or "~/Notes"))


def short(path):
    home = os.path.expanduser("~")
    return "~" + path[len(home):] if path.startswith(home + "/") else path


def daily(box):
    """Папка ежедневных заметок."""
    d = box
    while d != "/":
        if os.path.isdir(d + "/.obsidian"):
            try:
                with open(d + "/.obsidian/daily-notes.json") as f:
                    sub = os.path.realpath(os.path.join(d, (json.load(f).get("folder") or "").strip("/")))
                return sub if sub == d or sub.startswith(d + "/") else box
            except (OSError, ValueError, AttributeError):
                return box
        d = os.path.dirname(d)
    return box


def name(title, text):
    s = title or next((x for x in text.splitlines() if x.strip()), "")
    s = re.sub(r'[\\/:*?"<>|#^\[\]\x00-\x1f]', " ", s)
    s = re.sub(r"\s+", " ", s).strip(" .")
    if len(s) > 60:
        s = s[:60].rsplit(" ", 1)[0]
    return s or time.strftime("%Y-%m-%d %H-%M")


def save(box):
    job = json.load(sys.stdin)
    title, text = str(job.get("title") or ""), str(job.get("text") or "")
    if job.get("today"):
        box = daily(box)
        os.makedirs(box, exist_ok=True)
        path = f"{box}/{time.strftime('%Y-%m-%d')}.md"
        head = f"## {time.strftime('%H:%M')}" + (f" {title}" if title else "")
        lead = "\n" if os.path.exists(path) and os.path.getsize(path) else ""
        if lead:
            with open(path, "rb") as f:
                f.seek(-1, 2)
                lead = "\n" if f.read(1) == b"\n" else "\n\n"
        with open(path, "a") as f:
            f.write(f"{lead}{head}\n\n{text}\n" if text else f"{lead}{head}\n")
        return path
    os.makedirs(box, exist_ok=True)
    stem = name(title, text)
    for n in range(1, 1000):
        path = f"{box}/{stem}{'' if n == 1 else f' {n}'}.md"
        try:
            with open(path, "x") as f:
                f.write(text + "\n" if text else "")
            return path
        except FileExistsError:
            continue
    raise OSError("слишком много заметок с этим именем")


def listing(box):
    """День заметки — из имени (ГГГГ-ММ-ДД), иначе когда её меняли."""
    seen = {}
    for d in {box, daily(box)}:
        try:
            for f in os.scandir(d):
                if f.name.endswith(".md") and not f.name.startswith(".") and f.is_file():
                    seen[f.path] = f.stat().st_mtime
        except OSError:
            pass
    out = []
    for n, (path, at) in enumerate(sorted(seen.items(), key=lambda x: -x[1])[:400]):
        stem = os.path.basename(path)[:-3]
        day = re.match(r"\d{4}-\d\d-\d\d", stem)
        head = ""
        if n < 8:
            try:
                with open(path, errors="replace") as f:
                    lines = [x.strip(" #>*-\t") for x in f.read(2000).splitlines()]
                head = next((x for x in lines if x and x != stem and x != "---"), "")[:120]
            except OSError:
                pass
        out.append({"name": stem, "path": path, "day": day.group() if day else time.strftime("%Y-%m-%d", time.localtime(at)), "head": head})
    return out


if __name__ == "__main__":
    what, arg = (sys.argv[1:] + ["", ""])[:2]
    try:
        if what == "where":
            print(os.path.basename(base(arg)))
        elif what == "list":
            print(json.dumps(listing(base(arg)), ensure_ascii=False))
        elif what == "save":
            print(short(save(base(arg))))
        else:
            sys.exit(__doc__)
    except OSError as e:
        print(e.strerror or e)
        sys.exit(1)
