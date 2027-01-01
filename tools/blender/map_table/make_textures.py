# make_textures.py - the map table's texture sheet (B4 v2, 2026-12-30). Its stones, oak and iron are the quest desk's own tiles
# (run tools/blender/quest_desk/make_textures.py first); its frame is the same oak stained walnut. The parchment is make_sheet.py's.
#   python tools/blender/map_table/make_textures.py <folder holding desk_atlas.png / .json and desk_glyphs.json> <out folder>
# writes map_atlas.png / .json and map_glyphs.json (which pixels shine) for build_table.py.
import json, math, os, sys
import numpy as np
from PIL import Image
SRC, OUT = sys.argv[1].rstrip("/") + "/", sys.argv[2].rstrip("/") + "/"; rng = np.random.default_rng(4); UP = 4
C = lambda *c: np.array(c, float)
dj = json.load(open(SRC + "desk_atlas.json")); da = np.asarray(Image.open(SRC + "desk_atlas.png").convert("RGB"))[::UP, ::UP].astype(float); tile = lambda n: da[dj["rects"][n][1]:dj["rects"][n][1] + dj["rects"][n][3], dj["rects"][n][0]:dj["rects"][n][0] + dj["rects"][n][2]].copy()


class Sheet:
    def __init__(s, n): s.a = np.zeros((n, n, 3)) + C(20, 20, 38); s.n = n; s.r = {}
    def shelf(s, items, y, pad=1):
        x, row = 0, 0
        for name, img in items:
            h, w = img.shape[0] + 2 * pad, img.shape[1] + 2 * pad
            if x + w > s.n: x, y, row = 0, y + row, 0
            assert y + h <= s.n and w <= s.n, "no room for " + name
            s.a[y:y + h, x:x + w] = np.pad(img, ((pad, pad), (pad, pad), (0, 0)), "edge"); s.r[name] = [x + pad, y + pad, w - 2 * pad, h - 2 * pad]; x += w; row = max(row, h)
        return y + row


def speck(h, w, base, shades, n, run=3):
    """a painted ground: short strokes of two or three neighbouring shades"""
    a = np.zeros((h, w, 3)) + base
    for _ in range(n): c = shades[rng.integers(0, len(shades))]; y, x, r = rng.integers(0, h), rng.integers(0, w), rng.integers(1, run + 1); a[y, x:x + r] = c
    return a


# ---- the frame: the desk's own planks in dark, smoke-stained walnut (2026-12-31: the orange oak was too loud from the hall)
WALNUT = C(92, 66, 55)
def walnut(a, base=WALNUT, deep=1.0): lum = a.mean(2, keepdims=True); return np.clip(base * (1 + deep * (lum / lum.mean() - 1)), 0, 255)
rims = [("rim_" + k, walnut(tile("plank_" + k))) for k in "0234"] + [("rim_edge", walnut(tile("edge"), WALNUT * .74))]
small = [("rim_hi", np.zeros((4, 4, 3)) + C(128, 95, 76)), ("line", np.zeros((4, 4, 3)) + C(206, 156, 78))]

# ---- the moss and the iron corner
moss = speck(12, 12, C(98, 122, 54), [C(76, 98, 46), C(130, 152, 70), C(112, 138, 60)], 60)
cap = np.zeros((26, 26, 3)) + C(86, 82, 98); cap[:2] = cap[:, :2] = C(140, 136, 152); cap[-2:] = cap[:, -2:] = C(52, 48, 64)
for q in ((5, 5), (5, 19), (19, 5), (19, 19)): cap[q[0]:q[0] + 3, q[1]:q[1] + 3] = C(150, 146, 160); cap[q[0] + 2, q[1]:q[1] + 3] = C(44, 40, 56)
for _ in range(30): y, x = rng.integers(3, 23), rng.integers(3, 23); cap[y, x:x + 2] *= 1.12

# ---- a corner stone with the hourglass: the desk's plain stone with the sign cut into it
hour = tile("s_plain"); h, w = hour.shape[:2]; teal, rim = C(88, 246, 208), C(40, 150, 140); cx, cy, a, b = w / 2 - .5, 60, 11, 19; Yh, Xh = np.mgrid[0:h, 0:w]; t = np.abs(Yh - cy) / b
line = ((np.abs(np.abs(Xh - cx) - a * t) < 1.35) & (t <= 1)) | ((np.abs(np.abs(Yh - cy) - b) < 1.6) & (np.abs(Xh - cx) <= a + 2)) | ((np.abs(Yh - cy) > b * .55) & (t < 1) & (Yh > cy) & (np.abs(Xh - cx) < a * t - 3) & (Yh % 3 == 0))
grow = line.copy()
for dy in (-1, 0, 1):
    for dx in (-1, 0, 1): grow |= np.roll(np.roll(line, dy, 0), dx, 1)
hour[grow] = rim; hour[line] = teal
glow = {"s_dot": json.load(open(SRC + "desk_glyphs.json"))["s_dot"], "s_hour": [w, h, line.astype(int).tolist()]}

S = Sheet(512); names = lambda *q: [(n, tile(n)) for n in q]; y = 0
for r in rims: y = S.shelf([r], y)
y = S.shelf(names("hband"), y); y = S.shelf(names("wall", "s_dot", "s_plain") + [("s_hour", hour)], y)
y = S.shelf([("moss", moss), ("cap", cap)] + small + names("wax", "flame", "dark", "iron", "iron_hi", "mortar", "teal"), y)
Image.fromarray(np.clip(S.a, 0, 255).round().astype(np.uint8)).resize((512 * UP, 512 * UP), 0).save(OUT + "map_atlas.png"); json.dump({"size": 512, "rects": S.r}, open(OUT + "map_atlas.json", "w"), indent=0); json.dump(glow, open(OUT + "map_glyphs.json", "w"))
print("sheet written", len(S.r), "tiles, filled to", y)
