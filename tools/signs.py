#!/usr/bin/env python3
"""Spanish road signs drawn from scratch with PIL (geometry after the official
Catálogo de señales). No third-party artwork is used.

draw_sign(code, size, value=None) -> RGBA image
Supported codes:
  R-1   Ceda el paso              R-2   STOP
  R-101 Entrada prohibida         R-301 Velocidad máxima (value=km/h)
  R-305 Adelantamiento prohibido  R-308 Estacionamiento prohibido
  R-307 Parada y estacionamiento prohibidos
  R-400 Sentido obligatorio (value='right'|'left'|'straight')
  R-402 Intersección de sentido giratorio obligatorio
  R-500 Fin de prohibiciones      P-1   Intersección con prioridad
  P-4   Intersección de sentido giratorio
  P-20  Peatones                  P-50  Otros peligros
  S-13  Paso para peatones        S-1   Autopista
  S-17  Estacionamiento           S-28  Calle residencial
"""
import math
import os
from PIL import Image, ImageDraw, ImageFont

RED = (200, 16, 46)
BLUE = (0, 75, 155)
WHITE = (255, 255, 255)
BLACK = (20, 20, 20)
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
SS = 4  # supersampling


def _font(px):
    return ImageFont.truetype(FONT, int(px))


def _text(d, cx, cy, txt, px, fill):
    f = _font(px)
    b = d.textbbox((0, 0), txt, font=f)
    d.text((cx - (b[2] - b[0]) / 2 - b[0], cy - (b[3] - b[1]) / 2 - b[1]), txt, font=f, fill=fill)


def _poly(n, cx, cy, r, rot=0):
    return [(cx + r * math.cos(rot + 2 * math.pi * i / n), cy + r * math.sin(rot + 2 * math.pi * i / n)) for i in range(n)]


def _tri(cx, cy, r, down=False):
    rot = math.pi / 2 if down else -math.pi / 2
    return _poly(3, cx, cy, r, rot)


def _arrow(d, cx, cy, L, w, angle, fill):
    # straight arrow pointing at `angle` (radians, 0 = right)
    ca, sa = math.cos(angle), math.sin(angle)
    def P(x, y):
        return (cx + x * ca - y * sa, cy + x * sa + y * ca)
    head = L * 0.42
    pts = [P(-L / 2, -w / 2), P(L / 2 - head, -w / 2), P(L / 2 - head, -w * 1.5), P(L / 2, 0),
           P(L / 2 - head, w * 1.5), P(L / 2 - head, w / 2), P(-L / 2, w / 2)]
    d.polygon(pts, fill=fill)


def _car(d, cx, cy, s, fill):
    # simple side view of a car (pictogram)
    d.rounded_rectangle([cx - s, cy - s * .15, cx + s, cy + s * .35], radius=s * .15, fill=fill)
    d.polygon([(cx - s * .55, cy - s * .15), (cx - s * .3, cy - s * .55), (cx + s * .35, cy - s * .55), (cx + s * .6, cy - s * .15)], fill=fill)
    for x in (cx - s * .55, cx + s * .55):
        d.ellipse([x - s * .2, cy + s * .2, x + s * .2, cy + s * .6], fill=fill)


def _pedestrian(d, cx, cy, s, fill):
    d.ellipse([cx - s * .12, cy - s * .95, cx + s * .12, cy - s * .7], fill=fill)
    w = s * .1
    d.line([(cx, cy - s * .65), (cx - s * .05, cy + s * .05)], fill=fill, width=int(w * 1.6))
    d.line([(cx - s * .05, cy + s * .05), (cx - s * .35, cy + s * .75)], fill=fill, width=int(w))
    d.line([(cx - s * .05, cy + s * .05), (cx + s * .3, cy + s * .75)], fill=fill, width=int(w))
    d.line([(cx, cy - s * .5), (cx - s * .35, cy - s * .1)], fill=fill, width=int(w * .8))
    d.line([(cx, cy - s * .5), (cx + s * .3, cy - s * .15)], fill=fill, width=int(w * .8))


def draw_sign(code, size=200, value=None):
    S = size * SS
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    c = S / 2
    if code == "R-2":
        d.polygon(_poly(8, c, c, S * .5, math.pi / 8), fill=WHITE)
        d.polygon(_poly(8, c, c, S * .47, math.pi / 8), fill=RED)
        _text(d, c, c, "STOP", S * .3, WHITE)
    elif code == "R-1":
        d.polygon(_tri(c, c * 0.9, S * .52, down=True), fill=RED)
        d.polygon(_tri(c, c * 0.9, S * .33, down=True), fill=WHITE)
    elif code in ("P-1", "P-4", "P-20", "P-50"):
        cy = c * 1.08
        d.polygon(_tri(cy=cy, cx=c, r=S * .55), fill=RED)
        d.polygon(_tri(cy=cy, cx=c, r=S * .38), fill=WHITE)
        if code == "P-50":
            d.rounded_rectangle([c - S * .04, cy - S * .2, c + S * .04, cy + S * .05], radius=S * .03, fill=BLACK)
            d.ellipse([c - S * .045, cy + S * .09, c + S * .045, cy + S * .18], fill=BLACK)
        elif code == "P-1":
            d.rectangle([c - S * .04, cy - S * .22, c + S * .04, cy + S * .17], fill=BLACK)
            d.rectangle([c - S * .17, cy - S * .06, c + S * .17, cy + S * .02], fill=BLACK)
        elif code == "P-4":
            r = S * .12
            for k in range(3):
                a = -math.pi / 2 + k * 2 * math.pi / 3
                d.arc([c - r, cy - r, c + r, cy + r], math.degrees(a), math.degrees(a) + 80, fill=BLACK, width=int(S * .045))
                ax, ay = c + r * math.cos(a + 1.5), cy + r * math.sin(a + 1.5)
                _arrow(d, ax, ay, S * .1, S * .02, a + 1.5 + math.pi / 2, BLACK)
        elif code == "P-20":
            _pedestrian(d, c, cy + S * .03, S * .24, BLACK)
    elif code in ("R-101",):
        d.ellipse([0, 0, S, S], fill=RED)
        d.rectangle([S * .18, c - S * .09, S * .82, c + S * .09], fill=WHITE)
    elif code in ("R-301", "R-305", "R-500"):
        d.ellipse([0, 0, S, S], fill=RED if code != "R-500" else (60, 60, 60))
        d.ellipse([S * .1, S * .1, S * .9, S * .9], fill=WHITE)
        if code == "R-301":
            _text(d, c, c, str(value or 50), S * (.42 if len(str(value or 50)) < 3 else .33), BLACK)
        elif code == "R-305":
            _car(d, c - S * .16, c + S * .02, S * .14, RED)
            _car(d, c + S * .16, c + S * .02, S * .14, BLACK)
        else:
            for k in range(5):
                o = (k - 2) * S * .05
                d.line([(c - S * .3 + o, c + S * .3 + o), (c + S * .3 + o, c - S * .3 + o)], fill=(60, 60, 60), width=int(S * .02))
    elif code in ("R-307", "R-308"):
        d.ellipse([0, 0, S, S], fill=RED)
        d.ellipse([S * .12, S * .12, S * .88, S * .88], fill=BLUE)
        w = int(S * .1)
        d.line([(S * .22, S * .22), (S * .78, S * .78)], fill=RED, width=w)
        if code == "R-307":
            d.line([(S * .78, S * .22), (S * .22, S * .78)], fill=RED, width=w)
    elif code in ("R-400", "R-402"):
        d.ellipse([0, 0, S, S], fill=WHITE)
        d.ellipse([S * .03, S * .03, S * .97, S * .97], fill=BLUE)
        if code == "R-400":
            ang = {"right": 0, "left": math.pi, "straight": -math.pi / 2}[value or "right"]
            _arrow(d, c, c, S * .6, S * .12, ang, WHITE)
        else:
            r = S * .25
            for k in range(3):
                a = -math.pi / 2 + k * 2 * math.pi / 3
                d.arc([c - r, c - r, c + r, c + r], math.degrees(a) + 10, math.degrees(a) + 85, fill=WHITE, width=int(S * .08))
                ax, ay = c + r * math.cos(a + 1.6), c + r * math.sin(a + 1.6)
                _arrow(d, ax, ay, S * .2, S * .04, a + 1.6 + math.pi / 2, WHITE)
    elif code in ("S-13", "S-17", "S-28", "S-1"):
        d.rounded_rectangle([0, 0, S, S], radius=S * .08, fill=WHITE)
        d.rounded_rectangle([S * .03, S * .03, S * .97, S * .97], radius=S * .06, fill=BLUE)
        if code == "S-13":
            d.polygon(_tri(c, c * 1.05, S * .42), fill=WHITE)
            for k in range(4):
                y = c + S * .1 + k * 0
            _pedestrian(d, c, c + S * .06, S * .22, BLACK)
        elif code == "S-17":
            _text(d, c, c, "P", S * .7, WHITE)
        elif code == "S-28":
            d.rectangle([S * .15, S * .55, S * .85, S * .62], fill=WHITE)
            _pedestrian(d, S * .35, S * .4, S * .16, WHITE)
            d.polygon([(S * .6, S * .45), (S * .7, S * .3), (S * .8, S * .45)], fill=WHITE)
        elif code == "S-1":
            d.polygon([(S * .2, S * .85), (S * .42, S * .2), (S * .47, S * .2), (S * .4, S * .85)], fill=WHITE)
            d.polygon([(S * .8, S * .85), (S * .58, S * .2), (S * .53, S * .2), (S * .6, S * .85)], fill=WHITE)
            d.rectangle([S * .3, S * .55, S * .7, S * .6], fill=BLUE)
    else:
        raise ValueError("unknown sign " + code)
    return im.resize((size, size), Image.LANCZOS)


def place_on_pole(scene, code, x, y, size, value=None, pole=True):
    """Paste a sign with a grey pole under it; (x, y) = sign centre in px."""
    sign = draw_sign(code, size, value)
    d = ImageDraw.Draw(scene)
    if pole:
        d.rectangle([x - size * .04, y, x + size * .04, y + size * 2.2], fill=(120, 122, 125))
    scene.paste(sign, (int(x - size / 2), int(y - size / 2)), sign)
    return scene


if __name__ == "__main__":
    import sys
    codes = ["R-1", "R-2", "R-101", "R-301", "R-305", "R-307", "R-308", "R-400", "R-402", "R-500",
             "P-1", "P-4", "P-20", "P-50", "S-13", "S-17", "S-28", "S-1"]
    sheet = Image.new("RGB", (len(codes) * 110, 130), (235, 235, 235))
    for i, code in enumerate(codes):
        sheet.paste(draw_sign(code, 100, 90 if code == "R-301" else None), (i * 110 + 5, 5), draw_sign(code, 100, 90 if code == "R-301" else None))
        ImageDraw.Draw(sheet).text((i * 110 + 30, 110), code, fill=(0, 0, 0))
    sheet.save(sys.argv[1] if len(sys.argv) > 1 else "signs_sheet.png")


# ---------------------------------------------------------------------------
# Extended catalogue: generic shapes + Material Icons pictograms (Apache 2.0,
# bundled with the Flutter SDK). Drawn from the look of each sign.
# ---------------------------------------------------------------------------
ICON_FONT = os.path.expanduser("~/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf")
ICONS = {
    "tractor": 0xe063, "moto": 0xe689, "bike": 0xe483, "moped": 0xe400, "scooter": 0xe227,
    "truck": 0xe3a6, "tram": 0xe676, "bus": 0xe1d5, "cow": 0xe4a1, "car": 0xe1d7, "walk": 0xe1e1,
    "family": 0xe257, "fire": 0xe392, "drop": 0xf05a2, "toll": 0xe66d, "deer": 0xf04da,
}
YELLOW = (250, 200, 30)
GREY = (95, 98, 102)


def _icon(d, cx, cy, name, px, fill):
    f = ImageFont.truetype(ICON_FONT, int(px))
    ch = chr(ICONS[name])
    b = d.textbbox((0, 0), ch, font=f)
    d.text((cx - (b[2] - b[0]) / 2 - b[0], cy - (b[3] - b[1]) / 2 - b[1]), ch, font=f, fill=fill)


def _base(d, S, base):
    c = S / 2
    if base in ("warn", "ywarn"):
        cy = c * 1.08
        d.polygon(_tri(c, cy, S * .55), fill=RED)
        d.polygon(_tri(c, cy, S * .38), fill=YELLOW if base == "ywarn" else WHITE)
        return c, cy + S * .05, S * .3
    if base == "prohib":
        d.ellipse([0, 0, S, S], fill=RED); d.ellipse([S * .1, S * .1, S * .9, S * .9], fill=WHITE)
        return c, c, S * .5
    if base == "noparkblue":
        d.ellipse([0, 0, S, S], fill=RED); d.ellipse([S * .12, S * .12, S * .88, S * .88], fill=BLUE)
        return c, c, S * .5
    if base == "bcircle":
        d.ellipse([0, 0, S, S], fill=WHITE); d.ellipse([S * .03, S * .03, S * .97, S * .97], fill=BLUE)
        return c, c, S * .56
    if base == "end":
        d.ellipse([0, 0, S, S], fill=GREY); d.ellipse([S * .04, S * .04, S * .96, S * .96], fill=WHITE)
        return c, c, S * .5
    if base in ("bsquare", "brect"):
        d.rounded_rectangle([0, S * (.0 if base == "bsquare" else .18), S, S * (1 if base == "bsquare" else .82)], radius=S * .07, fill=WHITE)
        d.rounded_rectangle([S * .03, S * (.03 if base == "bsquare" else .21), S * .97, S * (.97 if base == "bsquare" else .79)], radius=S * .05, fill=BLUE)
        return c, c, S * (.6 if base == "bsquare" else .42)
    if base == "white_rect":
        d.rounded_rectangle([0, S * .25, S, S * .75], radius=S * .04, fill=BLACK)
        d.rounded_rectangle([S * .02, S * .27, S * .98, S * .73], radius=S * .03, fill=WHITE)
        return c, c, S * .4
    if base == "orange_rect":
        d.rounded_rectangle([0, S * .3, S, S * .7], radius=S * .03, fill=BLACK)
        d.rounded_rectangle([S * .02, S * .32, S * .98, S * .68], radius=S * .02, fill=(240, 120, 20))
        return c, c, S * .3
    raise ValueError(base)


# code -> (base, content, arg)
EXT = {
    "P-2": ("warn", "scurve", None), "P-3": ("warn", "sidejoin", None), "P-6": ("warn", "narrow", None),
    "P-8": ("warn", "dip", None), "P-13a": ("warn", "bend", None), "P-16": ("warn", "step", None),
    "P-18": ("warn", "icon", "tram"), "P-24": ("warn", "icon", "cow"), "P-33": ("warn", "fog", None),
    "R-100": ("prohib", None, None), "R-103": ("prohib", "icon", "tractor"), "R-104": ("prohib", "icon", "moto"),
    "R-106": ("prohib", "icon", "truck"), "R-107": ("prohib", "icon2", ("truck", "fire")),
    "R-108": ("prohib", "updown", None), "R-110": ("prohib", "num", "t"), "R-111": ("prohib", "icon", "bike"),
    "R-112": ("prohib", "icon", "moped"), "R-118": ("prohib", "icon", "scooter"),
    "R-120": ("prohib", "icon2", ("truck", "drop")), "R-201": ("prohib", "num", "t"),
    "R-202": ("prohib", "num", "t"), "R-204": ("prohib", "width", None), "R-205": ("prohib", "height", None),
    "R-302": ("bcircle", "num", ""), "R-308a": ("noparkblue", "bar_arrows", None),
    "R-308b": ("noparkblue", "bar_I", None), "R-308c": ("noparkblue", "bar_II", None),
    "R-308d": ("noparkblue", "bar_txt", "1-15"), "R-308e": ("noparkblue", "bar_txt", "16-31"),
    "R-401a": ("bcircle", "arrow_dr", None), "R-401b": ("bcircle", "arrow_both", None),
    "R-405": ("bcircle", "icon", "moped"), "R-406": ("bcircle", "icon", "moped"),
    "R-407": ("bcircle", "icon", "bike"), "R-407b": ("bcircle", "icon", "moto"),
    "R-411": ("bcircle", "num", ""), "R-502": ("end", "endnum", None),
    "S-3": ("bsquare", "motorway_end", None), "S-6": ("bsquare", "icon", "family"),
    "S-7": ("bsquare", "tunnel", None), "S-8": ("bsquare", "tunnel_end", None),
    "S-10": ("bsquare", "bridge", None), "S-15": ("bsquare", "deadend", None),
    "S-15b": ("bsquare", "deadend_left", None), "S-18": ("bsquare", "icon", "deer"),
    "S-1c": ("bsquare", "two_plus_one", None), "S-20": ("brect", "chevrons", None),
    "S-40": ("bsquare", "icon", "car"), "S-47": ("bsquare", "icon", "family"),
    "S-51a": ("bsquare", "bus_lane", None), "S-51b": ("bsquare", "vao", None),
    "S-52": ("bsquare", "icon", "bus"), "S-80": ("bsquare", "num", ""), "S-500": ("bsquare", "exit", None),
    "S-520": ("white_rect", "town_end", None), "S-890": ("bsquare", "icon", "toll"),
    "S-860": ("bsquare", "text", None),
    "TP-1": ("ywarn", "works", None), "TP-2": ("ywarn", "scurve", None), "TP-6": ("ywarn", "narrow", None),
    "V-19": ("orange_rect", "text", None), "V-40": ("prohib", "num", ""),
}


def draw_ext(code, size=200, value=None):
    S = size * SS
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    base, kind, arg = EXT[code]
    cx, cy, r = _base(d, S, base)
    dark = BLACK if base in ("warn", "ywarn", "prohib", "end", "white_rect") else WHITE
    lw = int(S * .045)
    if kind == "icon":
        _icon(d, cx, cy, arg, r * 1.05, dark)
    elif kind == "icon2":
        _icon(d, cx - r * .22, cy + r * .05, arg[0], r * .8, dark)
        _icon(d, cx + r * .38, cy - r * .3, arg[1], r * .5, RED)
    elif kind == "num":
        txt = str(value if value not in (None, "") else "40") + (arg or "")
        _text(d, cx, cy, txt, r * (.7 if len(txt) <= 2 else .5), dark)
    elif kind == "endnum":
        _text(d, cx, cy, str(value or 60), r * .7, (120, 120, 120))
        for k in range(5):
            o = (k - 2) * S * .045
            d.line([(cx - S * .3 + o, cy + S * .3 + o), (cx + S * .3 + o, cy - S * .3 + o)], fill=GREY, width=int(S * .018))
    elif kind == "text":
        _text(d, cx, cy, str(value or ""), r * .45, dark)
    elif kind == "updown":
        _arrow(d, cx - r * .22, cy, r * 1.1, r * .16, -math.pi / 2, RED)
        _arrow(d, cx + r * .22, cy, r * 1.1, r * .16, math.pi / 2, BLACK)
    elif kind in ("width", "height"):
        ang = 0 if kind == "width" else math.pi / 2
        _arrow(d, cx, cy, r * 1.3, r * .08, ang, BLACK)
        _arrow(d, cx, cy, r * 1.3, r * .08, ang + math.pi, BLACK)
        _text(d, cx + (0 if kind == "width" else r * .45), cy + (r * .42 if kind == "width" else 0), f"{value or 3.5}m", r * .3, BLACK)
    elif kind and kind.startswith("bar_"):
        d.line([(S * .22, S * .22), (S * .78, S * .78)], fill=RED, width=int(S * .1))
        if kind == "bar_I":
            d.rectangle([cx - S * .03, cy - S * .2, cx + S * .03, cy + S * .2], fill=WHITE)
        elif kind == "bar_II":
            for o in (-.07, .07):
                d.rectangle([cx + S * o - S * .03, cy - S * .2, cx + S * o + S * .03, cy + S * .2], fill=WHITE)
        elif kind == "bar_txt":
            _text(d, cx, cy - S * .22 if arg == "1-15" else cy + S * .22, arg, S * .1, WHITE)
        elif kind == "bar_arrows":
            _arrow(d, cx - S * .2, cy + S * .05, S * .25, S * .04, math.pi, WHITE)
            _arrow(d, cx + S * .2, cy - S * .05, S * .25, S * .04, 0, WHITE)
    elif kind == "arrow_dr":
        _arrow(d, cx, cy, r * 1.2, r * .22, math.pi / 4, WHITE)
    elif kind == "arrow_both":
        d.ellipse([cx - r * .14, cy - r * .14, cx + r * .14, cy + r * .14], fill=WHITE)
        _arrow(d, cx - r * .3, cy, r * .9, r * .14, math.pi * .62, WHITE)
        _arrow(d, cx + r * .3, cy, r * .9, r * .14, math.pi * .38, WHITE)
    elif kind in ("scurve", "bend"):
        pts = [(cx + r * .1 * (1 if kind == "bend" else -1) * math.sin(t / 10 * math.pi * (1 if kind == "bend" else 2)) * 3,
                cy + r * .45 - t * r * .09) for t in range(11)]
        d.line(pts, fill=dark, width=int(lw * 1.2), joint="curve")
    elif kind == "sidejoin":
        d.line([(cx, cy + r * .45), (cx, cy - r * .5)], fill=dark, width=lw)
        d.line([(cx, cy), (cx - r * .4, cy - r * .2)], fill=dark, width=int(lw * .7))
    elif kind == "narrow":
        d.line([(cx + r * .25, cy + r * .45), (cx + r * .25, cy - r * .45)], fill=dark, width=lw)
        d.line([(cx - r * .3, cy + r * .45), (cx - r * .3, cy + r * .05), (cx - r * .05, cy - r * .15), (cx - r * .05, cy - r * .45)], fill=dark, width=lw)
    elif kind == "dip":
        d.line([(cx - r * .5, cy - r * .1), (cx - r * .15, cy - r * .1), (cx, cy + r * .25), (cx + r * .15, cy - r * .1), (cx + r * .5, cy - r * .1)], fill=dark, width=lw)
    elif kind == "step":
        d.line([(cx - r * .45, cy - r * .1), (cx + r * .45, cy - r * .1)], fill=dark, width=lw)
        d.rectangle([cx - r * .45, cy, cx + r * .1, cy + r * .1], fill=dark)
        d.rectangle([cx + r * .1, cy + r * .2, cx + r * .45, cy + r * .3], fill=dark)
    elif kind == "fog":
        for k in range(3):
            y = cy - r * .25 + k * r * .2
            d.line([(cx - r * .4, y), (cx + r * .4, y)], fill=dark, width=int(lw * .8))
    elif kind == "works":
        _icon(d, cx, cy, "walk", r, dark)
    elif kind in ("tunnel", "tunnel_end"):
        d.pieslice([cx - r * .5, cy - r * .5, cx + r * .5, cy + r * .5], 180, 360, fill=WHITE)
        d.rectangle([cx - r * .5, cy, cx + r * .5, cy + r * .35], fill=WHITE)
        d.pieslice([cx - r * .3, cy - r * .25, cx + r * .3, cy + r * .35], 180, 360, fill=BLUE)
        d.rectangle([cx - r * .3, cy + r * .05, cx + r * .3, cy + r * .35], fill=BLUE)
        if kind == "tunnel_end":
            d.line([(cx - r * .55, cy + r * .45), (cx + r * .55, cy - r * .45)], fill=RED, width=lw)
    elif kind == "bridge":
        d.rectangle([cx - r * .55, cy - r * .1, cx + r * .55, cy + r * .02], fill=WHITE)
        for x in (-.35, .35):
            d.rectangle([cx + r * x - r * .05, cy, cx + r * x + r * .05, cy + r * .4], fill=WHITE)
    elif kind in ("deadend", "deadend_left"):
        d.rectangle([cx - r * .1, cy - r * .3, cx + r * .1, cy + r * .5], fill=WHITE)
        d.rectangle([cx - r * .25, cy - r * .42, cx + r * .25, cy - r * .3], fill=RED)
        if kind == "deadend_left":
            d.rectangle([cx - r * .5, cy + r * .1, cx - r * .1, cy + r * .25], fill=WHITE)
    elif kind == "two_plus_one":
        for k, x in enumerate((-.35, 0, .35)):
            d.rectangle([cx + r * x - r * .1, cy - r * .45, cx + r * x + r * .1, cy + r * .45], fill=WHITE)
        _arrow(d, cx, cy - r * .2, r * .3, r * .05, -math.pi / 2, BLUE)
        _arrow(d, cx, cy + r * .2, r * .3, r * .05, math.pi / 2, BLUE)
    elif kind == "chevrons":
        for k in range(3):
            x = cx - r * .9 + k * r * .9
            d.polygon([(x - r * .15, cy - r * .4), (x + r * .15, cy), (x - r * .15, cy + r * .4), (x - r * .35, cy + r * .4), (x - r * .05, cy), (x - r * .35, cy - r * .4)], fill=WHITE)
    elif kind == "motorway_end":
        d.polygon([(S * .2, S * .85), (S * .42, S * .2), (S * .47, S * .2), (S * .4, S * .85)], fill=WHITE)
        d.polygon([(S * .8, S * .85), (S * .58, S * .2), (S * .53, S * .2), (S * .6, S * .85)], fill=WHITE)
        d.line([(S * .15, S * .85), (S * .85, S * .15)], fill=RED, width=int(S * .08))
    elif kind == "bus_lane":
        _icon(d, cx, cy - r * .12, "bus", r * .75, WHITE)
        _text(d, cx, cy + r * .42, "BUS", r * .25, WHITE)
    elif kind == "vao":
        d.polygon([(cx, cy - r * .4), (cx + r * .3, cy), (cx, cy + r * .4), (cx - r * .3, cy)], outline=WHITE, width=lw)
        _text(d, cx, cy, str(value or "2+"), r * .25, WHITE)
    elif kind == "exit":
        for o in (-.12, .12):
            d.line([(cx - r * .3 + r * o, cy + r * .4), (cx + r * .3 + r * o, cy - r * .4)], fill=WHITE, width=lw)
    elif kind == "town_end":
        _text(d, cx, cy, str(value or "Villanueva"), r * .22, BLACK)
        d.line([(S * .1, S * .7), (S * .9, S * .3)], fill=RED, width=int(S * .05))
    return im.resize((size, size), Image.LANCZOS)


_draw_base = draw_sign


def draw_sign(code, size=200, value=None):  # noqa: F811
    # numbers on R-400 mean a blue minimum-speed disc (agents sometimes use that code)
    if code == "R-400" and isinstance(value, (int, float)):
        return draw_ext("R-411", size, value)
    try:
        return _draw_base(code, size, value)
    except ValueError:
        if code in EXT:
            return draw_ext(code, size, value)
        raise
