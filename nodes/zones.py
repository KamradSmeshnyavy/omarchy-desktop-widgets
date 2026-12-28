#!/usr/bin/python3 -I
"""Часовые пояса дашборда Nodes (NdDash.qml).

  zones.py ГОРОД…   города — как в базе поясов («New_York», «Tokyo») или пояс целиком («Europe/Paris», «UTC»)

Печатает JSON [{en, ru, min}]: min — сдвиг от UTC сейчас, в минутах. Незнакомые пропускает.
"""
import json
import sys
from datetime import datetime
from zoneinfo import ZoneInfo, available_timezones

RU = {
    "New York": "Нью-Йорк", "Los Angeles": "Лос-Анджелес", "Chicago": "Чикаго", "Denver": "Денвер", "Toronto": "Торонто", "Sao Paulo": "Сан-Паулу",
    "London": "Лондон", "Paris": "Париж", "Berlin": "Берлин", "Madrid": "Мадрид", "Rome": "Рим", "Lisbon": "Лиссабон", "Warsaw": "Варшава", "Prague": "Прага",
    "Belgrade": "Белград", "Istanbul": "Стамбул", "Athens": "Афины", "Helsinki": "Хельсинки", "Kyiv": "Киев", "Minsk": "Минск", "Moscow": "Москва",
    "Samara": "Самара", "Yekaterinburg": "Екатеринбург", "Omsk": "Омск", "Novosibirsk": "Новосибирск", "Krasnoyarsk": "Красноярск", "Irkutsk": "Иркутск",
    "Vladivostok": "Владивосток", "Kamchatka": "Камчатка", "Kaliningrad": "Калининград", "Tbilisi": "Тбилиси", "Yerevan": "Ереван", "Baku": "Баку",
    "Almaty": "Алматы", "Tashkent": "Ташкент", "Dubai": "Дубай", "Kolkata": "Калькутта", "Bangkok": "Бангкок", "Jakarta": "Джакарта", "Singapore": "Сингапур",
    "Hong Kong": "Гонконг", "Shanghai": "Шанхай", "Seoul": "Сеул", "Tokyo": "Токио", "Sydney": "Сидней", "Auckland": "Окленд", "Cairo": "Каир", "Jerusalem": "Иерусалим",
}


def main():
    names = available_timezones()
    by_tail = {}
    for n in sorted(names, key=len, reverse=True):
        by_tail[n.rsplit("/", 1)[-1].lower()] = n
    out = []
    for arg in " ".join(sys.argv[1:]).replace(",", " ").split():
        zone = arg if arg in names else by_tail.get(arg.lower())
        if not zone:
            continue
        en = zone.rsplit("/", 1)[-1].replace("_", " ")
        out.append({"en": en, "ru": RU.get(en, en), "min": int(datetime.now(ZoneInfo(zone)).utcoffset().total_seconds() // 60)})
    print(json.dumps(out, ensure_ascii=False))


main()
