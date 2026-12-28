#!/usr/bin/python3 -I
"""История буфера обмена для Nodes (NdClip.qml): cliphist и то, чего он не хранит, — время, размер, картинки файлами.

  clips.py list              записи, новые сверху: [{id, kind, text, pic, w, h, n, t, pin}]
  clips.py mark              буфер изменился: запомнить время новых записей (зовёт оболочка, когда меняется база)
  clips.py info ID…          размер, полный текст (до 6000 знаков) или файл картинки
  clips.py copy ID           положить в буфер
  clips.py paste ID          то же и вставить в окно с фокусом (Shift+Insert, как в Omarchy)
  clips.py pin ID            закрепить / открепить (общий список с Clip из glyph-rice)
  clips.py del ID…           удалить; закреплённые остаются

kind: text | link | image | code | file. Время известно только у записей, сделанных, пока Nodes был включён.
Копии картинок лежат в ~/.cache/omarchy/nodes-clips (только для владельца) и пропадают вместе с записью.
"""
import fcntl
import json
import os
import re
import subprocess
import sys
import time

HOME = os.path.expanduser("~")
STATE = os.environ.get("XDG_STATE_HOME") or HOME + "/.local/state"
META = STATE + "/omarchy/nodes-clips.json"
PINS = HOME + "/.local/state/omarchy/clip-held"      # путь из glyph/Clip.qml
PICS = (os.environ.get("XDG_CACHE_HOME") or HOME + "/.cache") + "/omarchy/nodes-clips"
BINARY = re.compile(r"^\[\[ binary data (.+?) (\w+) (\d+)x(\d+) \]\]$")


def cliphist(*args, data=None):
    return subprocess.run(["cliphist", *args], input=data, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL).stdout


def entries():
    out = []
    for line in cliphist("list").decode("utf-8", "replace").split("\n"):
        i, tab, text = line.partition("\t")
        if tab and i.isdigit():
            out.append((i, text))
    return out


def load():
    try:
        with open(META) as f:
            d = json.load(f)
        return {"top": int(d["top"]), "of": {str(k): dict(v) for k, v in d["of"].items()}}
    except (OSError, ValueError, KeyError, TypeError, AttributeError):
        return {"top": 0, "of": {}}


def save(d):
    os.makedirs(os.path.dirname(META), exist_ok=True)
    tmp = f"{META}.{os.getpid()}"
    with open(os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w") as f:
        json.dump(d, f, separators=(",", ":"))
    os.replace(tmp, META)


class Locked:
    """Записи меняют разные процессы (mark — из оболочки, info — из панели): по очереди."""
    def __enter__(self):
        os.makedirs(os.path.dirname(META), exist_ok=True)
        self.f = open(META + ".lock", "w")
        fcntl.flock(self.f, fcntl.LOCK_EX)
        self.d = load()
        return self.d

    def __exit__(self, kind, *_):
        if kind is None:
            save(self.d)
        self.f.close()


def pins():
    try:
        with open(PINS) as f:
            return [x for x in f.read().split("\n") if x]
    except OSError:
        return []


def kind(text):
    s = text.strip()
    if BINARY.match(s):
        return "image"
    if s.startswith("[[ binary data"):
        return "file"
    if re.match(r"^(https?|ftp)://\S+$", s) or re.match(r"^www\.\S+\.\S+$", s):
        return "link"
    if re.match(r"^(file://|~/|/)\S", s) and "\n" not in s and not s.startswith("//"):
        return "file"
    if re.search(r"[{};]\s*$|^\s*(def|class|import|from|function|const|let|var|local|return|if|for|#include|#!|<\w+[ >])\b"
                 r"|=>|\)\s*\{|</\w+>|^(sudo|git|cd|hyprctl|pacman|paru|yay|npm|cargo|systemctl|curl|python3?|just) ", s):
        return "code"
    return "text"


def known(d, rows, now):
    """Записи новее последней виденной получают время now (None — неизвестно); ушедшие забываются."""
    ids = {i for i, _ in rows}
    for i, _ in rows:
        if int(i) > d["top"] and now and d["top"]:
            d["of"].setdefault(i, {})["t"] = now
    if rows:
        d["top"] = max(d["top"], max(int(i) for i in ids))
    for i in [i for i in d["of"] if i not in ids]:
        del d["of"][i]
    return ids


def sweep(ids):
    if os.path.isdir(PICS):
        for name in os.listdir(PICS):
            if name.split(".")[0] not in ids:
                os.unlink(os.path.join(PICS, name))


def cmd_mark():
    with Locked() as d:
        sweep(known(d, entries(), int(time.time())))


def cmd_list():
    rows = entries()
    with Locked() as d:
        # запись моложе двух секунд могла опередить mark: время — сейчас; остальные новые копировали без нас
        try:
            fresh = time.time() - os.stat((os.environ.get("XDG_CACHE_HOME") or HOME + "/.cache") + "/cliphist/db").st_mtime < 2
        except OSError:
            fresh = False
        known(d, rows, int(time.time()) if fresh else None)
        of = d["of"]
        held, out = set(pins()), []
        for i, text in rows:
            m, pic = of.get(i, {}), BINARY.match(text.strip())
            o = {"id": i, "kind": kind(text), "text": text, "pin": i in held, "t": m.get("t", 0), "n": m.get("n", 0)}
            if pic:
                o.update(w=int(pic[3]), h=int(pic[4]), about=pic[1], ext=pic[2].upper())
                if m.get("ext"):
                    path = f"{PICS}/{i}.{m['ext']}"
                    o["pic"] = path if os.path.exists(path) else ""
            out.append(o)
    print(json.dumps(out, ensure_ascii=False))


def cmd_info(*ids):
    rows, got = dict(entries()), {}
    for i in ids:
        if i not in rows:
            continue
        raw = cliphist("decode", i)
        o, pic = {"n": len(raw)}, BINARY.match(rows[i].strip())
        if pic:
            ext = re.sub(r"\W", "", pic[2]).lower() or "png"
            os.makedirs(PICS, mode=0o700, exist_ok=True)
            path = f"{PICS}/{i}.{ext}"
            if not os.path.exists(path):
                with open(os.open(path + ".part", os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "wb") as f:
                    f.write(raw)
                os.replace(path + ".part", path)
            o.update(ext=ext, pic=path)
        else:
            o["full"] = raw[:24000].decode("utf-8", "replace")[:6000]
        got[i] = o
    with Locked() as d:
        for i, o in got.items():
            d["of"].setdefault(i, {}).update({k: o[k] for k in ("n", "ext") if k in o})
    print(json.dumps(got, ensure_ascii=False))


def cmd_copy(i):
    pic = BINARY.match(dict(entries()).get(i, "").strip())
    raw = cliphist("decode", i)
    if not raw:
        sys.exit(f"записи {i} нет")
    mime = ["--type", "image/" + {"jpg": "jpeg"}.get(pic[2], pic[2])] if pic else []
    subprocess.run(["wl-copy", *mime], input=raw, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=True)


def cmd_paste(i):
    cmd_copy(i)
    time.sleep(0.2)      # центр закрывается, фокус возвращается окну
    subprocess.run(["wtype", "-M", "shift", "-k", "Insert", "-m", "shift"], stderr=subprocess.DEVNULL)


def cmd_pin(i):
    held = pins()
    held = [x for x in held if x != i] if i in held else held + [i]
    os.makedirs(os.path.dirname(PINS), exist_ok=True)
    with open(PINS, "w") as f:
        f.write("\n".join(held))


def cmd_del(*ids):
    held = set(pins())
    gone = [i for i in ids if i.isdigit() and i not in held]
    if gone:
        cliphist("delete", data="".join(f"{i}\t\n" for i in gone).encode())
        cmd_mark()


if __name__ == "__main__":
    args = sys.argv[1:]
    run = {"list": cmd_list, "mark": cmd_mark, "info": cmd_info, "copy": cmd_copy, "paste": cmd_paste, "pin": cmd_pin, "del": cmd_del}.get(args[0] if args else "")
    if not run or (args[0] in ("copy", "paste", "pin") and len(args) != 2) or any(not a.isdigit() for a in args[1:]):
        sys.exit(__doc__)
    run(*args[1:])
