#!/usr/bin/env python3
"""Generate exam images via the OpenAI Images API (paid, needs OPENAI_API_KEY).
Usage: openai_img_gen.py jobs.json OUTDIR [--limit 10] [--model gpt-image-2] [--quality medium] [--parallel 3]
Same jobs format / output as codex_gen.py: writes OUTDIR/<id>.jpg (800x600), skips existing.
Prints token usage per image and a total so the real cost can be checked."""
import argparse, base64, io, json, os, sys, urllib.request, urllib.error
from concurrent.futures import ThreadPoolExecutor
from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
from codex_gen import STYLE  # same style prompt as the Codex pipeline

KEY = os.environ.get("OPENAI_API_KEY", "").strip()


def gen(job, out, a):
    body = {"model": a.model, "prompt": job["prompt"] if a.raw else f"{STYLE} Scene: {job['prompt']}",
            "size": "1536x1024", "quality": a.quality, "n": 1}
    req = urllib.request.Request("https://api.openai.com/v1/images/generations",
                                 data=json.dumps(body).encode(),
                                 headers={"Authorization": f"Bearer {KEY}", "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=300) as r:
            d = json.load(r)
    except urllib.error.HTTPError as e:
        print(f"{job['id']}: HTTP {e.code} {e.read()[:300]!r}", flush=True)
        return None
    except Exception as e:
        print(f"{job['id']}: {e}", flush=True)
        return None
    im = Image.open(io.BytesIO(base64.b64decode(d["data"][0]["b64_json"]))).convert("RGB")
    w, h = im.size
    tw = min(w, int(h * 4 / 3)); th = int(tw * 3 / 4)
    im = im.crop(((w - tw) // 2, (h - th) // 2, (w - tw) // 2 + tw, (h - th) // 2 + th)).resize((a.width, a.width * 3 // 4), Image.LANCZOS)
    im.save(os.path.join(out, job["id"] + ".jpg"), quality=86)
    u = d.get("usage", {})
    print(f"{job['id']}: ok usage={json.dumps(u)}", flush=True)
    return u


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("jobs"); ap.add_argument("out")
    ap.add_argument("--limit", type=int, default=10)
    ap.add_argument("--model", default="gpt-image-2")
    ap.add_argument("--quality", default="medium")
    ap.add_argument("--parallel", type=int, default=3)
    ap.add_argument("--raw", action="store_true", help="send the job prompt as is (no DGT photo style)")
    ap.add_argument("--width", type=int, default=800, help="output width (4:3)")
    a = ap.parse_args()
    if not KEY:
        sys.exit("OPENAI_API_KEY is not set")
    os.makedirs(a.out, exist_ok=True)
    jobs = [j for j in json.load(open(a.jobs)) if not os.path.exists(os.path.join(a.out, j["id"] + ".jpg"))]
    if a.limit:
        jobs = jobs[:a.limit]
    print(f"{len(jobs)} jobs, model={a.model} quality={a.quality}", flush=True)
    with ThreadPoolExecutor(a.parallel) as ex:
        res = [u for u in ex.map(lambda j: gen(j, a.out, a), jobs) if u is not None]
    tot = {}
    for u in res:
        for k in ("input_tokens", "output_tokens"):
            tot[k] = tot.get(k, 0) + u.get(k, 0)
    print(f"done {len(res)}/{len(jobs)} total_usage={tot}", flush=True)


if __name__ == "__main__":
    main()
