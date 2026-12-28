#!/usr/bin/python3
"""Ромадзи для текста песни: на входе JSON-список строк, на выходе такой же список (не японские строки — пустые).

Читает pykakasi (пакет python-pykakasi); без него — пустой список. Частицы は, へ, を — как звучат: wa, e, o.
"""
import json
import re
import sys

KANA = re.compile(r"[\u3040-\u309f\u30a0-\u30fa\u30fc-\u30ff\uff66-\uff9f]")
JA = re.compile(r"[\u3040-\u30ff\u3400-\u9fff\uff66-\uff9f々]")
PARTICLE = {"は": "wa", "へ": "e", "を": "o"}
# в песнях эти слова почти всегда читаются так, а словарь даёт другое чтение
SUNG = {"君": "kimi", "明日": "ashita", "一人": "hitori", "二人": "futari"}


def main():
    lines = [str(x) for x in json.load(sys.stdin)]
    # иероглифы без каны во всей песне — это китайский, по-японски их читать нельзя
    if not KANA.search("".join(lines)):
        print("[]")
        return
    try:
        import pykakasi
    except ImportError:
        print("[]")
        return
    kks, memo = pykakasi.kakasi(), {}

    def read(s):
        if not JA.search(s):
            return ""
        words = []
        for w in kks.convert(s):
            o = w["orig"].strip()
            # частица приклеена к слову: «私は» — kakasi отдаёт её хвостом хираганы
            r = PARTICLE.get(o) or SUNG.get(o) or w["hepburn"].replace("・", " ").strip()
            if len(o) > 1 and o[-1] in "はへを" and re.search(r"[\u30a0-\u30ff\u3400-\u9fff々]", o[-2]):
                r = re.sub(r"(ha|he|wo)$", "", r) + " " + PARTICLE[o[-1]]
            if r:
                words.append(r)
        return re.sub(r"\s+([,.!?)」』、。])", r"\1", re.sub(r"\s+", " ", " ".join(words))).strip()

    print(json.dumps([memo.setdefault(s, read(s)) if s not in memo else memo[s] for s in lines], ensure_ascii=False))


main()
