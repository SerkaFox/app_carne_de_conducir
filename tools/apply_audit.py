#!/usr/bin/env python3
"""Apply content/audit/out/*.json: fix answer index, or mark broken questions as skipped."""
import json, glob, os
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
fixes = []
for f in sorted(glob.glob(os.path.join(ROOT, "content/audit/out/*.json"))):
    try:
        fixes += json.load(open(f))
    except Exception as e:
        print("skip", f, e)
by_file = {}
for x in fixes:
    by_file.setdefault(os.path.basename(x["file"]), {})[x["id"]] = x
fixed = dropped = 0
for name, items in by_file.items():
    path = next((p for p in (os.path.join(ROOT, "content/batches/out", name), os.path.join(ROOT, "content/recover/out", name), os.path.join(ROOT, "content/pilot", name)) if os.path.exists(p)), None)
    if not path:
        print("no file", name); continue
    data = json.load(open(path))
    for q in data:
        x = items.get(q.get("id"))
        if not x or "skip" in q:
            continue
        if x.get("c_new") is None:
            q.clear(); q.update({"oldId": x["id"].replace("own_", ""), "skip": "audit: " + x.get("reason", "broken")}); dropped += 1
        elif x["c_new"] != q["c"]:
            q["c"] = x["c_new"]; q["audited"] = x.get("reason", ""); fixed += 1
    json.dump(data, open(path, "w"), ensure_ascii=False)
print("fixed", fixed, "dropped", dropped)
