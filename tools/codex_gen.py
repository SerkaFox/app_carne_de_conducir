#!/usr/bin/env python3
"""Generate exam images with Codex CLI's image tool.
Usage: codex_gen.py jobs.json OUTDIR [--per-run 8] [--parallel 3]
jobs: [{"id":..., "prompt":...}]. Writes OUTDIR/<id>.jpg (800x600). Skips existing."""
import argparse, glob, json, os, re, subprocess, tempfile, shutil
from concurrent.futures import ThreadPoolExecutor
from PIL import Image

STYLE = ("Realistic photograph in the style of the official Spanish DGT driving theory exam (permiso B), Spain, "
         "landscape 4:3. Spanish road infrastructure; if a traffic sign is described it must follow the official "
         "Spanish catalogue exactly. No captions, no watermark, no logos, no extra text.")


def run_chunk(chunk, out):
    work = tempfile.mkdtemp(prefix="cx_")
    if len(chunk) == 1:
        j = chunk[0]
        prompt = (f"Use your image generation tool to create one image and save it in the current directory as {j['id']}.png. "
                  f"{STYLE} Scene: {j['prompt']}")
    else:
        lines = "\n".join(f"- {j['id']}.png : {j['prompt']}" for j in chunk)
        prompt = (f"Use your image generation tool to create {len(chunk)} separate images and save each one in the current "
                  f"directory with exactly the given file name. Style for all: {STYLE}\n\n{lines}")
    out_text = ""
    try:
        r = subprocess.run(["codex", "exec", "--skip-git-repo-check", "-s", "workspace-write", prompt],
                           cwd=work, capture_output=True, text=True, timeout=900, stdin=subprocess.DEVNULL)
        out_text = r.stdout + r.stderr
    except subprocess.TimeoutExpired as e:
        out_text = str(e.stdout or "")
    if os.environ.get('CODEX_DEBUG'):
        print(out_text[-1500:], flush=True)
    # Codex keeps generated images in ~/.codex/generated_images/<session id>/
    m = re.search(r"session id:\s*([0-9a-f-]{36})", out_text)
    gen = sorted(glob.glob(os.path.expanduser(f"~/.codex/generated_images/{m.group(1)}/*.png")), key=os.path.getmtime) if m else []
    done = 0
    for k, j in enumerate(chunk):
        src = os.path.join(work, j["id"] + ".png")
        pngs = glob.glob(os.path.join(work, "*.png"))
        if not os.path.exists(src) and len(chunk) == 1 and len(pngs) == 1:
            src = pngs[0]
        if not os.path.exists(src) and len(gen) == len(chunk):
            src = gen[k]
        if os.path.exists(src):
            im = Image.open(src).convert("RGB")
            w, h = im.size
            tw = min(w, int(h * 4 / 3)); th = int(tw * 3 / 4)
            im = im.crop(((w - tw) // 2, (h - th) // 2, (w - tw) // 2 + tw, (h - th) // 2 + th)).resize((800, 600), Image.LANCZOS)
            im.save(os.path.join(out, j["id"] + ".jpg"), quality=86)
            done += 1
    shutil.rmtree(work, ignore_errors=True)
    print(f"chunk {chunk[0]['id']}: {done}/{len(chunk)}", flush=True)
    return done


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("jobs"); ap.add_argument("out")
    ap.add_argument("--per-run", type=int, default=1); ap.add_argument("--parallel", type=int, default=3)
    ap.add_argument("--limit", type=int, default=0)
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    jobs = [j for j in json.load(open(a.jobs)) if not os.path.exists(os.path.join(a.out, j["id"] + ".jpg"))]
    if a.limit:
        jobs = jobs[:a.limit]
    chunks = [jobs[i:i + a.per_run] for i in range(0, len(jobs), a.per_run)]
    print(len(jobs), "images in", len(chunks), "runs", flush=True)
    with ThreadPoolExecutor(a.parallel) as ex:
        total = sum(ex.map(lambda c: run_chunk(c, a.out), chunks))
    print("generated", total, flush=True)


if __name__ == "__main__":
    main()
