#!/usr/bin/env python3
"""Assemble our own question bank from content/pilot + content/batches/out.

  python3 tools/build_bank.py            # write assets/data/questions_b_own.json + sign images,
                                         # and list scenes still to render in content/scene_jobs.json
  python3 tools/comfy_gen.py content/scene_jobs.json content/scenes_raw   # render scenes (slow, GPU)
  python3 tools/build_bank.py            # run again to pick the rendered scenes up

Questions whose sign is not drawn yet or whose scene is not rendered yet are kept
WITHOUT an image only if they don't refer to it; otherwise they wait (reported).
"""
import glob, json, os, re, sys
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(__file__))
SIGNS = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "content/signs_commons")


def sign_file(code, value=None):
    """Real sign from Wikimedia Commons; ValueError if we have no verified file."""
    if code == "R-400":
        key = {"right": "R-400a", "left": "R-400b", "straight": "R-400c"}.get(value, "none")
    else:
        key = f"R-301_{value}" if code == "R-301" else code
    f = os.path.join(SIGNS, key + ".png")
    if not os.path.exists(f):
        raise ValueError(code)
    return f


ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_IMG = os.path.join(ROOT, "assets/images/own")
RAW = os.path.join(ROOT, "content/scenes_raw")
BG = os.path.join(ROOT, "content/pilot/raw")
REFERS = re.compile(r"\b(esta señal|este panel|la señal de la imagen|la imagen|esta situación|esta vía|este cruce|"
                    r"esta intersección|este vehículo|el vehículo de la imagen|la fotografía)\b", re.I)


def sign_image(code, value, idx, dest):
    bg = Image.open(os.path.join(BG, f"bg_{idx % 3}.jpg")).convert("RGB").filter(ImageFilter.GaussianBlur(6))
    W, H = bg.size
    size = int(H * .5)
    x, y = W // 2, int(H * .38)
    ImageDraw.Draw(bg).rectangle([x - size * .035, y, x + size * .035, H], fill=(128, 130, 133))
    sign = Image.open(sign_file(code, value)).convert("RGBA")
    k = size / max(sign.size)
    sign = sign.resize((int(sign.width * k), int(sign.height * k)), Image.LANCZOS)
    bg.paste(sign, (x - sign.width // 2, y - sign.height // 2), sign)
    bg.save(dest, quality=86)


def load_items():
    items = []
    for f in sorted(glob.glob(os.path.join(ROOT, "content/pilot/questions_*.json"))):
        items += json.load(open(f))
    for f in sorted(glob.glob(os.path.join(ROOT, "content/batches/out/batch_*.json"))) + \
            sorted(glob.glob(os.path.join(ROOT, "content/recover/out/rec_*.json"))):
        items += [q for q in json.load(open(f)) if "skip" not in q]
    # illustration pass: image specs (and sign-referring stems) for imageless questions
    illus = {}
    for f in sorted(glob.glob(os.path.join(ROOT, "content/illus/out/illus_*.json"))):
        try:
            illus.update(json.load(open(f)))
        except Exception:
            pass
    for q in items:
        spec = illus.get(q["id"])
        if q.get("img") or not spec:
            continue
        spec = dict(spec)
        if spec.get("type") == "sign":
            # codes were guessed from memory: accept verified files only, else keep the text-only question
            try:
                if spec.get("code") == "P-50":
                    raise ValueError("generic")
                sign_file(spec.get("code", ""), spec.get("value"))
            except ValueError:
                if not os.path.exists(os.path.join(ROOT, "content/scenes_codex", q["id"] + ".jpg")):
                    continue
        if spec.get("stem_es"):
            q["es"]["q"] = spec.pop("stem_es")
        if spec.get("stem_ru"):
            q["ru"]["q"] = spec.pop("stem_ru")
        if spec.get("type") == "scene" and not isinstance(spec.get("seed"), int):
            spec["seed"] = abs(hash(q["id"])) % 100000
        q["img"] = spec
    return items


def main():
    os.makedirs(OUT_IMG, exist_ok=True)
    items = load_items()
    bank, jobs, waiting, missing_signs = [], [], 0, {}
    for i, q in enumerate(items):
        img, image = q.get("img"), None
        if img and img["type"] == "sign":
            path = f"images/own/{q['id']}.jpg"
            dest = os.path.join(ROOT, "assets", path)
            codex = os.path.join(ROOT, "content/scenes_codex", q["id"] + ".jpg")
            # a prepared image (Codex photo or a hand-checked sign composite) wins over the spec's code,
            # because some codes in the specs were guessed wrong
            if os.path.exists(codex):
                if not os.path.exists(dest) or os.path.getmtime(codex) > os.path.getmtime(dest):
                    Image.open(codex).save(dest, quality=86)
                image = path
            else:
                try:
                    if not os.path.exists(dest):
                        sign_image(img["code"], img.get("value"), i, dest)
                    image = path
                except (ValueError, KeyError, TypeError):
                    missing_signs[img["code"]] = img.get("desc", "")
        elif img and img["type"] == "scene":
            path = f"images/own/{q['id']}.jpg"
            dest = os.path.join(ROOT, "assets", path)
            raw = os.path.join(RAW, q["id"] + ".jpg")
            codex = os.path.join(ROOT, "content/scenes_codex", q["id"] + ".jpg")
            if os.path.exists(codex) and (not os.path.exists(dest) or os.path.getmtime(codex) > os.path.getmtime(dest)):
                Image.open(codex).save(dest, quality=86)
                image = path
            elif os.path.exists(dest):
                image = path
            elif os.path.exists(raw):
                Image.open(raw).save(dest, quality=86)
                image = path
            else:
                jobs.append({"id": q["id"], "seed": img["seed"], "prompt": img["prompt"] + ", no traffic signs, no text"})
        if img and image is None and img["type"] == "sign":
            waiting += 1
            continue
        if img and image is None and REFERS.search(q["es"]["q"]):
            waiting += 1
            continue
        bank.append({
            "id": q["id"], "category": "B",
            "question": q["es"]["q"], "answers": q["es"]["a"], "correctIndex": q["c"],
            "explanation": q["es"]["exp"], "image": image,
            "source": {"kind": "own", "basis": "Reglamento General de Circulación (RD 1428/2003, mod. RD 518/2026)"},
            "questionRu": q["ru"]["q"], "answersRu": q["ru"]["a"], "explanationRu": q["ru"]["exp"],
            "teacherExplanationRu": q["ru"]["exp"], "teacherExplanationEs": q["es"]["exp"],
            "primaryLessonId": q["lesson"], "status": "current",
        })
    json.dump(bank, open(os.path.join(ROOT, "assets/data/questions_b_own.json"), "w"), ensure_ascii=False)
    json.dump(jobs, open(os.path.join(ROOT, "content/scene_jobs.json"), "w"), ensure_ascii=False)
    json.dump(missing_signs, open(os.path.join(ROOT, "content/missing_signs.json"), "w"), ensure_ascii=False, indent=1)

    # point each lesson's practice list at our own questions
    lp = os.path.join(ROOT, "assets/data/textbook_lessons.json")
    lessons = json.load(open(lp))
    by_lesson = {}
    for q in bank:
        by_lesson.setdefault(q["primaryLessonId"], []).append(q["id"])
    for l in lessons:
        l["ownPracticeQuestionIds"] = by_lesson.get(l["lessonId"], [])[:12]
    json.dump(lessons, open(lp, "w"), ensure_ascii=False, indent=2)

    # lesson illustrations generated by Codex
    for f in glob.glob(os.path.join(ROOT, "content/scenes_codex/lesson_*.jpg")):
        dest = os.path.join(ROOT, "assets/ui/lessons", os.path.basename(f)[len("lesson_"):])
        if not os.path.exists(dest) or os.path.getmtime(f) > os.path.getmtime(dest):
            Image.open(f).save(dest, quality=84)
    with_img = sum(1 for q in bank if q["image"])
    print(f"bank: {len(bank)} questions ({with_img} with image); waiting for image: {waiting}; "
          f"scenes to render: {len(jobs)}; signs to draw: {len(missing_signs)} {sorted(missing_signs)[:20]}")


if __name__ == "__main__":
    main()
