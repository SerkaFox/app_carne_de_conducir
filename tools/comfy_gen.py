#!/usr/bin/env python3
"""Generate exam images via local ComfyUI (z-image turbo).
Usage: comfy_gen.py jobs.json OUTDIR   where jobs.json = [{"id":..,"prompt":..,"seed":..}, ...]"""
import json, sys, time, urllib.request, urllib.parse, os
HOST = os.environ.get("COMFY", "http://127.0.0.1:18188")
W, H = 1024, 768
STYLE = ("photorealistic photograph for an official Spanish DGT driving theory exam question, "
         "Spain, realistic Spanish roads, clear daylight unless stated, roadside completely free of signs, poles and billboards, "
         "sharp focus, neutral colours, clean documentary composition, driver's-eye or elevated view as described")
NEG = ("text, watermark, logo, caption, cartoon, illustration, anime, painting, blurry, distorted cars, "
       "melted shapes, deformed people, extra wheels, gibberish signs, american road signs, yellow diamond signs")

def graph(prompt, seed, prefix, style=None, w=None, h=None):
    return {
        "1": {"class_type": "UNETLoader", "inputs": {"unet_name": "z_image_turbo_bf16.safetensors", "weight_dtype": "default"}},
        "2": {"class_type": "CLIPLoader", "inputs": {"clip_name": "qwen_3_4b.safetensors", "type": "qwen_image"}},
        "3": {"class_type": "VAELoader", "inputs": {"vae_name": "ae.safetensors"}},
        "4": {"class_type": "CLIPTextEncode", "inputs": {"text": prompt + ". " + (STYLE if style is None else style), "clip": ["2", 0]}},
        "5": {"class_type": "CLIPTextEncode", "inputs": {"text": NEG, "clip": ["2", 0]}},
        "6": {"class_type": "EmptyLatentImage", "inputs": {"width": w or W, "height": h or H, "batch_size": 1}},
        "7": {"class_type": "KSampler", "inputs": {"seed": seed, "steps": 9, "cfg": 1.0, "sampler_name": "euler", "scheduler": "simple", "denoise": 1.0, "model": ["1", 0], "positive": ["4", 0], "negative": ["5", 0], "latent_image": ["6", 0]}},
        "8": {"class_type": "VAEDecode", "inputs": {"samples": ["7", 0], "vae": ["3", 0]}},
        "9": {"class_type": "SaveImage", "inputs": {"filename_prefix": prefix, "images": ["8", 0]}},
    }

def call(path, data=None):
    req = urllib.request.Request(HOST + path, data=json.dumps(data).encode() if data else None,
                                 headers={"Content-Type": "application/json"})
    return urllib.request.urlopen(req, timeout=60).read()

def main():
    jobs = json.load(open(sys.argv[1])); out = sys.argv[2]; os.makedirs(out, exist_ok=True)
    for j in jobs:
        dest = os.path.join(out, f"{j['id']}.jpg")
        if os.path.exists(dest): continue
        pid = json.loads(call("/prompt", {"prompt": graph(j["prompt"], j.get("seed", 1234), "dgt_" + j["id"], j.get("style"), j.get("w"), j.get("h"))}))["prompt_id"]
        t = time.time()
        while True:
            h = json.loads(call("/history/" + pid))
            if pid in h and h[pid].get("outputs"): break
            if time.time() - t > 600: raise SystemExit("timeout " + j["id"])
            time.sleep(2)
        img = next(i for n in h[pid]["outputs"].values() for i in n.get("images", []))
        raw = call("/view?" + urllib.parse.urlencode({"filename": img["filename"], "subfolder": img["subfolder"], "type": img["type"]}))
        tmp = dest + ".png"; open(tmp, "wb").write(raw)
        from PIL import Image
        im = Image.open(tmp).convert("RGB")
        (im if j.get("w") else im.resize((800, 600), Image.LANCZOS)).save(dest, quality=86); os.remove(tmp)
        print(j["id"], round(time.time() - t, 1), "s", flush=True)

if __name__ == "__main__": main()
