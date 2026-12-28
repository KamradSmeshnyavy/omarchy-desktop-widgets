#!/usr/bin/python3 -I
"""Снимок с подписью (NdShot.qml): shot.py "x,y ШxВ" масштаб язык фон цвет, подпись — в stdin.

Область снимает grim, подпись дописывается полосой снизу (без подписи — просто снимок). Результат — в буфере обмена и в
папке снимков (OMASNAP_SCREENSHOT_DIR или OMARCHY_SCREENSHOT_DIR, иначе «Изображения»).
"""
import io
import os
import subprocess
import sys
import time

from PIL import Image, ImageColor, ImageDraw, ImageFont

EN = ("Caption shot saved", "The shot did not work")
RU = ("Снимок с подписью сохранён", "Снимок не получился")


def say(*a):
    subprocess.run(["notify-send", "-a", "Nodes", *a], check=False)


def folder():
    for k in ("OMASNAP_SCREENSHOT_DIR", "OMARCHY_SCREENSHOT_DIR"):
        if os.environ.get(k):
            return os.path.expanduser(os.environ[k])
    r = subprocess.run(["xdg-user-dir", "PICTURES"], stdout=subprocess.PIPE, text=True, check=False).stdout.strip()
    return r if r and r != os.path.expanduser("~") else os.path.expanduser("~/Pictures")


def wrap(text, font, width):
    out = []
    for part in text.split("\n"):
        line = ""
        for word in part.split():
            while font.getlength(word) > width:          # слово шире картинки — режем
                n = max(1, next((i for i in range(1, len(word) + 1) if font.getlength(word[:i]) > width), 2) - 1)
                if line:
                    out.append(line)
                    line = ""
                out.append(word[:n])
                word = word[n:]
            if line and font.getlength(f"{line} {word}") > width:
                out.append(line)
                line = word
            else:
                line = f"{line} {word}".strip()
        out.append(line)
    return out


def main():
    where, scale, lang, back, ink = sys.argv[1], float(sys.argv[2]), sys.argv[3], sys.argv[4], sys.argv[5]
    words = RU if lang == "ru" else EN
    text = sys.stdin.read().strip()
    raw = subprocess.run(["grim", "-t", "ppm", "-g", where, "-"], stdout=subprocess.PIPE, check=False).stdout
    if not raw:
        say(words[1])
        return 1
    pic = Image.open(io.BytesIO(raw)).convert("RGB")
    if text:
        file = subprocess.run(["fc-match", "-f", "%{file}", "IBM Plex Sans"], stdout=subprocess.PIPE, text=True, check=False).stdout
        size = round(14 * scale)
        font = ImageFont.truetype(file, size)
        pad, step = round(12 * scale), round(size * 1.4)
        lines = wrap(text, font, max(size * 4, pic.width - pad * 2))
        full = Image.new("RGB", (pic.width, pic.height + step * len(lines) + pad * 2 - round(size * 0.3)), ImageColor.getrgb(back))
        full.paste(pic)
        draw = ImageDraw.Draw(full)
        for i, line in enumerate(lines):
            draw.text((pad, pic.height + pad + i * step), line, font=font, fill=ImageColor.getrgb(ink))
        pic = full
    box = folder()
    os.makedirs(box, exist_ok=True)
    path = f"{box}/screenshot-{time.strftime('%Y-%m-%d_%H-%M-%S')}_caption.png"
    pic.save(path, compress_level=3)
    with open(path, "rb") as f:
        subprocess.run(["wl-copy", "--type", "image/png"], stdin=f, check=False)
    say("-i", path, words[0], path.replace(os.path.expanduser("~"), "~", 1))
    return 0


if __name__ == "__main__":
    sys.exit(main())
