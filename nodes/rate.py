#!/usr/bin/python3
"""Курс валюты для режима узлов Nodes: rate.py USD RUB → {"rate", "prev", "date", "at"}.

Открытый набор курсов fawazahmed0/currency-api (без ключа, раз в сутки), запасной — open.er-api.com. Наружу уходит только
код валюты. Ответ лежит в ~/.cache/omarchy/nodes-rate.json: чаще раза в три часа в сеть не ходит; без сети — прошлый курс.
"""
import datetime
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

CACHE = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache") / "omarchy/nodes-rate.json"
HOSTS = ["https://cdn.jsdelivr.net/npm/@fawazahmed0/currency-api@{day}/v1/currencies/{a}.min.json",
         "https://{day}.currency-api.pages.dev/v1/currencies/{a}.min.json"]
FRESH = 3 * 3600


def get(url):
    req = urllib.request.Request(url, headers={"User-Agent": "curl/8"})
    with urllib.request.urlopen(req, timeout=8) as r:
        return json.load(r)


def table(day, a):
    for h in HOSTS:
        try:
            return get(h.format(day=day, a=a))
        except urllib.error.HTTPError as e:
            if e.code == 404:       # сеть есть, а такой валюты нет
                return {}
        except (OSError, ValueError):
            pass
    return None


def fetch(a, b):
    now = table("latest", a)
    if now and b in now.get(a, {}):
        date = now["date"]
        eve = (datetime.date.fromisoformat(date) - datetime.timedelta(days=1)).isoformat()
        old = table(eve, a) or {}
        return {"rate": now[a][b], "prev": old.get(a, {}).get(b), "date": date}
    if now is not None:
        return {"error": "pair"}
    try:
        d = get("https://open.er-api.com/v6/latest/" + a.upper())
        return {"rate": d["rates"][b.upper()], "prev": None, "date": time.strftime("%Y-%m-%d", time.gmtime(d["time_last_update_unix"]))}
    except (OSError, ValueError, KeyError):
        return None


def main():
    pair = [x.lower() for x in re.findall(r"[A-Za-z0-9]{2,10}", " ".join(sys.argv[1:]))][:2]
    if len(pair) != 2:
        print(json.dumps({"error": "pair"}))
        return
    key = "/".join(pair)
    try:
        memo = json.loads(CACHE.read_text())
    except (OSError, ValueError):
        memo = {}
    was = memo.get(key)
    if not was or time.time() - was["at"] > FRESH:
        new = fetch(*pair)
        if new and "rate" in new:
            was = memo[key] = dict(new, at=int(time.time()))
            CACHE.parent.mkdir(parents=True, exist_ok=True)
            tmp = CACHE.with_suffix(".tmp")
            tmp.write_text(json.dumps(memo))
            tmp.replace(CACHE)
        elif new and not was:
            was = new
    print(json.dumps(was or {"error": "net"}))


main()
