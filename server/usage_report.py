#!/usr/bin/env python3
"""Anonymous usage report for coche.listoya.es / Android app.

Usage: python3 server/usage_report.py [--db PATH] [--top N]
Reads the usage DB written by coche_api.py (/api/ev); default ~/coche-data/usage.db.
"""
import argparse
import datetime as dt
import os
import sqlite3

p = argparse.ArgumentParser()
p.add_argument("--db", default=os.environ.get("COCHE_USAGE_DB", os.path.expanduser("~/coche-data/usage.db")))
p.add_argument("--top", type=int, default=10)
a = p.parse_args()

if not os.path.exists(a.db):
    raise SystemExit(f"no usage DB yet: {a.db}")
con = sqlite3.connect(f"file:{a.db}?mode=ro", uri=True)
today = dt.date.today()


def report(title, since):
    w, arg = "day >= ?", (since.isoformat(),)
    q = lambda sql, *x: con.execute(sql.replace("{W}", w), arg + x)
    one = lambda sql, *x: q(sql, *x).fetchone()[0]
    print(f"\n=== {title} (с {since}) ===")
    print(f"Уникальных устройств: {one('SELECT COUNT(DISTINCT device) FROM events WHERE {W}')}")
    for plat in ("web", "android"):
        n = one("SELECT COUNT(DISTINCT device) FROM events WHERE {W} AND platform=?", plat)
        e = one("SELECT COUNT(*) FROM events WHERE {W} AND platform=?", plat)
        print(f"  {plat:8} устройств {n:5}   событий {e}")

    def cnt(t, item=None):
        if item is None:
            return one("SELECT COUNT(*) FROM events WHERE {W} AND type=?", t)
        return one("SELECT COUNT(*) FROM events WHERE {W} AND type=? AND item=?", t, item)

    def dev(t):
        return one("SELECT COUNT(DISTINCT device) FROM events WHERE {W} AND type=?", t)

    print(f"Учебник открыт: {cnt('textbook_open')} раз ({dev('textbook_open')} устр.)")
    print(f"Уроки открыты: {cnt('lesson_open')} раз ({dev('lesson_open')} устр.), "
          f"разных уроков: {one('SELECT COUNT(DISTINCT item) FROM events WHERE {W} AND type=?', 'lesson_open')}")
    print(f"Мини-тесты уроков: {cnt('lesson_quiz')}")
    print(f"Тренировка: открыта {cnt('practice_open')} ({dev('practice_open')} устр.), "
          f"начато {cnt('practice_start')}, закончено {cnt('practice_finish')}")
    print(f"Экзамен: начато {cnt('exam_start')} ({dev('exam_start')} устр.), закончено {cnt('exam_finish')}, "
          f"сдано {cnt('exam_finish', 'pass')}, не сдано {cnt('exam_finish', 'fail')}")
    rows = q("SELECT item, COUNT(*) c, COUNT(DISTINCT device) d FROM events WHERE {W} AND type='lesson_open' "
             "GROUP BY item ORDER BY c DESC, item LIMIT ?", a.top).fetchall()
    if rows:
        print(f"Топ-{a.top} уроков (открытий / устройств):")
        for item, c, d in rows:
            print(f"  {c:5} / {d:<4} {item or '?'}")
    vers = q("SELECT platform, version, COUNT(DISTINCT device) FROM events WHERE {W} "
             "GROUP BY 1, 2 ORDER BY 1, 2").fetchall()
    if vers:
        print("Версии: " + ", ".join(f"{p} {v or '?'}: {n}" for p, v, n in vers))


report("Сегодня", today)
report("7 дней", today - dt.timedelta(days=6))
