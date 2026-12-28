#!/usr/bin/python3 -I
"""who.py УЗЕЛ:ПРОЦЕСС:КЛИЕНТ… — чей звук: {узел: [процесс, его родитель, …]} для потоков PipeWire (NdVol.qml).

Процесс в потоке бывает не указан — тогда берётся из подключения программы (его знает сам PipeWire).
"""
import json
import subprocess
import sys


def parents(pid):
    out = []
    while pid > 1 and pid not in out:
        out.append(pid)
        try:
            with open(f"/proc/{pid}/stat") as f:
                pid = int(f.read().rpartition(") ")[2].split()[1])
        except (OSError, ValueError, IndexError):
            break
    return out


def clients():
    out = {}
    try:
        for o in json.loads(subprocess.run(["pw-dump", "Client"], capture_output=True, timeout=3).stdout or b"[]"):
            p = (o.get("info") or {}).get("props") or {}
            pid = p.get("application.process.id") or p.get("pipewire.sec.pid")
            if pid:
                out[str(o["id"])] = int(pid)
    except (OSError, ValueError, KeyError, subprocess.SubprocessError):
        pass
    return out


asked = [a.split(":") for a in sys.argv[1:] if a.count(":") == 2]
known = clients() if any(not pid.isdigit() for _, pid, _ in asked) else {}
print(json.dumps({node: parents(int(pid) if pid.isdigit() else known.get(client, 0)) for node, pid, client in asked}))
