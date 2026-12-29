#!/usr/bin/python3
"""Данные страниц «Программы», «Клавиши» и «О системе» панели настроек (SysShared.qml).

system.py programs            → JSON [{id, t, cur, opts: [{v, l}]}] — только установленное
system.py set <id> <значение> → сделать программой по умолчанию
system.py keys                → JSON [{g, c, t}] — группа, сочетание, действие
system.py about               → JSON [[раздел, название, значение], …]
system.py updates             → число обновлений, «-1» — проверить не вышло
"""
import glob
import json
import os
import re
import shutil
import subprocess
import sys

TERMINALS = {"kitty": "kitty", "ghostty": "Ghostty", "foot": "foot", "alacritty": "Alacritty"}
EDITORS = {"nvim": ("nvim", "Neovim"), "code": ("code", "VS Code"), "helix": ("helix", "Helix"), "vim": ("vim", "Vim"), "zed": ("zeditor", "Zed"),
           "cursor": ("cursor", "Cursor"), "sublime_text": ("subl", "Sublime Text"), "emacs": ("emacs", "Emacs"), "plain": ("plain", "Plain")}
# браузеры, которые умеет ставить Omarchy: с ними он заодно настраивает расширения
BROWSERS = {"chromium.desktop": "chromium", "google-chrome.desktop": "chrome", "brave-browser.desktop": "brave", "brave-origin.desktop": "brave-origin",
            "microsoft-edge.desktop": "edge", "firefox.desktop": "firefox", "zen.desktop": "zen", "org.ladybird.Ladybird.desktop": "ladybird"}
KINDS = {
    "files": ("Folders", ["inode/directory"]),
    "images": ("Pictures", ["image/png", "image/jpeg", "image/webp", "image/gif", "image/bmp", "image/tiff", "image/avif", "image/svg+xml"]),
    "video": ("Video", ["video/mp4", "video/x-matroska", "video/webm", "video/quicktime", "video/x-msvideo"]),
    "music": ("Music", ["audio/mpeg", "audio/flac", "audio/ogg", "audio/x-wav", "audio/mp4", "audio/x-vorbis+ogg", "audio/x-opus+ogg"]),
    "pdf": ("PDF", ["application/pdf"]),
    "mail": ("Mail links", ["x-scheme-handler/mailto"]),
    "archives": ("Archives", ["application/zip", "application/x-tar", "application/x-compressed-tar", "application/x-7z-compressed", "application/vnd.rar"]),
}


def out(*argv, timeout=10):
    try:
        return subprocess.run(argv, capture_output=True, text=True, timeout=timeout).stdout.strip()
    except (OSError, subprocess.TimeoutExpired):
        return ""


def gio():
    from gi.repository import Gio
    return Gio


def options(apps):
    seen = {a.get_id(): a.get_display_name() for a in apps if a.get_id()}
    names = list(seen.values())
    # одинаковые имена (своя и чужая запись одной программы) различаем по файлу
    return sorted(({"v": i, "l": n if names.count(n) == 1 else f"{n} ({i.removesuffix('.desktop')})"} for i, n in seen.items()), key=lambda o: o["l"].lower())


def browsers(Gio):
    return [a for a in Gio.AppInfo.get_recommended_for_type("x-scheme-handler/https")
            if a.get_id() in BROWSERS or "WebBrowser" in (a.get_categories() or "").split(";") and a.get_id() != "omarchy-browser.desktop"]


def programs():
    Gio, rows = gio(), []
    rows.append({"id": "browser", "t": "Browser", "cur": out("omarchy-cmd-default-browser"), "opts": options(browsers(Gio))})
    rows.append({"id": "terminal", "t": "Terminal", "cur": out("omarchy-default-terminal"), "opts": [{"v": v, "l": n} for v, n in TERMINALS.items() if shutil.which(v)]})
    cur = out("omarchy-default-editor")
    rows.append({"id": "editor", "t": "Editor", "cur": next((k for k, (cmd, _) in EDITORS.items() if cur in (k, cmd)), cur),
                 "opts": [{"v": k, "l": n} for k, (cmd, n) in EDITORS.items() if shutil.which(cmd)]})
    for kind, (title, types) in KINDS.items():
        apps = Gio.AppInfo.get_recommended_for_type(types[0])
        if apps:
            cur = Gio.AppInfo.get_default_for_type(types[0], False)
            rows.append({"id": kind, "t": title, "cur": cur.get_id() if cur else "", "opts": options(apps)})
    return rows


def assign(kind, value):
    if value not in [o["v"] for r in programs() if r["id"] == kind for o in r["opts"]]:
        sys.exit("нет такой программы: " + value)
    if kind == "terminal":
        subprocess.run(["omarchy-default-terminal", value])
    elif kind == "editor":
        subprocess.run(["omarchy-default-editor", value])
    elif kind == "browser":
        if value in BROWSERS:
            subprocess.run(["omarchy-default-browser", BROWSERS[value]])
        else:   # как в omarchy-default-browser: xdg-settings должен видеть только mimeapps.list
            env = {k: v for k, v in os.environ.items() if k != "BROWSER"} | {"XDG_CURRENT_DESKTOP": ""}
            subprocess.run(["xdg-settings", "set", "default-web-browser", value], env=env)
    else:
        Gio, types = gio(), KINDS[kind][1]
        for i, t in enumerate(types):
            app = next((a for a in Gio.AppInfo.get_recommended_for_type(t) if a.get_id() == value), None)
            if app:
                app.set_as_default_for_type(t)


NAMES = {"RETURN": "Enter", "SPACE": "Space", "ESCAPE": "Esc", "BACKSPACE": "Backspace", "DELETE": "Delete", "TAB": "Tab", "PRINT": "PrtSc", "LEFT MOUSE BUTTON": "left button", "RIGHT MOUSE BUTTON": "right button", "MOUSE_DOWN": "wheel ↓", "MOUSE_UP": "wheel ↑", "COMMA": ",", "PERIOD": ".", "SLASH": "/",
         "SEMICOLON": ";", "MINUS": "-", "EQUAL": "=", "LEFT": "←", "RIGHT": "→", "UP": "↑", "DOWN": "↓", "GRAVE": "`", "BRACKETLEFT": "[", "BRACKETRIGHT": "]", "BACKSLASH": "\\", "APOSTROPHE": "'"}


def keys():
    rows = []
    for line in out("omarchy-menu-keybindings", "--print").split("\n"):
        combo, arrow, what = line.partition("→")
        if not arrow or not what.strip():
            continue
        mods, plus, key = combo.strip().rpartition(" + ")
        group = "+".join(m.capitalize() for m in mods.split())
        key = NAMES.get(key.strip().upper(), key.strip())
        rows.append({"g": group or "—", "c": (group + "+" if group else "") + key, "t": what.strip()})
    return rows


def read(path):
    try:
        with open(path, encoding="utf-8", errors="replace") as f:
            return f.read().strip()
    except OSError:
        return ""


def about():
    maker, model = read("/sys/class/dmi/id/sys_vendor"), read("/sys/class/dmi/id/product_name")
    cpu = re.search(r"model name\s*: (.+)", read("/proc/cpuinfo"))
    mem = re.search(r"MemTotal:\s+(\d+)", read("/proc/meminfo"))
    disk = shutil.disk_usage("/")
    up = int(float((read("/proc/uptime") or "0").split()[0]))
    hypr = re.search(r"Hyprland v?([\d.]+)", out("hyprctl", "version"))
    kernel = os.uname().release
    last = ""
    try:
        with open("/var/log/pacman.log", encoding="utf-8", errors="replace") as f:
            for line in f:
                if "starting full system upgrade" in line:
                    last = line[1:11]
    except OSError:
        pass
    rows = [["Omarchy", "Version", out("omarchy-version") + "   " + out("omarchy-version-channel")], ["Omarchy", "Hyprland", hypr[1] if hypr else ""],
            ["Omarchy", "Last update", ".".join(reversed(last.split("-")))], ["Omarchy", "Packages", str(len(glob.glob("/var/lib/pacman/local/*/")))],
            ["Computer", "Model", (model if model.startswith(maker) else maker + " " + model).strip()], ["Computer", "Processor", re.sub(r"\((R|TM)\)", "", cpu[1]) if cpu else ""],
            ["Computer", "Memory", f"{int(mem[1]) / 1048576:.0f} GB" if mem else ""], ["Computer", "Disk", f"{disk.used / 2**30:.0f} / {disk.total / 2**30:.0f} GB"],
            ["Computer", "Kernel", kernel], ["Computer", "Running for", f"{up // 3600}h {up // 60 % 60}m"]]
    if not os.path.isdir("/usr/lib/modules/" + kernel):
        rows.insert(0, ["Omarchy", "Restart needed", "the kernel was updated"])
    return [r for r in rows if r[2].strip()]


def updates():
    try:
        r = subprocess.run(["checkupdates", "--nocolor"], capture_output=True, text=True, timeout=60)
    except (OSError, subprocess.TimeoutExpired):
        return -1
    return len(r.stdout.split("\n")) - 1 if r.returncode == 0 else 0 if r.returncode == 2 else -1


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else ""
    if what == "set" and len(sys.argv) == 4:
        assign(sys.argv[2], sys.argv[3])
    elif what in ("programs", "keys", "about", "updates"):
        print(json.dumps({"programs": programs, "keys": keys, "about": about, "updates": updates}[what](), ensure_ascii=False))
    else:
        sys.exit(__doc__)
