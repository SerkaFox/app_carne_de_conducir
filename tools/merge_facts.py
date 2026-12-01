#!/usr/bin/env python3
"""Merge content/facts/out/*.json (theory + exam facts per lesson) into textbook_lessons.json."""
import json, glob, os, re
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
p = os.path.join(ROOT, "assets/data/textbook_lessons.json")
L = json.load(open(p))
new = {}
for f in sorted(glob.glob(os.path.join(ROOT, "content/facts/out/*.json"))):
    try:
        new.update(json.load(open(f)))
    except Exception as e:
        print("skip", f, e)
num = lambda t: set(re.findall(r"\d+(?:[.,]\d+)?", " ".join(t))) - {"01", "1", "10", "2026"}
n = 0
for l in L:
    o = new.get(l["lessonId"])
    if not o:
        continue
    if len(o.get("factsEs", [])) != len(o.get("factsRu", [])):
        print("es/ru mismatch", l["lessonId"])
    lost = num(l["theoryEs"]) - num(o.get("theoryEs", []) + o.get("factsEs", []))
    if lost:
        print("theory numbers lost, keeping old theory:", l["lessonId"], lost)
    else:
        l["theoryEs"], l["theoryRu"] = o["theoryEs"], o["theoryRu"]
    l["factsEs"], l["factsRu"] = o.get("factsEs", []), o.get("factsRu", [])
    n += 1
json.dump(L, open(p, "w"), ensure_ascii=False, indent=2)
print("merged", n, "lessons;", sum(len(l.get("factsEs", [])) for l in L), "facts")
