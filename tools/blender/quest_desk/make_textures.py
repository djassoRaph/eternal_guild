# make_textures.py - the quest desk's texture sheet (B3 v2, 2026-12-26), cut out of the approved pixel drawings of it: the
# front, the right end and the plan (jobs B3_turn_desk_front / _side / _top; the design is picked/B3_desk_corner_stones.png).
# Where something lies on the planks in the plan, the plank is patched from a clean stretch, because in 3D that thing
# stands there itself. The drawings are outside git:
#   python tools/blender/quest_desk/make_textures.py <art folder> <out folder>
# writes desk_atlas.png / .json and desk_glyphs.json (which pixels shine) for build_desk.py.
import glob, json, sys
import numpy as np
from PIL import Image
ART, OUT = sys.argv[1].rstrip("/") + "/generated/concept/", sys.argv[2].rstrip("/") + "/"
rng = np.random.default_rng(11); UP = 4
C = lambda *c: np.array(c, float)


def native(k, nx, ny):
    """a drawing brought back to its own pixels"""
    im = np.asarray(Image.open(glob.glob(ART + k + "/*__v1__*.png")[0]).convert("RGB")).astype(np.float32); H, X = im.shape[:2]
    cut = lambda i, n, L: slice(int(round((i + .3) * L / n)), max(int(round((i + .7) * L / n)), int(round((i + .3) * L / n)) + 1))
    return np.array([[im[cut(j, ny, H), cut(i, nx, X)].reshape(-1, 3).mean(0) for i in range(nx)] for j in range(ny)])


FR, SI, TP = native("B3_turn_desk_front", 431, 289), native("B3_turn_desk_side", 422, 282), native("B3_turn_desk_top", 431, 289)
cut = lambda a, x0, y0, x1, y1: a[y0:y1, x0:x1].copy()
def trim(img, col):
    """the drawing's grey backdrop, wherever it reaches in from the edge, becomes a dark stone colour"""
    h, w = img.shape[:2]; bg = np.abs(img - C(136, 134, 136)).max(2) < 15; todo = [(y, x) for y in range(h) for x in range(w) if (y in (0, h - 1) or x in (0, w - 1)) and bg[y, x]]; seen = set(todo)
    while todo:
        y, x = todo.pop(); img[y, x] = col
        for j, i in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
            if 0 <= j < h and 0 <= i < w and bg[j, i] and (j, i) not in seen: seen.add((j, i)); todo.append((j, i))
    return img


OAK, INK = C(199, 124, 60), C(20, 20, 38)


class Sheet:
    def __init__(s, n): s.a = np.zeros((n, n, 3)) + INK; s.n = n; s.r = {}; s.used = np.zeros((n, n), bool)
    def put(s, name, img, x, y, pad=1):
        h, w = img.shape[:2]; assert x - pad >= 0 and y - pad >= 0 and x + w + pad <= s.n and y + h + pad <= s.n, name
        assert not s.used[y - pad:y + h + pad, x - pad:x + w + pad].any(), "overlap: " + name
        s.a[y - pad:y + h + pad, x - pad:x + w + pad] = np.pad(img, ((pad, pad), (pad, pad), (0, 0)), "edge"); s.used[y - pad:y + h + pad, x - pad:x + w + pad] = True; s.r[name] = [x, y, w, h]
    def shelf(s, items, x0, y0, x1, y1, pad=1):
        x, y, row = x0, y0, 0
        for name, img in items:
            h, w = img.shape[0] + 2 * pad, img.shape[1] + 2 * pad
            if x + w > x1: x, y, row = x0, y + row, 0
            assert y + h <= y1 and x + w <= x1, "no room for " + name
            s.put(name, img, x + pad, y + pad, pad); x += w; row = max(row, h)


# ------------------------------------------------------------------ the top: five planks, the things on them taken away
P = [(58, 92), (92, 127), (127, 161), (161, 196), (196, 231)]; X0, X1 = 30, 402
top = TP.copy(); R = lambda k: cut(TP, 336, P[k][0], X1, P[k][1])
def fit(img, h): return img[np.clip((np.arange(h) * img.shape[0] / h).astype(int), 0, img.shape[0] - 1)]
def lay(k, x, img): y0, y1 = P[k]; img = fit(img, y1 - y0); top[y0:y1, x:x + img.shape[1]] = img
mir, fl = (lambda a: a[:, ::-1]), (lambda a: a[::-1])
lay(0, X0, mir(R(0))); lay(1, X0, mir(R(4))); lay(3, X0, mir(fl(R(0)))); lay(4, X0, mir(R(4)))              # left ends, under the chest and the bowl
top[127:135, 42:97] = top[135:143, 42:97]; top[127:129, X0:97] = TP[163:165, 60:127] * .0 + C(236, 164, 82)
lay(1, 336, fl(R(4))); lay(2, 336, fl(R(0))); top[161:173, 336:368] = top[177:189, 336:368]                  # right ends, under the candles and the letters
def clone(k, x0, x1, dx, y0=0, y1=999): a, b = P[k]; a, b = max(a, y0), min(b, y1); top[a:b, x0:x1] = top[a:b, x0 + dx:x1 + dx].copy()
clone(1, 243, 277, 40); clone(2, 243, 277, 34); clone(3, 303, 319, -20); clone(4, 303, 319, -20)              # the ink pot, its shadow, the bell
for k in (1, 2, 3):                                                                                          # under the book: seen from the side a little plank shows
    a, b = P[k]; q = top[a:b, 222:243]; top[a:b, 129:222] = np.concatenate([q, mir(q)] * 3, 1)[:, :93]
planks = [trim(cut(top, X0 + 1, a, X1 - 1, b), C(74, 42, 40)) for a, b in P]
strap = cut(TP, 97, 130, 111, 233); strap = np.concatenate([fl(strap)[:73], strap])

# ------------------------------------------------------------------ stones, wall, shield
s_dot, s_cand = cut(FR, 46, 112, 94, 241), cut(FR, 337, 112, 385, 241)
side_f, side_b = cut(SI, 113, 97, 163, 264), cut(SI, 258, 97, 309, 264)
patch = side_f[54:84, 11:39]; pale = np.median(side_f[90:120, 14:36].reshape(-1, 3), 0); patch[:] = pale     # that end stone stays plain, as in the design
s_plain = s_dot.copy(); s_plain[40:76, 7:42] = np.median(s_dot[78:92, 12:36].reshape(-1, 3), 0)          # a back stone: the same one without its sign
for y, x, k in ((44, 30, 5), (45, 29, 4), (46, 28, 3), (66, 14, 4), (67, 15, 4), (68, 16, 3)): s_plain[y, x:x + k - 2] = C(110, 140, 132); s_plain[y, x + k - 2] = C(244, 222, 186)
for s in (s_dot, s_cand, s_plain, side_f, side_b): trim(s, C(58, 84, 84)); s[np.abs(s - C(136, 134, 136)).max(2) < 15] = C(92, 122, 116)
for y, x in ((8, 9), (9, 9), (10, 8), (11, 8), (12, 7), (20, 19), (21, 19), (22, 18)): patch[y, x] = C(110, 140, 132); patch[y, x + 1] = C(244, 222, 186)
wall = cut(FR, 94, 112, 337, 234); shield = cut(FR, 177, 133, 255, 211)
corner = np.hypot(*np.meshgrid(np.arange(78) - 38.5, np.arange(78) - 38.5)) > 38.2; shield[corner] = C(48, 45, 60)
hb = cut(FR, 94, 125, 337, 136); hb[:, 83:161] = np.concatenate([hb[:, 161:200], hb[:, 161:200]], 1)
niche = cut(FR, 350, 150, 371, 186)
nmask = np.array([[abs(x - 10) <= (9 if y > 8 else [3, 5, 6, 7, 8, 8, 9, 9, 9][y]) for x in range(21)] for y in range(36)]); niche[~nmask] = C(70, 42, 42)
py, px = np.mgrid[0:36, 0:21]; near = np.hypot((px - 10) * 1.2, py - 16)            # its candle and flame stand in it in 3D: only their light stays painted
for q, c in ((99, C(70, 42, 42)), (14, C(88, 52, 45)), (10, C(112, 66, 48)), (6.5, C(146, 88, 54))): niche[near < q] = c
niche[32:] = C(58, 48, 58)

# ------------------------------------------------------------------ what lies on it
book = cut(TP, 133, 115, 220, 174); cover = cut(FR, 137, 92, 217, 94); leaves = cut(FR, 139, 87, 176, 91)
gold = cut(TP, 48, 91, 95, 115); half = cut(FR, 109, 66, 133, 94); chest = np.concatenate([mir(half)[:, :-1], half], 1)
qs = cut(SI, 264, 42, 286, 75); chest_end = np.concatenate([mir(qs), qs], 1); lid_out = cut(TP, 40, 55, 103, 72); lid_in = cut(TP, 45, 73, 97, 86); lid_end = cut(SI, 288, 8, 307, 39)
bowl = cut(FR, 54, 80, 100, 94); bowl[bowl.min(2) > 118] = C(126, 62, 50); bowl[6:, :6] = bowl[4:5, 8:9]; bowl[6:, -6:] = bowl[4:5, -9:-8]
roll = cut(FR, 73, 47, 81, 80); end = cut(SI, 173, 132, 187, 146); py, px = np.mgrid[0:14, 0:14]; end[np.hypot(px - 6.5, py - 6.5) > 7.2] = C(196, 160, 122)
roll_r = roll.copy(); roll_r[14:18] = C(182, 34, 52); roll_r[17] = C(110, 22, 42)
ink = cut(FR, 243, 82, 258, 94); ink[ink.min(2) > 110] = C(30, 30, 44); bell = cut(FR, 305, 81, 321, 94); bell[(abs(bell - C(136, 134, 136)).max(2) < 16)] = C(170, 110, 40); grip = cut(FR, 311, 69, 316, 81); grip[abs(grip - C(136, 134, 136)).max(2) < 16] = C(96, 54, 42)
quill = cut(FR, 248, 52, 270, 82); wax = cut(FR, 332, 53, 338, 66); flame = cut(FR, 333, 43, 338, 51); flame[abs(flame - C(136, 134, 136)).max(2) < 30] = C(255, 140, 44)
letter = np.zeros((17, 26, 3)) + C(248, 214, 166); letter[0] = letter[:, 0] = C(255, 232, 194); letter[-1] = letter[:, -1] = C(196, 152, 112)
for i in range(13): letter[min(9, i * 10 // 13) + 1, [i, 25 - i]] = C(206, 164, 122)
letter[8:12, 11:15] = C(186, 28, 46); letter[8, 12] = C(232, 84, 84); letter[11, 11:15] = C(122, 20, 38); qm = np.abs(quill - C(136, 134, 136)).max(2) > 22; qrows = [[int(np.where(m)[0].min()), int(np.where(m)[0].max()) + 1] if m.any() else [0, 0] for m in qm]
board = cut(SI, 166, 150, 257, 156); post = cut(SI, 208, 108, 213, 148)
fur = np.zeros((16, 44, 3)) + C(226, 220, 210)
for _ in range(150): x, y = rng.integers(0, 42), rng.integers(1, 14); fur[y:y + 2, x] = [C(246, 243, 236), C(196, 190, 186), C(208, 202, 196)][rng.integers(0, 3)]
fur[-2:] = C(160, 152, 158); fur[0] = C(248, 246, 240)
flat = lambda *c: np.zeros((4, 4, 3)) + C(*c)

S = Sheet(512); y = 0
for k, p in enumerate(planks): S.put("plank_%d" % k, p, 1, y + 1); y += p.shape[0] + 2                       # 0..183
S.put("strap", strap[:180], 376, 1); S.shelf([("shield", shield), ("quill", quill), ("book", book), ("letter", letter), ("chest", chest)], 391, 0, 512, 184)
S.shelf([("wall", wall), ("s_dot", s_dot), ("s_cand", s_cand), ("s_plain", s_plain), ("side_f", side_f), ("side_b", side_b)], 0, 184, 512, 356)
S.shelf([("edge", cut(FR, 38, 95, 392, 105)), ("hband", hb), ("band", cut(FR, 47, 106, 384, 112))], 0, 356, 360, 400)
S.shelf([("chest_end", chest_end), ("gold", gold), ("lid_out", lid_out), ("lid_in", lid_in), ("lid_end", lid_end), ("bowl", bowl), ("roll", roll), ("roll_r", roll_r), ("end", end), ("ink", ink), ("bell", bell), ("grip", grip), ("wax", wax), ("flame", flame), ("niche", niche),
         ("cover", cover), ("leaves", leaves), ("board", board), ("post", post), ("fur", fur), ("drop", cut(FR, 101, 94, 115, 111)), ("seat", cut(FR, 121, 96, 180, 104)), ("leg", cut(FR, 119, 138, 126, 205)),
         ("dark", flat(24, 22, 38)), ("inside", flat(74, 44, 48)), ("mortar", flat(20, 20, 38)), ("iron", flat(78, 73, 86)), ("iron_hi", flat(118, 114, 128)), ("hi", flat(240, 168, 86)), ("cut", flat(114, 67, 60)), ("teal", flat(80, 244, 200)), ("red", flat(150, 34, 52)), ("clay", flat(92, 48, 46))], 0, 400, 512, 512)
# the hall's light is dim and falls from above: what stands upright is painted lighter and warmer, so that it reads as drawn
for names, k in ((("s_dot", "s_cand", "s_plain", "side_f", "side_b", "shield"), C(1.20, 1.15, 1.05)), (("wall", "edge", "hband", "band", "drop", "board", "post", "end", "chest", "chest_end", "lid_end", "bowl", "leg"), C(1.42, 1.32, 1.16)), (("roll", "roll_r", "wax", "iron"), C(1.16, 1.12, 1.04))):
    for q in names: x, y, w, h = S.r[q]; S.a[y - 1:y + h + 1, x - 1:x + w + 1] *= k
im = Image.fromarray(np.clip(S.a, 0, 255).round().astype(np.uint8)); im.resize((S.n * UP, S.n * UP), 0).save(OUT + "desk_atlas.png"); json.dump({"size": S.n, "rects": S.r}, open(OUT + "desk_atlas.json", "w"), indent=0)
glow = {}
for name, img in (("s_dot", s_dot), ("s_cand", s_cand), ("s_plain", s_plain), ("side_f", side_f), ("side_b", side_b), ("shield", shield)): g = (img[..., 1] > 196) & (img[..., 0] < 138) & (img[..., 2] > 140); glow[name] = [img.shape[1], img.shape[0], g.astype(int).tolist()]
glow["quill_rows"] = qrows; json.dump(glow, open(OUT + "desk_glyphs.json", "w")); print("sheet written", len(S.r), "tiles; shining pixels", {k: int(np.sum(v[2])) for k, v in glow.items() if k != "quill_rows"})
