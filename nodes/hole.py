#!/usr/bin/python3 -I
"""Для «чёрной дыры» Nodes (NdHole.qml).

  hole.py check ПУТЬ…   те из них, что ещё на месте: JSON-список
  hole.py fetch         stdin — {urls, html} от брошенной мышью картинки; качает её в кэш, печатает [путь] или []

Берутся только картинки по http(s) или data:, не больше 40 МБ; копии старше недели из кэша убираются.
"""
import base64
import html.parser
import json
import os
import re
import sys
import time
import urllib.parse
import urllib.request

BOX = (os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache")) + "/omarchy/nodes-hole"
MOST = 40 << 20
EXT = {"image/png": ".png", "image/jpeg": ".jpg", "image/gif": ".gif", "image/webp": ".webp", "image/avif": ".avif",
       "image/svg+xml": ".svg", "image/bmp": ".bmp", "image/tiff": ".tiff", "image/x-icon": ".ico", "image/vnd.microsoft.icon": ".ico"}


class Pictures(html.parser.HTMLParser):
    def __init__(self):
        super().__init__()
        self.found = []

    def handle_starttag(self, tag, attrs):
        src = dict(attrs).get("src")
        if tag == "img" and src:
            self.found.append(src)


def get(url):
    """(содержимое, тип, имя) или None."""
    if url.startswith("data:"):
        head, _, body = url[5:].partition(",")
        data = base64.b64decode(body) if head.endswith(";base64") else urllib.parse.unquote_to_bytes(body)
        return data, head.split(";")[0].lower(), "image"
    if urllib.parse.urlsplit(url).scheme not in ("http", "https"):
        return None
    # имя клиента — общее: сайту незачем знать, кто мы
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0", "Accept": "image/*"})
    with urllib.request.urlopen(req, timeout=15) as r:
        kind = r.headers.get_content_type()
        if kind not in EXT:
            return None
        data = r.read(MOST + 1)
        return data, kind, urllib.parse.unquote(os.path.basename(urllib.parse.urlsplit(r.url).path)) or "image"


def save(data, kind, name):
    os.makedirs(BOX, mode=0o700, exist_ok=True)
    for f in os.scandir(BOX):
        if f.is_file(follow_symlinks=False) and time.time() - f.stat().st_mtime > 7 * 86400:
            os.unlink(f.path)
    stem = re.sub(r"[^\w .()-]", "_", os.path.splitext(name)[0]).strip(" .")[:80] or "image"
    for n in range(1, 1000):
        path = f"{BOX}/{stem}{'' if n == 1 else f' {n}'}{EXT[kind]}"
        try:
            with open(path, "xb") as f:
                f.write(data)
            return path
        except FileExistsError:
            continue


def fetch():
    job = json.loads(sys.stdin.readline() or "{}")
    p = Pictures()
    p.feed(job.get("html") or "")
    for url in p.found[:1] + [u for u in job.get("urls") or [] if u not in p.found]:
        try:
            got = get(url)
            if got and got[1] in EXT and 0 < len(got[0]) <= MOST:
                return [save(*got)]
        except (OSError, ValueError):
            continue
    return []


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else ""
    if what == "check":
        print(json.dumps([p for p in sys.argv[2:] if os.path.lexists(p)], ensure_ascii=False))
    elif what == "fetch":
        print(json.dumps(fetch(), ensure_ascii=False))
    else:
        sys.exit(__doc__)
