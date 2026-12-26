# make_textures.py - the round bar's two texture sheets (Raphael's design 21, 2026-12-26).
# The doors, bottles, jugs, kegs and shelf goods are cut from the approved pixel drawings; the stones, signs, oak and
# irons are painted here on the same pixel grid (64 to the metre) in the drawings' own colours, so they bend cleanly
# round the ring. The sheets are blown up 4x with hard edges: the game can filter them without blur or shimmer.
# The drawings are outside git:
#   python tools/blender/round_bar/make_textures.py <art folder> <out folder>
# writes bar_atlas.png / .json (counter), table_atlas.png / .json (inner table) and glyphs.json for build_bar.py.
import glob, json, math, sys
import numpy as np
from PIL import Image
ART, OUT = sys.argv[1].rstrip("/") + "/generated/concept/", sys.argv[2].rstrip("/") + "/"
rng = np.random.default_rng(7)
UP = 4
W = (360 - 2 * 16.3) / 23                      # one stone's angle (degrees): build_bar.py's too


def native(k, nx, ny, take="v1"):
    im = np.asarray(Image.open(glob.glob(ART + k + "/*__%s__*.png" % take)[0]).convert("RGB")).astype(np.float32)
    H, X = im.shape[:2]
    ix = [slice(int(round((i + .3) * X / nx)), max(int(round((i + .7) * X / nx)), int(round((i + .3) * X / nx)) + 1)) for i in range(nx)]
    iy = [slice(int(round((j + .3) * H / ny)), max(int(round((j + .7) * H / ny)), int(round((j + .3) * H / ny)) + 1)) for j in range(ny)]
    return np.array([[im[y, x].reshape(-1, 3).mean(0) for x in ix] for y in iy])


cb = native("B2_turn_counter_back", 431, 289)      # 53.2 px/m, seen 36 degrees from above
tf = native("B12_turn_table_flat2", 480, 268)      # 133 px/m
tk = native("B12_turn_table_back", 504, 376)

TEAL = np.array([98, 240, 206.]); TEAL_D = np.array([44, 142, 132.]); INK = np.array([22, 22, 40.])


class Sheet:
    def __init__(s, n):
        s.a = np.zeros((n, n, 3)) + INK; s.n = n; s.r = {}; s.used = np.zeros((n, n), bool)
    def put(s, name, img, x, y, pad=1, scale=1.0):
        h, w = img.shape[:2]
        assert x - pad >= 0 and y - pad >= 0 and x + w + pad <= s.n and y + h + pad <= s.n, name
        assert not s.used[y - pad:y + h + pad, x - pad:x + w + pad].any(), "overlap: " + name
        s.a[y - pad:y + h + pad, x - pad:x + w + pad] = np.pad(img, ((pad, pad), (pad, pad), (0, 0)), "edge")
        s.used[y - pad:y + h + pad, x - pad:x + w + pad] = True; s.r[name] = [x, y, w, h]
    def shelf(s, items, x0, y0, x1, y1, pad=1):
        x, y, row = x0, y0, 0
        for name, img in items:
            h, w = img.shape[0] + 2 * pad, img.shape[1] + 2 * pad
            if x + w > x1: x, y, row = x0, y + row, 0
            assert y + h <= y1 and x + w <= x1, "no room for " + name
            s.put(name, img, x + pad, y + pad, pad); x += w; row = max(row, h)
    def save(s, f):
        im = Image.fromarray(np.clip(s.a, 0, 255).round().astype(np.uint8)); im.resize((s.n * UP, s.n * UP), 0).save(OUT + f + ".png")
        json.dump({"size": s.n, "rects": s.r}, open(OUT + f + ".json", "w"), indent=0)


# ------------------------------------------------------------------ the drawing's colours
C = lambda *c: np.array(c, float)
FACE, HI, RIM, RIM_D, CRACK, OUTL = C(190, 167, 146), C(236, 207, 172), C(110, 132, 128), C(74, 97, 104), C(82, 108, 108), C(20, 20, 38)
MOSS = [C(58, 74, 38), C(84, 104, 44), C(116, 132, 58)]
OAK, GRAIN, GRAIN2, OAK_HI, EDGE = C(212, 127, 58), C(146, 84, 56), C(180, 105, 56), C(242, 160, 78), C(114, 67, 60)
IRON, IRON_HI, IRON_D = C(78, 73, 86), C(118, 114, 128), C(48, 45, 60)


def walk(n, lo, hi, step=6):
    """a wobbly edge: it stays level a few pixels, then steps by one"""
    v = rng.integers(lo, hi + 1); out = []
    while len(out) < n: out += [v] * int(rng.integers(max(2, step - 3), step + 4)); v = int(np.clip(v + rng.choice([-1, 1]), lo, hi))
    return np.array(out[:n])


def face(w, h, moss=True, cracks=2, glow=True):
    """one stone, plain: ink line, blue-grey rim, warm face lit from the top left, cracks (some with light in them), moss"""
    s = np.zeros((h, w, 3)) + RIM; g = np.zeros((h, w), int); big = h > 40; yy, xx = np.mgrid[0:h, 0:w]
    l, r, u, d = (walk(h, 2, 4), walk(h, 3, 5), walk(w, 4, 6), walk(w, 2, 4)) if big else (walk(h, 2, 3), walk(h, 2, 4), walk(w, 2, 3), walk(w, 2, 3)); R = 7 if big else 4
    m = (xx >= l[:, None]) & (xx < w - r[:, None]) & (yy >= u[None]) & (yy < h - d[None])
    for cx, cy, sx, sy in ((4 + R, 5 + R, -1, -1), (w - 6 - R, 5 + R, 1, -1), (4 + R, h - 4 - R, -1, 1), (w - 6 - R, h - 4 - R, 1, 1)):
        k = R + rng.integers(-1, 3); m &= ~((sx * (xx - cx) > 0) & (sy * (yy - cy) > 0) & (np.hypot(xx - cx, yy - cy) > k))
    s[m] = FACE; up, lf = np.roll(m, 1, 0), np.roll(m, 1, 1); edge = m & (~up | ~lf); keep = np.repeat(rng.random((h // 5 + 1, w // 5 + 1)) > .16, 5, 0)[:h].repeat(5, 1)[:, :w]
    s[edge & keep] = HI; dn, rt = np.roll(m, -1, 0), np.roll(m, -1, 1); low = m & (~dn | ~rt) & ~edge; s[low] = FACE * .86; s[~m & (np.roll(~m, 2, 1) & np.roll(~m, 2, 0)) & ((yy > h - 4) | (xx > w - 4))] = RIM_D
    for _ in range(7 if big else 3):                                            # a few worn patches
        x, y = rng.integers(6, w - 9), rng.integers(7, h - 7); a, b = rng.integers(2, 6), 1; q = m[y:y + b, x:x + a]; s[y:y + b, x:x + a][q] = FACE * rng.choice([.93, 1.06])
    for c in range(cracks):
        side = rng.integers(0, 4); x, y = [(w - 2, rng.integers(6, h // 2)), (1, rng.integers(h // 2, h - 8)), (rng.integers(w // 2 + 8, w - 5), 1), (rng.integers(4, w // 3), h - 2)][side]; dx, dy = [(-1, 1), (1, -1), (-1, 1), (1, -1)][side]
        n = int(rng.integers(8, 15)) if big else 5; lit = glow and rng.random() < .55
        for k in range(n):
            x, y = int(np.clip(x, 1, w - 2)), int(np.clip(y, 1, h - 2)); far = abs(x - w / 2) > w * .27 or abs(y - h / 2) > h * .33
            if not far: break
            if lit and k < n * .6: s[y, x] = TEAL; g[y, x] = 1
            else: s[y, x] = CRACK
            if y + 1 < h and x + 1 < w and m[y, min(w - 1, x + 1)] and k % 3: s[y, x + 1] = HI
            x += dx if rng.random() < (.35 if side > 1 else .7) else 0; y += dy if rng.random() < (.95 if side > 1 else .6) else 0
    if glow and rng.random() < .6:                                             # light seeping out of the joint
        y0 = int(rng.integers(6, h // 2)); xx0 = 1 if rng.random() < .5 else w - 2
        for y in range(y0, min(h - 6, y0 + int(rng.integers(h // 4, h // 2)))):
            if y % 11: s[y, xx0] = TEAL; g[y, xx0] = 1
    if moss:
        for cx in (0, w - 1):
            if rng.random() < .55:
                k = int(rng.integers(6, 13))
                for y in range(h - k, h):
                    a = int((y - h + k) * 1.1 + rng.integers(0, 3))
                    for x in range(a): x = x if cx == 0 else w - 1 - x; s[y, x] = MOSS[0 if (y > h - 3 or x == a - 1) else (2 if (x * 7 + y * 3) % 5 == 0 else 1)]; g[y, x] = 0
    s[0] = s[-1] = OUTL; s[:, 0] = s[:, -1] = OUTL; g[0] = g[-1] = 0; g[:, 0] = g[:, -1] = 0; return s, g


def seg(px, py, a, b):
    ax, ay = a; dx, dy = b[0] - ax, b[1] - ay; t = np.clip(((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy), 0, 1); return np.hypot(px - ax - t * dx, py - ay - t * dy)


def sign_dist(k, w, h, size, cy):
    """distance (pixels) from each pixel to the sign's line; the blueprint's signs"""
    py, px = np.mgrid[0:h, 0:w]; px = px + .5 - w / 2; py = cy - (py + .5); u = size / 2.; d = np.full((h, w), 99.)
    L = lambda P, c=0: [seg(px, py, P[i], P[(i + 1) % len(P)]) for i in range(len(P) - (0 if c else 1))]
    if k == "hour": q = L([(-u * .75, u), (u * .75, u), (-u * .75, -u), (u * .75, -u)], 1)
    elif k in ("ring", "dot"): q = [abs(np.hypot(px, py) - u * .88)] + ([np.maximum(np.hypot(px, py) - u * .12, 0)] if k == "dot" else [])
    elif k == "dia": q = L([(0, u), (u * .72, 0), (0, -u), (-u * .72, 0)], 1)
    elif k == "wave": q = L([(-u * 1.1, -u * .25), (-u * .55, u * .3), (u * .55, -u * .3), (u * 1.1, u * .25)])
    else: q = [e for o in (-u * .5, 0, u * .5) for e in L([(-u * .32 + o, -u * .75), (u * .32 + o, u * .75)])]
    for e in q: d = np.minimum(d, e)
    return d


GLOW = {}
HALL = C(1.26, 1.20, 1.06)       # the hall's light is dim and bluish: the stones are painted lighter and warmer, so they read as drawn
def stone(name, kind, w, h, size=None, cy=None, **k):
    """a finished stone tile; what shines on it is kept as a mask (build_bar.py lays the glow on it)"""
    s, g = face(w, h, **k); py, px = np.mgrid[0:h, 0:w]
    if kind == "cand":                                                          # the niche's rim (the hole itself is cut in 3D)
        x = px + .5 - w / 2; z = h - (py + .5); hw, z0, z1 = 7.7, 18, 37; grow = lambda n: (abs(x) < hw + n) & (z > z0 - n) & (z < z1) | (np.hypot(x, z - z1) < hw + n) & (z >= z1)
        s[grow(3.0)] = FACE; g[grow(3.0)] = 0; s[grow(2.1) & ((z < z1 - 6) | (x < 0))] = HI; s[grow(1.05)] = OUTL + 14; s[grow(0)] = C(70, 42, 42)
    elif kind:
        size = size or (30 if kind == "hour" else 22); cy = cy if cy is not None else h - 32
        d = sign_dist(kind, w, h, size, cy); core, rim = (1.35, 2.5) if h > 40 else (.85, 1.8); g[d < rim + 2] = 0; u = size / 2.
        s[(d < rim + 1.2) & (d >= rim)] = FACE * .9
        if kind == "hour": x, y = abs(px + .5 - w / 2), cy - (py + .5); s[(x < abs(y) * .75) & (abs(y) < u) & ((y < 0) | (y < u * .45))] = TEAL_D * .9; s[(x < abs(y) * .75) & (y < -u * .1) & (y > -u * .45) & (x > abs(y) * .30)] = FACE
        s[d < rim] = TEAL_D; s[d < core] = TEAL; g[d < core] = 1
    if kind == "cand":                                                          # the candle warms the stone round its niche, in two steps
        far = np.where(z > z1, np.hypot(x, z - z1), np.hypot(np.maximum(abs(x) - hw, 0), np.maximum(z0 - z, 0)) + hw) - hw
        for reach, k in ((9, .16), (5.2, .20)): q = (far > 3) & (far < reach + ((px + py) % 2) * .8) & (g == 0); s[q] = s[q] * (1 - k) + C(255, 196, 128) * k
    lit = g == 0; s[lit] = np.minimum(s[lit] * HALL, 250)
    GLOW[name] = [w, h, g.tolist()]; return s


def oak(n, m, lines, base=OAK, a=0, shade=0):
    """a board seen from above, n pixels long, m deep (row 0 = the guests' edge), its grain running the long way"""
    s = np.zeros((m, n, 3)) + base; rows = np.linspace(3, m - 3, lines) + rng.uniform(-1.2, 1.2, lines); q = base / OAK
    for y0 in rows:
        x = int(rng.integers(-10, 12)); y = int(round(y0)); col = GRAIN if rng.random() < .62 else GRAIN2
        while x < n:
            L = int(rng.integers(12, 40)); xs = slice(max(0, x), max(0, min(n, x + L)))
            if 1 < y < m - 1: s[y, xs] = col * q
            if rng.random() < .3 and 2 < y < m - 2: e = slice(max(0, x + L // 3), max(0, min(n, x + L // 3 + 7))); s[y + rng.choice([-1, 1]), e] = GRAIN2 * q
            x += L; r = rng.random()
            if r < .26: x += int(rng.integers(5, 18)); col = GRAIN if rng.random() < .62 else GRAIN2
            elif r < .85: y += int(rng.choice([-1, 1]))
            y = int(np.clip(y, y0 - 2, y0 + 2))
    s[0] = OAK_HI * q; br = np.repeat(rng.random(n // 8 + 1) < .35, 8)[:n]; s[1][br] = OAK_HI * q; s[-1][~br] = OAK_HI * q * .97
    if shade: s[-shade:] *= .66
    return s


def irons(n, w, every=12, rows=1):
    """a strap lying flat, n long, w wide: ink lines, a light edge, rivets"""
    s = np.zeros((n, w, 3)) + IRON; s[rng.random((n, w)) < .10] = IRON * .88; s[:, 1] = IRON_HI * .9; s[:, -2] = IRON_D; s[:, 0] = s[:, -1] = OUTL
    for y in range(every // 2, n - 2, every): c = w // 2; s[y, c - 1:c + 1] = IRON_HI * 1.12; s[y + 1, c - 1:c + 1] = IRON_D; s[y, c + 1] = IRON_D
    return s


S = Sheet(512)
OW, IW, SH = 52, 43, 62; cells = []
for pre, w, count in (("o", OW, dict(hour=1, ring=2, dot=2, wave=2, dia=2, bars=2, cand=5)), ("i", IW, dict(hour=1, ring=2, dot=2, wave=2, dia=1, bars=1, cand=4))):
    for k, c in count.items():
        for n in range(c): name = "%s_%s_%d" % (pre, k, n); cells.append((name, stone(name, k, w, SH)))
cells.append(("jamb", stone("jamb", None, 40, SH, glow=False)))
S.shelf(cells[:16], 0, 0, 436, 130); S.shelf(cells[16:], 0, 130, 512, 260)
S.shelf([("oak_%d" % i, oak(192, 48, 9)) for i in range(4)] + [("flap", oak(108, 48, 9, C(196, 112, 54)))], 0, 262, 392, 420)

# --- the rims, irons and doors, in the hole of the top view
def rect_doors():
    out = np.zeros((47, 121, 3)); k = 53.2; el = math.radians(36)
    for j in range(47):
        z = .90 - (j + .5) / 64
        for i in range(121):
            p = math.radians(180 - (((i + .5) / 121) - .5) * 2 * 15.8); x, y = 3.28 * math.sin(p), -3.28 * math.cos(p)     # left to right as seen from outside
            sx, sy = -x, -y * math.sin(el) + (z - .62) * math.cos(el); out[j, i] = cb[int(round(144.5 - sy * k - .5)), int(round(215.5 + sx * k - .5))]
    return out
doors = rect_doors()
edge = np.zeros((6, 48, 3)) + EDGE; edge[0] = C(170, 100, 62); edge[-1] = OUTL
for x, l in ((5, 9), (22, 6), (36, 8)): edge[2 + x % 2, x:x + l] = EDGE * .84
band = np.stack([IRON_HI * .8, IRON, IRON_D, OUTL])[:, None].repeat(48, 1); rail = np.stack([IRON_HI, IRON, IRON, IRON_D, OUTL])[:, None].repeat(6, 1)
strap = irons(74, 10, 13); strap[11] = OUTL; strap[12] = IRON_HI; strap_top = irons(48, 10, 16)
nb = np.zeros((40, 18, 3)); py, px = np.mgrid[0:40, 0:18]; gg = np.hypot((px - 8.5) * 1.25, py - 17); nb[:] = C(66, 39, 40); nb[gg < 14] = C(92, 54, 46); nb[gg < 9.5] = C(126, 74, 50); nb[gg < 5.5] = C(168, 102, 58); nb[34:] = C(58, 36, 40)
cand = np.zeros((11, 8, 3)) + C(228, 211, 184); cand[:, 5:] = C(188, 171, 152); cand[:, 7] = C(150, 132, 122); cand[8:, 2:4] = C(206, 189, 164); cand[0] = C(244, 232, 208)
flame = np.zeros((10, 6, 3)) + C(255, 148, 40); flame[3:, 1:5] = C(255, 192, 62); flame[5:9, 2:4] = C(255, 244, 178); flame[:2] = C(255, 122, 36); flame[9] = C(255, 170, 60)
moss = np.array([[MOSS[(x * 5 + y * 3 + x * y) % 3 if (x + y) % 4 else 1] for x in range(10)] for y in range(6)]); moss[-1] = MOSS[0]
flat = lambda c: np.zeros((4, 4, 3)) + c
tiles = [("doors", doors), ("strap", strap), ("strap_top", strap_top), ("edge", edge), ("band", band), ("rail", rail), ("iron", irons(12, 12, 14)), ("under", oak(48, 6, 1, C(150, 86, 56))), ("niche", nb), ("cand", cand), ("flame", flame), ("moss", moss),
         ("teal", flat(TEAL)), ("teal_d", flat(TEAL * .62)), ("mortar", flat(OUTL)), ("hi", flat(OAK_HI)), ("hi_flap", flat(OAK_HI * .92)), ("cut", flat(EDGE))]
S.shelf(tiles, 0, 422, 512, 512)
S.save("bar_atlas")

# ------------------------------------------------------------------ the inner table
T = Sheet(256)
cells = [("t_%s" % k, stone("t_" + k, k, 33, 25, size=15, cy=12.5, moss=False, cracks=1)) for k in ("ring", "dot", "wave", "dia", "bars")]
cells += [("t_back_%d" % i, stone("t_back_%d" % i, None, 33, 25, moss=False, cracks=1, glow=False)) for i in range(2)]
T.shelf(cells, 0, 0, 256, 28)
T.shelf([("t_oak_%d" % i, oak(100, 24, 5)) for i in range(2)] + [("t_low_%d" % i, oak(76, 29, 6, shade=4)) for i in range(3)], 0, 28, 256, 90)
foot = np.zeros((8, 72, 3)) + FACE * .95; foot[0] = HI; foot[1, ::3] = HI * .95; foot[6] = RIM; foot[7] = OUTL
for x in (0, 18, 40, 55): foot[:, x] = OUTL; foot[1:6, (x - 1) % 72] = RIM
for x, y, l in ((6, 3, 5), (26, 4, 7), (46, 2, 4), (62, 4, 5)): foot[y, x:x + l] = FACE * .84
slab = np.concatenate([np.pad(np.zeros((22, 22, 3)) + FACE * f, ((0, 1), (0, 1), (0, 0)), constant_values=60) for f in (.90, .82, .95)], 1)
for y, x, l in ((5, 4, 9), (14, 10, 6), (9, 30, 8), (17, 27, 5), (4, 54, 7), (12, 50, 10)): slab[y, x:x + l] *= .9
back = np.zeros((25, 33, 3)) + C(44, 32, 42); back[:5] = C(28, 22, 36)
post = irons(22, 7); post[:] = OAK * .80; post[:, 0] = post[:, -1] = OUTL; post[:, 1] = OAK * .98; post[4:15, 3] = GRAIN * .9; post[10:20, 5] = GRAIN * .9
tile2 = [("t_foot", foot), ("t_slab", slab), ("t_dark", back), ("t_post", post), ("t_edge", edge), ("t_band", band), ("t_strap", irons(24, 9, 12)), ("t_iron", irons(12, 12, 14)), ("t_rail", rail), ("t_flame", flame), ("t_wood", oak(40, 7, 1, C(160, 94, 58)))]
tile2 += [("t_" + k, flat(c)) for k, c in (("teal", TEAL), ("teal_d", TEAL * .62), ("mortar", OUTL), ("hi", OAK_HI), ("wax", C(236, 220, 192)), ("cut", EDGE), ("ironf", IRON), ("ironh", IRON_HI))] + [("t_brass", tf[146:151, 358:368].copy())]
T.shelf(tile2, 0, 92, 256, 174)
spr = {"bottle_b": (212, 54, 223, 91), "bottle_g": (169, 54, 180, 91), "jug": (253, 65, 271, 91), "mug": (188, 135, 203, 152), "glass": (358, 126, 367, 143), "keg": (181, 180, 207, 211), "cloth": (350, 190, 387, 206), "box": (91, 193, 118, 210), "jar": (77, 191, 91, 211)}
sp = [(k, tf[b[1]:b[3], b[0]:b[2]].copy()) for k, b in spr.items()]
br = np.zeros((10, 16, 3)) + np.array([206, 132, 66]); br[:3] = np.array([228, 164, 92]); br[8:] = np.array([160, 92, 48])
for c in (3, 8, 13): br[1:6, c - 1] = np.array([238, 196, 132]); br[1:6, c] = np.array([170, 98, 50])
sp += [("rack", tk[340:346, 210:290].copy()), ("bread", br)]
kd = np.zeros((22, 22, 3)); py, px = np.mgrid[0:22, 0:22]; rr = np.hypot(px - 10.5, py - 10.5); kd[:] = np.array([112, 64, 42]); kd[(px % 5) == 0] = np.array([78, 42, 34]); kd[rr > 8.6] = np.array([84, 80, 92]); kd[rr > 10] = INK
sp.append(("keg_end", kd)); T.shelf(sp, 0, 176, 256, 256)
T.save("table_atlas"); json.dump({"glow": GLOW, "W": W}, open(OUT + "glyphs.json", "w"))
print("sheets written", len(S.r), len(T.r))
