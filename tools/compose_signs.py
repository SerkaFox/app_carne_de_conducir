#!/usr/bin/env python3
"""Compose sign images for sign questions whose spec code was missing or guessed wrong.
Real signs from content/signs_commons (Wikimedia Commons, see credits.json) on a pole over a blurred
road background, optionally stacked (danger sign above a limit) and with a drawn complementary panel
("150 m", "NIEBLA", snowflake). Writes content/scenes_codex/<id>.jpg, which build_bank.py prefers.
Each entry was checked by hand against the question and the official catalogue (2026-12-02)."""
import os
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SIGNS = os.path.join(ROOT, "content/signs_commons")
BG = os.path.join(ROOT, "content/pilot/raw")
OUT = os.path.join(ROOT, "content/scenes_codex")
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"

# question id -> (signs top to bottom, panel text or None)
MAP = {
    "own_0010": (["R-301_70"], None),
    "own_eada70177bee50fcb9c6": (["R-301_80"], None),
    "own_bccc83cd5b34a8b62501": (["R-301_60"], "NIEBLA"),
    "own_28b52c14b234bdbfe630": (["P-1", "R-301_60"], None),
    "own_d6e443228fd4b1f12d6a": (["P-21", "R-301_30"], None),
    "own_7bcf356dd6f4c57d97fb": (["P-13a", "S-7_30"], None),
    "own_8013fd74e486354c4f9a": (["R-301_80"], None),
    "own_0167bdf40a3980c721da": (["R-301_80"], "❄"),
    "own_6b1a8aaae26fd503e12b": (["P-1"], "150 m"),
    "own_fed30024e78ebbd5f9da": (["R-100"], None),
    "own_ec83f16f201a6d5e35be": (["P-15"], "400 m"),
    "own_813cfcff51e7ce483e7f": (["P-15"], None),
    "own_07a287593fc19500c528": (["P-15a"], None),
    "own_bf738a3fc93dabfa75cb": (["P-16a"], None),
    "own_9af5e429d87bdcc4dc2f": (["P-24a"], None),
    "own_0afc06fefcacedf64700": (["P-22"], None),
    "own_380f6eba984f00a11fcc": (["R-5"], None),
    "own_542162caa698f4c3280a": (["R-6"], None),
    "own_defb4b1c20ca283c4c8b": (["R-2"], "150 m"),
    "own_a99adc9c3b8ab8fe854a": (["R-301_40"], None),
    "own_7c2408d853798f9a5aa2": (["P-1a"], None),
    "own_0162283cac9ca7852c1c": (["P-1b"], None),
    "own_559d0035aa3b39e2857a": (["R-3"], None),
    "own_a969269de5beb7694eb6": (["P-17a"], None),
    "own_389a473f0038aea48986": (["R-3"], None),
    "own_c5da9b522b6929f17be1": (["R-116"], None),
    "own_d0d0cd0444907f1ec053": (["P-22"], None),
    "own_e128ad858792246a3eba": (["S-30"], None),
    "own_78852b5dc65ecbfe9edd": (["TR-301_40"], None),
    "own_a2136bf8fac4f7a2f7fc": (["R-301_90"], None),
    "own_ad51d56d480aca0b4e8b": (["R-502"], None),
    "own_4f812d4f715562251b32": (["R-301_50"], None),
    "own_3ccb7ae9fc69ffdc6e8c": (["R-502"], None),
    "own_9aed868ca6de14d900fd": (["R-503"], None),
    "own_a20d14900eae3e4a8f65": (["R-301_40"], None),
    "own_e45a560d0670403d9bb7": (["R-304"], None),
    "own_f207b14e4ac3e164e6ec": (["R-303"], None),
    "own_9bedc44a835c6efb51f0": (["P-29"], None),
    "own_947c0d495ef2f78cd6b1": (["R-120"], None),
    "own_a078923f56b75229d130": (["P-24a"], None),
    "own_365a789ff117720379fc": (["R-118"], None),
    "own_987e0eea58bf7468c45b": (["S-892"], None),
    "own_57f420e690a68c1da76b": (["S-991g"], None),
    "own_0219d856f209b4f9c8c2": (["R-301_40"], "VILLANUEVA"),  # limit above S-500 town entry
    "own_0ba828b5a4076321a821": (["R-106"], "VILLANUEVA"),     # prohibition above S-500 town entry
}


def panel(text, w):
    h = int(w * .42)
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([0, 0, w - 1, h - 1], radius=int(h * .12), fill="white", outline="black", width=max(3, w // 45))
    px = int(h * (1.0 if text == "❄" else .5))
    f = ImageFont.truetype(FONT, px)
    while d.textlength(text, font=f) > w * .82:
        px -= 2; f = ImageFont.truetype(FONT, px)
    d.text((w / 2, h / 2), text, font=f, fill="black", anchor="mm")
    return im


def compose(i, signs, text, dest):
    bg = Image.open(os.path.join(BG, f"bg_{i % 3}.jpg")).convert("RGB").filter(ImageFilter.GaussianBlur(6))
    W, H = bg.size
    parts = []
    size = int(H * (.5 if len(signs) == 1 and not text else .36))
    for s in signs:
        im = Image.open(os.path.join(SIGNS, s + ".png")).convert("RGBA")
        k = size / max(im.size)
        parts.append(im.resize((int(im.width * k), int(im.height * k)), Image.LANCZOS))
    if text:
        parts.append(panel(text, int(size * .95)))
    gap = int(H * .015)
    total = sum(p.height for p in parts) + gap * (len(parts) - 1)
    x, y = W // 2, max(int(H * .08), int(H * .45) - total // 2)
    ImageDraw.Draw(bg).rectangle([x - size * .035, y + parts[0].height // 2, x + size * .035, H], fill=(128, 130, 133))
    for p in parts:
        bg.paste(p, (x - p.width // 2, y), p)
        y += p.height + gap
    bg.save(dest, quality=86)


if __name__ == "__main__":
    for i, (qid, (signs, text)) in enumerate(MAP.items()):
        compose(i, signs, text, os.path.join(OUT, qid + ".jpg"))
    print("composed", len(MAP))
