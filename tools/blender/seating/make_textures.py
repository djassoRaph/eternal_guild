# make_textures.py - the tavern seating's texture sheet (T1 v2, 2026-12-27): table, chair and bar stool "like the counter"
# (Raphael's pick 1, drawing T1_seating_oak). The oak and the irons are painted by the round bar's own painter, in the
# counter's colours, on a grid of 128 pixels to the metre (about one screen pixel each from the hall's camera).
#   python tools/blender/seating/make_textures.py <out folder>        writes t1_seating_atlas.png / .json
import json, math, os, sys
import numpy as np
from PIL import Image
OUT = sys.argv[1].rstrip("/") + "/"; rng = np.random.default_rng(5); UP = 4; PPM = 128
src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "round_bar", "make_textures.py"), encoding="utf-8").read()
TEAL = TEAL_D = None; INK = np.array([22, 22, 40.]); W = 0
exec("class Sheet:" + src.split("class Sheet:")[1].split("\nS = Sheet(512)")[0])      # Sheet, the colours, oak(), irons()
DARK = C(158, 91, 54)                                                         # the posts, rungs and feet: a darker oak


def bar(n, w, base=DARK, lines=None):
    """a squared timber, n long, w wide, grain along it: a light edge on the left, a dark one on the right, so each corner is drawn"""
    s = oak(n, w, lines or max(1, w // 4), base); s[0] = OAK_HI * (base / OAK) * .96; s[-1] = EDGE * .62; s[-2] = np.minimum(s[-2], base * .84)
    s[:, 0] = s[:, 0] * .72; s[:, -1] = s[:, -1] * .72; return s
up = lambda a: a[:, ::-1].transpose(1, 0, 2)                                     # the same timber standing: its light edge to the left


def round_top(r, boards, rings=0, knots=0):
    """a round top seen from above: straight boards with ink between them, worn darker to the rim, a few mug rings"""
    n = int(round(2 * r * PPM)); s = np.zeros((n, n, 3)); cut = [round(n * i / boards) for i in range(boards + 1)]
    for i, (a, b) in enumerate(zip(cut, cut[1:])):
        q = oak(n, b - a, max(2, (b - a) // 5), OAK * [1.0, .93, 1.04, .96, 1.02, .91][i % 6]); q[-1] = OUTL + 16; s[a:b] = q
    yy, xx = np.mgrid[0:n, 0:n]; d = np.hypot(xx - n / 2 + .5, yy - n / 2 + .5) / (n / 2); s[d > .93] *= .84
    for _ in range(rings):
        a, q = rng.uniform(0, 6.28), rng.uniform(.35, .68) * n / 2; cx, cy = n / 2 + q * math.cos(a), n / 2 + q * math.sin(a); e = np.hypot(xx - cx, yy - cy); m = (abs(e - 5.4) < .6) & (rng.random((n, n)) < .82); s[m] *= .82
    for _ in range(knots): cx, cy = rng.integers(n // 4, 3 * n // 4, 2); s[cy, cx - 2:cx + 3] = GRAIN; s[cy - 1:cy + 2, cx - 1:cx + 2] = GRAIN * .8
    return s


def hoop(n, h, every):
    """an iron hoop seen from the side: light above, ink below, a rivet every so many pixels"""
    s = np.zeros((h, n, 3)) + IRON; s[rng.random((h, n)) < .12] = IRON * .88; s[0] = IRON_HI; s[-1] = OUTL; s[-2] = IRON_D
    for x in range(every // 2, n, every): y = h // 2 - 1; s[y, x:x + 2] = IRON_HI * 1.14; s[y + 1, x:x + 2] = IRON_D
    return s


def capped(s, k):
    """a standing post with an iron plate over its upper k pixels"""
    p = irons(k, s.shape[1], 9); p[0] = IRON_HI; p[-1] = OUTL; s = s.copy(); s[:k] = p; return s


def hourglass(w=15, h=20):
    """the carved hourglass, its light edge to the left"""
    s = np.zeros((h, w, 3)) + OAK * 1.04; half = lambda y: max(1.9, abs(y - (h - 1) / 2) / ((h - 1) / 2) * 6.9 if 2 < y < h - 3 else 7.4)
    for y in range(h):
        a, b = (w - 1) / 2 - half(y), (w - 1) / 2 + half(y); l, r = int(round(a)), int(round(b)); s[y, :l + 1] = OAK_HI; s[y, r:] = EDGE * .75; s[y, max(l + 1, r - 1)] = GRAIN
        if y % 5 == 3: s[y, l + 2:max(l + 2, r - 3)] = GRAIN2
    s[0] = OAK_HI; s[2, 1:-1] = GRAIN; s[-3, 1:-1] = OAK_HI; s[-1] = EDGE * .75; return s


S = Sheet(256); flat = lambda c: np.zeros((4, 4, 3)) + c
S.put("table", round_top(.53, 6, rings=4, knots=1), 1, 1)
S.shelf([("stool", round_top(.18, 3)), ("rail_top", bar(56, 17, OAK * .92, 3)), ("rail_low", bar(56, 9, OAK * .86, 2))], 140, 0, 256, 80)
S.shelf([("seat_%d" % i, oak(54, 18, 4, OAK * f)) for i, f in enumerate((.95, 1.0, .90))], 140, 82, 256, 124)
S.shelf([("back_%d" % i, capped(up(bar(69, 7)), 17)) for i in range(2)] + [("leg_%d" % i, up(bar(84, 7))) for i in range(3)] + [("column", up(bar(76, 20, DARK, 5))), ("spindle", up(bar(24, 5)))], 0, 140, 138, 256)
S.shelf([("beam", bar(48, 14, DARK, 3)), ("beam_side", bar(48, 11, DARK * .86, 2)), ("rung", bar(50, 5, DARK, 1)), ("hoop", hoop(64, 9, 16)), ("hoop_s", hoop(48, 6, 12)), ("band", hoop(24, 6, 12)), ("ring", hoop(24, 4, 60))], 140, 126, 256, 200)
end = np.zeros((9, 9, 3)) + OAK * .70; yy, xx = np.mgrid[0:9, 0:9]; end[(np.hypot(xx - 4, yy - 4) % 2.6) < 1] = GRAIN * .9; end[0] = end[:, 0] = OAK_HI * .8; end[-1] = end[:, -1] = OUTL + 20
S.shelf([("end", end), ("hi", flat(OAK_HI)), ("hi_low", flat(OAK_HI * .8)), ("glass", hourglass()), ("glass_side", flat(OAK * .72)), ("iron", flat(IRON)), ("iron_hi", flat(IRON_HI)), ("dark", flat(EDGE * .5)), ("edge", bar(56, 6, OAK * .72, 1))], 140, 202, 256, 256)
S.save("t1_seating_atlas"); print("sheet written:", len(S.r), "tiles")
