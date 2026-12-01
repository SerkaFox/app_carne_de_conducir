#!/usr/bin/env python3
"""Merge rewritten lessons (content/lessons/out/*.json) into assets/data/textbook_lessons.json; report lost numbers."""
import json, glob, re, os
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
p = os.path.join(ROOT, "assets/data/textbook_lessons.json")
L = json.load(open(p))
orig = {}
for f in glob.glob(os.path.join(ROOT, "content/lessons/in/*.json")):
    orig.update({l["lessonId"]: l for l in json.load(open(f))})
new = {}
for f in sorted(glob.glob(os.path.join(ROOT, "content/lessons/out/*.json"))):
    new.update(json.load(open(f)))
num = lambda t: set(re.findall(r"\d+(?:[.,]\d+)?", " ".join(x or "" for x in t)))
F = ["storyEs", "storyRu", "theoryEs", "theoryRu", "examTrapsEs", "examTrapsRu", "memoryTipEs", "memoryTipRu"]
n = 0
for l in L:
    o = new.get(l["lessonId"])
    if not o:
        continue
    i = orig[l["lessonId"]]
    lost = num(i["theoryEs"] + i["examTrapsEs"] + [i["memoryTipEs"]]) - num(o["theoryEs"] + o["examTrapsEs"] + [o["memoryTipEs"], o["storyEs"]])
    lost -= {"01", "1", "10", "2026"}
    if lost:
        print("numbers lost, kept original theory:", l["lessonId"], lost)
        o = {k: v for k, v in o.items() if not k.startswith("theory")}
    for k in F:
        if k in o and o[k]:
            l[k] = o[k]
    n += 1
json.dump(L, open(p, "w"), ensure_ascii=False, indent=2)
print("merged", n, "lessons")
