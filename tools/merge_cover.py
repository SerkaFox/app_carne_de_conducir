#!/usr/bin/env python3
"""Append facts from content/cover/out/*.json to lessons (dedup)."""
import json, glob, os
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
p = os.path.join(ROOT, "assets/data/textbook_lessons.json")
L = {l["lessonId"]: l for l in json.load(open(p))}
added = checked = unc = 0
for f in sorted(glob.glob(os.path.join(ROOT, "content/cover/out/*.json"))):
    for lid, o in json.load(open(f)).items():
        l = L.get(lid)
        if not l:
            continue
        checked += o.get("checked", 0); unc += o.get("uncovered", 0)
        es, ru = o.get("addEs", []), o.get("addRu", [])
        for e, r in zip(es, ru):
            if e not in l.setdefault("factsEs", []):
                l["factsEs"].append(e); l.setdefault("factsRu", []).append(r); added += 1
json.dump(list(L.values()), open(p, "w"), ensure_ascii=False, indent=2)
print(f"checked {checked}, uncovered {unc}, facts added {added}")
