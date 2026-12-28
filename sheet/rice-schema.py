#!/usr/bin/python3
"""SchemaRice.js — страница Rice панели настроек: собирается из settings.json Customizer.

Ключ райса помечается там: "rice" — id райса, "group" — раздел, "short" — короткая подпись. Так одна и та же настройка
есть и в Customizer, и в панели (Super+Alt+I); новый ключ — пометить и запустить скрипт.

  python3 sheet/rice-schema.py           собрать
  python3 sheet/rice-schema.py --check   сверить: всё ли собрано и нет ли у райсов ключей без пометки
"""
import json
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
SRC = HERE.parent.parent / "kamradsmeshnyavy.customizer/settings.json"
OUT = HERE / "SchemaRice.js"
WIDGETS = "~/.config/omarchy/widgets.json"
# роли цвета, понятные всем плагинам; свой #hex по-прежнему задаётся в Customizer
ROLES = ["foreground", "accent", "muted", "background", "urgent"]
UNITS = {"glyphDuration": " ms", "glyphThickness": " px", "ndCardTime": " s", "ndDim": " %", "ndDrift": " px", "ndTilt": "°", "ndBob": " px", "ndLockTilt": "°", "ndLockBack": " s", "ndOsdDim": " %", "ndHoleSize": " px", "ndVolStep": " %", "ndWaterGoal": " ml", "ndGlass": " ml", "ndGreyAt": " %", "ndStoryLen": " s", "ndTimer": " min", "ndChimeVol": " %", "ndRingFor": " s", "ndRipple": " s", "ndRingSize": " px", "ndRingLine": " px", "ndRingPop": " ms", "ndSwipeVol": "×", "windowNiriWidth": "×", "niriZoom": "×", "windowTapeMain": "×", "windowTapeSide": "×", "border.thickness": " px", "border.rounding": " px", "border.smoothing": " px",
         "appearance.scale.ui": "×", "appearance.animScale": "×"}
# написаны в SchemaShared.js руками (раздел HEX)
BY_HAND = {"activity", "activityVolume"}


def cap(v):
    return v[:1].upper() + v[1:]


def control(it, file):
    c = {"type": "", "key": ("w." if file == WIDGETS else "cz.") + it["key"], "label": it["short"], "cap": "rice:" + it["rice"]}
    # пояснение под строкой (облик Nodes): длинная подпись Customizer без имени райса, если она говорит больше короткой
    long = re.sub(r"^[^:]{1,24}: ", "", it.get("label", ""))
    if long and long.lower() != it["short"].lower():
        c["hint"] = long
    kind = it["type"]
    if kind == "bool":
        c.update(type="toggle", dflt=bool(it.get("default", False)))
    elif kind == "num":
        c.update(type="slider", min=it["min"], max=it["max"], step=it["step"], unit=UNITS.get(it["key"], ""), dflt=it.get("default", it["min"]))
    elif kind == "enum":
        d = it.get("default", it["values"][0])
        c.update(type="choice", options=[dict({"v": v, "l": cap(v)}, **({"dflt": True} if v == d else {})) for v in it["values"]])
    elif kind == "color":
        d = it.get("default", "default")
        c.update(type="choice", options=[dict({"v": v, "l": cap(v)}, **({"dflt": True} if v == d else {}))
                                         for v in ([d] if d not in ROLES else []) + ROLES])
    elif kind == "text":  # поле есть только в SheetNd.qml, остальные облики такую строку пропускают
        c.update(type="text", dflt=it.get("default", ""))
    else:
        sys.exit(f"{it['key']}: тип {kind} панель не умеет")
    return c


def build(doc):
    order, secs = [], {}
    for t in doc["tables"]:
        for it in t["items"]:
            if "rice" in it:
                k = (it["rice"], it["group"])
                if k not in secs:
                    order.append(k)
                    secs[k] = []
                secs[k].append(control(it, t["file"]))
    # сперва то, что на столе (widgets.json), потом блокировка, громкость и прочие файлы
    order.sort(key=lambda k: not any(c["key"].startswith("w.") for c in secs[k][:1]) and k[0] == "nodes")
    names = [g for _, g in order]
    assert len(names) == len(set(names)), "названия разделов не должны повторяться: " + ", ".join(names)
    cols, seen = [[], [], []], {}
    for rice, group in order:  # разделы одного райса — по разным колонкам
        i = seen.get(rice, 0)
        cols[min(i, 2)].append(group)
        seen[rice] = i + 1
    lines = [".pragma library", "// Собрано sheet/rice-schema.py из settings.json Customizer — руками не править.", "var SECTIONS = ["]
    lines.append(",\n".join("    { label: %s, controls: [\n%s\n    ] }" % (
        json.dumps(g), ",\n".join("        " + json.dumps(c, ensure_ascii=False) for c in secs[(r, g)])) for r, g in order))
    return "\n".join(lines) + "\n]\nvar COLUMNS = " + json.dumps(cols, ensure_ascii=False) + "\n"


def main():
    doc = json.loads(SRC.read_text())
    text = build(doc)
    if "--check" not in sys.argv:
        OUT.write_text(text)
        return 0
    bad = [] if OUT.exists() and OUT.read_text() == text else ["SchemaRice.js устарел — запустите sheet/rice-schema.py"]
    ids = {r["id"]: r["name"] for r in json.loads((SRC.parent / "rices.json").read_text())["rices"]}
    names = "|".join(re.escape(n) for n in ids.values())
    for t in doc["tables"]:
        for it in t["items"]:
            if "key" in it and "rice" not in it and it["key"] not in BY_HAND and re.match(rf"({names}): ", it.get("label", "")):
                bad.append(f"{it['key']}: настройка райса без пометки rice / group / short")
    print("\n".join(bad) or "ok")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
