#!/usr/bin/env python3
"""Validate a rewritten batch: python3 tools/validate_batch.py content/batches/out/batch_NN.json"""
import json, sys, os, re, difflib

SIGNS = {"R-1", "R-2", "R-101", "R-301", "R-305", "R-307", "R-308", "R-400", "R-402", "R-500",
         "P-1", "P-4", "P-20", "P-50", "S-1", "S-13", "S-17"}

def words(t):
    return re.findall(r"\w+", (t or "").lower())

def main(path):
    out = json.load(open(path))
    inp_path = path.replace("/out/", "/in/")
    old = {q["oldId"]: q for q in json.load(open(inp_path))} if os.path.exists(inp_path) else {}
    errs = []
    seen = set()
    for i, q in enumerate(out):
        tag = f"#{i} {q.get('oldId')}"
        if q.get("oldId") in seen:
            errs.append(f"{tag}: duplicate oldId")
        seen.add(q.get("oldId"))
        if "skip" in q:
            continue
        for k in ("id", "lesson", "c", "es", "ru"):
            if k not in q:
                errs.append(f"{tag}: missing {k}")
        if errs and errs[-1].startswith(tag):
            continue
        for lang in ("es", "ru"):
            b = q[lang]
            if not b.get("q") or not b.get("exp") or len(b.get("a", [])) != 3:
                errs.append(f"{tag}: {lang} needs q, exp and exactly 3 answers")
        if not isinstance(q["c"], int) or not 0 <= q["c"] <= 2:
            errs.append(f"{tag}: c must be 0..2")
        img = q.get("img")
        if img is not None:
            if img.get("type") == "sign":
                code = img.get("code") or ""
                if not re.fullmatch(r"[PRS]-\d{1,4}[a-z]?", code):
                    errs.append(f"{tag}: bad sign code {code}")
                elif code not in SIGNS and not img.get("desc"):
                    errs.append(f"{tag}: sign {code} not drawn yet - add a desc")
            elif img.get("type") == "scene":
                if not img.get("prompt") or not isinstance(img.get("seed"), int):
                    errs.append(f"{tag}: scene needs prompt and int seed")
            else:
                errs.append(f"{tag}: bad img type")
        o = old.get(q["oldId"])
        if o:
            sim = difflib.SequenceMatcher(None, words(o["question"]), words(q["es"]["q"])).ratio()
            if sim > 0.72:
                errs.append(f"{tag}: Spanish question too close to the old wording ({sim:.2f}); rephrase")
    missing = set(old) - seen
    if missing:
        errs.append(f"{len(missing)} input questions have no output item: {sorted(missing)[:5]}...")
    written = sum(1 for q in out if "skip" not in q)
    print(f"{written} written, {len(out) - written} skipped, {len(errs)} problems")
    for e in errs[:60]:
        print(" -", e)
    sys.exit(1 if errs else 0)

if __name__ == "__main__":
    main(sys.argv[1])
