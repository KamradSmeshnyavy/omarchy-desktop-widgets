#!/usr/bin/python3 -I
"""Данные Директора Guardian (DashGd.qml) одной строкой JSON; ничего не меняет и в сеть не ходит.

  director.py          службы с ошибками, контейнеры, Tailscale, загрузки, корзина, снимки, программы, приём и память диска
  director.py updates  обновления пакетов (checkupdates; кэш 30 минут) — единственное, что ходит к зеркалам pacman
"""
import json
import os
import shutil
import subprocess
import sys
import time

HOME = os.path.expanduser("~")


def out(*cmd, wait=6):
    try:
        return subprocess.run(cmd, capture_output=True, text=True, timeout=wait).stdout
    except (OSError, subprocess.TimeoutExpired):
        return ""


def failed(*scope):
    try:
        return [u["unit"] for u in json.loads(out("systemctl", *scope, "list-units", "--state=failed", "--output=json") or "[]")]
    except (ValueError, KeyError):
        return []


def containers():
    if not shutil.which("docker"):
        return None
    if not os.access("/var/run/docker.sock", os.R_OK | os.W_OK):
        return None
    rows = [l.split("\t") for l in out("docker", "ps", "-a", "--format", "{{.Names}}\t{{.State}}", wait=3).splitlines()]
    return [{"name": r[0], "up": r[1] == "running"} for r in rows if len(r) == 2]


def tailscale():
    if not shutil.which("tailscale"):
        return None
    try:
        s = json.loads(out("tailscale", "status", "--json", wait=3))
    except ValueError:
        return None
    peers = list((s.get("Peer") or {}).values())
    return {"up": s.get("BackendState") == "Running", "all": len(peers), "online": sum(bool(p.get("Online")) for p in peers),
            "names": [p.get("HostName", "") for p in peers if p.get("Online")][:6]}


def downloads():
    d = out("xdg-user-dir", "DOWNLOAD").strip() or HOME + "/Downloads"
    files = []
    try:
        with os.scandir(d) as it:
            for e in it:
                if e.name.startswith("."):
                    continue
                st = e.stat(follow_symlinks=False)
                files.append((st.st_mtime, e.name, 0 if e.is_dir() else st.st_size, e.is_dir()))
    except OSError:
        return {"dir": d, "n": 0, "size": 0, "last": []}
    files.sort(reverse=True)
    return {"dir": d, "n": len(files), "size": sum(f[2] for f in files), "today": sum(f[0] > time.time() - 86400 for f in files),
            "last": [{"t": f[0], "name": f[1], "size": f[2], "folder": f[3]} for f in files[:7]]}


def trash():
    d = os.environ.get("XDG_DATA_HOME", HOME + "/.local/share") + "/Trash/files"
    total = n = 0
    try:
        n = len(os.listdir(d))
        for root, _, names in os.walk(d):
            for f in names:
                try:
                    total += os.lstat(os.path.join(root, f)).st_size
                except OSError:
                    pass
    except OSError:
        pass
    return {"n": n, "size": total}


def snapshots():
    """Снимки читает только root, но время изменения их каталога видно всем: это время последнего снимка."""
    got = []
    for name, p in (("root", "/.snapshots"), ("home", "/home/.snapshots")):
        try:
            got.append({"name": name, "t": os.stat(p).st_mtime})
        except OSError:
            pass
    return got


def programs():
    by = {}
    for l in out("ps", "-eo", "pcpu=,pss=,rss=,comm=").splitlines():
        f = l.split(None, 3)
        if len(f) == 4:
            b = by.setdefault(f[3][:22], [0.0, 0])
            b[0] += float(f[0])
            b[1] += (int(f[1]) if f[1].isdigit() else 0) or int(f[2])
    top = sorted(by.items(), key=lambda x: -x[1][1])[:5]
    return [{"name": n, "cpu": round(v[0]), "mem": v[1] * 1024} for n, v in top]


def battery():
    base = "/sys/class/power_supply/"
    for n in sorted(os.listdir(base)) if os.path.isdir(base) else []:
        if not n.startswith("BAT"):
            continue

        def rd(f):
            try:
                with open(base + n + "/" + f) as h:
                    return float(h.read())
            except (OSError, ValueError):
                return 0
        full, design = rd("energy_full") or rd("charge_full"), rd("energy_full_design") or rd("charge_full_design")
        watts = rd("power_now") / 1e6 or rd("current_now") * rd("voltage_now") / 1e12
        return {"health": round(full / design, 3) if design else 0, "cycles": int(rd("cycle_count")), "watts": round(watts, 1)}
    return None


def updates():
    cache = os.environ.get("XDG_CACHE_HOME", HOME + "/.cache") + "/omarchy-guardian/updates.json"
    try:
        if time.time() - os.stat(cache).st_mtime < 1800:
            with open(cache) as f:
                return f.read()
    except OSError:
        pass
    if not shutil.which("checkupdates"):
        return json.dumps({"n": -1, "list": []})
    r = subprocess.run(["checkupdates"], capture_output=True, text=True)
    if r.returncode not in (0, 2):      # 2 — обновлений нет
        return json.dumps({"n": -1, "list": []})
    rows = [l.split() for l in r.stdout.splitlines() if l.strip()]
    res = json.dumps({"n": len(rows), "list": [[x[0], x[-1]] for x in rows[:8]]})
    os.makedirs(os.path.dirname(cache), exist_ok=True)
    with open(cache, "w") as f:
        f.write(res)
    return res


if __name__ == "__main__":
    if sys.argv[1:] == ["updates"]:
        print(updates())
    else:
        print(json.dumps({"failed": failed() + failed("--user"), "containers": containers(), "tailscale": tailscale(), "downloads": downloads(),
                          "trash": trash(), "snapshots": snapshots(), "programs": programs(), "battery": battery()}, ensure_ascii=False))
