"""The guild's fields and the town's farm props (Story 25.36; exec'd after qkit, qhouse, qprops, qrough).

The farmland grant (story bible §5) starts with hops: the guild's parcel south of the tavern is a fenced hop yard and
a kitchen garden. Each is ONE baked asset, origin at its centre on the ground, the fence round its edge:
  hopyard(into, w, d)  - rows of tall poles, a wire along the tops, strings down, bines climbing them, hop cones
  garden(into, w, d)   - plank-edged beds of cabbages and leeks, pumpkins, a scarecrow, a water butt
  haybale(into)        - one round bale (the town's meadow scatters them)
Blender frame, Z up; front = -y like the houses (Godot +Z).

Refined 2026-12-01 (Raphael: "it's cute, but we need to refine it a little bit"; 11_TOWN_LAYOUT_PLAN.md §9.5 E14):
- the wood is the kit's textured MI_WoodTrim (the houses' wood; exterior_look tints MI_* in game), and the fence is the
  kit's own Prop_WoodenFence (the same pieces as the town's fences, E32), with an open gate;
- nothing ruler-straight: posts, poles and fence lengths lean a few degrees (cheaper than the houses' rough pass);
- hops: two greens of leaf and pale, bigger cones hanging in clusters, so the crop reads from the game camera;
  the soil is hilled into rows;
- the garden's beds have plank edges and mounded soil, the cabbages two tones, the pumpkins stems and a leaf;
- the hay bale has rolled grooves, a dished end and two twine bands.
"""
import bpy
import math
import random
from mathutils import Vector

FENCE_PIECE = 2.06       # Prop_WoodenFence_Single's length (measured 2026-12-01; Extension1/2 ~2.04)


def _m():
    return {
        "wood": mat("", kit="MI_WoodTrim"),
        "soil": mat("F_Soil", (0.16, 0.10, 0.06)),
        "soil_dark": mat("F_SoilDark", (0.10, 0.06, 0.035)),
        "leaf": mat("F_Leaf", (0.10, 0.28, 0.07)),
        "leaf_light": mat("F_LeafLight", (0.20, 0.42, 0.10)),
        "hop": mat("F_HopCone", (0.50, 0.64, 0.20)),
        "string": mat("F_String", (0.55, 0.48, 0.34)),
        "cabbage": mat("F_Cabbage", (0.22, 0.42, 0.26)),
        "cabbage_heart": mat("F_CabbageHeart", (0.48, 0.66, 0.40)),
        "leek": mat("F_Leek", (0.30, 0.52, 0.18)),
        "pumpkin": mat("F_Pumpkin", (0.78, 0.32, 0.06)),
        "stem": mat("F_Stem", (0.24, 0.30, 0.10)),
        "straw": mat("F_Straw", (0.78, 0.60, 0.26)),
        "straw_dark": mat("F_StrawDark", (0.58, 0.42, 0.16)),
        "burlap": mat("F_Burlap", (0.42, 0.30, 0.18)),
        "coat": mat("F_Coat", (0.20, 0.16, 0.24)),
    }


## MI_WoodTrim is a trim sheet (T_WoodTrim_BaseColor, 2048 px): light planks at v 0.69-1.0, dark planks at
## v 0.375-0.69, log end grain at v 0.21-0.375, grey stone below v 0.21. The grain runs along u.
WOOD_LIGHT = (0.72, 0.97)
WOOD_DARK = (0.42, 0.66)


def _wood_uv(ob, band=WOOD_DARK, scale=0.35):
    """Re-map a plank's or pole's UVs onto one wood band of the trim sheet, the grain along its longest side
    (qprops' box-projected UVs land on the sheet's grey stone strip for thin pieces)."""
    me = ob.data
    if not me.uv_layers:
        return ob
    cos = [v.co for v in me.vertices]
    ext = [max(c[i] for c in cos) - min(c[i] for c in cos) for i in range(3)]
    long_ax = max(range(3), key=lambda i: ext[i])
    uv = me.uv_layers.active.data
    b0, b1 = band
    for poly in me.polygons:
        n_ax = max(range(3), key=lambda i: abs(poly.normal[i]))
        others = [i for i in range(3) if i != n_ax]
        u_ax = long_ax if long_ax in others else others[0]
        v_ax = [i for i in others if i != u_ax][0]
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            uv[li].uv = (co[u_ax] * scale, b0 + (b1 - b0) * ((co[v_ax] * 0.9 + 0.37) % 1.0))
    return ob


def _lean(ob, rng, deg=3.0):
    """A hand-set lean: a few degrees off upright, any direction (the posts, the poles, the fence lengths)."""
    ob.rotation_euler.x += math.radians(rng.uniform(-deg, deg))
    ob.rotation_euler.y += math.radians(rng.uniform(-deg, deg))
    return ob


def _fence_run(c, rng, ax, ay, bx, by, first=True):
    """Kit fence lengths from (ax, ay) to (bx, by), stretched to fit; the first is Single (posts both ends)."""
    L = math.hypot(bx - ax, by - ay)
    if L < 0.4:
        return
    n = max(1, int(round(L / FENCE_PIECE)))
    seg = L / n
    rot = math.degrees(math.atan2(by - ay, bx - ax))
    for i in range(n):
        t = (i + 0.5) / n
        x, y = ax + (bx - ax) * t, ay + (by - ay) * t
        name = "Prop_WoodenFence_Single" if (i == 0 and first) else ("Prop_WoodenFence_Extension1" if i % 2 else "Prop_WoodenFence_Extension2")
        ob = place(name, x, y, 0.0, rot + rng.uniform(-1.5, 1.5), into=c.name, sx=seg / FENCE_PIECE)
        _lean(ob, rng, 1.6)


def fence(c, w, d, gate=1.6):
    """The kit's wooden fence round a w x d rectangle centred on the origin; a gate gap on the -y side with the gate
    standing open (a short fence length hinged at the gap's left post, swung outward)."""
    rng = random.Random(int(w * 10 + d))
    hx, hy = w / 2.0, d / 2.0
    _fence_run(c, rng, hx, -hy, hx, hy)
    _fence_run(c, rng, hx, hy, -hx, hy)
    _fence_run(c, rng, -hx, hy, -hx, -hy)
    _fence_run(c, rng, -hx, -hy, -gate / 2.0, -hy)
    _fence_run(c, rng, gate / 2.0, -hy, hx, -hy, first=False)
    # the gate: hinged at (-gate/2, -hy), swung ~35 degrees out (toward -y); wider swings read as a loose length
    swing = math.radians(-35.0)
    half = gate * 0.5
    gx = -gate / 2.0 + math.cos(swing) * half
    gy = -hy + math.sin(swing) * half
    ob = place("Prop_WoodenFence_Single", gx, gy, 0.0, math.degrees(swing), into=c.name, sx=gate / FENCE_PIECE * 0.95)
    _lean(ob, rng, 1.0)


def _bine(c, m, x, y, top, rng):
    """A hop bine: leaf clusters spiralling up a string from the ground to the wire, cone clusters in the upper half."""
    box("F_String", (0.015, 0.015, top), (x, y, 0.0), m["string"], c)
    z = 0.3
    a = rng.uniform(0, math.tau)
    while z < top - 0.1:
        r = 0.16 + 0.06 * math.sin(z * 2.0)
        leaf = m["leaf"] if rng.random() < 0.6 else m["leaf_light"]
        size = rng.uniform(0.16, 0.22) * (1.0 + 0.25 * z / top)      # fuller toward the top
        blob("F_HopLeaf", size, 1.1, (x + r * math.cos(a), y + r * math.sin(a), z), leaf, c,
             seed=rng.randint(0, 999), rough=0.35)
        if z > top * 0.35 and rng.random() < 0.75:
            # a cluster of 2-3 cones hanging just under the leaves
            ca = a + 0.7
            for k in range(rng.randint(2, 3)):
                cr = r + 0.14 + 0.05 * k
                blob("F_HopCones", rng.uniform(0.10, 0.13), 1.45,
                     (x + cr * math.cos(ca + 0.35 * k), y + cr * math.sin(ca + 0.35 * k), z - 0.16 - 0.07 * k),
                     m["hop"], c, seed=rng.randint(0, 999), rough=0.18, subdiv=1)
        z += rng.uniform(0.30, 0.40)
        a += rng.uniform(1.6, 2.4)
    # the bine spills over the wire
    blob("F_HopTop", 0.34, 0.7, (x, y, top - 0.05), m["leaf_light"], c, seed=rng.randint(0, 999), rough=0.4)
    for k in range(2):
        blob("F_HopCones", 0.12, 1.45, (x + rng.uniform(-0.25, 0.25), y + rng.uniform(-0.25, 0.25), top - 0.35),
             m["hop"], c, seed=rng.randint(0, 999), rough=0.18, subdiv=1)


def hopyard(into, w=6.0, d=6.0, rows=3, poles=4, top=3.6):
    c = coll(into)
    m = _m()
    rng = random.Random(3601)
    box("F_HopSoil", (w - 0.3, d - 0.3, 0.05), (0, 0, 0.0), m["soil"], c)
    xs = [(-1 + 2 * i / (rows - 1)) * (w / 2 - 1.0) for i in range(rows)]
    ys = [(-1 + 2 * j / (poles - 1)) * (d / 2 - 0.8) for j in range(poles)]
    for x in xs:
        # the row is hilled: a low ridge of dark soil along the poles
        box("F_HopRidge", (0.9, ys[-1] - ys[0] + 0.9, 0.16), (x, 0.0, 0.03), m["soil_dark"], c, taper=0.55)
        for y in ys:
            pole = lathe("F_HopPole", [(0.075, 0.0), (0.065, top * 0.6), (0.05, top + 0.25)], (x + rng.uniform(-0.05, 0.05), y, 0.0),
                         m["wood"], c, seg=6, wobble=0.15, seed=rng.randint(0, 999))
            _wood_uv(pole, WOOD_DARK)
            _lean(pole, rng, 2.5)
        box("F_HopWire", (0.02, ys[-1] - ys[0], 0.02), (x, 0.0, top), m["string"], c)
        for j in range(len(ys) - 1):
            for t in (0.33, 0.67):
                _bine(c, m, x + rng.uniform(-0.12, 0.12), ys[j] + (ys[j + 1] - ys[j]) * t, top, rng)
    fence(c, w, d)


def _cabbage(c, m, loc, rng):
    x, y, z = loc
    blob("F_CabbageLeaves", rng.uniform(0.27, 0.32), 0.45, (x, y, z), m["cabbage"], c, seed=rng.randint(0, 999), rough=0.35)
    blob("F_CabbageHead", rng.uniform(0.16, 0.2), 0.85, (x, y, z + 0.06), m["cabbage_heart"], c, seed=rng.randint(0, 999), rough=0.2)


def _pumpkin(c, m, loc, rng):
    x, y, z = loc
    r = rng.uniform(0.25, 0.33)
    blob("F_Pumpkin", r, 0.7, (x, y, z), m["pumpkin"], c, seed=rng.randint(0, 999), rough=0.15)
    stem = lathe("F_PumpkinStem", [(0.04, 0.0), (0.03, 0.1), (0.02, 0.16)], (x, y, z + r * 0.62), m["stem"], c, seg=5)
    _lean(stem, rng, 12.0)
    leaf = blob("F_PumpkinLeaf", 0.2, 0.25, (x + rng.uniform(-0.3, 0.3), y + 0.28, z + 0.02), m["leaf_light"], c,
                seed=rng.randint(0, 999), rough=0.3)
    return leaf


def garden(into, w=6.0, d=5.0):
    c = coll(into)
    m = _m()
    rng = random.Random(3602)
    bed_len = d - 1.2
    for i, x in enumerate([(-1 + 2 * k / 3) * (w / 2 - 1.0) for k in range(4)]):
        # a plank-edged bed of mounded soil
        box("F_Bed", (0.86, bed_len - 0.08, 0.22), (x, 0.0, 0.0), m["soil_dark"], c, taper=0.85)
        for s in (-1, 1):
            plank = box("F_BedPlank", (0.06, bed_len, 0.2), (x + s * 0.46, 0.0, 0.0), m["wood"], c)
            _lean(_wood_uv(plank, WOOD_LIGHT), rng, 1.0)
            end = box("F_BedPlank", (0.98, 0.06, 0.2), (x, s * (bed_len / 2 + 0.03), 0.0), m["wood"], c)
            _lean(_wood_uv(end, WOOD_LIGHT), rng, 1.0)
        y = -bed_len / 2 + 0.3
        while y < bed_len / 2 - 0.2:
            if i % 2 == 0:
                _cabbage(c, m, (x + rng.uniform(-0.08, 0.08), y, 0.2), rng)
                y += 0.55
            else:
                for dx in (-0.2, 0.2):
                    lathe("F_LeekLeaf", [(0.05, 0.0), (0.04, 0.25), (0.0, 0.55 + rng.uniform(-0.1, 0.1))],
                          (x + dx, y, 0.2), m["leek"], c, seg=5, wobble=0.3, seed=rng.randint(0, 999))
                y += 0.35
    for px, py in [(w / 2 - 0.45, d / 2 - 0.6), (w / 2 - 0.5, -d / 2 + 0.7), (-w / 2 + 0.5, d / 2 - 0.5)]:
        _pumpkin(c, m, (px, py, 0.0), rng)
    scarecrow(c, m, (0.0, d / 2 - 0.35, 0.0))
    # the water butt stands outside, left of the gate (the beds fill the inside to 0.5 m of the fence)
    barrel(c, (-1.7, -d / 2 - 0.45, 0.0), name="F_WaterButt", water=True)
    fence(c, w, d)


def scarecrow(c, m, loc):
    x, y, z = loc
    rng = random.Random(77)
    pole = _wood_uv(box("F_ScarePole", (0.08, 0.08, 1.9), (x, y, z), m["wood"], c), WOOD_DARK)
    _lean(pole, rng, 3.0)
    arms = _wood_uv(box("F_ScareArms", (1.3, 0.07, 0.07), (x, y, z + 1.35), m["wood"], c), WOOD_DARK)
    arms.rotation_euler.y = math.radians(4.0)
    box("F_ScareCoat", (0.55, 0.3, 0.7), (x, y, z + 0.85), m["coat"], c, taper=0.75)
    for s in (-1, 1):
        box("F_ScareSleeve", (0.45, 0.16, 0.16), (x + s * 0.42, y, z + 1.28 + s * 0.03), m["coat"], c)
        blob("F_ScareStraw", 0.09, 1.0, (x + s * 0.68, y, z + 1.33 + s * 0.03), m["straw"], c, seed=7 + s, rough=0.5)
    blob("F_ScareHead", 0.2, 1.05, (x, y, z + 1.62), m["burlap"], c, seed=11, rough=0.15)
    hat = lathe("F_ScareHat", [(0.34, 0.0), (0.34, 0.03), (0.16, 0.05), (0.13, 0.28), (0.0, 0.3)], (x, y, z + 1.78), m["straw"], c,
                seg=12, wobble=0.12, seed=5)
    hat.rotation_euler.x = math.radians(8.0)


def haybale(into):
    """A round bale on its side: rolled grooves round the drum, the ends dished in, two twine bands."""
    c = coll(into)
    m = _m()
    prof = [(0.0, -0.56), (0.30, -0.58), (0.60, -0.60), (0.68, -0.52)]
    zz = -0.42
    k = 0
    while zz < 0.42:
        prof.append((0.72 if k % 2 == 0 else 0.69, zz))
        zz += 0.12
        k += 1
    prof += [(0.68, 0.52), (0.60, 0.60), (0.30, 0.58), (0.0, 0.56)]
    b = lathe("F_HayBale", prof, (0, 0, 0), m["straw"], c, seg=16, wobble=0.07, seed=3)
    b.rotation_euler = (math.radians(90), 0.0, 0.0)
    b.location = (0.0, 0.0, 0.69)
    for zb in (-0.22, 0.22):
        t = lathe("F_HayTwine", [(0.715, zb - 0.025), (0.74, zb), (0.715, zb + 0.025)], (0, 0, 0), m["straw_dark"], c,
                  seg=16, cap_top=False, cap_bottom=False)
        t.rotation_euler = (math.radians(90), 0.0, 0.0)
        t.location = (0.0, 0.0, 0.69)
    return b
