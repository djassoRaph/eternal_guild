"""Town v2 layout sketch (plan 11_TOWN_LAYOUT_PLAN.md, 2026-11-30). Pure Python + Pillow, no Godot, no Blender.

Draws the proposed top-down layout of ExteriorWorld: the tavern (fixed where it is today), the market square, the
roads as splines, the river with its waterfall and two bridges, the districts, the farmland, the Prior Ruins on the
ridge, the church on its hill, the airship port, the forest clumps, the walkable area, and the camera's view now vs
proposed. Houses are placed by a first version of the lot placer the v2 generator would use (seeded, re-runnable).
Godot frame: x east, z south; the sketch has north (-z) up. Units: metres.

Usage: python tools/exterior/town_v2_sketch.py [out.png]
Default out: documentation/design/11_town/11_town_v2_sketch.png
Nothing here touches the game: it reads tools/exterior/exterior_terrain.py (the tavern rect) and gen_town.py
(the house sizes) only.
"""
import importlib.util
import math
import os
import random
import re
import sys

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "documentation", "design", "11_town", "11_town_v2_sketch.png")
spec = importlib.util.spec_from_file_location("et", os.path.join(HERE, "exterior_terrain.py"))
et = importlib.util.module_from_spec(spec)
spec.loader.exec_module(et)
_src = open(os.path.join(HERE, "gen_town.py"), encoding="utf-8").read()
HOUSES = eval(re.search(r"HOUSES = (\{.*?\n\})", _src, re.S).group(1))   # name: (w, d, floors), front = +Z local
rng = random.Random(1130)

# ============================================================== THE PLAN (all numbers here; Godot frame)
PLAY_NOW = et.PLAY                                  # (-48, 46, -26, 46): today's walls, 94 x 72 m
PLAY = (-95.0, 105.0, -75.0, 85.0)                  # proposed walkable area: 200 x 160 m
VIEW = (-105.0, 115.0, -85.0, 95.0)                 # what the sketch shows
TAVERN = et.TAVERN_RECT                             # (-30.8, -19.4, 5.6, 20.4): stays exactly where it is
DOOR = (-19.4, 10.0)
SQUARE = (36.0, 4.0, 12.0)                          # centre x, z, radius (today 17.5, 8.0, r 7)

# the tavern plateau's edge (y 0 west of it, the valley y -3 east of it); curves west in the south
def plateau_edge(z):
    base = -6.0 if z < 30 else -6.0 - (z - 30) * 0.4
    return base + 1.8 * math.sin(z / 9.0 + 0.7)

RIVER = [(16, -88), (16, -75), (15, -63), (11, -48), (7, -33), (5, -18), (6, -3), (9, 11), (6, 26), (-1, 42),
         (-8, 58), (-12, 74), (-14, 92), (-15, 100)]
RIVER_HALF = lambda z: 3.4 if z < 0 else 4.4
POOL = (15.0, -62.0, 7.0)                           # the waterfall's plunge pool
FALL_Z = -66.0                                      # the cliff line the river falls over
HILLS = {   # name: (cx, cz, rx, rz, height label, colour)
    "ruin_ridge": (-70.0, -60.0, 34.0, 24.0, "+8 m", (150, 150, 128)),
    "north_high": (12.0, -86.0, 70.0, 20.0, "+6 m", (122, 150, 104)),
    "church_hill": (64.0, -54.0, 21.0, 15.0, "+5 m", (140, 168, 112)),
    "airship_bluff": (84.0, 63.0, 19.0, 14.0, "+3 m", (150, 162, 110)),
}
ROADS = {   # name: (kind, half-width, control points); kinds: cobble, dirt, track, stair
    "tavern_road": ("cobble", 1.6, [DOOR, (-13, 10.5), (-7, 14.5), (-1, 15.5), (4, 13.5), (14, 11), (21, 9.5), (25.5, 7.5)]),
    "main_east": ("cobble", 1.6, [(47.5, 4.5), (58, 7), (70, 4), (82, 6), (94, 5), (101, 5), (110, 5)]),
    "north_lane": ("dirt", 1.2, [(31, -7), (28, -18), (31, -30), (38, -39), (47, -41), (51, -43)]),
    "church_stair": ("stair", 1.3, [(51, -43), (56, -47), (60, -50)]),
    "mill_lane": ("dirt", 1.1, [(28, -18), (21, -23), (18, -27), (20, -38), (23, -49), (26, -56)]),
    "east_loop": ("dirt", 1.1, [(58, 7), (64, -6), (63, -20), (56, -31), (47, -41)]),
    "south_lane": ("dirt", 1.2, [(37, 15.8), (35, 28), (39, 40), (48, 49), (60, 53), (68, 57), (75, 61)]),
    "east_south": ("dirt", 1.1, [(82, 6), (81, 22), (74, 38), (63, 51)]),
    "back_lane": ("dirt", 1.0, [(70, 4), (71.5, 16), (67, 25)]),
    "pasture_lane": ("dirt", 1.0, [(64, -6), (74, -10), (83, -13)]),
    "river_lane": ("dirt", 1.0, [(17, 10.6), (17.5, 22), (21, 34), (26, 45.5)]),
    "farm_track": ("track", 0.9, [(39, 40), (26, 46), (15, 53), (8, 63), (7, 72)]),
    "ruin_track": ("track", 1.0, [(-24, 5.4), (-20, -8), (-19, -20), (-25, -31), (-39, -37), (-51, -43), (-60, -51)]),
    "river_path": ("track", 0.9, [(-1, 15.5), (-2, 0), (-1, -14), (1, -24), (11, -25.5), (18, -27)]),
}
BRIDGES = [((3.0, 13.8), (15.0, 10.8), 3.6, "stone"), ((0.5, -24.2), (11.5, -25.6), 2.0, "plank")]
SPECIAL = [   # name, centre x, z, w, d, yaw deg (front = +Z local turned by yaw), colour, label
    ("Guild Tavern", (TAVERN[0] + TAVERN[1]) / 2, (TAVERN[2] + TAVERN[3]) / 2, TAVERN[1] - TAVERN[0], TAVERN[3] - TAVERN[2], 0, (150, 38, 38), "GUILD TAVERN"),
    ("Town Hall", 39.0, -14.5, 13.0, 9.0, 0, (112, 74, 132), "Town hall + tower"),
    ("Smithy", 21.0, -5.0, 7.0, 6.2, 90, (95, 95, 105), "Smithy"),
    ("Pottery", 60.0, 15.0, 7.0, 6.2, 180, (176, 110, 70), "Pottery"),
    ("Watermill", 14.0, -31.0, 6.2, 6.2, -90, (120, 90, 60), "Watermill"),
    ("Sawmill", 30.5, -60.0, 9.0, 6.0, -60, (120, 90, 60), "Sawmill"),
    ("Church", 66.0, -56.0, 8.0, 15.0, 225, (225, 222, 205), "Church"),
    ("Barn", 9.0, 79.0, 11.0, 7.0, 180, (140, 70, 50), "Barn"),
    ("Prior Ruins", -66.0, -57.0, 15.0, 12.0, 30, (130, 120, 105), "PRIOR RUINS"),
]
GATE = (101.0, 5.0)
AIRSHIP = {"mast": (86.0, 66.0), "deck": (78.0, 60.0, 12.0, 7.0, 35), "ship": (92.0, 56.0, 26.0, 7.5, 35)}
CEMETERY = (-30.0, -18.0, 8.0)                      # gen_town's clearing (the memorial, planned)
FOUNTAIN_R = 2.2
FIELDS = [   # polygon, row angle deg, colour, walled
    ([(-48, 26), (-34, 25), (-34, 50), (-47, 52)], 0, (150, 120, 70), True),
    ([(-34, 25), (-22, 24), (-21, 48), (-34, 50)], 90, (176, 156, 86), True),
    ([(10, 56), (24, 50), (30, 62), (14, 70)], 30, (168, 150, 80), False),
    ([(28, 64), (44, 56), (54, 70), (36, 80)], -20, (140, 126, 66), False),
    ([(14, 72), (30, 64), (36, 82), (18, 84)], 60, (176, 156, 86), False),
    ([(86, 22), (100, 20), (102, 40), (88, 44)], 0, (160, 140, 76), False),
]
PASTURE = [(84, -32), (104, -30), (104, -8), (86, -6)]
ORCHARDS = [(-62.0, -42.0, 4.0, 24.0, 5.5), (48.0, 60.0, 30.0, 42.0, 4.5)]    # x0, x1, z0, z1, step
KITCHEN_PLOTS = [(-26.0, 25.8, 4.0), (-25.5, 33.2, 4.0)]                    # today's two plots, kept
LANTERN_ROADS = ["tavern_road", "main_east"]
DISTRICTS = [   # number, x, z, name
    (1, -40, 2, "Tavern Hill"), (2, -66, -38, "Ruin Ridge"), (3, 3, -45, "The river"), (4, 41, -6, "Market square"),
    (5, 19, -40, "Mill quarter"), (6, 40, -28, "North lane"), (7, 66, -40, "Church Hill"), (8, 76, 12, "East road"),
    (9, 34, 58, "South fields"), (10, 84, 50, "Airship bluff"),
]
# where houses go: road, side (+1 left of travel, -1 right), from/to arc length (m), gap range near/far, floors bias
LOTS = [
    ("tavern_road", 1, 30, 48, (2.6, 3.5), "big"),
    ("river_lane", 1, 2, 36, (3.5, 6.0), "mid"),
    ("river_lane", -1, 2, 36, (3.5, 6.0), "mid"),
    ("tavern_road", -1, 30, 48, (2.6, 3.5), "big"),
    ("main_east", 1, 2, 62, (3.0, 8.0), "big"),
    ("main_east", -1, 2, 62, (3.0, 8.0), "big"),
    ("north_lane", 1, 4, 46, (3.5, 7.0), "mid"),
    ("north_lane", -1, 4, 46, (3.5, 7.0), "mid"),
    ("east_loop", 1, 4, 52, (5.0, 9.0), "small"),
    ("east_loop", -1, 4, 52, (5.0, 9.0), "small"),
    ("south_lane", 1, 4, 44, (4.0, 8.0), "mid"),
    ("south_lane", -1, 4, 44, (4.0, 8.0), "mid"),
    ("east_south", 1, 4, 44, (6.0, 11.0), "small"),
    ("east_south", -1, 4, 44, (6.0, 11.0), "small"),
    ("back_lane", 1, 2, 24, (5.0, 8.0), "small"),
    ("back_lane", -1, 2, 24, (5.0, 8.0), "small"),
    ("pasture_lane", 1, 2, 20, (6.0, 9.0), "small"),
    ("pasture_lane", -1, 2, 20, (6.0, 9.0), "small"),
    ("mill_lane", 1, 6, 34, (6.0, 9.0), "small"),
]
SQUARE_RING = 10  # houses facing the square round its rim (road mouths left open)

# ============================================================== geometry helpers
def catmull(pts, step=0.5):
    out = []
    P = [pts[0]] + list(pts) + [pts[-1]]
    for i in range(1, len(P) - 2):
        p0, p1, p2, p3 = P[i - 1], P[i], P[i + 1], P[i + 2]
        n = max(2, int(math.dist(p1, p2) / step))
        for k in range(n):
            t = k / n
            t2, t3 = t * t, t * t * t
            out.append(tuple(0.5 * ((2 * p1[j]) + (-p0[j] + p2[j]) * t + (2 * p0[j] - 5 * p1[j] + 4 * p2[j] - p3[j]) * t2
                                    + (-p0[j] + 3 * p1[j] - 3 * p2[j] + p3[j]) * t3) for j in range(2)))
    out.append(tuple(pts[-1]))
    return out


def arclen(poly):
    s = [0.0]
    for a, b in zip(poly, poly[1:]):
        s.append(s[-1] + math.dist(a, b))
    return s


def at(poly, s_list, s):
    for i in range(1, len(poly)):
        if s_list[i] >= s:
            a, b = poly[i - 1], poly[i]
            seg = max(1e-6, s_list[i] - s_list[i - 1])
            t = (s - s_list[i - 1]) / seg
            p = (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
            L = max(1e-6, math.dist(a, b))
            return p, ((b[0] - a[0]) / L, (b[1] - a[1]) / L)
    a, b = poly[-2], poly[-1]
    L = max(1e-6, math.dist(a, b))
    return poly[-1], ((b[0] - a[0]) / L, (b[1] - a[1]) / L)


def dist_poly(x, z, poly):
    best = 1e9
    for (ax, az), (bx, bz) in zip(poly, poly[1:]):
        dx, dz = bx - ax, bz - az
        L2 = dx * dx + dz * dz
        t = 0.0 if L2 == 0 else max(0.0, min(1.0, ((x - ax) * dx + (z - az) * dz) / L2))
        best = min(best, math.hypot(x - ax - t * dx, z - az - t * dz))
    return best


def rect(cx, cz, w, d, yaw_deg):
    a = math.radians(yaw_deg)
    c, s = math.cos(a), math.sin(a)
    pts = []
    for lx, lz in [(-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (-w / 2, d / 2)]:
        pts.append((cx + lx * c + lz * s, cz - lx * s + lz * c))   # Godot yaw about +Y
    return pts


def in_poly(x, z, poly):
    inside = False
    j = len(poly) - 1
    for i in range(len(poly)):
        xi, zi = poly[i]
        xj, zj = poly[j]
        if (zi > z) != (zj > z) and x < (xj - xi) * (z - zi) / (zj - zi + 1e-12) + xi:
            inside = not inside
        j = i
    return inside


def in_ellipse(x, z, e, grow=0.0):
    cx, cz, rx, rz = e[:4]
    return ((x - cx) / (rx + grow)) ** 2 + ((z - cz) / (rz + grow)) ** 2 <= 1.0


def seg_dist(p, q, a, b):
    def pd(pt, s0, s1):
        vx, vz = s1[0] - s0[0], s1[1] - s0[1]
        L = vx * vx + vz * vz
        t = 0 if L == 0 else max(0, min(1, ((pt[0] - s0[0]) * vx + (pt[1] - s0[1]) * vz) / L))
        return math.hypot(pt[0] - s0[0] - t * vx, pt[1] - s0[1] - t * vz)
    return min(pd(p, a, b), pd(q, a, b), pd(a, p, q), pd(b, p, q))


def rect_gap(A, B):
    if any(in_poly(x, z, B) for x, z in A) or any(in_poly(x, z, A) for x, z in B):
        return 0.0
    return min(seg_dist(A[i], A[(i + 1) % 4], B[j], B[(j + 1) % 4]) for i in range(4) for j in range(4))


# ============================================================== sampled geometry
RIVER_S = catmull(RIVER, 0.8)
ROAD_S = {k: catmull(v[2], 0.5) for k, v in ROADS.items()}
ROAD_L = {k: arclen(v) for k, v in ROAD_S.items()}

def near_river(x, z, m):
    return dist_poly(x, z, RIVER_S) < RIVER_HALF(z) + m or math.hypot(x - POOL[0], z - POOL[1]) < POOL[2] + m


def near_road(x, z, m, skip=()):
    for k, poly in ROAD_S.items():
        if k in skip:
            continue
        if dist_poly(x, z, poly) < ROADS[k][1] + m:
            return True
    return math.hypot(x - SQUARE[0], z - SQUARE[1]) < SQUARE[2] + m


def on_slope(x, z, m=3.0):
    e = plateau_edge(z)
    return e - m < x < e + 5.0 + m and z > -40


def in_hill(x, z, grow=0.0, only=None):
    return any(in_ellipse(x, z, h, grow) for k, h in HILLS.items() if only is None or k in only)


placed = []          # (name, corners, colour, kind)
for nm, cx, cz, w, d, yaw, col, lab in SPECIAL:
    placed.append((nm, rect(cx, cz, w, d, yaw), col, "special"))
field_polys = [f[0] for f in FIELDS] + [PASTURE]


REASONS = {}
CUR_ROAD = ["ring"]


def _no(why):
    key = (CUR_ROAD[0], why)
    REASONS[key] = REASONS.get(key, 0) + 1
    return False


def lot_ok(corners, road_name):
    pts = corners + [((corners[0][0] + corners[2][0]) / 2, (corners[0][1] + corners[2][1]) / 2)]
    for x, z in pts:
        if not (PLAY[0] + 4 < x < PLAY[1] - 4 and PLAY[2] + 4 < z < PLAY[3] - 4):
            return _no("outside")
        if near_river(x, z, 3.0):
            return _no("river")
        if near_road(x, z, 0.6):
            return _no("road")
        if on_slope(x, z):
            return _no("slope")
        if in_hill(x, z, 2.0, only=("ruin_ridge", "north_high", "church_hill", "airship_bluff")):
            return _no("hill")
        if x < plateau_edge(z) + 5:        # houses stay off the tavern's hill (it keeps its open meadow)
            return _no("tavern hill")
        if any(in_poly(x, z, f) for f in field_polys):
            return _no("field")
        if any(ox0 - 1 < x < ox1 + 1 and oz0 - 1 < z < oz1 + 1 for ox0, ox1, oz0, oz1, _ in ORCHARDS):
            return _no("orchard")
    for _, other, _, kind in placed:
        if rect_gap(corners, other) < (2.4 if kind == "house" else 3.0):
            return _no("building")
    return True


def pick_house(bias):
    pools = {"big": ["H05", "H12", "H04", "H09", "H10", "H07", "H02"], "mid": ["H02", "H04", "H07", "H08", "H01", "H10", "H03"],
             "small": ["H01", "H03", "H06", "H11", "H08", "H02"]}
    name = rng.choice(pools[bias])
    w, d, fl = HOUSES[name]
    return name, w + 1.0, d + 1.0, fl          # + eaves


ROOF = [(150, 92, 108), (92, 112, 160), (166, 74, 64), (186, 142, 70), (98, 128, 92), (120, 98, 150), (84, 132, 132), (104, 104, 112)]
houses = []
# a ring round the square, facing its centre
ring_n = 0
for k in range(72):
    if ring_n >= SQUARE_RING:
        break
    ang = math.radians(k * 5.0 + rng.uniform(-1.5, 1.5))
    name, w, d, fl = pick_house("big")
    r = SQUARE[2] + 1.2 + d / 2
    cx, cz = SQUARE[0] + math.cos(ang) * r, SQUARE[1] + math.sin(ang) * r
    yaw = math.degrees(math.atan2(SQUARE[0] - cx, SQUARE[1] - cz))
    c = rect(cx, cz, w, d, yaw)
    if lot_ok(c, None):
        placed.append((name, c, rng.choice(ROOF), "house"))
        houses.append((name, cx, cz, fl, "ring"))
        ring_n += 1
# along the roads, facing them; the gap grows with the distance from the square
for road, side, s0, s1, (g_near, g_far), bias in LOTS:
    poly, sl = ROAD_S[road], ROAD_L[road]
    CUR_ROAD[0] = road
    s1 = min(s1, sl[-1])
    s = s0
    while s < s1:
        name, w, d, fl = pick_house(bias)
        p, t = at(poly, sl, s + w / 2)
        nx, nz = -t[1] * side, t[0] * side
        set_back = ROADS[road][1] + 1.2 + rng.uniform(0.0, 1.8) + d / 2
        cx, cz = p[0] + nx * set_back, p[1] + nz * set_back
        yaw = math.degrees(math.atan2(-nx, -nz)) + rng.uniform(-7, 7)
        c = rect(cx, cz, w, d, yaw)
        if lot_ok(c, road):
            placed.append((name, c, rng.choice(ROOF), "house"))
            houses.append((name, cx, cz, fl, road))
            far = min(1.0, math.hypot(cx - SQUARE[0], cz - SQUARE[1]) / 70.0)
            s += w + g_near + (g_far - g_near) * far + rng.uniform(0, 2.0)
        else:
            s += 1.0
# infill: the same lots again with small houses, which only fit the holes left
for road, side, s0, s1, (g_near, g_far), bias in LOTS:
    poly, sl = ROAD_S[road], ROAD_L[road]
    CUR_ROAD[0] = road + " (infill)"
    s1 = min(s1, sl[-1])
    s = s0
    while s < s1:
        name, w, d, fl = pick_house("small")
        p, t = at(poly, sl, s + w / 2)
        nx, nz = -t[1] * side, t[0] * side
        set_back = ROADS[road][1] + 1.2 + rng.uniform(0.0, 1.8) + d / 2
        cx, cz = p[0] + nx * set_back, p[1] + nz * set_back
        yaw = math.degrees(math.atan2(-nx, -nz)) + rng.uniform(-7, 7)
        c = rect(cx, cz, w, d, yaw)
        if lot_ok(c, road):
            placed.append((name, c, rng.choice(ROOF), "house"))
            houses.append((name, cx, cz, fl, road))
            s += w + g_near
        else:
            s += 1.0
# the farmstead's house by the barn
c = rect(19.0, 77.0, 7.0, 7.0, 200)
if lot_ok(c, None):
    placed.append(("H03", c, ROOF[3], "house"))
    houses.append(("H03", 19.0, 77.0, 1, "farm"))

# market tents round the fountain
tents = []
for k in range(6):
    a = math.radians(20 + k * 60 + rng.uniform(-8, 8))
    tents.append((SQUARE[0] + math.cos(a) * 7.0, SQUARE[1] + math.sin(a) * 7.0, k))

# forest: clumps in the forest zones, nothing on roads, water, buildings, fields, the square, the meadows
def forest_ok(x, z):
    if near_river(x, z, 2.0) or near_road(x, z, 2.5) or any(in_poly(x, z, f) for f in field_polys):
        return False
    for _, c, _, kind in placed:
        cx = sum(p[0] for p in c) / 4
        cz = sum(p[1] for p in c) / 4
        if math.hypot(x - cx, z - cz) < 9.0:
            return False
    if math.hypot(x - CEMETERY[0], z - CEMETERY[1]) < CEMETERY[2] + 2:
        return False
    for ox0, ox1, oz0, oz1, _ in ORCHARDS:
        if ox0 - 2 < x < ox1 + 2 and oz0 - 2 < z < oz1 + 2:
            return False
    if math.hypot(x - AIRSHIP["mast"][0], z - AIRSHIP["mast"][1]) < 18:
        return False
    if in_ellipse(x, z, HILLS["church_hill"], -4) or math.hypot(x - GATE[0], z - GATE[1]) < 10:
        return False
    # the tavern's open meadow (the view down to the town) and the town's own open ground
    if -40 < x < 2 and -12 < z < 26:
        return False
    if 12 < x < 100 and -48 < z < 52 and not (x > 66 and z < -20):
        return rng.random() < 0.07       # a few single trees in town
    return True


trees = []
centres = [(rng.uniform(VIEW[0], VIEW[1]), rng.uniform(VIEW[2], VIEW[3])) for _ in range(140)]
for cx, cz in centres:
    n = rng.randint(6, 22)
    rad = rng.uniform(5, 13)
    for _ in range(n):
        a = rng.uniform(0, math.tau)
        r = rad * math.sqrt(rng.random())
        x, z = cx + math.cos(a) * r, cz + math.sin(a) * r
        if VIEW[0] < x < VIEW[1] and VIEW[2] < z < VIEW[3] and forest_ok(x, z):
            pine = in_hill(x, z, 6.0, only=("ruin_ridge", "north_high")) or rng.random() < 0.3
            trees.append((x, z, rng.uniform(1.6, 2.8), pine))

# ============================================================== stats
def road_dist(*names):
    return sum(ROAD_L[n][-1] for n in names)


gaps = []
hs = [p for p in placed if p[3] == "house"]
for i, (_, a, _, _) in enumerate(hs):
    best = min((rect_gap(a, b) for j, (_, b, _, _) in enumerate(placed) if b is not a), default=0)
    gaps.append(best)
gaps.sort()
town = [c for nm, c, _, kind in placed if kind == "house" or nm in ("Town Hall", "Smithy", "Pottery", "Watermill", "Sawmill", "Church")]
tx = [p[0] for c in town for p in c]
tz = [p[1] for c in town for p in c]
TOWN_HA = (max(tx) - min(tx)) * (max(tz) - min(tz)) / 10000.0
STATS = {
    "houses": len(hs),
    "town_ha": TOWN_HA,
    "per_ha": len(town) / TOWN_HA,
    "special": len(SPECIAL) - 1,
    "gap_median": gaps[len(gaps) // 2] if gaps else 0,
    "area_now": (PLAY_NOW[1] - PLAY_NOW[0]) * (PLAY_NOW[3] - PLAY_NOW[2]),
    "area_new": (PLAY[1] - PLAY[0]) * (PLAY[3] - PLAY[2]),
    "door_square": ROAD_L["tavern_road"][-1] + 10.5,
    "square_church": ROAD_L["north_lane"][-1] + ROAD_L["church_stair"][-1] + 12,
    "square_gate": ROAD_L["main_east"][-1] - 9 + 12,
    "square_airship": ROAD_L["south_lane"][-1] + 12,
    "door_ruins": ROAD_L["ruin_track"][-1],
    "trees": len(trees),
}

# ============================================================== camera footprints (ground at the player's feet)
def cam_view(target, pitch, yaw, ortho_size=None, fov=None, dist=None, centred=True, offset=None):
    p, y = math.radians(pitch), math.radians(yaw)
    back = (math.sin(y) * math.cos(p), math.sin(p), math.cos(y) * math.cos(p))
    fwd = tuple(-v for v in back)
    right = (math.cos(y), 0.0, -math.sin(y))
    up = (right[1] * fwd[2] - right[2] * fwd[1], right[2] * fwd[0] - right[0] * fwd[2], right[0] * fwd[1] - right[1] * fwd[0])
    up = tuple(-v for v in up)
    tx, tz = target
    ty = 1.0
    if offset is not None:      # today's camera: player + offset, then looks along its own rotation
        cam = (tx + offset[0], offset[1], tz + offset[2])
    else:
        cam = (tx + back[0] * dist, ty + back[1] * dist, tz + back[2] * dist)
    asp = 16 / 9
    out = []
    for sx, sy in [(-1, -1), (1, -1), (1, 1), (-1, 1)]:
        if ortho_size is not None:
            o = tuple(cam[i] + right[i] * sx * ortho_size * asp / 2 + up[i] * sy * ortho_size / 2 for i in range(3))
            d = fwd
        else:
            th = math.tan(math.radians(fov) / 2)
            o = cam
            d = tuple(fwd[i] + right[i] * sx * th * asp + up[i] * sy * th for i in range(3))
        t = (0.0 - o[1]) / d[1]
        out.append((o[0] + d[0] * t, o[2] + d[2] * t))
    return out


PLAYER_AT = (31.0, 13.0)
CAM_NOW = cam_view(PLAYER_AT, 30, 45, ortho_size=25.0, offset=(15, 20, 15))
CAM_NEW = cam_view(PLAYER_AT, 40, 45, fov=30.0, dist=38.0)

# ============================================================== drawing
S = 14                                      # px per metre while drawing (2x); halved at the end
W = int((VIEW[1] - VIEW[0]) * S)
H = int((VIEW[3] - VIEW[2]) * S)
PANEL = 900
img = Image.new("RGB", (W + PANEL, H), (236, 226, 200))
d = ImageDraw.Draw(img, "RGBA")


def P(x, z):
    return ((x - VIEW[0]) * S, (z - VIEW[2]) * S)


def font(size, bold=False):
    try:
        return ImageFont.truetype("arialbd.ttf" if bold else "arial.ttf", size)
    except OSError:
        return ImageFont.load_default()


F_S, F_M, F_L, F_XL, F_T = font(22), font(26, True), font(32, True), font(40, True), font(52, True)

# ground: plateau (lighter), valley (darker), hills (ellipses), slope band
for zi in range(int(VIEW[2]), int(VIEW[3]) + 1):
    e = plateau_edge(zi)
    d.rectangle([P(VIEW[0], zi), P(e, zi + 1)], fill=(176, 196, 132))
    d.rectangle([P(e, zi), P(e + 5, zi + 1)], fill=(150, 174, 116))
    d.rectangle([P(e + 5, zi), P(VIEW[1], zi + 1)], fill=(160, 184, 122))
for k, (cx, cz, rx, rz, lab, col) in HILLS.items():
    for shrink, f in [(0, 0.0), (0.18, 0.06), (0.4, 0.12)]:
        cc = tuple(int(c * (1 + f)) for c in col)
        d.ellipse([P(cx - rx * (1 - shrink), cz - rz * (1 - shrink)), P(cx + rx * (1 - shrink), cz + rz * (1 - shrink))], fill=cc)
    d.ellipse([P(cx - rx, cz - rz), P(cx + rx, cz + rz)], outline=(90, 80, 60, 160), width=4)
# the ridge's rocky cliff (south-east face) and the north cliff the river falls over
for a in range(-40, 80, 6):
    r = math.radians(a)
    cx, cz, rx, rz = HILLS["ruin_ridge"][:4]
    x, z = cx + rx * math.cos(r), cz + rz * math.sin(r)
    d.line([P(x, z), P(x + 2.4 * math.cos(r), z + 2.4 * math.sin(r))], fill=(80, 70, 60, 220), width=6)
for x in range(-50, 75, 3):
    zc = HILLS["north_high"][1] + HILLS["north_high"][3] * math.sqrt(max(0, 1 - ((x - HILLS["north_high"][0]) / HILLS["north_high"][2]) ** 2))
    d.line([P(x, zc), P(x, zc + 2.2)], fill=(80, 70, 60, 200), width=5)
# the slope's crest
d.line([P(plateau_edge(z), z) for z in range(int(VIEW[2]), int(VIEW[3]) + 1)], fill=(96, 84, 56, 200), width=4)

# fields, pasture, orchards, kitchen plots, cemetery
for poly, ang, col, walled in FIELDS:
    d.polygon([P(*p) for p in poly], fill=col)
    # rows
    a = math.radians(ang)
    ux, uz = math.cos(a), math.sin(a)
    cx = sum(p[0] for p in poly) / len(poly)
    cz = sum(p[1] for p in poly) / len(poly)
    for k in range(-30, 31):
        ox, oz = cx - uz * k * 1.6, cz + ux * k * 1.6
        seg = []
        for tt in range(-40, 41):
            x, z = ox + ux * tt * 0.5, oz + uz * tt * 0.5
            if in_poly(x, z, poly):
                seg.append(P(x, z))
        if len(seg) > 1:
            d.line(seg, fill=tuple(int(c * 0.82) for c in col), width=3)
    d.line([P(*p) for p in poly + [poly[0]]], fill=(110, 104, 96) if walled else (70, 110, 60), width=7 if walled else 9)
d.polygon([P(*p) for p in PASTURE], fill=(176, 200, 130))
d.line([P(*p) for p in PASTURE + [PASTURE[0]]], fill=(120, 90, 60), width=4)
for ox0, ox1, oz0, oz1, st in ORCHARDS:
    zz = oz0
    while zz <= oz1:
        xx = ox0
        while xx <= ox1:
            d.ellipse([P(xx - 1.4, zz - 1.4), P(xx + 1.4, zz + 1.4)], fill=(96, 150, 80), outline=(60, 100, 50))
            d.ellipse([P(xx - 0.4, zz - 0.4), P(xx + 0.4, zz + 0.4)], fill=(220, 120, 110))
            xx += st
        zz += st
for x, z, s in KITCHEN_PLOTS:
    d.rectangle([P(x - s / 2, z - s / 2), P(x + s / 2, z + s / 2)], fill=(130, 92, 56), outline=(80, 60, 40), width=3)
cx, cz, cr = CEMETERY
d.ellipse([P(cx - cr, cz - cr), P(cx + cr, cz + cr)], fill=(168, 182, 140), outline=(110, 104, 96), width=6)
for k in range(9):
    a = k * 2.399
    r = cr * 0.7 * math.sqrt((k + 0.5) / 9)
    x, z = cx + math.cos(a) * r, cz + math.sin(a) * r
    d.rectangle([P(x - 0.5, z - 0.25), P(x + 0.5, z + 0.25)], fill=(120, 120, 124))

# the river: the bed, the pool, the waterfall
def ribbon(poly, half_fn):
    left, right = [], []
    for i, (x, z) in enumerate(poly):
        a = poly[max(0, i - 1)]
        b = poly[min(len(poly) - 1, i + 1)]
        tx, tz = b[0] - a[0], b[1] - a[1]
        L = math.hypot(tx, tz) or 1
        nx, nz = -tz / L, tx / L
        h = half_fn(z)
        left.append((x + nx * h, z + nz * h))
        right.append((x - nx * h, z - nz * h))
    return left, right


L1, R1 = ribbon(RIVER_S, lambda z: RIVER_HALF(z) + 1.2)
d.polygon([P(*p) for p in L1 + R1[::-1]], fill=(186, 170, 130))
L2, R2 = ribbon(RIVER_S, RIVER_HALF)
d.polygon([P(*p) for p in L2 + R2[::-1]], fill=(92, 148, 196))
d.ellipse([P(POOL[0] - POOL[2], POOL[1] - POOL[2]), P(POOL[0] + POOL[2], POOL[1] + POOL[2])], fill=(92, 148, 196), outline=(186, 170, 130), width=8)
for k in range(9):
    x = 12.5 + k * 0.7
    d.line([P(x, FALL_Z - 4), P(x + 0.2, FALL_Z + 1)], fill=(240, 248, 255), width=5)
d.ellipse([P(POOL[0] - 3, POOL[1] - 1.5), P(POOL[0] + 3, POOL[1] + 2.5)], fill=(230, 240, 250, 180))

# roads
ROAD_COL = {"cobble": ((196, 180, 146), (150, 132, 100)), "dirt": ((206, 184, 140), (168, 144, 104)),
            "track": ((214, 196, 156), (176, 156, 116)), "stair": ((190, 186, 176), (120, 116, 108))}
for k, (kind, half, _) in ROADS.items():
    poly = ROAD_S[k]
    fill, edge = ROAD_COL[kind]
    d.line([P(*p) for p in poly], fill=edge, width=int((half * 2 + 0.6) * S), joint="curve")
for k, (kind, half, _) in ROADS.items():
    poly = ROAD_S[k]
    fill, edge = ROAD_COL[kind]
    d.line([P(*p) for p in poly], fill=fill, width=int(half * 2 * S), joint="curve")
    if kind == "stair":
        sl = ROAD_L[k]
        s = 0.0
        while s < sl[-1]:
            p, t = at(poly, sl, s)
            nx, nz = -t[1], t[0]
            d.line([P(p[0] - nx * half, p[1] - nz * half), P(p[0] + nx * half, p[1] + nz * half)], fill=edge, width=3)
            s += 0.8
# the square
sx, sz, sr = SQUARE
d.ellipse([P(sx - sr - 0.4, sz - sr - 0.4), P(sx + sr + 0.4, sz + sr + 0.4)], fill=(150, 132, 100))
d.ellipse([P(sx - sr, sz - sr), P(sx + sr, sz + sr)], fill=(200, 186, 156))
for rr in (sr * 0.75, sr * 0.45):
    d.ellipse([P(sx - rr, sz - rr), P(sx + rr, sz + rr)], outline=(180, 164, 132), width=3)
d.ellipse([P(sx - FOUNTAIN_R, sz - FOUNTAIN_R), P(sx + FOUNTAIN_R, sz + FOUNTAIN_R)], fill=(150, 150, 160), outline=(90, 90, 100), width=4)
d.ellipse([P(sx - 1.4, sz - 1.4), P(sx + 1.4, sz + 1.4)], fill=(120, 176, 220))
TENT_COL = [(200, 60, 60), (60, 120, 200), (230, 190, 60), (70, 150, 90), (200, 110, 170), (240, 240, 230)]
for x, z, k in tents:
    d.rectangle([P(x - 1.5, z - 1.5), P(x + 1.5, z + 1.5)], fill=TENT_COL[k], outline=(60, 40, 30), width=3)
    d.line([P(x - 1.5, z), P(x + 1.5, z)], fill=(255, 255, 255, 200), width=2)
# bridges
for a, b, wdt, kind in BRIDGES:
    ang = math.atan2(b[1] - a[1], b[0] - a[0])
    nx, nz = -math.sin(ang) * wdt / 2, math.cos(ang) * wdt / 2
    poly = [(a[0] + nx, a[1] + nz), (b[0] + nx, b[1] + nz), (b[0] - nx, b[1] - nz), (a[0] - nx, a[1] - nz)]
    col = (170, 166, 156) if kind == "stone" else (150, 110, 70)
    d.polygon([P(*p) for p in poly], fill=col, outline=(70, 60, 50))
    d.line([P(*poly[0]), P(*poly[1])], fill=(70, 60, 50), width=6)
    d.line([P(*poly[2]), P(*poly[3])], fill=(70, 60, 50), width=6)
# lanterns along the main roads
for k in LANTERN_ROADS:
    poly, sl = ROAD_S[k], ROAD_L[k]
    s, side = 4.0, 1
    while s < sl[-1] - 2:
        p, t = at(poly, sl, s)
        off = ROADS[k][1] + 0.8
        x, z = p[0] - t[1] * off * side, p[1] + t[0] * off * side
        d.ellipse([P(x - 1.6, z - 1.6), P(x + 1.6, z + 1.6)], fill=(255, 214, 90, 90))
        d.ellipse([P(x - 0.45, z - 0.45), P(x + 0.45, z + 0.45)], fill=(255, 200, 60), outline=(90, 60, 20))
        s += 11.0
        side = -side
for k in range(10):   # round the square
    a = math.radians(k * 36 + 18)
    x, z = sx + math.cos(a) * (sr - 0.8), sz + math.sin(a) * (sr - 0.8)
    d.ellipse([P(x - 1.6, z - 1.6), P(x + 1.6, z + 1.6)], fill=(255, 214, 90, 90))
    d.ellipse([P(x - 0.45, z - 0.45), P(x + 0.45, z + 0.45)], fill=(255, 200, 60), outline=(90, 60, 20))

# trees (shadow, then crown)
for x, z, r, pine in sorted(trees, key=lambda t: t[1]):
    d.ellipse([P(x - r + 0.6, z - r + 0.8), P(x + r + 0.6, z + r + 0.8)], fill=(40, 60, 30, 90))
for x, z, r, pine in sorted(trees, key=lambda t: t[1]):
    col = (52, 96, 64) if pine else (78, 128, 66)
    d.ellipse([P(x - r, z - r), P(x + r, z + r)], fill=col, outline=(36, 66, 40))
    d.ellipse([P(x - r * 0.5, z - r * 0.6), P(x + r * 0.1, z - r * 0.1)], fill=tuple(min(255, c + 26) for c in col))

# buildings: shadow, body, roof ridge
for nm, c, col, kind in placed:
    d.polygon([P(x + 0.9, z + 1.1) for x, z in c], fill=(40, 40, 30, 110))
for nm, c, col, kind in placed:
    d.polygon([P(*p) for p in c], fill=col, outline=(46, 32, 26))
    mid1 = ((c[0][0] + c[3][0]) / 2, (c[0][1] + c[3][1]) / 2)
    mid2 = ((c[1][0] + c[2][0]) / 2, (c[1][1] + c[2][1]) / 2)
    d.line([P(*mid1), P(*mid2)], fill=tuple(int(v * 0.7) for v in col), width=4)
    if nm == "Town Hall":   # the tower
        tx, tz = c[1]
        d.rectangle([P(tx - 4.6, tz + 0.4), P(tx - 0.4, tz + 4.6)], fill=(90, 60, 110), outline=(46, 32, 26), width=4)
        d.ellipse([P(tx - 3.6, tz + 1.4), P(tx - 1.4, tz + 3.6)], fill=(230, 210, 150))
    if nm == "Church":      # the bell tower at its far end
        tx, tz = (c[0][0] + c[1][0]) / 2, (c[0][1] + c[1][1]) / 2
        d.ellipse([P(tx - 2.6, tz - 2.6), P(tx + 2.6, tz + 2.6)], fill=(205, 200, 180), outline=(46, 32, 26), width=4)
    if nm == "Prior Ruins":  # broken walls and the pillar stump
        for i in range(4):
            a, b = c[i], c[(i + 1) % 4]
            for t0 in (0.0, 0.55):
                p0 = (a[0] + (b[0] - a[0]) * t0, a[1] + (b[1] - a[1]) * t0)
                p1 = (a[0] + (b[0] - a[0]) * (t0 + 0.3), a[1] + (b[1] - a[1]) * (t0 + 0.3))
                d.line([P(*p0), P(*p1)], fill=(80, 74, 66), width=9)
        mx, mz = sum(p[0] for p in c) / 4, sum(p[1] for p in c) / 4
        d.ellipse([P(mx - 1.6, mz - 1.6), P(mx + 1.6, mz + 1.6)], fill=(200, 190, 150), outline=(80, 74, 66), width=4)
# the gate: two towers, an arch, wall stubs
gx, gz = GATE
d.line([P(gx, gz - 18), P(gx, gz - 4)], fill=(120, 110, 98), width=int(1.6 * S))
d.line([P(gx, gz + 4), P(gx, gz + 18)], fill=(120, 110, 98), width=int(1.6 * S))
for oz in (-3.6, 3.6):
    d.rectangle([P(gx - 2.2, gz + oz - 2.2), P(gx + 2.2, gz + oz + 2.2)], fill=(150, 140, 126), outline=(60, 50, 40), width=4)
    d.rectangle([P(gx + 2.2, gz + oz - 0.4), P(gx + 3.8, gz + oz + 0.4)], fill=(40, 70, 160))   # banners
d.line([P(gx, gz - 1.4), P(gx, gz + 1.4)], fill=(60, 50, 40), width=8)
# the airship port: mast, deck, the ship moored
mx, mz = AIRSHIP["mast"]
dx, dz, dw, dd, dy = AIRSHIP["deck"]
d.polygon([P(*p) for p in rect(dx, dz, dw, dd, dy)], fill=(150, 110, 70), outline=(70, 50, 30))
shx, shz, shl, shw, shy = AIRSHIP["ship"]
a = math.radians(-shy)
pts = []
for k in range(40):
    t = k / 40 * math.tau
    lx, lz = math.cos(t) * shl / 2, math.sin(t) * shw / 2
    pts.append(P(shx + lx * math.cos(a) - lz * math.sin(a), shz + lx * math.sin(a) + lz * math.cos(a)))
d.polygon(pts, fill=(196, 180, 150, 220), outline=(90, 70, 50))
d.line([P(mx, mz), P(shx - shl * 0.35 * math.cos(a), shz - shl * 0.35 * math.sin(a))], fill=(60, 40, 30), width=3)
d.ellipse([P(mx - 1.6, mz - 1.6), P(mx + 1.6, mz + 1.6)], fill=(110, 80, 60), outline=(40, 30, 20), width=4)

# the walkable area (proposed) and today's walls, for scale
def dashed_rect(r, col, width, dash=3.0):
    x0, x1, z0, z1 = r
    for (ax, az), (bx, bz) in [((x0, z0), (x1, z0)), ((x1, z0), (x1, z1)), ((x1, z1), (x0, z1)), ((x0, z1), (x0, z0))]:
        L = math.hypot(bx - ax, bz - az)
        n = int(L / dash)
        for i in range(0, n, 2):
            t0, t1 = i / n, min(1, (i + 1) / n)
            d.line([P(ax + (bx - ax) * t0, az + (bz - az) * t0), P(ax + (bx - ax) * t1, az + (bz - az) * t1)], fill=col, width=width)


x0, x1, z0, z1 = PLAY
SHADE = (60, 50, 40, 70)      # the backdrop outside the walkable area: seen, not walked
d.rectangle([P(VIEW[0], VIEW[2]), P(VIEW[1], z0)], fill=SHADE)
d.rectangle([P(VIEW[0], z1), P(VIEW[1], VIEW[3])], fill=SHADE)
d.rectangle([P(VIEW[0], z0), P(x0, z1)], fill=SHADE)
d.rectangle([P(x1, z0), P(VIEW[1], z1)], fill=SHADE)
d.rectangle([P(x0, z0), P(x1, z1)], outline=(30, 90, 200, 255), width=8)
dashed_rect(PLAY_NOW, (210, 40, 40, 230), 7)
d.text(P(PLAY_NOW[0] + 1, PLAY_NOW[2] - 3.4), "today's walls (94 x 72 m)", fill=(190, 30, 30), font=F_M)

# camera views at the square
d.polygon([P(*p) for p in CAM_NOW], outline=(210, 40, 40, 230), width=6)
d.polygon([P(*p) for p in CAM_NEW], fill=(30, 90, 200, 40), outline=(30, 90, 200, 255), width=6)
px_, pz_ = PLAYER_AT
d.polygon([P(px_, pz_ - 1.6), P(px_ + 1.2, pz_ + 1.0), P(px_ - 1.2, pz_ + 1.0)], fill=(30, 90, 200), outline=(255, 255, 255), width=3)

# labels
def label(x, z, text, f, col=(30, 24, 20), bg=(255, 250, 235, 200)):
    bb = d.textbbox((0, 0), text, font=f)
    w, h = bb[2] - bb[0], bb[3] - bb[1]
    X, Z = P(x, z)
    d.rounded_rectangle([X - w / 2 - 8, Z - h / 2 - 6, X + w / 2 + 8, Z + h / 2 + 10], radius=8, fill=bg)
    d.text((X - w / 2, Z - h / 2), text, fill=col, font=f)


label((TAVERN[0] + TAVERN[1]) / 2, TAVERN[2] - 3.5, "GUILD TAVERN (stays put)", F_M, (120, 20, 20))
label(-66, -46, "Prior Ruins on the ridge", F_M)
label(-30, -18, "cemetery", F_S)
label(66, -66, "Church on its hill", F_M)
label(52, -46, "stair", F_S)
label(36, -21, "Town hall + tower", F_S)
label(17, -60, "waterfall", F_S)
label(30, -66, "sawmill", F_S)
label(6, -36, "watermill", F_S)
label(9, 18, "stone bridge", F_S)
label(-2, -28.5, "footbridge", F_S)
label(14, -1.5, "smithy", F_S)
label(60, 21, "pottery", F_S)
label(101, 22, "town gate", F_S)
label(80, 76, "airship port", F_M)
label(-35, 56, "the guild's walled fields", F_S)
label(-52, -3, "orchard", F_S)
label(32, 88, "farmland", F_S)
label(9, 87, "farmstead", F_S)
label(94, -34, "pasture", F_S)
label(54, 27.5, "orchard", F_S)
label(px_ - 2, pz_ + 19, "the camera's view: now (red) vs proposed (blue)", F_S, (20, 50, 140))
for n, x, z, nm in DISTRICTS:
    X, Z = P(x, z)
    d.ellipse([X - 26, Z - 26, X + 26, Z + 26], fill=(30, 30, 30, 200), outline=(255, 255, 255), width=4)
    t = str(n)
    bb = d.textbbox((0, 0), t, font=F_L)
    d.text((X - (bb[2] - bb[0]) / 2, Z - (bb[3] - bb[1]) / 2 - 6), t, fill=(255, 255, 255), font=F_L)

# north arrow + scale bar
X, Z = P(VIEW[1] - 8, VIEW[2] + 9)
d.polygon([(X, Z - 70), (X + 24, Z), (X, Z - 14), (X - 24, Z)], fill=(40, 40, 40))
d.text((X - 12, Z + 4), "N", fill=(40, 40, 40), font=F_L)
X0, Z0 = P(VIEW[1] - 62, VIEW[3] - 6)
for i in range(5):
    d.rectangle([X0 + i * 10 * S, Z0, X0 + (i + 1) * 10 * S, Z0 + 16], fill=(40, 40, 40) if i % 2 == 0 else (250, 250, 250), outline=(40, 40, 40))
for i in range(6):
    t = "%d m" % (i * 10) if i == 5 else str(i * 10)
    d.text((X0 + i * 10 * S - 8, Z0 - 32), t, fill=(40, 40, 40), font=F_S)

# side panel
X = W + 40
d.rectangle([W, 0, W + PANEL, H], fill=(250, 244, 228))
d.line([W, 0, W, H], fill=(120, 100, 80), width=6)
yy = 40
d.text((X, yy), "Town v2: layout sketch", fill=(40, 30, 20), font=F_T)
yy += 74
d.text((X, yy), "Plan 11_TOWN_LAYOUT_PLAN.md, 2026-11-30. Not built.", fill=(90, 80, 70), font=F_S)
yy += 34
d.text((X, yy), "Drawn by tools/exterior/town_v2_sketch.py", fill=(90, 80, 70), font=F_S)
yy += 60
d.text((X, yy), "Districts", fill=(40, 30, 20), font=F_XL)
yy += 56
KEY = {1: "Tavern Hill: the tavern where it is, its yard,\n    walled fields and an orchard; an open meadow\n    looks down on the town",
       2: "Ruin Ridge: the Prior Ruins on a rocky ridge,\n    a track past the cemetery (landmark 1)",
       3: "The river: wider, winding, a waterfall in the\n    north, a stone bridge, a footbridge",
       4: "Market square: r 12 m (today 7), fountain,\n    coloured tents, the town hall on its north side",
       5: "Mill quarter: smithy, watermill, sawmill",
       6: "North lane: homes with gardens, up to the stair",
       7: "Church Hill: the church up a long stair\n    (landmark 2)",
       8: "East road: homes thinning out to the gate",
       9: "South fields: hedged fields, the farmstead",
       10: "Airship bluff: mooring mast, deck, the ship\n    (Raphael's wish of 2026-11-04)"}
for n, txt in KEY.items():
    d.ellipse([X, yy + 2, X + 40, yy + 42], fill=(30, 30, 30), outline=(255, 255, 255), width=3)
    t = str(n)
    bb = d.textbbox((0, 0), t, font=F_M)
    d.text((X + 20 - (bb[2] - bb[0]) / 2, yy + 6), t, fill=(255, 255, 255), font=F_M)
    d.multiline_text((X + 56, yy + 4), txt, fill=(40, 30, 20), font=F_S, spacing=6)
    yy += 32 * (txt.count("\n") + 1) + 22
yy += 20
d.text((X, yy), "Numbers (now -> proposed)", fill=(40, 30, 20), font=F_XL)
yy += 56
rows = [
    ("Walkable area", "6,800 m2 -> %s m2 (x%.1f)" % (format(int(STATS["area_new"]), ","), STATS["area_new"] / STATS["area_now"])),
    ("Houses", "16 -> %d (all 12 kit variants)" % STATS["houses"]),
    ("Other buildings", "4 -> %d" % (STATS["special"] + 3)),
    ("Nearest house (median)", "2.7 m -> %.1f m" % STATS["gap_median"]),
    ("Town footprint", "0.23 ha -> %.2f ha" % STATS["town_ha"]),
    ("Buildings per hectare", "87 -> %d" % round(STATS["per_ha"])),
    ("Square", "r 7 m -> r 12 m"),
    ("Door to square", "%d m -> %d m (%d s walking)" % (43, round(STATS["door_square"]), round(STATS["door_square"] / 5))),
    ("Square to church / gate", "%d m / %d m" % (round(STATS["square_church"]), round(STATS["square_gate"]))),
    ("Square to airship", "%d m" % round(STATS["square_airship"])),
    ("Door to the ruins", "%d m" % round(STATS["door_ruins"])),
]
for a, b in rows:
    d.text((X, yy), a, fill=(90, 80, 70), font=F_S)
    d.text((X + 300, yy), b, fill=(40, 30, 20), font=F_S)
    yy += 36
yy += 26
d.text((X, yy), "Legend", fill=(40, 30, 20), font=F_XL)
yy += 56
LEG = [((196, 180, 146), "cobbled road (lanterns: yellow dots)"), ((206, 184, 140), "dirt lane / track"),
       ((92, 148, 196), "river, pool, waterfall"), ((176, 196, 132), "the tavern's plateau (y 0)"),
       ((160, 184, 122), "the valley (y -3)"), ((150, 150, 128), "hills: ridge +8, church +5, bluff +3"),
       ((168, 150, 80), "fields (grey edge: stone wall)"), ((52, 96, 64), "forest clumps")]
for col, txt in LEG:
    d.rectangle([X, yy + 4, X + 40, yy + 30], fill=col, outline=(60, 50, 40))
    d.text((X + 56, yy + 2), txt, fill=(40, 30, 20), font=F_S)
    yy += 38
d.line([X, yy + 16, X + 40, yy + 16], fill=(30, 90, 200), width=8)
d.text((X + 56, yy + 2), "proposed walkable area (shaded: backdrop)", fill=(40, 30, 20), font=F_S)
yy += 38
d.line([X, yy + 16, X + 16, yy + 16], fill=(210, 40, 40), width=7)
d.line([X + 24, yy + 16, X + 40, yy + 16], fill=(210, 40, 40), width=7)
d.text((X + 56, yy + 2), "today's walls", fill=(40, 30, 20), font=F_S)

os.makedirs(os.path.dirname(OUT), exist_ok=True)
img = img.resize((img.width // 2, img.height // 2), Image.LANCZOS)
img = img.quantize(colors=256, method=Image.MEDIANCUT, dither=Image.NONE)   # flat colours: ~0.4 MB, not 1.4
img.save(OUT, optimize=True)
print("wrote", OUT, img.size)
for k, v in STATS.items():
    print("  %-16s %s" % (k, round(v, 1) if isinstance(v, float) else v))
print("  lots refused:", REASONS)
print("  houses by road:", {r: sum(1 for h in houses if h[4] == r) for r in sorted(set(h[4] for h in houses))})
