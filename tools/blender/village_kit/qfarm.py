"""The guild's fields and the town's farm props (Story 25.36; exec'd after qkit, qhouse, qprops, qrough).

The farmland grant (story bible §5) starts with hops: the guild's parcel south of the tavern is a fenced hop yard and
a kitchen garden. Each is ONE baked asset, origin at its centre on the ground, the fence round its edge:
  hopyard(into, w, d)  - rows of tall poles, a wire along the tops, strings down, bines climbing them, hop cones
  garden(into, w, d)   - raised soil, rows of cabbages and leeks, a few pumpkins, a scarecrow
  haybale(into)        - one round bale (the town's meadow scatters them)
Blender frame, Z up; front = -y like the houses (Godot +Z).
"""
import bpy
import math
import random
from mathutils import Vector


def _m():
    return {
        "soil": mat("F_Soil", (0.13, 0.08, 0.05)),
        "pole": mat("F_Pole", (0.20, 0.13, 0.08)),
        "leaf": mat("F_Leaf", (0.12, 0.30, 0.08)),
        "hop": mat("F_HopCone", (0.42, 0.60, 0.22)),
        "string": mat("F_String", (0.55, 0.48, 0.34)),
        "cabbage": mat("F_Cabbage", (0.22, 0.42, 0.26)),
        "leek": mat("F_Leek", (0.30, 0.52, 0.18)),
        "pumpkin": mat("F_Pumpkin", (0.78, 0.32, 0.06)),
        "straw": mat("F_Straw", (0.72, 0.54, 0.22)),
        "burlap": mat("F_Burlap", (0.42, 0.30, 0.18)),
        "coat": mat("F_Coat", (0.20, 0.16, 0.24)),
    }


def fence(c, w, d, gate=1.6, post=1.0):
    """A rough post-and-rail fence round a w x d rectangle centred on the origin, a gate gap on the -y side."""
    m = _m()
    rng = random.Random(int(w * 10 + d))
    hx, hy = w / 2.0, d / 2.0
    corners = [(-hx, -hy), (hx, -hy), (hx, hy), (-hx, hy)]
    for (ax, ay), (bx, by) in zip(corners, corners[1:] + corners[:1]):
        L = math.hypot(bx - ax, by - ay)
        n = max(1, int(round(L / 2.0)))
        for i in range(n + 1):
            t = i / n
            x, y = ax + (bx - ax) * t, ay + (by - ay) * t
            if ay == -hy and by == -hy and abs(x) < gate / 2.0:
                continue
            box("F_FencePost", (0.12, 0.12, post + rng.uniform(-0.08, 0.08)), (x, y, 0.0), m["pole"], c, rot=rng.uniform(-8, 8))
        ang = math.degrees(math.atan2(by - ay, bx - ax))
        for z in (0.45, 0.85):
            if ay == -hy and by == -hy:   # the front: two lengths either side of the gate
                for s in (-1, 1):
                    seg = hx - gate / 2.0
                    cx = s * (gate / 2.0 + seg / 2.0)
                    box("F_FenceRail", (seg, 0.06, 0.07), (cx, -hy, z + rng.uniform(-0.04, 0.04)), m["pole"], c)
            else:
                rail = box("F_FenceRail", (L, 0.06, 0.07), ((ax + bx) / 2, (ay + by) / 2, z + rng.uniform(-0.04, 0.04)), m["pole"], c)
                rail.rotation_euler.z = math.radians(ang)


def _bine(c, m, x, y, top, rng):
    """A hop bine: leaf clusters spiralling up a string from the ground to the wire, cones in the upper half."""
    box("F_String", (0.015, 0.015, top), (x, y, 0.0), m["string"], c)
    z = 0.3
    a = rng.uniform(0, math.tau)
    while z < top - 0.1:
        r = 0.16 + 0.06 * math.sin(z * 2.0)
        blob("F_HopLeaf", rng.uniform(0.17, 0.24), 1.1, (x + r * math.cos(a), y + r * math.sin(a), z), m["leaf"], c,
             seed=rng.randint(0, 999), rough=0.35)
        if z > top * 0.45 and rng.random() < 0.55:
            blob("F_HopCones", 0.09, 1.3, (x + (r + 0.12) * math.cos(a + 0.7), y + (r + 0.12) * math.sin(a + 0.7), z - 0.1),
                 m["hop"], c, seed=rng.randint(0, 999), rough=0.2)
        z += rng.uniform(0.32, 0.42)
        a += rng.uniform(1.6, 2.4)
    # the bine spills over the wire
    blob("F_HopTop", 0.3, 0.7, (x, y, top - 0.05), m["leaf"], c, seed=rng.randint(0, 999), rough=0.4)


def hopyard(into, w=6.0, d=6.0, rows=3, poles=4, top=3.6):
    c = coll(into)
    m = _m()
    rng = random.Random(3601)
    box("F_HopSoil", (w - 0.4, d - 0.4, 0.06), (0, 0, 0.0), m["soil"], c)
    xs = [(-1 + 2 * i / (rows - 1)) * (w / 2 - 1.0) for i in range(rows)]
    ys = [(-1 + 2 * j / (poles - 1)) * (d / 2 - 0.8) for j in range(poles)]
    for x in xs:
        for y in ys:
            lathe("F_HopPole", [(0.07, 0.0), (0.06, top * 0.6), (0.045, top + 0.25)], (x + rng.uniform(-0.05, 0.05), y, 0.0),
                  m["pole"], c, seg=6, wobble=0.15, seed=rng.randint(0, 999))
        box("F_HopWire", (0.02, ys[-1] - ys[0], 0.02), (x, 0.0, top), m["string"], c)
        for j in range(len(ys) - 1):
            for t in (0.33, 0.67):
                _bine(c, m, x + rng.uniform(-0.12, 0.12), ys[j] + (ys[j + 1] - ys[j]) * t, top, rng)
    fence(c, w, d)


def garden(into, w=6.0, d=5.0):
    c = coll(into)
    m = _m()
    rng = random.Random(3602)
    for i, x in enumerate([(-1 + 2 * k / 3) * (w / 2 - 1.0) for k in range(4)]):
        box("F_Bed", (0.9, d - 1.2, 0.18), (x, 0.0, 0.0), m["soil"], c)
        y = -(d - 1.2) / 2 + 0.3
        while y < (d - 1.2) / 2 - 0.2:
            if i % 2 == 0:
                blob("F_CabbageHead", rng.uniform(0.2, 0.27), 0.75, (x + rng.uniform(-0.1, 0.1), y, 0.18), m["cabbage"], c,
                     seed=rng.randint(0, 999), rough=0.3)
                y += 0.55
            else:
                for dx in (-0.2, 0.2):
                    lathe("F_LeekLeaf", [(0.05, 0.0), (0.04, 0.25), (0.0, 0.55 + rng.uniform(-0.1, 0.1))],
                          (x + dx, y, 0.18), m["leek"], c, seg=5, wobble=0.3, seed=rng.randint(0, 999))
                y += 0.35
    for px, py in [(w / 2 - 0.45, d / 2 - 0.6), (w / 2 - 0.5, -d / 2 + 0.7), (-w / 2 + 0.5, d / 2 - 0.5)]:
        blob("F_Pumpkin", rng.uniform(0.25, 0.33), 0.7, (px, py, 0.0), m["pumpkin"], c, seed=rng.randint(0, 999), rough=0.15)
    scarecrow(c, m, (0.0, d / 2 - 0.35, 0.0))
    fence(c, w, d)


def scarecrow(c, m, loc):
    x, y, z = loc
    box("F_ScarePole", (0.08, 0.08, 1.9), (x, y, z), m["pole"], c)
    arms = box("F_ScareArms", (1.3, 0.07, 0.07), (x, y, z + 1.35), m["pole"], c)
    box("F_ScareCoat", (0.55, 0.3, 0.7), (x, y, z + 0.85), m["coat"], c, taper=0.75)
    for s in (-1, 1):
        box("F_ScareSleeve", (0.45, 0.16, 0.16), (x + s * 0.42, y, z + 1.28), m["coat"], c)
        blob("F_ScareStraw", 0.09, 1.0, (x + s * 0.68, y, z + 1.33), m["straw"], c, seed=7 + s, rough=0.5)
    blob("F_ScareHead", 0.2, 1.05, (x, y, z + 1.62), m["burlap"], c, seed=11, rough=0.15)
    lathe("F_ScareHat", [(0.34, 0.0), (0.34, 0.03), (0.16, 0.05), (0.13, 0.28), (0.0, 0.3)], (x, y, z + 1.78), m["straw"], c,
          seg=12, wobble=0.12, seed=5)


def haybale(into):
    c = coll(into)
    m = _m()
    b = lathe("F_HayBale", [(0.0, -0.6), (0.62, -0.6), (0.7, -0.45), (0.72, 0.0), (0.7, 0.45), (0.62, 0.6), (0.0, 0.6)],
              (0, 0, 0), m["straw"], c, seg=14, wobble=0.06, seed=3)
    b.rotation_euler = (math.radians(90), 0.0, 0.0)
    b.location = (0.0, 0.0, 0.66)
