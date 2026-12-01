#!/usr/bin/env python3
"""Build own-bank questions + images from content/pilot into app assets."""
import json, glob, os, sys
from PIL import Image, ImageFilter
sys.path.insert(0, os.path.dirname(__file__))
from signs import draw_sign

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = os.path.join(ROOT, "content/pilot/raw")
OUT_IMG = os.path.join(ROOT, "assets/images/own")
os.makedirs(OUT_IMG, exist_ok=True)

def sign_image(code, value, idx):
    bg = Image.open(os.path.join(RAW, f"bg_{idx % 3}.jpg")).convert("RGB")
    bg = bg.filter(ImageFilter.GaussianBlur(6))
    W, H = bg.size
    size = int(H * 0.5)
    x, y = W // 2, int(H * 0.38)
    from PIL import ImageDraw
    d = ImageDraw.Draw(bg)
    d.rectangle([x - size * .035, y, x + size * .035, H], fill=(128, 130, 133))
    sign = draw_sign(code, size, value)
    bg.paste(sign, (x - size // 2, y - size // 2), sign)
    return bg

qs = []
for f in sorted(glob.glob(os.path.join(ROOT, "content/pilot/questions_*.json"))):
    qs += json.load(open(f))
out = []
for i, q in enumerate(qs):
    image = None
    if q["img"]:
        path = f"images/own/{q['id']}.jpg"
        if q["img"]["type"] == "sign":
            sign_image(q["img"]["code"], q["img"].get("value"), i).save(os.path.join(ROOT, "assets", path), quality=88)
        else:
            Image.open(os.path.join(RAW, q["id"] + ".jpg")).save(os.path.join(ROOT, "assets", path), quality=88)
        image = path
    labels = "ABC"
    out.append({
        "id": q["id"], "category": "B",
        "question": q["es"]["q"], "answers": q["es"]["a"], "correctIndex": q["c"],
        "explanation": q["es"]["exp"], "image": image,
        "source": {"kind": "own", "basis": "Reglamento General de Circulación (RD 1428/2003, mod. RD 518/2026)"},
        "questionRu": q["ru"]["q"], "answersRu": q["ru"]["a"], "explanationRu": q["ru"]["exp"],
        "teacherExplanationRu": q["ru"]["exp"], "teacherExplanationEs": q["es"]["exp"],
        "primaryLessonId": q["lesson"], "status": "current",
    })
json.dump(out, open(os.path.join(ROOT, "assets/data/questions_b_own.json"), "w"), ensure_ascii=False, indent=1)
print(len(out), "questions,", sum(1 for o in out if o["image"]), "images")
