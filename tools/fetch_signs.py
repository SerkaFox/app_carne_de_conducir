#!/usr/bin/env python3
"""Download real Spanish signs from Wikimedia Commons + licence info (content/signs_commons/credits.json)."""
import json, os, re, time, urllib.parse, urllib.request
D = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "content/signs_commons")
UA = {"User-Agent": "sign-lookup/1.0"}
# key -> candidate Commons files
W = {k: [f"Spain traffic signal {k.lower().replace('-', '')}.svg"] for k in
     ["R-1", "R-2", "R-101", "R-305", "R-307", "R-308", "R-402", "R-500", "P-1", "P-4", "P-20", "P-50", "S-13", "S-17", "S-1",
      "R-400a", "R-400b", "R-400c"]}
for v in (20, 30, 50, 60, 70, 80, 90, 100, 120):
    W[f"R-301_{v}"] = [f"Spain traffic signal r301-{v}.svg", f"Spain traffic signal R-301 ({v}).svg", f"Spain traffic signal r301 {v}.svg"]
W["P-20"].append("Spain traffic signal p20a.svg"); W["R-2"].append("Spain traffic signal r2 (2023).svg")
def get(u): return urllib.request.urlopen(urllib.request.Request(u, headers=UA), timeout=30).read()
titles = ["File:" + t for c in W.values() for t in c]; info = {}
for i in range(0, len(titles), 40):
    q = urllib.parse.urlencode(dict(action="query", format="json", titles="|".join(titles[i:i+40]), prop="imageinfo",
        iiprop="url|extmetadata", iiurlwidth=500))
    for p in json.loads(get("https://commons.wikimedia.org/w/api.php?" + q))["query"]["pages"].values():
        if "imageinfo" in p: info[p["title"][5:]] = p["imageinfo"][0]
cred = {}
for k, c in W.items():
    f = next((x for x in c if x in info), None)
    if not f: print("MISSING", k); continue
    m = info[f]["extmetadata"]; g = lambda n: re.sub("<[^>]+>", "", m.get(n, {}).get("value", ""))[:160]
    dest = os.path.join(D, k + ".png")
    if not os.path.exists(dest):
        try: open(dest, "wb").write(get(info[f]["thumburl"])); time.sleep(1.5)
        except Exception as e: print("ERR", k, e); continue
    cred[k] = dict(file=f, licence=g("LicenseShortName"), author=g("Artist"), source=info[f]["descriptionurl"], about=g("ImageDescription"))
json.dump(cred, open(os.path.join(D, "credits.json"), "w"), ensure_ascii=False, indent=1)
for k, v in cred.items(): print(k, "|", v["licence"], "|", v["about"][:70])
