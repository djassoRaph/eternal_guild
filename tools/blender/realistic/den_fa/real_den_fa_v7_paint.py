# real_den_fa_v7_paint.py - Den Fa v7 (the 2026-11-28 redesign, pick <art>/picked/C_G9_den_fa_v2.png): his body atlas,
# system Python (numpy + Pillow), through real_paint.body_texture over real_layout.REG's boxes, like v6's
# real_den_fa_paint.py (kept untouched for v6). The redesign: a black high-collared frock coat with a silver spider web
# across the chest plastron and a second across the upper back, two columns of gold buttons, a red standing collar and
# red cuffs (gold buttons), white gloves, black trousers and black shoes, light-brown fur on the skull, the bat ears
# light brown outside and pale pink inside, and the golden dragon wings (gold scaled bones, amber-gold membrane, gold
# claws). Nothing is painted on the mask (it has no texture).
#   python real_den_fa_v7_paint.py <out.png> [--overwrite]   (default out: <art>/textures/realistic/g9_den_fa_real_v7_body.png)
# Regions (real_den_fa.py / real_den_fa_v7.py build the UVs):
#   shirt    the coat's body (wraps; u 0.5 his front, 0.75 his left, 0 / 1 his back; v by height 1.16 -> 2.035 m)
#   apron    the skirt halves (u 0 the front opening, 1 the back vent; v 0 the hem)
#   bib      the red stand collar (wraps)          sleeve   the coat sleeves (wrap)
#   roll     the red cuffs (wrap)                  hand     the white gloves
#   trousers the black trousers (wrap)             boots    v7's shoes: v >= 0.40 the trouser leg, below the shoe
#   forearm  the light-brown fur (skull, neck, the tuft)    seat  the bat ears (u 0.75 the inner bowl: pink)
#   cloth    the wings' scaled gold bones (wrap)   straps   the wing membrane (u across a panel, v 1 at the wrist)
#   belt     the wing claws (wrap; v 0 the root, 1 the tip)
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import real_layout as L  # noqa: E402
import real_paint as RP  # noqa: E402

OUT = "F:/GAME I AM MAKING/eternal_guild_art/textures/realistic/g9_den_fa_real_v7_body.png"

PALETTE = {
    # a charcoal black, not pure black: the toon look needs some value to shade (the pick's coat reads ~ (30, 30, 32))
    "coat": (34, 34, 38), "coat_dark": (20, 20, 23), "coat_light": (52, 52, 58), "coat_edge": (12, 12, 14),
    "dirt": (26, 26, 30),
    "web": (206, 210, 216), "web_dim": (150, 154, 162),
    "gold": (212, 166, 58), "gold_dark": (112, 78, 20), "gold_light": (246, 214, 122),
    "red": (150, 24, 28), "red_dark": (86, 12, 16), "red_light": (184, 46, 46),
    "glove": (226, 226, 220), "glove_dark": (178, 178, 172),
    "trousers": (30, 30, 34), "shoe": (22, 22, 25), "shoe_light": (82, 82, 90), "sole": (12, 12, 14),
    # v7b: the fur lighter (the pick's beige; v7 read brown), the wings' gold brighter and more saturated (the pick)
    "fur": (184, 156, 122), "fur_dark": (128, 102, 74), "fur_light": (222, 200, 166),
    "skin": (184, 156, 122), "hair": (128, 102, 74),
    "ear_in": (228, 168, 174), "ear_in_dark": (194, 122, 136),
    "membrane": (224, 168, 50), "membrane_light": (250, 210, 104), "membrane_dark": (160, 104, 24),
    "scale": (224, 172, 48), "scale_dark": (116, 74, 10), "scale_light": (252, 224, 118),
    "claw": (214, 162, 52), "claw_dark": (104, 70, 16),
    "apron_dark": (20, 20, 23), "apron": (34, 34, 38), "apron_edge": (12, 12, 14),
    "button": (212, 166, 58), "ink": (10, 10, 12),
}
col = RP.col
mix = RP.mix
fbm = RP.fbm
tint = RP.tint
lines_layer = RP.lines_layer
fold_strokes = RP.fold_strokes

# the coat body's loft (real_den_fa.COAT_TORSO: z, rx, n_front), copied here: this file runs outside Blender
TORSO_RX = [(1.16, 0.140, 2.2), (1.24, 0.166, 2.3), (1.36, 0.168, 2.3), (1.52, 0.195, 2.3), (1.68, 0.240, 2.3),
            (1.80, 0.272, 2.3), (1.88, 0.290, 2.2), (1.94, 0.278, 2.1), (1.985, 0.232, 2.0), (2.020, 0.160, 2.0),
            (2.035, 0.090, 2.0)]
TORSO_Z0, TORSO_Z1 = 1.16, 2.035


def _interp(table, z):
    rows = sorted(table)
    if z <= rows[0][0]:
        return rows[0][1:]
    for a, b in zip(rows[:-1], rows[1:]):
        if z <= b[0]:
            t = (z - a[0]) / (b[0] - a[0])
            return tuple(x + (y - x) * t for x, y in zip(a[1:], b[1:]))
    return rows[-1][1:]


def torso_uv(x, z, back=False):
    """A point on the coat body (x m from the midline, + his left; z m) -> the loft's (u, v): the inverse of
    real_body.loft's superellipse ring (x = rx * |sin th|^(2/n)); the front (th 0) is u 0.5, the back u 0 / 1."""
    rx, n = _interp(TORSO_RX, z)
    t = min(0.999, abs(x) / rx)
    th = math.asin(t ** (n / 2.0))
    if back:
        th = math.pi - th
    th = math.copysign(th, x) if x != 0 else (math.pi if back else 0.0)
    u = ((th / (2 * math.pi)) + 0.5) % 1.0
    v = (z - TORSO_Z0) / (TORSO_Z1 - TORSO_Z0)
    return u, v


def _px(cv, u, v):
    return u * cv.pw, (1.0 - v) * cv.ph


def web_strokes(cv, cx, cz, rx, rz, back=False, spokes=10, rings=7, sag=0.10, seed=0):
    """A spider web in the coat's metres (centre cx, cz; radii rx, rz) as lines_layer strokes in the canvas' px:
    the spokes, then each ring's threads sagging toward the centre between two spokes. The back web sits on the
    wrap seam (u 0 / 1): its u is unwrapped round 0 (lines_layer draws periodic strokes past the edges)."""
    rng = np.random.default_rng(seed)
    angs = [2 * math.pi * k / spokes + rng.normal() * 0.06 for k in range(spokes)]
    out = []

    def P(a, f):
        return cx + rx * f * math.sin(a), cz + rz * f * math.cos(a)

    def to_px(x, z):
        u, v = torso_uv(x, z, back)
        if back and u > 0.5:
            u -= 1.0
        return _px(cv, u, v)

    for a in angs:                                            # the spokes, in short segments (the map is curved)
        out.append(([to_px(*P(a, f)) for f in np.linspace(0.0, 1.0, 9)], 0.9))
    fr = [((j + 1) / rings) ** 1.15 for j in range(rings)]
    for f in fr:
        for k in range(spokes):
            a0, a1 = angs[k], angs[(k + 1) % spokes] + (2 * math.pi if k == spokes - 1 else 0.0)
            pts = []
            for s in np.linspace(0.0, 1.0, 7):
                a = a0 + (a1 - a0) * s
                ff = f * (1.0 - sag * math.sin(math.pi * s) * (0.6 + 0.4 * f))
                pts.append(to_px(*P(a, ff)))
            out.append((pts, 0.75))
    return out


def gold_button(img, x, y, r):
    """A domed gold button at canvas px (x, y), radius r px: a dark rim, the gold face, a highlight."""
    h, w = img.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w]
    d = np.sqrt((xx - x) ** 2 + (yy - y) ** 2)
    img[d < r + 1.0] = col("gold_dark")
    img[d < r] = col("gold")
    hl = np.sqrt((xx - x + 0.35 * r) ** 2 + (yy - y + 0.35 * r) ** 2) < 0.38 * r
    img[hl] = col("gold_light")
    return img


def _wool(w, h, seed, wrap, folds=14, vertical=True, curl=0.4, fold_len=0.25):
    n = fbm(w, h, 5, 4, (wrap, False), seed)
    img = tint(col("coat"), n, 0.12)
    img = mix(img, np.clip((fbm(w, h, 8, 3, (wrap, False), seed + 1) - 0.58) * 3, 0, 1), col("coat_dark"), 0.45)
    img = mix(img, np.clip((fbm(w, h, 11, 3, (wrap, False), seed + 2) - 0.66) * 4, 0, 1), col("coat_light"), 0.30)
    st = fold_strokes(w, h, folds, (h if vertical else w) * fold_len, vertical, curl, seed + 3, (0.05, 0.95))
    img = mix(img, lines_layer(w, h, st, 1.8, wrap, 0.7), col("ink"), 0.45)
    return img


def coat_body(cv):
    """The coat body: black wool; the plastron's edges, the chest web between two columns of gold buttons, the
    waist seam with two buttons at the back, the back web across the shoulder blades."""
    w, h = cv.pw, cv.ph
    img = _wool(w, h, 701, True, folds=16)
    # the plastron's two edges (x +-0.165 m) from under the collar to the waist seam, and the waist seam itself
    edges = []
    for sx in (1, -1):
        edges.append(([_px(cv, *torso_uv(sx * 0.165, z)) for z in np.linspace(1.42, 2.00, 12)], 1.0))
    seam = [(x, (1.0 - (1.40 - TORSO_Z0) / (TORSO_Z1 - TORSO_Z0)) * h) for x in np.linspace(0, w, 40)]
    edges.append((seam, 1.0))
    img = mix(img, lines_layer(w, h, edges, 2.4, True, 0.5), col("ink"), 0.85)
    # the webs: silver threads, a soft halo under them so they read on the black at the game camera
    front = web_strokes(cv, 0.0, 1.76, 0.150, 0.23, back=False, seed=711)
    back = web_strokes(cv, 0.0, 1.73, 0.22, 0.27, back=True, spokes=12, rings=8, seed=712)
    halo = lines_layer(w, h, front + back, 3.0, True, 1.2)
    img = mix(img, halo, col("web_dim"), 0.18)
    img = mix(img, lines_layer(w, h, front + back, 1.5, True, 0.35), col("web"), 0.95)
    # the gold buttons: three down each side of the plastron, one each side at the waist seam, two at the back waist
    r = max(3.0, 0.011 * w / 1.4 * 1.0)
    for sx in (1, -1):
        for z in (1.95, 1.80, 1.64):
            gold_button(img, *_px(cv, *torso_uv(sx * 0.140, z)), r)
        gold_button(img, *_px(cv, *torso_uv(sx * 0.100, 1.44)), r)
        gold_button(img, *_px(cv, *torso_uv(sx * 0.060, 1.44, back=True)), r)
    cv.put(img)


def coat_skirt(cv):
    """The skirt halves: black wool, the front opening and the back vent bound darker, a clean hem (the pick's frock
    coat is pressed, not torn)."""
    w, h = cv.pw, cv.ph
    img = _wool(w, h, 721, False, folds=20, fold_len=0.35)
    yy = np.linspace(1, 0, h)[:, None] * np.ones((1, w))
    xx = np.ones((h, 1)) * np.linspace(0, 1, w)[None, :]
    img = mix(img, np.clip((0.15 - yy) / 0.15, 0, 1) * 0.5, col("coat_dark"), 0.8)
    img = mix(img, np.clip((0.014 - yy) / 0.014, 0, 1), col("ink"), 1.0)                  # the hem's edge
    edge = np.clip((0.05 - np.minimum(xx, 1 - xx)) / 0.05, 0, 1)
    img = mix(img, edge, col("coat_edge"), 0.85)
    img = mix(img, (np.minimum(xx, 1 - xx) < 0.012).astype(float), col("ink"), 1.0)
    img = mix(img, ((yy > 0.965) & (yy < 0.985)).astype(float), col("ink"), 0.8)          # the waist seam's line
    cv.put(img)


def collar(cv):
    """The red standing collar (v7b's short collar, real_den_fa_v7.build_collar: v by ring, 0 the foot inside the
    coat, 0.30 the coat's neckline, 0.70 the top edge, 0.80 / 1.0 the lip inside): the outer wall red with a darker
    fold under the top edge, an ink line at the edge, the lip in shadow, one gold button each side of the front."""
    w, h = cv.pw, cv.ph
    img = tint(col("red"), fbm(w, h, 6, 3, (True, False), 731), 0.12)
    img = mix(img, np.clip((fbm(w, h, 10, 3, (True, False), 732) - 0.6) * 3, 0, 1), col("red_light"), 0.35)
    yy = np.linspace(1, 0, h)[:, None] * np.ones((1, w))
    img = mix(img, (yy < 0.20).astype(float), col("red_dark"), 0.8)
    img = mix(img, np.clip((yy - 0.58) / 0.10, 0, 1) * (yy < 0.70), col("red_dark"), 0.45)
    img = mix(img, ((yy > 0.67) & (yy < 0.73)).astype(float), col("ink"), 0.8)
    img = mix(img, (yy >= 0.73).astype(float), col("red_dark"), 0.8)
    for u in (0.5 - 0.075, 0.5 + 0.075):
        gold_button(img, u * w, (1 - 0.50) * h, max(3.0, 0.016 * w))
    cv.put(img)


def sleeve(cv):
    w, h = cv.pw, cv.ph
    img = _wool(w, h, 741, True, folds=6)
    creases = fold_strokes(w, h, 16, w * 0.35, False, 0.5, 742, (0.35, 0.65))
    img = mix(img, lines_layer(w, h, creases, 2.0, True, 0.6), col("ink"), 0.5)
    yy = np.linspace(0, 1, h)[:, None] * np.ones((1, w))
    img = mix(img, np.clip(0.10 - yy, 0, 1) * 8, col("coat_dark"), 0.4)
    cv.put(img)


def cuff(cv):
    """The red cuffs: two gold buttons on each side (u 0.25 and 0.75: the outer side of either arm), dark edges."""
    w, h = cv.pw, cv.ph
    img = tint(col("red"), fbm(w, h, 8, 3, (True, True), 751), 0.12)
    yy = np.linspace(1, 0, h)[:, None] * np.ones((1, w))
    img = mix(img, ((yy < 0.10) | (yy > 0.90)).astype(float), col("red_dark"), 0.85)
    for u in (0.25, 0.75):
        for v in (0.38, 0.62):
            gold_button(img, u * w, (1 - v) * h, max(2.5, 0.022 * w))
    cv.put(img)


def gloves(cv):
    w, h = cv.pw, cv.ph
    img = tint(col("glove"), fbm(w, h, 6, 3, (False, False), 761), 0.05)
    img = mix(img, np.clip((fbm(w, h, 9, 3, (False, False), 762) - 0.55) * 3, 0, 1), col("glove_dark"), 0.45)
    kn = lines_layer(w, h, [([(w * (0.15 + 0.2 * i), h * 0.42), (w * (0.18 + 0.2 * i), h * 0.46)], 1.0) for i in range(4)], 2, False, 0.5)
    img = mix(img, kn, col("glove_dark"), 0.8)
    seams = lines_layer(w, h, [([(w * (0.25 + 0.25 * i), h * 0.05), (w * (0.25 + 0.25 * i), h * 0.38)], 1.0) for i in range(3)], 1.4, False, 0.3)
    img = mix(img, seams, col("glove_dark"), 0.7)
    cv.put(img)


def trousers(cv, seed=771):
    """v7b: the whole leg (real_den_fa_v7.build_leg: v 0 inside the skirt, 1 the hem over the shoe; u 0 his front):
    the pressed crease down the front, a few breaks over the shoe, the hem's edge."""
    w, h = cv.pw, cv.ph
    img = tint(col("trousers"), fbm(w, h, 6, 4, (True, False), seed), 0.14)
    img = mix(img, lines_layer(w, h, fold_strokes(w, h, 14, w * 0.3, False, 0.45, seed + 1, (0.4, 0.95)), 2, True, 0.6), col("ink"), 0.5)
    crease = [([(0.0, 0), (0.0, h)], 1.0), ([(w * 1.0, 0), (w * 1.0, h)], 1.0)]
    img = mix(img, lines_layer(w, h, crease, 1.6, True, 0.5), col("coat_light"), 0.45)
    yy = np.linspace(1, 0, h)[:, None] * np.ones((1, w))
    brk = fold_strokes(w, h, 6, w * 0.25, False, 0.3, seed + 2, (0.0, 0.06))
    img = mix(img, lines_layer(w, h, brk, 1.6, True, 0.4), col("ink"), 0.5)
    img = mix(img, (yy > 0.975).astype(float), col("ink"), 0.85)
    cv.put(img)


def shoes(cv):
    """v7's shoes (real_den_fa_v7.build_shoe): v >= 0.40 the trouser leg over the shoe, below it polished black
    leather with a highlight band, laces at the front (u 0.5), the sole."""
    w, h = cv.pw, cv.ph
    yy = np.linspace(1, 0, h)[:, None] * np.ones((1, w))
    uu = np.ones((h, 1)) * np.linspace(0, 1, w, endpoint=False)[None, :]
    cloth = tint(col("trousers"), fbm(w, h, 6, 4, (True, False), 781), 0.14)
    cloth = mix(cloth, lines_layer(w, h, fold_strokes(w, h, 10, w * 0.3, False, 0.45, 782, (0.0, 0.5)), 2, True, 0.6), col("ink"), 0.5)
    shoe = tint(col("shoe"), fbm(w, h, 10, 3, (True, False), 783), 0.15)
    shoe = mix(shoe, np.clip(1.0 - np.abs(yy - 0.24) / 0.04, 0, 1) * 0.7, col("shoe_light"), 0.6)       # the shine
    shoe = mix(shoe, (yy < 0.05).astype(float), col("sole"), 1.0)
    shoe = mix(shoe, ((yy < 0.11) & (np.abs(uu - 0.5) > 0.36)).astype(float), col("sole"), 1.0)   # v7b: the heel
    shoe = mix(shoe, ((yy > 0.05) & (yy < 0.065)).astype(float), col("ink"), 0.9)
    lace = np.zeros((h, w))
    for k in range(4):
        v = 0.22 + 0.04 * k
        lace += lines_layer(w, h, [([(w * 0.46, (1 - v) * h), (w * 0.54, (1 - v - 0.02) * h)], 1.0),
                                   ([(w * 0.54, (1 - v) * h), (w * 0.46, (1 - v - 0.02) * h)], 1.0)], 1.5, True, 0.2)
    shoe = mix(shoe, np.clip(lace, 0, 1), col("ink"), 0.9)
    img = np.where((yy >= 0.40)[..., None], cloth, shoe)
    img = mix(img, ((yy >= 0.40) & (yy < 0.425)).astype(float), col("ink"), 0.9)          # the trouser hem's edge
    cv.put(img)


def fur(cv):
    """Light-brown fur: short strokes, darker roots, light tips (the skull, the neck and the tuft)."""
    w, h = cv.pw, cv.ph
    img = tint(col("fur"), fbm(w, h, 6, 4, (True, False), 791), 0.12)
    img = mix(img, np.clip((fbm(w, h, 10, 3, (True, False), 792) - 0.55) * 3, 0, 1), col("fur_dark"), 0.5)
    hairs = fold_strokes(w, h, 160, h * 0.07, True, 0.35, 793, (0.0, 1.0))
    img = mix(img, lines_layer(w, h, hairs, 1.2, True, 0.2), col("fur_dark"), 0.55)
    tips = fold_strokes(w, h, 120, h * 0.05, True, 0.35, 794, (0.0, 1.0))
    img = mix(img, lines_layer(w, h, tips, 1.0, True, 0.2), col("fur_light"), 0.5)
    cv.put(img)


def ears(cv):
    """The bat ears: light-brown fur outside, the inner bowl (the ring's front, u 0.75) pale pink, deeper toward the
    middle, an ink rim round it, a few veins."""
    w, h = cv.pw, cv.ph
    img = tint(col("fur"), fbm(w, h, 6, 3, (True, False), 801), 0.10)
    hairs = fold_strokes(w, h, 60, h * 0.08, True, 0.3, 802, (0.0, 1.0))
    img = mix(img, lines_layer(w, h, hairs, 1.0, True, 0.2), col("fur_dark"), 0.45)
    uu = np.ones((h, 1)) * np.linspace(0, 1, w, endpoint=False)[None, :]
    yy = np.linspace(1, 0, h)[:, None] * np.ones((1, w))
    inner = np.clip((0.20 - np.abs(uu - 0.75)) / 0.05, 0, 1) * np.clip((yy - 0.10) / 0.10, 0, 1) * np.clip((0.97 - yy) / 0.05, 0, 1)
    img = mix(img, inner, col("ear_in"), 0.95)
    deep = np.clip((0.10 - np.abs(uu - 0.75)) / 0.06, 0, 1) * inner
    img = mix(img, deep, col("ear_in_dark"), 0.6)
    rim = np.clip(1.0 - np.abs(np.abs(uu - 0.75) - 0.20) / 0.012, 0, 1) * (yy > 0.10)
    img = mix(img, rim, col("ink"), 0.5)
    veins = fold_strokes(w, h, 6, h * 0.5, True, 0.15, 803, (0.1, 0.6))
    img = mix(img, lines_layer(w, h, veins, 1.2, True, 0.5) * inner, col("ear_in_dark"), 0.6)
    cv.put(img)


def wing_bones(cv):
    """The wings' bones (tubes: u round, v along): polished gold scales in offset rows, each scale's lower edge an
    ink arc with a bright crown above it; the rows squashed in v (the bones are long against 192 px)."""
    w, h = cv.pw, cv.ph
    img = tint(col("scale"), fbm(w, h, 6, 3, (True, False), 811), 0.12)
    cols_n, rows_n = 10, 26
    sw, sh = w / cols_n, h / rows_n
    arcs, crowns = [], []
    for j in range(rows_n + 1):
        off = 0.5 * sw if j % 2 else 0.0
        y = j * sh
        for i in range(cols_n + 1):
            x = i * sw + off
            arcs.append(([(x - 0.5 * sw + sw * s, y + 0.9 * sh * math.sin(math.pi * s)) for s in np.linspace(0, 1, 7)], 1.0))
            crowns.append(([(x - 0.25 * sw + 0.5 * sw * s, y + 0.25 * sh + 0.35 * sh * math.sin(math.pi * s)) for s in np.linspace(0, 1, 5)], 1.0))
    img = mix(img, lines_layer(w, h, crowns, 2.2, True, 0.6), col("scale_light"), 0.7)
    img = mix(img, lines_layer(w, h, arcs, 1.4, True, 0.2), col("scale_dark"), 0.95)
    yy = np.linspace(1, 0, h)[:, None] * np.ones((1, w))
    img = mix(img, ((yy < 0.02) | (yy > 0.98)).astype(float), col("ink"), 0.8)
    cv.put(img)


def wing_membrane(cv):
    """The membrane (a panel between two fingers: u 0 / 1 the fingers, v 1 at the wrist, 0 the trailing edge): amber
    gold, lighter in the middle (where the pick lets the light through), darker along the fingers, thin veins down the
    panel, the ragged trailing edge dark and torn."""
    w, h = cv.pw, cv.ph
    xx = np.ones((h, 1)) * np.linspace(0, 1, w)[None, :]
    yy = np.linspace(1, 0, h)[:, None] * np.ones((1, w))
    img = tint(col("membrane"), fbm(w, h, 5, 4, (False, False), 821), 0.10)
    mid = np.clip(1.0 - np.abs(xx - 0.5) / 0.38, 0, 1) ** 1.3
    img = mix(img, mid, col("membrane_light"), 0.55)
    img = mix(img, np.clip((0.12 - np.minimum(xx, 1 - xx)) / 0.12, 0, 1), col("membrane_dark"), 0.7)
    rng = np.random.default_rng(822)
    veins = []
    for k in range(5):
        x0 = w * (0.15 + 0.7 * k / 4 + rng.normal() * 0.03)
        veins.append(([(x0 + 6 * math.sin(3 * t + k) + 0.05 * w * t * (k - 2), h * t) for t in np.linspace(0, 1, 9)], 0.8))
    img = mix(img, lines_layer(w, h, veins, 1.2, False, 0.4), col("membrane_dark"), 0.55)
    # v7b: the pleats (real_den_fa_v7.build_membrane: the odd columns of 6 stand out, the even ones fold in): light
    # ridges at u 1/6, 1/2, 5/6, dark valleys at 1/3, 2/3 with an ink crease, fading out toward the wrist (v 1)
    fade = np.clip((1.0 - yy) / 0.35, 0, 1)
    ridge = np.clip(-np.cos(6 * math.pi * xx), 0, 1) ** 2 * fade
    valley = np.clip(np.cos(6 * math.pi * xx), 0, 1) ** 3 * fade * (np.minimum(xx, 1 - xx) > 0.2)
    img = mix(img, ridge, col("membrane_light"), 0.45)
    img = mix(img, valley, col("membrane_dark"), 0.55)
    crease = [([(w * u, h * 0.40), (w * u, h)], 1.0) for u in (1.0 / 3.0, 2.0 / 3.0)]
    img = mix(img, lines_layer(w, h, crease, 1.3, False, 0.5), col("ink"), 0.35)
    img = mix(img, (np.minimum(xx, 1 - xx) < 0.02).astype(float), col("ink"), 0.6)          # the finger's edge
    ragged = np.clip((0.07 - yy) / 0.07, 0, 1) * (0.6 + 0.4 * fbm(w, h, 20, 2, (False, False), 823))
    img = mix(img, ragged, col("membrane_dark"), 0.8)
    tears = [([(x, h), (x + rng.normal() * 3, h - h * (0.03 + 0.06 * rng.random()))], 1.0) for x in rng.random(7) * w]
    img = mix(img, lines_layer(w, h, tears, 1.6, False, 0.3), col("ink"), 0.8)
    cv.put(img)


def wing_claws(cv):
    w, h = cv.pw, cv.ph
    yy = np.linspace(1, 0, h)[:, None] * np.ones((1, w))
    img = tint(col("claw"), fbm(w, h, 6, 3, (True, False), 831), 0.10)
    img = mix(img, np.clip(yy, 0, 1) ** 1.5, col("claw_dark"), 0.75)                    # darker toward the tip
    img = mix(img, lines_layer(w, h, [([(w * 0.5, 0), (w * 0.5, h)], 1.0)], 2.0, True, 0.6), col("scale_light"), 0.6)
    cv.put(img)


PAINTERS = [
    ("shirt", True, False, coat_body),
    ("apron", False, False, coat_skirt),
    ("bib", True, False, collar),
    ("sleeve", True, False, sleeve),
    ("roll", True, True, cuff),
    ("hand", False, False, gloves),
    ("trousers", True, False, trousers),
    ("boots", True, False, shoes),
    ("forearm", True, False, fur),
    ("seat", True, False, ears),
    ("cloth", True, False, wing_bones),
    ("straps", False, False, wing_membrane),
    ("belt", True, False, wing_claws),
]


def misc(img):
    u0, v0, u1, v1 = L.REG["misc"]
    N = img.shape[0]
    cw = (u1 - u0) * N / 4
    for i, key in enumerate(L.MISC_CELLS):
        cx = u0 * N + cw * (i % 4)
        cy = (1 - v0) * N - cw * (i // 4 + 1)
        img[int(cy):int(cy + cw), int(cx):int(cx + cw)] = col({"skin": "fur", "sole": "sole"}.get(key, "coat_dark"))


def paint(out=OUT):
    os.makedirs(os.path.dirname(out), exist_ok=True)
    RP.body_texture(out, painters=PAINTERS, palette=PALETTE, ground="coat_dark", misc_fn=misc)
    return out


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    out = args[0] if args else OUT
    if os.path.exists(out) and "--overwrite" not in sys.argv:
        sys.exit("%s exists (--overwrite to repaint)" % out)
    paint(out)
