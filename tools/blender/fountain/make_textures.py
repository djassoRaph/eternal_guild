# make_textures.py - the town fountain's texture sheet (E21 v2, 2026-12-30): an ordinary village fountain with one pipe and
# a trough for the animals (Raphael's pick C, drawing E21_fountain_mix_one_pipe). The stones are painted by the round
# bar's own painter in the drawing's colours, on a grid of 64 pixels to the metre (the drawing's own pixel size).
#   python tools/blender/fountain/make_textures.py <out folder>        writes e21_fountain_atlas.png / .json
import json, math, os, sys
import numpy as np
from PIL import Image
OUT = sys.argv[1].rstrip("/") + "/"; rng = np.random.default_rng(11); UP = 4; PPM = 64
src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "round_bar", "make_textures.py"), encoding="utf-8").read()
TEAL = TEAL_D = None; INK = np.array([22, 22, 40.]); W = 0
exec("class Sheet:" + src.split("class Sheet:")[1].split("\nS = Sheet(512)")[0])      # Sheet, the colours, walk(), face(), irons()
TAN, GREY, PEACH, OLIVE = C(150, 130, 106), C(125, 122, 110), C(178, 138, 102), C(124, 122, 94)          # a shade under the drawing's: the town's sun lifts them


def block(w, h, base=TAN, moss=False, cracks=1, k=1.0):
    """one stone of the fountain in one of its four colours: the bar's painter, without the magic light"""
    global FACE, HI, RIM, RIM_D, CRACK
    FACE, HI, RIM, RIM_D, CRACK = base * k, np.minimum(base * 1.20, 250) * k, base * .74 * k, base * .60 * k, base * .56 * k
    return face(w, h, moss=False, cracks=cracks, glow=False)[0] if not moss else mossy(face(w, h, moss=False, cracks=cracks, glow=False)[0])


def mossy(s, top=False):
    """moss creeping up from the foot (or, on a lying stone, in from one edge)"""
    h, w = s.shape[:2]; a = walk(w, 2, max(3, h // 3), 4)
    for x in range(1, w - 1):
        n = int(a[x] * (0.35 + 0.65 * abs(math.sin(x * .21 + 1.3))))
        for y in range(h - 1 - n, h - 1): s[y, x] = MOSS[0 if y == h - 1 - n or rng.random() < .2 else (2 if rng.random() < .22 else 1)]
    return s


def overgrown(s, sides=True):
    """much moss, as on the drawing's shady side: a deep hem below, patches in from the ends"""
    s = mossy(s.copy()); h, w = s.shape[:2]; a, b = walk(h, 1, 7, 4), walk(h, 1, 9, 4); a2 = walk(w, h // 6, h // 2, 5)
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            if x < a[y] or x > w - 2 - b[y] or y > h - 1 - a2[x] * (.4 + .6 * abs(math.sin(x * .13))): s[y, x] = MOSS[0 if rng.random() < .30 else 2 if rng.random() < .16 else 1]
    return s


def slope(w, h, base, moss=0):
    """a leaning face of the cap: a light worn lower edge, a dark joint above, a chip or two"""
    s = np.zeros((h, w, 3)) + base; s[0] = base * .60; s[1, rng.random(w) < .5] = base * .86; s[-1] = np.minimum(base * 1.32, 250); lo = np.repeat(rng.random(w // 4 + 1) < .55, 4)[:w]; s[-2, lo] = np.minimum(base * 1.22, 250); s[-1, np.repeat(rng.random(w // 5 + 1) < .2, 5)[:w]] = base * .84
    for _ in range(3): x, y = int(rng.integers(3, w - 8)), int(rng.integers(2, h - 2)); s[y, x:x + int(rng.integers(2, 6))] = base * .86
    for _ in range(moss): x = int(rng.integers(0, w - 12)); n = int(rng.integers(6, 12)); s[-3:-1, x:x + n] = MOSS[1]; s[-3, x + 1:x + n:3] = MOSS[2]
    return s


def lying(w, h, base, moss=False):
    """a coping stone seen from above, worn light where people sit"""
    s = block(w, h, base, False, 1); yy, xx = np.mgrid[0:h, 0:w]; m = (np.hypot((xx - w / 2) / (w * .36), (yy - h * .55) / (h * .30)) < 1) & (rng.random((h, w)) < .9); s[m] = np.minimum(s[m] * 1.06, 250)
    return mossy(s) if moss else s


def band(n, h, every):
    s = np.zeros((h, n, 3)) + IRON; s[0] = IRON_HI; s[-1] = OUTL
    for x in range(every // 2, n, every): s[h // 2, x:x + 2] = IRON_HI * 1.2
    return s


def moulding(n, h, base=TAN, k=1.0):
    s = np.zeros((h, n, 3)) + base * k; s[0] = np.minimum(base * 1.22, 250) * k; s[-1] = base * .52 * k; s[:, 0] = s[:, -1] = base * .72 * k
    for _ in range(n // 16): x = int(rng.integers(2, n - 6)); s[h // 2, x:x + 4] = base * .86 * k
    return s


def ball(n):
    """the stone ball: three rings of light from the upper left, as drawn"""
    yy, xx = np.mgrid[0:n, 0:n]; c = (n - 1) / 2; s = np.zeros((n, n, 3)) + TAN * .80; d = np.hypot(xx - c * .72, yy - c * .66) / c; s[d < 1.02] = TAN * .95; s[d < .62] = TAN * 1.08; s[d < .22] = np.minimum(TAN * 1.28, 250); s[d > 1.32] = TAN * .64
    return s


S = Sheet(256); flat = lambda c: np.zeros((4, 4, 3)) + c
bases = (TAN, GREY, PEACH, OLIVE)
S.shelf([("wall_%d" % i, block(45, 28, b, i in (1, 3), 1 + i % 2)) for i, b in enumerate(bases)], 0, 0, 200, 32)
S.shelf([("top_%d" % i, lying(45, 22, b, i == 3)) for i, b in enumerate(bases)], 0, 32, 200, 58)
S.shelf([("cop_%d" % i, moulding(45, 8, b)) for i, b in enumerate(bases)], 0, 58, 200, 70)
S.shelf([("wallm_%d" % i, overgrown(block(45, 28, b))) for i, b in enumerate(bases)] + [("trough_m", overgrown(block(34, 24, GREY)))], 0, 70, 256, 101)
S.shelf([("topm_%d" % i, overgrown(lying(45, 22, b))) for i, b in enumerate(bases)] + [("shaft_m", overgrown(block(40, 24, GREY)))], 0, 101, 256, 128)
S.shelf([("trough_long", mossy(block(96, 24, TAN, False, 2))), ("trough_end", block(34, 24, GREY, False, 1)), ("inner", block(45, 20, GREY * .72, False, 1)), ("plinth", mossy(block(52, 24, TAN * .92, False, 1)))], 0, 128, 256, 155)
S.shelf([("shaft_%d" % i, block(36, 86, b, False, 3)) for i, b in enumerate((TAN, GREY * 1.04))] + [("ball", ball(26)), ("trough_in", block(90, 18, GREY * .62, False, 0)), ("mould", moulding(56, 6)), ("mould_low", moulding(56, 5, TAN * .82)), ("slope", slope(56, 8, TAN)), ("slope_m", slope(56, 8, GREY, 3)), ("band", band(45, 4, 15))], 0, 155, 256, 256)
S.shelf([("hi", flat(np.minimum(TAN * 1.20, 250))), ("hi_low", flat(TAN * .92)), ("iron", flat(IRON)), ("iron_hi", flat(IRON_HI)), ("dark", flat(C(44, 40, 48))), ("pipe", np.array([IRON_HI * 1.05, IRON_HI, IRON, IRON, IRON_D, IRON_D])[:, None].repeat(6, 1))], 204, 0, 256, 60)
S.save("e21_fountain_atlas"); print("sheet written:", len(S.r), "tiles")
