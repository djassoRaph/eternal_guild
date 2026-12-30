"""Town v2: the spread-out town's plan (documentation/design/11_TOWN_LAYOUT_PLAN.md §3, settled 2026-12-01).

Pure data and geometry, no Blender, no Godot, no files written. Godot frame: x east, y up, z south; metres.
- the numbers: the walls (PLAY), the roads, the river, the hills, the special buildings, the farms;
- h(x, z): the ground (plateau, valley, ridge, hills, river bed, the waterfall's cliff, the rim outside the walls);
- place_town(): the lot placer. Houses face their lane; the gap grows with the distance from the square.
terrain_v2.py writes the ground from h(); gen_town_v2.py writes the scene. Same seed, same town.
"""
import bisect
import json
import math
import os
import random

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..")).replace("\\", "/") + "/"
VK = "res://assets/environment/village_kit/"
NK = "res://assets/environment/nature_kit/"
SEED = 1130

# ================================================================ the plan
VALLEY = -3.0
PLAY = (-95.0, 105.0, -75.0, 85.0)                 # the walls: 200 x 160 m
EXTENT = (-133.0, 143.0, -113.0, 123.0)            # the terrain mesh (the rim outside the walls is seen, not walked)
TAVERN_RECT = (-30.8, -19.4, 5.6, 20.4)            # the guild tavern stays exactly where it is
DOOR = (-20.9, 10.0)
SQUARE = (36.0, 4.0, 12.0)                         # centre x, z, radius
CEMETERY = (-30.0, -18.0, 8.0)                     # kept clear for Story 19.2
OLD_SQUARE = (17.5, 8.0)
CAT_SHIFT = (-2.3, 0.0, -9.9)                      # the cat's stroll (its parent's offset): by the path from the bridge since 2026-12-28, a roof hid it behind the big house
CAT = [(x + CAT_SHIFT[0], z + CAT_SHIFT[2]) for x, z in ((24.2, 16.0), (25.5, 17.3), (26.0, 16.2))]

RIVER = [(16, -120), (16, -100), (16, -88), (16, -75), (15, -63), (11.6, -48), (9.4, -36), (9.0, -25), (7.4, -13), (6.4, -2), (9, 11),
         (6, 26), (-1, 42), (-8, 58), (-12, 74), (-14, 92), (-15, 110), (-15, 130)]
BANK = 2.4
BED = 1.0
WATER_Y = VALLEY - 0.28
POOL = (15.0, -61.5, 7.0)
FALL_TOP = 3.0                                     # the north highland's height over the falls
UPPER_WATER_Y = FALL_TOP - 0.28

BRIDGE = {"x0": 3.0, "x1": 15.0, "z": 12.0, "width": 3.4}
# the mill bridge (Raphael 2026-12-03: the mill house on a wide stone bridge, "the space to let people walk past the house"):
# S_millbridge + S_millhouse (tools/blender/village_kit/export_bridge.py has the same numbers)
MILLBRIDGE = {"x0": -1.5, "x1": 19.5, "z": -25.0, "width": 5.2, "deck": 1.7, "flat": 4.0}
MILL_HOUSE = (9.0, MILLBRIDGE["z"] - 2.6 - 3.3)    # on its platform north of the road, its door to the road

# name: (kind, half width, control points). Kinds: cobble, dirt, track.
ROADS = {
    "tavern_road": ("cobble", 1.6, [DOOR, (-15.0, 10.6), (-10.2, 12.0), (-3.6, 13.4), (0.2, 13.0), (3.0, 12.0), (9.0, 12.0), (15.0, 12.0), (21, 9.8), (25.5, 7.5)]),
    "main_east": ("cobble", 1.6, [(47.5, 4.5), (58, 7), (70, 4), (82, 6), (94, 5), (104, 5), (118, 4), (142, 2)]),
    "north_lane": ("dirt", 1.3, [(31, -7), (28, -18), (31, -30), (38, -39), (47, -41), (51, -43)]),
    "church_stair": ("track", 1.2, [(51, -43), (56, -47), (60, -50), (63, -53)]),
    "mill_lane": ("dirt", 1.2, [(28, -18), (24.5, -24), (23.5, -31), (24, -40), (24.5, -49), (26, -56)]),
    "east_loop": ("dirt", 1.2, [(58, 7), (64, -6), (63, -20), (56, -31), (47, -41)]),
    "south_lane": ("dirt", 1.3, [(37, 15.8), (35, 28), (39, 40), (48, 49), (60, 53), (68, 57), (76, 61)]),
    "east_south": ("dirt", 1.2, [(82, 6), (81, 22), (74, 38), (63, 53.5)]),
    "back_lane": ("dirt", 1.1, [(70, 4), (71.5, 16), (67, 25)]),
    "pasture_lane": ("dirt", 1.1, [(64, -6), (74, -10), (82, -13)]),
    "river_lane": ("dirt", 1.1, [(17, 11.6), (17.5, 22), (21, 34), (26, 45.5)]),
    "farm_track": ("track", 1.0, [(39, 40), (26, 45.5), (15, 51.6), (9.6, 58.0), (9.3, 66.5)]),
    "ruin_track": ("track", 1.1, [(-22.5, 5.0), (-18.5, -8), (-18.5, -20), (-25, -31), (-39, -37), (-51, -43), (-62, -52)]),
    "river_path": ("track", 1.0, [(-1.5, 13.4), (-2.6, 2), (-2.8, -12), (-4.6, -18), (-5.0, -22.0), (-3.4, -24.2), (-0.5, -24.5), (4, -24.4), (9, -24.4), (14, -24.4), (19, -24.5), (24.0, -25.2)]),
    "field_track": ("track", 1.0, [(-21.0, 8.8), (-18.6, 16), (-19.2, 25), (-20.2, 37), (-20.4, 46)]),
}
LAMP_ROADS = ["tavern_road", "main_east"]

HILLS = {   # name: (cx, cz, rx, rz, top y, width of the slope as a share of the radius)
    "ruin_ridge": (-70.0, -60.0, 34.0, 24.0, 8.0, 0.62),
    "church_hill": (64.0, -55.0, 21.0, 15.0, VALLEY + 5.0, 0.72),
    "airship_bluff": (84.0, 63.0, 19.0, 14.0, VALLEY + 3.0, 0.60),
}
RIDGE_CLIFF = (-25.0, 75.0)                        # the ridge's south-east face, degrees (x to z): a rock wall
MAX_GRADE = math.tan(math.radians(24.0))
GRADED = {"ruin_track": 24.0, "church_stair": 15.0, "south_lane": 10.0, "pasture_lane": 8.0}

# The tavern's terrace (2026-12-24, toward "Town 2", the redraw Raphael picked): a dry-stone wall holds the plateau's edge
# in two bulges, a stair goes down between them to the bridge. TERRACE: the line the ground drops at, north to south (z
# grows along it); it fades into the old 5 m slope at both ends. The stair replaces the graded road there.
TERRACE = [(-11.0, -9.5), (-7.2, -7.0), (-5.4, -2.0), (-5.5, 4.0), (-7.6, 8.2), (-9.7, 10.2), (-9.6, 14.0), (-7.4, 16.6), (-6.2, 21.0), (-7.8, 26.0), (-11.5, 28.6)]
TERRACE_DROP = 0.9                                  # metres the ground takes to fall, hidden inside the wall
WALL = (1.0, 1.28)                                  # the wall's outer face past the line: at its top, at its foot
STAIR = ((-10.2, 12.0), (-3.6, 13.4), 1.55, 16)     # top, foot, half width, steps
# fences that close nothing: name -> points (terrain_v2.py builds them like the pastures')
YARD_FENCES = {
    "bee_yard": [(-17.2, 23.6), (-16.2, 27.6), (-12.6, 30.4), (-10.6, 34.6), (-11.4, 40.0)],
    "north_yard": [(-24.0, -3.4), (-29.0, -4.4), (-34.5, -3.0), (-39.6, -5.6)],
}

# fixed kit buildings: name -> (asset, x, z, yaw degrees); the mill house stands on its bridge (MILL_HOUSE)
SPECIALS = {
    "Smithy": ("S_smithy", 18.8, -5.0, 90.0),
    "Pottery": ("S_pottery", 60.5, 15.2, 180.0),
}
BIG_HOUSES = [   # hand-placed on the square and the main road: (asset, x, z, yaw degrees)
    ("H12", 47.9, 21.4, 216.0),
    ("H07", 27.9, 22.0, 155.0),
    ("H04", 79.0, -3.6, 4.0),
    ("H09", 42.0, -30.2, 280.0),
]
FARM_BUILDINGS = {   # in node Farms; must fit. name -> (asset, x, z, yaw degrees)
    "Barn": ("S_barn", 7.0, 75.9, 180.0),
    "CartShed": ("S_cartshed", 80.0, -18.8, 0.0),
    "Garden": ("S_garden", -26.0, 26.4, 0.0),
    "HopYard1": ("S_hopyard", -25.5, 34.8, 0.0),
    "HopYard2": ("S_hopyard", -33.4, 34.8, 0.0),
}
FARM_HOUSES = [("H06", 3.4, 64.0, 90.0), ("H03", 89.8, 13.6, 200.0), ("H11", 70.0, -17.0, 20.0)]
# farm fields: name -> (polygon, crop, row angle degrees, edge, gate edge index, gate at 0..1 along it)
FIELDS = {
    "guild_wheat": ([(-54, 25), (-39.5, 24.5), (-39, 50), (-53, 52)], "wheat", 90, "wall", 1, 0.5),
    "guild_rows": ([(-36.5, 41), (-23, 40.5), (-22.6, 51.5), (-36.5, 52)], "cabbage", 0, "wall", 1, 0.35),
    "south_wheat": ([(12.8, 57.8), (25, 52), (30, 62), (14.4, 69.5)], "wheat", -28, "hedge", 0, 0.5),
    "south_rows": ([(29.5, 64), (44, 56.5), (54, 70), (37, 79.5)], "cabbage", 26, "hedge", 0, 0.5),
    "south_fallow": ([(17, 73), (28, 67.5), (34, 79), (19, 80.5)], "plough", -22, "fence", 3, 0.4),
    "east_wheat": ([(87, 23.5), (101, 22), (102, 41), (89, 44)], "wheat", 90, "fence", 3, 0.6),
}
PASTURES = {"east_pasture": ([(85.5, -32), (101, -30), (101, -7), (87, -5.5)], "fence", 3, 0.4)}
ORCHARDS = [(-64.0, -44.0, 2.0, 22.0, 5.0), (48.5, 60.0, 30.0, 42.5, 4.2)]      # x0, x1, z0, z1, step
HAY = [(91, -24, 20), (95, -18, 70), (92.5, -12, 140), (97.5, -26, 100), (21, 58.5, 30), (26, 60, 80), (-42.5, 56, 15),
       (-46, 57.5, 60), (12.5, 83, 10), (84.4, -24.6, 35)]                                        # x, z, yaw degrees
WAGONS = [(13.0, 71.0, 35), (76.4, -23.6, 100), (-16.0, 42.4, 70), (45.4, -6.5, 60)]
HAYSTACKS = [(-15.6, 37.2, 0, 1.0), (-13.4, 39.6, 80, 0.86), (-33.4, -7.2, 30, 1.05), (-37.0, -9.4, 200, 0.9), (-39.4, -7.6, 120, 1.0), (92.6, -20.6, 40, 1.0),
             (96.4, -15.0, 10, 0.85), (27.0, 57.0, 0, 1.0), (57.4, 24.6, 0, 0.8)]                    # x, z, yaw degrees, scale
BEEHIVES = [(-15.4, 31.4, 30), (-13.7, 33.2, 50), (-15.3, 34.0, 20), (-28.4, 21.9, 60)]
JETTY = 18.2                                       # z along the river; it stands on the west bank, below the bridge
ROWBOAT = (22.6, -2.9, -14)                         # z, metres off the river's middle, yaw degrees off the stream
LANDMARKS = [   # the town's own landmarks, Spellcast3D models (art batch 03, 2026-12-07; their two drawn sides face +X/+Z,
    # the town camera's): name, res, x, z, yaw degrees, scale. Houses keep clear of them (lot_problem).
    ("PriorRuins", "res://assets/environment/custom/e30_prior_chapel_seed1_spellcast.gltf", -67.0, -58.0, 0.0, 1.0),   # E30
    ("Church", "res://assets/environment/custom/e5_church_spellcast.gltf", 64.5, -62.0, 0.0, 1.0),          # E5, its door to the stair
    ("TownHall", "res://assets/environment/custom/e27_town_hall_v1_spellcast.gltf", 39.0, -15.0, -90.0, 1.0),   # E27, door to the square
    ("TownGate", "res://assets/environment/custom/e17_town_gate_spellcast.gltf", 101.0, 5.5, 90.0, 1.0),    # E17, at the east wall, the road through it
]
# 2026-12-11 (Raphael, at the Prior chapel: "why is there a shadow under it? maybe we need to lower it down"): the
# chapel stands on a rock plinth that narrows below, like a floating island; its grass top is 2.5-2.7 m up (2.2 at its
# lowest edge). Sunk by this many metres, its top meets the ridge and the undercut and its shadow go under the ground.
# The other three go straight down to the ground. Test 9 (the seated check) reads the same number (SUNK_LANDMARKS).
LANDMARK_SINK = {"PriorRuins": 2.4}
TENTS = 6
_TR = 32.726                                      # the terrace's stair made the tavern road 27 cm shorter: the same lots as before it
LOTS = [   # road, side (+1 left of travel, -1 right), from/to metres along it, gap near the square/far, which houses
    ("tavern_road", 1, _TR, _TR + 17, (2.6, 3.5), "big"),
    ("tavern_road", -1, _TR, _TR + 17, (2.6, 3.5), "big"),
    ("river_lane", 1, 2, 36, (4.0, 7.0), "mid"),
    ("river_lane", -1, 2, 36, (4.0, 7.0), "mid"),
    ("main_east", 1, 2, 50, (3.5, 9.0), "big"),
    ("main_east", -1, 2, 50, (3.5, 9.0), "big"),
    ("north_lane", 1, 4, 46, (4.0, 8.0), "mid"),
    ("north_lane", -1, 4, 46, (4.0, 8.0), "mid"),
    ("east_loop", 1, 4, 52, (6.0, 10.0), "small"),
    ("east_loop", -1, 4, 52, (6.0, 10.0), "small"),
    ("south_lane", 1, 4, 44, (5.0, 9.0), "mid"),
    ("south_lane", -1, 4, 44, (5.0, 9.0), "mid"),
    ("east_south", 1, 6, 44, (8.0, 13.0), "small"),
    ("east_south", -1, 6, 44, (8.0, 13.0), "small"),
    ("back_lane", 1, 4, 24, (6.0, 9.0), "small"),
    ("back_lane", -1, 4, 24, (6.0, 9.0), "small"),
    ("pasture_lane", 1, 2, 20, (6.0, 9.0), "small"),
    ("mill_lane", 1, 8, 36, (7.0, 10.0), "small"),
]
RING_HOUSES = 9
# the woods: centre x, z, radius, kind (P firs, T firs and a few round trees, B round trees). 2026-12-24, toward Town 2: mostly firs,
# and nothing tall in front of the tavern's terrace.
CLUMPS = [(-82, -28, 13, "P"), (-84, 2, 11, "P"), (-84, 30, 11, "T"), (-80, 62, 15, "T"), (-58, 72, 13, "T"), (-36, 70, 10, "T"), (-69, 8, 6, "P"),
          (-72, 46, 8, "P"), (-50, -8, 7, "P"), (-42, -30, 7, "P"), (-12, -32, 7, "P"), (-10, -54, 11, "P"), (-32, -62, 12, "P"), (-9, -16, 4, "P"),
          (-84, -66, 12, "P"), (-58, -70, 9, "P"), (-82, -48, 8, "P"), (30, -66, 8, "P"), (44, -62, 9, "P"), (84, -52, 12, "P"), (97, -58, 9, "P"),
          (98, -40, 7, "P"), (76, -34, 6, "T"), (52, -14, 4, "B"), (64, 34, 5, "B"), (97, 56, 9, "T"), (92, 74, 11, "T"), (66, 76, 9, "T"),
          (-14, 60, 9, "T"), (-24, 78, 8, "P"), (30, 46, 3, "B"), (100, -2, 5, "T"), (56, 62, 4, "B"), (84, 34, 4, "B"), (-1, 74, 5, "T"),
          (-45, 8, 4, "P"), (46, 66, 3, "B"), (-40, -3, 4, "P"), (2, -44, 5, "P"), (-5, -40, 5, "P")]
HOUSES_MAX = 31
HOUSES = {  # name: (w, d, floors) of the walls; front = +Z local (as gen_town.py)
    "H01": (4, 4, 2), "H02": (4, 6, 2), "H03": (6, 6, 1), "H04": (6, 8, 2), "H05": (8, 10, 3), "H06": (4, 6, 1),
    "H07": (6, 6, 2), "H08": (4, 8, 2), "H09": (8, 8, 2), "H10": (6, 10, 2), "H11": (4, 4, 1), "H12": (6, 8, 3),
}
POOLS = {"big": ["H05", "H12", "H04", "H09", "H10", "H07", "H02"], "mid": ["H02", "H04", "H07", "H08", "H01", "H10", "H03"],
         "small": ["H01", "H03", "H06", "H11", "H08", "H02"]}
ROOFS = [(0.62, 0.40, 0.46), (0.40, 0.50, 0.72), (0.70, 0.32, 0.28), (0.80, 0.62, 0.30), (0.42, 0.56, 0.40),
         (0.52, 0.42, 0.66), (0.36, 0.58, 0.58), (0.44, 0.44, 0.48)]


# ================================================================ geometry
def clamp01(t):
    return 0.0 if t < 0.0 else 1.0 if t > 1.0 else t


def smooth(t):
    t = clamp01(t)
    return t * t * (3.0 - 2.0 * t)


def lerp(a, b, t):
    return a + (b - a) * t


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
    out.append(tuple(map(float, pts[-1])))
    return out


def arclen(poly):
    s = [0.0]
    for a, b in zip(poly, poly[1:]):
        s.append(s[-1] + math.dist(a, b))
    return s


def at(poly, sl, s):
    """The point and the direction at arc length s."""
    i = min(max(bisect.bisect_left(sl, s), 1), len(poly) - 1)
    a, b = poly[i - 1], poly[i]
    t = clamp01((s - sl[i - 1]) / max(1e-6, sl[i] - sl[i - 1]))
    L = max(1e-6, math.dist(a, b))
    return (lerp(a[0], b[0], t), lerp(a[1], b[1], t)), ((b[0] - a[0]) / L, (b[1] - a[1]) / L)


def near_poly(x, z, poly):
    """(distance, arc-length index + fraction) of the nearest point on a polyline."""
    best, where = 1e9, 0.0
    for i in range(len(poly) - 1):
        ax, az = poly[i]
        bx, bz = poly[i + 1]
        dx, dz = bx - ax, bz - az
        L2 = dx * dx + dz * dz
        t = 0.0 if L2 == 0 else clamp01(((x - ax) * dx + (z - az) * dz) / L2)
        d = math.hypot(x - ax - t * dx, z - az - t * dz)
        if d < best:
            best, where = d, i + t
    return best, where


def dist_poly(x, z, poly):
    return near_poly(x, z, poly)[0]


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


def near_polygon(x, z, poly, m):
    return in_poly(x, z, poly) or dist_poly(x, z, list(poly) + [poly[0]]) < m


def in_rect(x, z, r, m=0.0):
    return r[0] - m <= x <= r[1] + m and r[2] - m <= z <= r[3] + m


class Rect:
    """An oriented rectangle on the ground: local x0..x1, z0..z1 about (x, z), turned by yaw (Godot: local -> world
    wx = c*lx + s*lz, wz = -s*lx + c*lz)."""
    def __init__(self, x, z, yaw, x0, x1, z0, z1):
        self.x, self.z, self.yaw = x, z, yaw
        self.x0, self.x1, self.z0, self.z1 = x0, x1, z0, z1

    def to_world(self, lx, lz):
        c, s = math.cos(self.yaw), math.sin(self.yaw)
        return self.x + c * lx + s * lz, self.z - s * lx + c * lz

    def to_local(self, px, pz):
        c, s = math.cos(self.yaw), math.sin(self.yaw)
        dx, dz = px - self.x, pz - self.z
        return c * dx - s * dz, s * dx + c * dz

    def corners(self):
        return [self.to_world(a, b) for a, b in ((self.x0, self.z0), (self.x1, self.z0), (self.x1, self.z1), (self.x0, self.z1))]

    def contains(self, px, pz, m=0.0):
        lx, lz = self.to_local(px, pz)
        return self.x0 - m <= lx <= self.x1 + m and self.z0 - m <= lz <= self.z1 + m

    def outside(self, px, pz):
        """How far (metres) a point is outside the rectangle; 0 inside."""
        lx, lz = self.to_local(px, pz)
        return math.hypot(max(self.x0 - lx, 0.0, lx - self.x1), max(self.z0 - lz, 0.0, lz - self.z1))

    def edge_points(self, step=0.6):
        pts = []
        cs = self.corners()
        for (ax, az), (bx, bz) in zip(cs, cs[1:] + cs[:1]):
            n = max(1, int(math.hypot(bx - ax, bz - az) / step))
            pts += [(ax + (bx - ax) * t / n, az + (bz - az) * t / n) for t in range(n)]
        return pts + [(self.x, self.z)]


def overlap(a, b, gap):
    ra, rb = (math.hypot(max(abs(r.x0), abs(r.x1)), max(abs(r.z0), abs(r.z1))) for r in (a, b))
    if math.hypot(a.x - b.x, a.z - b.z) > ra + rb + 1.5 * gap:
        return False
    axes = []
    for r in (a, b):
        c, s = math.cos(r.yaw), math.sin(r.yaw)
        axes += [(c, -s), (s, c)]
    for ax, az in axes:
        pa = [x * ax + z * az for x, z in a.corners()]
        pb = [x * ax + z * az for x, z in b.corners()]
        if max(pa) + gap < min(pb) or max(pb) + gap < min(pa):
            return False
    return True


_BOUNDS = {}


def glb_bounds(res):
    """(lo, hi) of a .gltf's drawn meshes, from its accessors."""
    if res in _BOUNDS:
        return _BOUNDS[res]
    g = json.load(open(ROOT + res[len("res://"):], encoding="utf-8"))
    lo, hi = [1e9] * 3, [-1e9] * 3

    def qm(q):
        x, y, z, w = q
        return [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]

    def walk(i, chain):
        nd = g["nodes"][i]
        chain = chain + [(qm(nd.get("rotation", [0, 0, 0, 1])), nd.get("translation", [0, 0, 0]), nd.get("scale", [1, 1, 1]))]
        if "mesh" in nd and not nd.get("name", "").endswith("colonly"):
            for pr in g["meshes"][nd["mesh"]]["primitives"]:
                a = g["accessors"][pr["attributes"]["POSITION"]]
                for cx in (a["min"][0], a["max"][0]):
                    for cy in (a["min"][1], a["max"][1]):
                        for cz in (a["min"][2], a["max"][2]):
                            p = [cx, cy, cz]
                            for m, t, s in reversed(chain):
                                p = [sum(m[r][c] * p[c] * s[c] for c in range(3)) + t[r] for r in range(3)]
                            for k in range(3):
                                lo[k] = min(lo[k], p[k])
                                hi[k] = max(hi[k], p[k])
        for c in nd.get("children", []):
            walk(c, chain)
    for r in g["scenes"][g.get("scene", 0)]["nodes"]:
        walk(r, [])
    _BOUNDS[res] = (lo, hi)
    return lo, hi


def bounds_rect(res, x, z, yaw):
    lo, hi = glb_bounds(res)
    return Rect(x, z, yaw, lo[0], hi[0], lo[2], hi[2])


def front(res):
    """How far the piece reaches in front of its origin (local +Z, the door side)."""
    return glb_bounds(res)[1][2]


# ================================================================ the river and the roads, sampled
RIVER_S = catmull(RIVER, 0.5)
_RZ = [p[1] for p in RIVER_S]
assert all(b > a for a, b in zip(_RZ, _RZ[1:])), "the river must run north to south"
ROAD_S = {k: catmull(v[2], 0.5) for k, v in ROADS.items()}
ROAD_L = {k: arclen(v) for k, v in ROAD_S.items()}
_ROAD_BOX = {k: (min(p[0] for p in v), max(p[0] for p in v), min(p[1] for p in v), max(p[1] for p in v)) for k, v in ROAD_S.items()}


def stream_x(z):
    i = min(max(bisect.bisect_left(_RZ, z), 1), len(_RZ) - 1)
    a, b = RIVER_S[i - 1], RIVER_S[i]
    return lerp(a[0], b[0], clamp01((z - a[1]) / (b[1] - a[1])))


def river_half(z):
    pond = smooth((z + 50.0) / 18.0) * smooth((-13.0 - z) / 10.0)            # the mill bridge's wide water
    return max(lerp(3.4, 4.4, smooth((z + 25.0) / 40.0)), lerp(3.4, 5.7, pond))


def bridge_y(x, z):
    """The mill bridge's road over the point, or None (the same curve as qbridge.deck_height)."""
    b = MILLBRIDGE
    if not (b["x0"] < x < b["x1"] and abs(z - b["z"]) <= b["width"] / 2):
        return None
    half, d = (b["x1"] - b["x0"]) / 2, abs(x - (b["x0"] + b["x1"]) / 2)
    return VALLEY + b["deck"] * smooth((half - d) / (half - b["flat"]))


def river_d(x, z):
    """Distance from the river's middle, across it (the slant of its course taken out)."""
    sx = (stream_x(z + 0.5) - stream_x(z - 0.5))
    return abs(x - stream_x(z)) / math.sqrt(1.0 + sx * sx)


def river_edge(x, z):
    """Metres outside the water's bed (river and pool); 0 or less is in it."""
    return min(river_d(x, z) - river_half(z), math.hypot(x - POOL[0], z - POOL[1]) - POOL[2])


def road_gap(x, z, m, skip=()):
    """The name of a road whose edge is within m of the point, or ''."""
    for k, poly in ROAD_S.items():
        if k in skip:
            continue
        w = ROADS[k][1] + m
        bx = _ROAD_BOX[k]
        if not (bx[0] - w < x < bx[1] + w and bx[2] - w < z < bx[3] + w):
            continue
        if dist_poly(x, z, poly) < w:
            return k
    return ""


# ================================================================ the ground
PADS = []          # (Rect, y): flat ground under the buildings off the town's flat floor (set by place_town)


def plateau_edge(z):
    base = -6.0 if z < 30 else -6.0 - (z - 30) * 0.4
    base -= 4.0 * math.exp(-((z - 13.0) / 9.0) ** 2)         # room for the road to come down before the bridge
    return base + 1.8 * math.sin(z / 9.0 + 0.7)


TERRACE_S = catmull(TERRACE, 0.35)
_TZ = [p[1] for p in TERRACE_S]
assert all(b > a for a, b in zip(_TZ, _TZ[1:])), "the terrace line must run north to south"


def terrace_x(z):
    i = min(max(bisect.bisect_left(_TZ, z), 1), len(_TZ) - 1)
    a, b = TERRACE_S[i - 1], TERRACE_S[i]
    return lerp(a[0], b[0], clamp01((z - a[1]) / (b[1] - a[1])))


def terrace_k(z):
    """1 where the wall stands, 0 where the old slope is, between at the wall's two ends."""
    return smooth((z - TERRACE[0][1]) / 3.0) * smooth((TERRACE[-1][1] - z) / 3.0)


def terrace_d(x, z):
    """Metres outside (+, the valley's side) or inside (-) the terrace line; None far from it."""
    if not (TERRACE[0][1] - 4.0 < z < TERRACE[-1][1] + 4.0 and -16.0 < x < 1.0):
        return None
    d = dist_poly(x, z, TERRACE_S)
    return d if x > terrace_x(z) else -d


def _ramp(x, z):
    """How far down from the plateau (0) to the valley (1)."""
    old = clamp01((x - plateau_edge(z)) / 5.0)
    k = terrace_k(z)
    if k <= 0.0:
        return old
    d = terrace_d(x, z)
    new = (1.0 if x > terrace_x(z) else 0.0) if d is None else clamp01(d / TERRACE_DROP)
    return lerp(old, new, k)


def stair_at(x, z):
    """(metres along the stair from its top, metres off its middle)."""
    (ax, az), (bx, bz), _, _ = STAIR
    L = math.dist(*STAIR[:2])
    ux, uz = (bx - ax) / L, (bz - az) / L
    return (x - ax) * ux + (z - az) * uz, (x - ax) * -uz + (z - az) * ux


def stair_y(t):
    """The stair's slope at t metres along it (its steps stand on this line)."""
    L = math.dist(*STAIR[:2])
    return lerp(_ground(*STAIR[0]), _ground(*STAIR[1]), clamp01(t / L))


def _undulation(x, z):
    return (math.sin(x * 0.093 + z * 0.051 + 0.4) * 0.5 + math.sin(x * 0.047 - z * 0.121 + 1.7) * 0.35
            + math.sin(x * 0.19 + z * 0.17 + 3.1) * 0.15)


def rim(x, z):
    """The rise outside the walls: the valley is closed by wooded slopes (low toward the camera, south and east)."""
    north, west = PLAY[2] - z, PLAY[0] - x
    south, east = z - PLAY[3], x - PLAY[1]
    r = max(8.0 * smooth((north - 2) / 30.0), 8.0 * smooth((west - 2) / 30.0), 3.5 * smooth((south - 2) / 30.0),
            4.0 * smooth((east - 2) / 30.0))
    gate = smooth((abs(z - 4.0) - 5.0) / 14.0) if x > PLAY[1] - 4 else 1.0        # the east road leaves by a low pass
    return r * gate * smooth((river_d(x, z) - 8.0) / 16.0)                      # the river leaves by its own valley


def cliff_z(x):
    """The north cliff's line (the waterfall drops over it)."""
    t = (x - 12.0) / 70.0
    if abs(t) >= 1.0:
        return None
    crag = (0.8 * math.sin(x * 0.6) + 0.5 * math.sin(x * 1.3 + 1.0)) * (1.0 - math.exp(-((x - stream_x(-66.0)) / 9.0) ** 2))
    return -86.0 + 20.0 * math.sqrt(1.0 - t * t) + crag


def _hill_mask(x, z, name):
    cx, cz, rx, rz, top, w = HILLS[name]
    dx, dz = (x - cx) / rx, (z - cz) / rz
    r = math.hypot(dx, dz)
    if r >= 1.0:
        return 0.0
    if name == "ruin_ridge" and r > 1e-6:
        a = math.degrees(math.atan2(dz, dx))
        lo, hi = RIDGE_CLIFF
        side = smooth((a - lo) / 18.0) * smooth((hi - a) / 18.0)
        w = lerp(w, 0.16, side)
    return smooth((1.0 - r) / w)


def _ground(x, z):
    """The ground before the river, the graded roads and the pads."""
    y = VALLEY * _ramp(x, z)
    # gentle swells away from the town, the river, the tavern's yard and the square
    flat_town = math.hypot((x - 46.0) / 40.0, (z - 2.0) / 38.0)
    m = smooth((flat_town - 1.0) * 2.6)
    m *= smooth((river_edge(x, z) - 4.0) / 14.0)
    m *= smooth(max(-38.0 - x, x + 10.0, -2.0 - z, z - 24.0) / 12.0)
    m *= smooth((math.hypot(x - CEMETERY[0], z - CEMETERY[1]) - CEMETERY[2] - 2.0) / 8.0)
    y += 0.55 * _undulation(x, z) * m
    y += rim(x, z)
    for name in HILLS:
        k = _hill_mask(x, z, name)
        if k > 0.0:
            y = lerp(y, max(y, HILLS[name][4]), k)
    cz = cliff_z(x)
    if cz is not None:
        edge = smooth((1.0 - abs((x - 12.0) / 70.0)) / 0.18)            # the cliff dies out at its two ends
        k = clamp01((cz - z) / 2.2)
        if k > 0.0:
            y = lerp(y, max(y, FALL_TOP + rim(x, z) * 0.6), k * edge)
    return y


def _profile(name, window):
    """A graded road's smoothed heights along its sampled polyline."""
    poly, sl = ROAD_S[name], ROAD_L[name]
    raw = [_ground(x, z) for x, z in poly]
    out = []
    n = len(poly)
    for i in range(n):
        half = min(window / 2.0, sl[i] - sl[0], sl[-1] - sl[i])
        j0 = bisect.bisect_left(sl, sl[i] - half - 1e-6)
        j1 = bisect.bisect_right(sl, sl[i] + half + 1e-6)
        out.append(sum(raw[j0:j1]) / max(1, j1 - j0))
    # then no step steeper than MAX_GRADE: the middle of the steepest allowed curves under and over the profile
    low, up = out[:], out[:]
    for rng_i in (range(1, n), range(n - 2, -1, -1)):
        for i in rng_i:
            k = i - 1 if rng_i.step > 0 else i + 1
            g = MAX_GRADE * abs(sl[i] - sl[k])
            low[i] = min(low[i], low[k] + g)
            up[i] = max(up[i], up[k] - g)
    out = [(a + b) / 2.0 for a, b in zip(low, up)]
    return out


PROFILES = {k: _profile(k, w) for k, w in GRADED.items()}


def h(x, z, pads=True):
    """The ground's height."""
    y = _ground(x, z)
    for k, prof in PROFILES.items():
        bx = _ROAD_BOX[k]
        half = ROADS[k][1] + 0.5
        reach = half + 3.0
        if not (bx[0] - reach < x < bx[1] + reach and bx[2] - reach < z < bx[3] + reach):
            continue
        d, w = near_poly(x, z, ROAD_S[k])
        if d < reach:
            i = min(int(w), len(prof) - 2)
            py = lerp(prof[i], prof[i + 1], w - i)
            y = lerp(py, y, smooth((d - half) / (reach - half)))
    t, off = stair_at(x, z)
    if -0.5 < t < math.dist(*STAIR[:2]) + 0.5 and abs(off) < STAIR[2] + 0.75:
        y = lerp(stair_y(t), y, smooth((abs(off) - STAIR[2] - 0.2) / 0.55))
    if pads:
        for r, py in PADS:
            if abs(x - r.x) > 16 or abs(z - r.z) > 16:
                continue
            d = r.outside(x, z)
            if d < 4.0:
                y = lerp(py, y, smooth((d - 0.8) / 3.2))
    # the river's bed, last: nothing fills it
    e = river_edge(x, z)
    if e < BANK:
        y -= BED * (1.0 - smooth(e / BANK))
    return y


def water_y(z):
    """The water's level along the river: the upper river, the fall, the valley."""
    return lerp(WATER_Y, UPPER_WATER_Y, clamp01((-65.4 - z) / 1.8))


# ================================================================ what the ground is painted with
def ground_masks(x, z):
    """(worn earth, wet bank, forest floor), 0..1 each: the grass shader paints them (terrain_v2.py writes them as the
    ground's vertex colours). Call place_town() first."""
    worn = 0.0
    out = math.hypot(max(TAVERN_RECT[0] - x, 0.0, x - TAVERN_RECT[1]), max(TAVERN_RECT[2] - z, 0.0, z - TAVERN_RECT[3]))
    worn = max(worn, 0.75 * smooth((2.6 - out) / 2.2), 0.95 * smooth(1.35 - math.hypot((x + 16.6) / 5.0, (z - 11.6) / 4.2)))
    for nm, res, bx, bz, yaw, r, roof, parent in placed:
        if abs(x - bx) > 12.0 or abs(z - bz) > 12.0 or nm in ("Watermill", "Fountain"):
            continue
        dx, dz = r.to_world((r.x0 + r.x1) / 2.0, r.z1 + 1.0)                     # the ground before the door
        worn = max(worn, 0.62 * smooth((1.7 - r.outside(x, z)) / 1.5), 0.9 * smooth((3.1 - math.hypot(x - dx, z - dz)) / 2.2))
    ring = math.hypot(x - SQUARE[0], z - SQUARE[1]) - SQUARE[2]
    if ring < 3.0:
        worn = max(worn, 0.7 * smooth((2.0 - ring) / 2.0))
    t, off = stair_at(x, z)
    L = math.dist(*STAIR[:2])
    worn = max(worn, 0.8 * smooth((3.4 - math.hypot(t - L - 0.8, off)) / 2.4))
    for name, (poly, *_rest) in list(FIELDS.items()) + list(PASTURES.items()):
        if near_polygon(x, z, poly, 1.4):
            worn = max(worn, 0.35)
    e = river_edge(x, z)
    wet = 1.0 - smooth((e - 0.9) / 1.9)
    woods = 1.0 if not (PLAY[0] < x < PLAY[1] and PLAY[2] < z < PLAY[3]) else 0.0
    for cx, cz, cr, kind in CLUMPS:
        d = math.hypot(x - cx, z - cz)
        if d < cr * 1.35:
            woods = max(woods, smooth((cr * 1.35 - d) / (cr * 0.6)) * (0.6 if kind == "B" else 1.0))
    return worn, wet, woods


# ================================================================ the lots
placed = []            # (name, res, x, z, yaw, Rect, roof, node parent)
REASONS = {}


def field_polys():
    return [f[0] for f in FIELDS.values()] + [p[0] for p in PASTURES.values()]


def lot_problem(r, kind, special=False):
    # the quick tests first (2026-12-24): the answer is the same in any order, only faster
    if any(r.contains(cx, cz, 2.0) for cx, cz in CAT):
        return "cat"
    for nm, res, lx, lz, deg, s in LANDMARKS:
        lo, hi = glb_bounds(res)
        if overlap(r, Rect(lx, lz, math.radians(deg), lo[0] * s, hi[0] * s, lo[2] * s, hi[2] * s), 1.6):
            return "landmark"
    for p in placed:
        if overlap(r, p[5], 2.4 if p[0].startswith("House") and kind.startswith("H") else 1.6):
            return "building"
    for x, z in r.edge_points():
        if not (PLAY[0] + 3 < x < PLAY[1] - 3 and PLAY[2] + 3 < z < PLAY[3] - 3):
            return "outside"
        if not special and river_edge(x, z) < BANK + 0.8:
            return "river"
        if math.hypot(x - SQUARE[0], z - SQUARE[1]) < SQUARE[2] + 0.5:
            return "square"
        k = road_gap(x, z, 0.6)
        if k:
            return "road"
        if in_rect(x, z, TAVERN_RECT, 2.0):
            return "tavern"
        if math.hypot(x - CEMETERY[0], z - CEMETERY[1]) < CEMETERY[2] + 1.0:
            return "cemetery"
        if not special:
            if plateau_edge(z) - 3.0 < x < plateau_edge(z) + 8.0:
                return "slope"
            if any(_hill_mask(x, z, n) > 0.0 for n in HILLS):
                return "hill"
            c = cliff_z(x)
            if c is not None and z < c + 4.0:
                return "cliff"
            if any(near_polygon(x, z, f, 1.6) for f in field_polys()):
                return "field"
            if any(o[0] - 2 < x < o[1] + 2 and o[2] - 2 < z < o[3] + 2 for o in ORCHARDS):
                return "orchard"
    return ""


def _try(name, res, x, z, yaw, roof=None, special=False, parent="Village"):
    r = bounds_rect(res, x, z, yaw)
    why = lot_problem(r, os.path.basename(res)[:-5], special)
    if why:
        REASONS[why] = REASONS.get(why, 0) + 1
        return why
    placed.append((name, res, x, z, yaw, r, roof, parent))
    return ""


def place_town():
    """Place every building (deterministic), then set the pads. Returns `placed`."""
    rng = random.Random(SEED)
    placed.clear()
    PADS.clear()
    REASONS.clear()
    # S_fountain_v2 (E21, 2026-12-30) stands inside the first one's outline: its rectangle stays, so no house moves
    placed.append(("Fountain", VK + "S_fountain_v2.gltf", SQUARE[0], SQUARE[1], 0.0,
                   bounds_rect(VK + "S_fountain.gltf", SQUARE[0], SQUARE[1], 0.0), None, "Village"))
    # the mill house on its bridge, the door to the road (south), its wheel in the east channel
    why = _try("Watermill", VK + "S_millhouse.gltf", MILL_HOUSE[0], MILL_HOUSE[1], 0.0, special=True)
    assert not why, "watermill: " + why
    for nm, (asset, x, z, deg) in SPECIALS.items():
        why = _try(nm, VK + asset + ".gltf", x, z, math.radians(deg))
        assert not why, "%s does not fit at (%.1f, %.1f): %s" % (nm, x, z, why)
    for nm, (asset, x, z, deg) in FARM_BUILDINGS.items():
        why = _try(nm, VK + asset + ".gltf", x, z, math.radians(deg), parent="Farms", roof=(0.55, 0.36, 0.28) if asset in ("S_barn", "S_cartshed") else None)
        assert not why, "%s does not fit at (%.1f, %.1f): %s" % (nm, x, z, why)
    count = [0]

    def house(asset, x, z, yaw):
        nm = "House%02d" % (count[0] + 1)
        why = _try(nm, VK + asset + ".gltf", x, z, yaw, rng.choice(ROOFS))
        if not why:
            count[0] += 1
        return why

    for asset, x, z, deg in FARM_HOUSES:
        why = house(asset, x, z, math.radians(deg))
        assert not why, "farm house %s does not fit at (%.1f, %.1f): %s" % (asset, x, z, why)
    for asset, x, z, deg in BIG_HOUSES:
        why = house(asset, x, z, math.radians(deg))
        assert not why, "house %s does not fit at (%.1f, %.1f): %s" % (asset, x, z, why)
    # a ring round the square, facing it
    ring = 0
    used = []
    for k in range(120):
        if ring >= RING_HOUSES:
            break
        ang = math.radians(k * 3.0 + rng.uniform(-0.8, 0.8))
        pool = [a for a in POOLS["big"] if a not in used[-3:]]
        rng.shuffle(pool)
        for asset in pool:
            off = SQUARE[2] + 1.0 + front(VK + asset + ".gltf")
            x, z = SQUARE[0] + math.cos(ang) * off, SQUARE[1] + math.sin(ang) * off
            if not house(asset, x, z, math.atan2(SQUARE[0] - x, SQUARE[1] - z)):
                ring += 1
                used.append(asset)
                break
    # along the lanes, facing them (a second pass fills what is left with small houses)
    for infill in (False, True):
        for road, side, s0, s1, (g0, g1), bias in LOTS:
            poly, sl = ROAD_S[road], ROAD_L[road]
            s = s0
            end = min(s1, sl[-1])
            while s < end and count[0] < HOUSES_MAX:
                pool = [a for a in POOLS["small" if infill else bias] if a not in used[-2:]]
                rng.shuffle(pool)
                done = False
                for asset in pool:
                    res = VK + asset + ".gltf"
                    lo, hi = glb_bounds(res)
                    w = hi[0] - lo[0]
                    (px, pz), (tx, tz) = at(poly, sl, s + w / 2)
                    nx, nz = -tz * side, tx * side
                    for back in (rng.uniform(0.0, 1.6), 2.6):
                        off = ROADS[road][1] + 0.9 + back + front(res)
                        x, z = px + nx * off, pz + nz * off
                        if not house(asset, x, z, math.atan2(-nx, -nz) + math.radians(rng.uniform(-6, 6))):
                            done = True
                            break
                    if done:
                        used.append(asset)
                        far = clamp01(math.hypot(x - SQUARE[0], z - SQUARE[1]) / 70.0)
                        s += w + lerp(g0, g1, far) + rng.uniform(0, 2.0) + (4.0 if infill else 0.0)
                        break
                if not done:
                    s += 1.0
    # flat ground under each building
    for nm, res, x, z, yaw, r, roof, parent in placed:
        if nm != "Watermill":                            # the mill house stands on its bridge, over the river
            PADS.append((r, round(h(x, z, pads=False), 3)))
    for nm, res, x, z, deg, s in LANDMARKS:
        lo, hi = glb_bounds(res)
        PADS.append((Rect(x, z, math.radians(deg), lo[0] * s, hi[0] * s, lo[2] * s, hi[2] * s), round(h(x, z, pads=False), 3)))
    return placed


def tents():
    rng = random.Random(SEED + 1)
    out = []
    for k in range(TENTS):
        a = math.radians(10 + k * 60 + rng.uniform(-5, 5))
        x, z = SQUARE[0] + math.cos(a) * 6.8, SQUARE[1] + math.sin(a) * 6.8
        out.append((x, z, math.degrees(math.atan2(SQUARE[0] - x, SQUARE[1] - z))))
    return out


def lamp_points():
    """Lamp posts round the square's rim and along the main road; braziers along the tavern road: [(x, z)]."""
    lamps, braziers = [], []
    sx, sz, sr = SQUARE
    for k in range(8):
        a = math.radians(k * 45 + 22)
        lamps.append((sx + math.cos(a) * (sr - 0.8), sz + math.sin(a) * (sr - 0.8)))
    for road, out, first, step in (("main_east", lamps, 6.0, 13.0), ("tavern_road", braziers, 4.0, 9.0)):
        poly, sl = ROAD_S[road], ROAD_L[road]
        s, side = first, 1
        while s < min(sl[-1], 58.0) - 2:
            (x, z), (tx, tz) = at(poly, sl, s)
            off = ROADS[road][1] + 0.9
            px, pz = x - tz * off * side, z + tx * off * side
            if river_edge(px, pz) > BANK + 0.3 and not any(p[5].contains(px, pz, 0.5) for p in placed):
                out.append((px, pz))
            s += step
            side = -side
    foot, top = STAIR[1], STAIR[0]                       # none on the stair: two at its top, two at its foot
    braziers = [q for q in braziers if not (-0.5 - 3.0 < stair_at(*q)[0] < math.dist(foot, top) + 2.5)]
    braziers += [(-11.7, 9.6), (-11.5, 14.6), (-2.3, 11.0), (-2.9, 16.2)]
    b = MILLBRIDGE                                       # one at each end of the mill bridge
    lamps += [(b["x0"] - 0.7, b["z"] + 3.1), (b["x1"] + 0.7, b["z"] - 3.1)]
    return lamps, braziers


if __name__ == "__main__":
    place_town()
    hs = [p for p in placed if p[0].startswith("House")]
    print("houses %d, assets %s" % (len(hs), sorted(set(os.path.basename(p[1])[:-5] for p in hs))))
    print("others", [p[0] for p in placed if not p[0].startswith("House")])
    print("refusals", REASONS)
    for k, poly in ROAD_S.items():
        sl = ROAD_L[k]
        worst, where = 0.0, None
        s = 1.0
        while s < sl[-1]:
            a, b = at(poly, sl, s - 1.0)[0], at(poly, sl, s)[0]
            if not (PLAY[0] < b[0] < PLAY[1]):
                break
            g = abs(h(*b) - h(*a))
            if g > worst and min(river_edge(*a), river_edge(*b)) > BANK:
                worst, where = g, b
            s += 0.5
        print("  %-13s %5.1f m, steepest %4.1f deg at %s" % (k, sl[-1], math.degrees(math.atan(worst)), where and tuple(round(v, 1) for v in where)))
