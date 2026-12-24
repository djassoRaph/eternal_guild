"""The airship port (E22 / C15, 11_TOWN_LAYOUT_PLAN.md section 9.4): the moored steampunk airship, its mooring mast
and the landing quay, after the picked concept `<art>/refs/airship_port_steampunk_v2.png` (the quay is stone since
2026-12-11, Raphael's wish; the concept's is a wooden deck on stilts).
Exec'd in Blender after qkit.py and qprops.py (it uses their place / coll / load and mat / box / lathe / _obj).

Blender coords, Z up. The front (the landing deck, its stairs and the gangway) faces -y, like the houses; the ship
lies along x with the prow to +x; the mast stands at the -x end. Sizes from the plan: mast 14 m; ship 26 x 7.5 m
(a 21 m envelope, its nose cowl and the prow crystal; 7.5 m across).
    port(into)  the mast on its stone footing, the stone landing quay, its stair and cargo   (budget 8k tris)
    ship(into)  the envelope, the gondola, its cabin, stacks, propellers, crystals, the suspension ropes and the
                gangway (budget 20k tris). Kept apart so Godot can bob it (airship_bob.gd, planned).
build(into_port, into_ship) runs both. Kit materials (MI_*) stay kit materials so exterior_look.gd tints them;
brass, copper, canvas and the crystals are flat P_* colours like qprops' iron.
"""
import bpy
import bmesh
import math
import random
from mathutils import Vector, Matrix

DECK_Z = 6.0            # the gondola's deck
ENV_Z = 12.6            # the envelope's axis
ENV_R = 3.75            # its radius (7.5 m across)
ENV_NOSE = 11.0         # nose and tail of the envelope's profile (x)
ENV_TAIL = -10.0
HULL_X0, HULL_X1 = -6.5, 7.5
HULL_W = 2.3            # half width
HULL_D = 2.4            # depth at midship, below the gunwale
LAND = (0.8, -9.0)      # the landing quay's centre (6 x 6 m, top at 3 m): in line with the cabin door, clear of the
                        # port outrigger's propeller at x = -3.4 (the first build's gangway ran through it)
LAND_Z = 3.0
MAST = (-13.0, -4.5)
MAST_H = 14.0


# The palette (2026-12-02 grit pass, Raphael: "a bit more gritty ... the world is under some sort of constant menace";
# 01_VISION's tone: "weathered and tired, never glamorous"): stained canvas, tarnished brass with patina, dark copper;
# the crystals stay the one strong colour but glow low by day. name: (colour, roughness, emission, strength)
# The values sit at the kit's level: the town's daylight is strong and exterior_look.gd dims every kit material by
# 20-50 % (KIT_TINT) and toon-shades it, so a flat colour has to start that much darker to read the same.
# (Blender colours are linear: 0.42 still reads as light beige in town, 0.24 as a mid, weathered tone.)
PALETTE = {
    "P_Brass": ((0.20, 0.14, 0.06), 0.75, None, 0.0),
    "P_Verdigris": ((0.12, 0.18, 0.15), 0.9, None, 0.0),
    "P_Copper": ((0.17, 0.085, 0.05), 0.7, None, 0.0),
    "P_Iron": ((0.06, 0.06, 0.065), 1.0, None, 0.0),
    "P_Canvas": ((0.24, 0.21, 0.17), 1.0, None, 0.0),
    "P_CanvasPatch": ((0.15, 0.13, 0.10), 1.0, None, 0.0),
    "P_CanvasPatchGrey": ((0.19, 0.185, 0.165), 1.0, None, 0.0),
    "P_Tarp": ((0.09, 0.10, 0.08), 1.0, None, 0.0),
    "P_Rope": ((0.19, 0.155, 0.105), 1.0, None, 0.0),
    "P_PortGlass": ((0.05, 0.08, 0.09), 1.0, None, 0.0),
    "P_DoorWood": ((0.10, 0.06, 0.035), 1.0, None, 0.0),
    "P_RepairWood": ((0.13, 0.10, 0.07), 1.0, None, 0.0),
    "P_Coal": ((0.05, 0.045, 0.045), 1.0, None, 0.0),
    # light, not ink (the 08 build contract): roughness exactly 0
    "P_CrystalBlue": ((0.08, 0.20, 0.50), 0.0, (0.22, 0.48, 0.95), 0.4),
    "P_CrystalViolet": ((0.22, 0.10, 0.46), 0.0, (0.45, 0.20, 0.90), 0.4),
    "P_LampGlow": ((1.0, 0.78, 0.45), 1.0, (1.0, 0.7, 0.35), 3.0),
}


def _toned(name):
    """mat() keeps an existing material as it is; this sets the palette's values every time, so a re-run recolours."""
    col, rough, emit, strength = PALETTE[name]
    mt = mat(name, col)
    b = next(n for n in mt.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Roughness"].default_value = rough
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1)
        b.inputs["Emission Strength"].default_value = strength
    return mt


def _mats():
    # MI_UnevenBrick = fieldstone in mortar, MI_Brick = coursed blocks: both tile (MI_RockTrim is a trim sheet, it doesn't)
    m = {"wood": mat("", kit="MI_WoodTrim"), "stone": mat("", kit="MI_UnevenBrick"), "block": mat("", kit="MI_Brick")}
    keys = {"brass": "P_Brass", "verdigris": "P_Verdigris", "copper": "P_Copper", "iron": "P_Iron",
            "canvas": "P_Canvas", "patch": "P_CanvasPatch", "patch2": "P_CanvasPatchGrey", "tarp": "P_Tarp",
            "rope": "P_Rope", "glass": "P_PortGlass", "door": "P_DoorWood", "repair": "P_RepairWood",
            "soot": "P_Coal", "blue": "P_CrystalBlue", "violet": "P_CrystalViolet", "lamp": "P_LampGlow"}
    for k, name in keys.items():
        m[k] = _toned(name)
    return m


# ---------------------------------------------------------------- shape helpers (world coordinates)

def _frame(p0, p1):
    """Matrix taking local +x onto p0 -> p1 (and local origin onto p0), and the length."""
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    q = d.normalized().to_track_quat("X", "Z")
    return Matrix.Translation(p0) @ q.to_matrix().to_4x4(), d.length


def beam(name, p0, p1, w, h, material, coll):
    """A square-ish beam (rope, bar, plank) from p0 to p1, w across, h thick."""
    M, L = _frame(p0, p1)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = M @ Vector(((v.co.x + 0.5) * L, v.co.y * w, v.co.z * h))
    return _obj(name, bm, material, coll)


def axial(name, p0, p1, profile, material, coll, seg=12, cap0=True, cap1=True):
    """A lathe along the axis p0 -> p1. profile: [(t, r)], t in metres from p0 along the axis."""
    M, L = _frame(p0, p1)
    bm = bmesh.new()
    rings = []
    for t, r in profile:
        ring = []
        for i in range(seg):
            a = 2 * math.pi * i / seg
            ring.append(bm.verts.new(M @ Vector((t, r * math.cos(a), r * math.sin(a)))))
        rings.append(ring)
    for k in range(len(rings) - 1):
        a, b = rings[k], rings[k + 1]
        for i in range(seg):
            bm.faces.new((a[i], a[(i + 1) % seg], b[(i + 1) % seg], b[i]))
    if cap0 and profile[0][1] > 0.001:
        bm.faces.new(list(reversed(rings[0])))
    if cap1 and profile[-1][1] > 0.001:
        bm.faces.new(rings[-1])
    if min(r for _t, r in profile) <= 0.001:            # a point (a crystal's tip): weld its ring into one vertex
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _obj(name, bm, material, coll)


def cyl(name, p0, p1, r, material, coll, seg=10, caps=True):
    L = (Vector(p1) - Vector(p0)).length
    return axial(name, p0, p1, [(0.0, r), (L, r)], material, coll, seg=seg, cap0=caps, cap1=caps)


def ring(name, centre, axis, r, width, thick, material, coll, seg=16):
    """A flat band (hoop) round an axis: inner radius r, width along the axis, thick outward."""
    c, a = Vector(centre), Vector(axis).normalized()
    p0, p1 = c - a * (width / 2), c + a * (width / 2)
    return axial(name, p0, p1, [(0.0, r), (0.0, r + thick), (width, r + thick), (width, r)], material, coll,
                 seg=seg, cap0=False, cap1=False)


def crystal(name, base, direction, length, radius, material, coll):
    """A six-sided crystal: a short point at the base, the long body, the tip."""
    d = Vector(direction).normalized()
    b = Vector(base)
    prof = [(0.0, radius * 0.35), (length * 0.16, radius), (length * 0.70, radius * 0.88), (length, 0.0)]
    return axial(name, b, b + d * length, prof, material, coll, seg=6, cap0=True, cap1=False)


def gear(name, centre, axis, r, teeth, material, coll, thick=0.12):
    c, a = Vector(centre), Vector(axis).normalized()
    out = [axial(name, c - a * thick / 2, c + a * thick / 2, [(0.0, r * 0.25), (0.0, r), (thick, r), (thick, r * 0.25)],
                 material, coll, seg=max(12, teeth), cap0=False, cap1=False)]
    out.append(cyl(name + "_hub", c - a * thick, c + a * thick, r * 0.28, material, coll, seg=8))
    # the spokes and the teeth, in the gear's plane
    u = a.orthogonal().normalized()
    v = a.cross(u).normalized()
    for k in range(4):
        ang = math.pi * k / 4
        e = u * math.cos(ang) + v * math.sin(ang)
        out.append(beam(name + "_spoke", c - e * r * 0.95, c + e * r * 0.95, thick * 0.9, r * 0.14, material, coll))
    for k in range(teeth):
        ang = 2 * math.pi * k / teeth
        e = u * math.cos(ang) + v * math.sin(ang)
        out.append(beam(name + "_tooth", c + e * (r - 0.02), c + e * (r + r * 0.16), thick, r * 0.16, material, coll))
    return out


def propeller(name, centre, axis, r, m, coll, blades=4):
    c, a = Vector(centre), Vector(axis).normalized()
    out = [axial(name + "_hub", c - a * 0.25, c + a * 0.35, [(0.0, 0.18), (0.25, 0.22), (0.5, 0.14), (0.6, 0.02)],
                 m["brass"], coll, seg=10, cap1=False)]
    u = a.orthogonal().normalized()
    v = a.cross(u).normalized()
    for k in range(blades):
        ang = 2 * math.pi * k / blades
        e = u * math.cos(ang) + v * math.sin(ang)
        side = a.cross(e).normalized()
        tw = math.radians(28)
        wdir = side * math.cos(tw) + a * math.sin(tw)        # the blade's width, twisted toward the axis
        bm = bmesh.new()
        root, tip = c + e * 0.15, c + e * r
        pts = []
        for t, wid in ((0.0, 0.10), (0.35, 0.26), (0.8, 0.24), (1.0, 0.10)):
            p = root.lerp(tip, t)
            pts.append((p - wdir * wid, p + wdir * wid))
        verts = [(bm.verts.new(p0 - a * 0.03), bm.verts.new(p1 - a * 0.03), bm.verts.new(p1 + a * 0.03),
                  bm.verts.new(p0 + a * 0.03)) for p0, p1 in pts]
        for i in range(len(verts) - 1):
            q0, q1 = verts[i], verts[i + 1]
            for j in range(4):
                bm.faces.new((q0[j], q0[(j + 1) % 4], q1[(j + 1) % 4], q1[j]))
        bm.faces.new(list(reversed(verts[0])))
        bm.faces.new(verts[-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        out.append(_obj(name + "_blade", bm, m["brass"], coll))
    return out


def coil(name, loc, r, material, coll):
    """A rope coil lying on the deck."""
    x, y, z = loc
    return [lathe(name, [(r - 0.16, 0.0), (r, 0.0), (r + 0.02, 0.07), (r, 0.14), (r - 0.16, 0.14), (r - 0.18, 0.07),
                         (r - 0.16, 0.0)], (x, y, z), material, coll, seg=12, cap_top=False, cap_bottom=False)]


WOOD_LIGHT = (0.71, 0.98)   # T_WoodTrim's bands, as v ranges: pale timber with a strong grain (its top 316 rows of 1024)
WOOD_DARK = (0.40, 0.67)    # and dark planks (rows 318-633); the grain of both runs along u


def _grain(ob, p0, p1, band=WOOD_LIGHT, period=0.6):
    """MI_WoodTrim is a trim sheet (pale timber, dark planks, end grain, a grey strip, top to bottom), so the
    box-projected UVs every piece gets run a long one through all four: the 14 m mast came out in hoops. This lays the
    grain along p0 -> p1 instead and keeps the piece inside one band, mirrored back and forth across the grain so that
    no seam shows. For one timber: a mast, an arm, a log. Returns ob."""
    me = ob.data
    M = ob.matrix_basis
    R = M.to_3x3()
    o = Vector(p0)
    a = (Vector(p1) - o).normalized()
    lo, hi = band
    uv = me.uv_layers[0].data
    for poly in me.polygons:
        side = a.cross(R @ poly.normal)
        if side.length < 0.2:                 # an end face
            side = a.orthogonal()
        side.normalize()
        for li in poly.loop_indices:
            d = M @ me.vertices[me.loops[li].vertex_index].co - o
            t = 1.0 - abs((d.dot(side) / period) % 2.0 - 1.0)
            uv[li].uv = (d.dot(a) * UV_SCALE, lo + (hi - lo) * t)
    return ob


# ---------------------------------------------------------------- the ship

def env_r(x):
    """The envelope's radius at x (a soft cigar: blunter nose, longer tail)."""
    L = ENV_NOSE if x >= 0 else -ENV_TAIL
    k = min(1.0, abs(x) / L)
    return ENV_R * max(0.0, 1.0 - k ** 2.4) ** (1 / 2.4)


def hull_w(x):
    u = (x - HULL_X0) / (HULL_X1 - HULL_X0)
    if u < 0.55:
        f = 0.78 + 0.22 * math.sin(u / 0.55 * math.pi / 2)
    else:
        f = max(0.05, math.cos((u - 0.55) / 0.45 * math.pi / 2)) ** 0.7
    return HULL_W * f


def _hull_shape(x):
    u = (x - HULL_X0) / (HULL_X1 - HULL_X0)
    d = HULL_D * (1.0 - 0.55 * max(0.0, (u - 0.62) / 0.38) ** 1.4 - 0.30 * max(0.0, (0.12 - u) / 0.12))
    sheer = 0.45 * (2 * u - 1) ** 4 + 0.35 * max(0.0, u - 0.7) ** 2 * 4
    return hull_w(x), d, sheer


def hull_y(x, z):
    """The hull's half width at height z (the U section narrows toward the keel)."""
    w, d, sh = _hull_shape(x)
    top = DECK_Z + 0.6 + sh
    s = max(0.0, min(1.0, (top - z) / d)) ** (1 / 0.7)
    return w * math.sqrt(max(0.0, 1.0 - s * s))


def hull(m, coll):
    """The gondola: a lofted boat hull (copper below, planks above), a planked deck, the bulwark's inner face and a
    brass cap on the gunwale."""
    st = 18
    n = 8
    bm = bmesh.new()
    rings = []
    xs = [HULL_X0 + (HULL_X1 - HULL_X0) * i / (st - 1) for i in range(st)]
    for x in xs:
        w, d, sh = _hull_shape(x)
        top = DECK_Z + 0.6 + sh
        ring_ = []
        for k in range(n + 1):
            ph = math.pi * k / n
            ring_.append(bm.verts.new((x, -w * math.cos(ph), top - d * math.sin(ph) ** 0.7)))
        rings.append(ring_)
    for i in range(st - 1):
        a, b = rings[i], rings[i + 1]
        for k in range(n):
            f = bm.faces.new((a[k], b[k], b[k + 1], a[k + 1]))
            f.material_index = 1 if 2 <= k <= n - 3 else 0     # copper bottom along whole section strips: a clean line
    tr = bm.faces.new(list(reversed(rings[0])))                # the transom
    tr.material_index = 0
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    _uv_box(bm)
    me = bpy.data.meshes.new("S_Hull")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(m["wood"])
    me.materials.append(m["copper"])
    hull_ob = bpy.data.objects.new("S_Hull", me)
    coll.objects.link(hull_ob)
    out = [hull_ob]
    # the deck, the bulwark's inside and the gunwale cap
    bm = bmesh.new()
    inner, deck, outer = [], [], []
    for x in xs:
        w, d, sh = _hull_shape(x)
        top = DECK_Z + 0.6 + sh
        wi = max(0.02, w - 0.12)
        dz = DECK_Z + sh * 0.85
        outer.append((Vector((x, -w, top)), Vector((x, w, top))))
        inner.append((Vector((x, -wi, top)), Vector((x, wi, top)), Vector((x, -wi, dz)), Vector((x, wi, dz))))
    deck_bm, cap_bm = bmesh.new(), bmesh.new()
    for i in range(st - 1):
        (l0t, r0t, l0d, r0d), (l1t, r1t, l1d, r1d) = inner[i], inner[i + 1]
        deck_bm.faces.new([deck_bm.verts.new(p) for p in (l0d, l1d, r1d, r0d)])
        bm.faces.new([bm.verts.new(p) for p in (l0t, l0d, l1d, l1t)])          # inner bulwark, port side
        bm.faces.new([bm.verts.new(p) for p in (r0t, r1t, r1d, r0d)])          # starboard
        (ol0, or0), (ol1, or1) = outer[i], outer[i + 1]
        cap_bm.faces.new([cap_bm.verts.new(p + Vector((0, 0, 0.04))) for p in (ol0, ol1, l1t, l0t)])
        cap_bm.faces.new([cap_bm.verts.new(p + Vector((0, 0, 0.04))) for p in (r0t, r1t, or1, or0)])
    for b_ in (bm, deck_bm, cap_bm):
        bmesh.ops.remove_doubles(b_, verts=b_.verts, dist=0.001)
        b_.normal_update()
    for f in bm.faces:                  # the bulwark's inner face looks inward (toward y = 0)
        if f.normal.y * f.calc_center_median().y > 0:
            f.normal_flip()
    for b_ in (deck_bm, cap_bm):        # the deck and the cap look up
        for f in b_.faces:
            if f.normal.z < 0:
                f.normal_flip()
    out.append(_obj("S_Bulwark", bm, m["wood"], coll))
    out.append(_obj("S_Deck", deck_bm, m["wood"], coll))
    out.append(_obj("S_Gunwale", cap_bm, m["brass"], coll))
    # portholes along both sides
    for side in (-1, 1):
        for x in (-4.2, -2.2, 2.8, 4.6):
            z = DECK_Z - 0.45
            c = Vector((x, side * (hull_y(x, z) + 0.03), z))
            out.append(ring("S_Porthole", c, (0, side, 0), 0.22, 0.08, 0.09, m["brass"], coll, seg=12))
            out.append(cyl("S_PortGlass", c - Vector((0, side * 0.03, 0)), c + Vector((0, side * 0.01, 0)), 0.22,
                           m["glass"], coll, seg=12))
    # repairs: mismatched planks over the wood, iron plates riveted over the copper (mostly on the -y side)
    for x0, x1, z0, z1, side, key in ((-3.2, -1.9, DECK_Z - 0.05, DECK_Z + 0.35, -1, "repair"),
                                      (2.0, 3.4, DECK_Z - 0.3, DECK_Z + 0.05, -1, "repair"),
                                      (-5.6, -4.9, DECK_Z + 0.0, DECK_Z + 0.4, -1, "repair"),
                                      (-1.0, 0.4, DECK_Z - 1.55, DECK_Z - 0.95, -1, "iron"),
                                      (3.4, 4.3, DECK_Z - 1.45, DECK_Z - 1.0, -1, "iron"),
                                      (-4.6, -3.8, DECK_Z - 1.4, DECK_Z - 0.9, 1, "iron"),
                                      (0.5, 1.8, DECK_Z - 0.1, DECK_Z + 0.3, 1, "repair")):
        out.append(_hull_patch("S_Repair", x0, x1, z0, z1, side, m[key], coll))
    return out


def _hull_patch(name, x0, x1, z0, z1, side, material, coll, lift=0.03, n=3):
    """A plate or a plank laid on the curved hull (a small grid that follows hull_y)."""
    bm = bmesh.new()
    grid = []
    for i in range(n + 1):
        x = x0 + (x1 - x0) * i / n
        grid.append([bm.verts.new((x, side * (hull_y(x, z) + lift), z)) for z in (z0 + (z1 - z0) * j / n for j in range(n + 1))])
    for i in range(n):
        for j in range(n):
            f = bm.faces.new((grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]))
            f.normal_update()
            if f.normal.y * side < 0:
                f.normal_flip()
    return _obj(name, bm, material, coll)


def _skin(name, x0, x1, a0, a1, lift, material, coll, nx=2, na=2, jitter=0.0, seed=0):
    """A piece of cloth lying on the envelope: a grid from x0..x1 and angle a0..a1 (the envelope's convention: 0 =
    underneath, pi = on top), `lift` metres proud of the canvas, edges wobbled by `jitter` so it isn't a clean rectangle."""
    rng = random.Random(seed)
    bm = bmesh.new()
    grid = []
    for i in range(nx + 1):
        row = []
        for j in range(na + 1):
            x = x0 + (x1 - x0) * i / nx
            a = a0 + (a1 - a0) * j / na
            edge = i in (0, nx) or j in (0, na)
            if edge and jitter:
                x += rng.uniform(-jitter, jitter)
                a += rng.uniform(-jitter, jitter) / max(env_r(x), 0.5)
            r = env_r(x) + lift
            row.append(bm.verts.new((x, r * math.sin(a), ENV_Z - r * math.cos(a))))
        grid.append(row)
    for i in range(nx):
        for j in range(na):
            f = bm.faces.new((grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]))
            c = f.calc_center_median()
            f.normal_update()
            if f.normal.dot(c - Vector((c.x, 0, ENV_Z))) < 0:
                f.normal_flip()
    return _obj(name, bm, material, coll)


def envelope(m, coll):
    out = []
    xs = [ENV_TAIL + 0.08, -9.7, -9.0, -7.8, -6.0, -3.5, -1.0, 1.5, 4.0, 6.2, 8.0, 9.2, 9.9, 10.4]
    prof = [(x - ENV_TAIL, max(0.12, env_r(x))) for x in xs]
    out.append(axial("S_Envelope", (ENV_TAIL, 0, ENV_Z), (ENV_NOSE + 2, 0, ENV_Z), prof, m["canvas"], coll, seg=24,
                     cap0=True, cap1=False))
    # brass hoops (two have gone green with patina)
    for x in (-7.6, -4.6, -1.6, 1.4, 4.4, 7.4):
        key = "verdigris" if x in (-7.6, 4.4) else "brass"
        out.append(ring("S_Hoop", (x, 0, ENV_Z), (1, 0, 0), env_r(x) - 0.04, 0.38, 0.13, m[key], coll, seg=24))
    # the side strakes (a brass strip along each flank) and a keel strip underneath
    for ang in (math.pi / 2, -math.pi / 2, math.pi):
        bm = bmesh.new()
        sx = [-8.8 + i * 0.9 for i in range(21)]
        prev = None
        for x in sx:
            r = env_r(x) + 0.05
            half = 0.2 / max(r, 0.5)
            pa = Vector((x, r * math.sin(ang - half), ENV_Z - r * math.cos(ang - half)))
            pb = Vector((x, r * math.sin(ang + half), ENV_Z - r * math.cos(ang + half)))
            cur = (bm.verts.new(pa), bm.verts.new(pb))
            if prev:
                bm.faces.new((prev[0], cur[0], cur[1], prev[1]))
            prev = cur
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        for f in bm.faces:              # outward
            if f.normal.dot(f.calc_center_median() - Vector((f.calc_center_median().x, 0, ENV_Z))) < 0:
                f.normal_flip()
        out.append(_obj("S_Strake", bm, m["brass"], coll))
    # canvas patches: years of repairs, most of them on the side the town sees (-y: angles near 3*pi/2).
    # (x, angle round the axis: 0 = underneath, pi = on top, 3*pi/2 = the -y flank; size, tone)
    rng = random.Random(7)
    patches = ((-3.0, 2.4, 1.3, "patch"), (3.1, 2.0, 1.0, "patch2"), (-6.2, 1.2, 0.9, "patch"), (5.6, 3.6, 1.1, "patch"),
               (0.2, 4.3, 1.2, "patch2"), (-5.4, 4.0, 1.4, "patch2"), (-3.6, 4.9, 0.8, "patch"), (2.9, 4.6, 1.5, "patch"),
               (6.3, 4.2, 0.9, "patch2"), (-1.2, 3.5, 0.7, "patch"), (4.9, 5.2, 0.7, "patch2"), (-7.0, 4.5, 0.8, "patch"))
    for x, ang, s, key in patches:
        out.append(_skin("S_Patch", x - s * 0.55, x + s * 0.55, ang - s * 0.28 / env_r(x) * 2, ang + s * 0.28 / env_r(x) * 2,
                         0.03 + 0.01 * rng.random(), m[key], coll, nx=2, na=2, jitter=0.04, seed=rng.randint(0, 999)))
    # a waxed tarp lashed over a torn panel, three lashings across it
    out.append(_skin("S_Tarp", -2.3, 0.4, 3.85, 4.75, 0.07, m["tarp"], coll, nx=4, na=4, jitter=0.07, seed=3))
    for x in (-1.9, -0.95, 0.0):
        out.append(_skin("S_Lashing", x - 0.06, x + 0.06, 3.7, 4.9, 0.1, m["rope"], coll, nx=1, na=6))
    # the nose cowl, its cage and the prow crystal
    r0 = env_r(9.8) + 0.1
    out.append(axial("S_Cowl", (9.8, 0, ENV_Z), (11.6, 0, ENV_Z),
                     [(0.0, r0), (0.2, r0 + 0.12), (1.5, r0 + 0.1), (1.75, r0 - 0.15), (1.6, r0 - 0.45)],
                     m["brass"], coll, seg=24, cap0=False, cap1=False))
    out.append(crystal("S_ProwCrystal", (10.2, 0, ENV_Z), (1, 0, 0), 5.0, 1.05, m["blue"], coll))
    for k in range(6):
        a = 2 * math.pi * k / 6 + 0.3
        p0 = Vector((11.5, (r0 - 0.2) * math.cos(a), ENV_Z + (r0 - 0.2) * math.sin(a)))
        p1 = Vector((12.9, 0.95 * math.cos(a), ENV_Z + 0.95 * math.sin(a)))
        out.append(beam("S_CageBar", p0, p1, 0.12, 0.12, m["brass"], coll))
    out.append(ring("S_CageRing", (12.9, 0, ENV_Z), (1, 0, 0), 0.9, 0.22, 0.1, m["brass"], coll, seg=12))
    # the tail crystals, fanned like fins
    tail = Vector((ENV_TAIL + 0.6, 0, ENV_Z))
    for i, (d, L, r, key) in enumerate((((-1, 0, 0.05), 3.4, 0.55, "violet"), ((-0.75, 0, 0.66), 3.0, 0.45, "blue"),
                                        ((-0.75, 0, -0.6), 2.6, 0.42, "blue"), ((-0.7, 0.62, 0.2), 2.8, 0.42, "violet"),
                                        ((-0.7, -0.62, 0.2), 2.8, 0.42, "violet"))):
        out.append(crystal("S_TailCrystal", tail, d, L, r, m[key], coll))
    out.append(ring("S_TailCollar", (ENV_TAIL + 0.7, 0, ENV_Z), (1, 0, 0), 0.75, 0.4, 0.12, m["brass"], coll, seg=12))
    # small crystals growing through the canvas
    for x, ang, L in ((8.4, 2.7, 1.0), (8.9, 3.4, 0.8), (-8.2, 2.9, 0.9), (6.9, 1.4, 0.7)):
        r = env_r(x)
        n_ = Vector((0.15, math.sin(ang), -math.cos(ang))).normalized()
        out.append(crystal("S_SmallCrystal", Vector((x, 0, ENV_Z)) + Vector((0, math.sin(ang), -math.cos(ang))) * (r - 0.2),
                           n_, L, 0.18, m["blue"], coll))
    return out


def gondola_kit(m, coll):
    """The cabin, the stacks, the propellers, the gears and the crystal pods on the gondola."""
    out = []
    cx = 0.4
    out.append(box("S_Cabin", (3.4, 2.6, 2.3), (cx, 0, DECK_Z), m["wood"], coll))
    out.append(box("S_CabinRoof", (3.7, 2.9, 0.16), (cx, 0, DECK_Z + 2.3), m["brass"], coll))
    out.append(lathe("S_Dome", [(1.15, 0.0), (1.1, 0.35), (0.9, 0.72), (0.55, 1.0), (0.12, 1.12)],
                     (cx, 0, DECK_Z + 2.46), m["brass"], coll, seg=16, cap_bottom=False))
    out.append(lathe("S_Spike", [(0.14, 0.0), (0.0, 0.7)], (cx, 0, DECK_Z + 3.56), m["brass"], coll, seg=8))
    for sx in (-0.85, 1.65):
        c = Vector((cx + sx - 0.4, -1.32, DECK_Z + 1.45))
        out.append(ring("S_CabinPort", c, (0, 1, 0), 0.24, 0.08, 0.08, m["brass"], coll, seg=12))
        out.append(cyl("S_CabinGlass", c + Vector((0, 0.02, 0)), c + Vector((0, 0.05, 0)), 0.24, m["glass"], coll, seg=12))
    out.append(box("S_Door", (0.95, 0.08, 1.85), (cx + 0.4, -1.34, DECK_Z), m["door"], coll))
    out.append(box("S_DoorFrame", (1.15, 0.05, 2.0), (cx + 0.4, -1.31, DECK_Z), m["brass"], coll))
    # the stacks at the stern
    for sy in (-0.7, 0.7):
        x = -4.4
        out.append(lathe("S_Stack", [(0.3, DECK_Z), (0.3, DECK_Z + 2.8), (0.38, DECK_Z + 2.9), (0.38, DECK_Z + 3.15),
                                     (0.3, DECK_Z + 3.15)], (x, sy, 0), m["iron"], coll, seg=10, cap_top=False))
        out.append(lathe("S_StackSoot", [(0.3, DECK_Z + 3.05), (0.0, DECK_Z + 3.05)], (x, sy, 0), m["soot"], coll,
                         seg=10, cap_top=False, cap_bottom=False))
        out.append(ring("S_StackBand", (x, sy, DECK_Z + 1.4), (0, 0, 1), 0.3, 0.22, 0.06, m["brass"], coll, seg=10))
    # propellers: one at the stern, two on outriggers
    sz = DECK_Z - 0.35
    out.append(cyl("S_Shaft", (HULL_X0 + 0.2, 0, sz), (HULL_X0 - 0.9, 0, sz), 0.1, m["iron"], coll, seg=8))
    out += propeller("S_PropStern", (HULL_X0 - 1.0, 0, sz), (-1, 0, 0), 1.25, m, coll)
    for side in (-1, 1):
        x = -3.4
        p_in = Vector((x, side * (hull_y(x, DECK_Z - 0.3) - 0.1), DECK_Z - 0.3))
        p_out = Vector((x, side * 3.9, DECK_Z - 0.3))
        out.append(beam("S_Outrigger", p_in, p_out, 0.22, 0.22, m["copper"], coll))
        out.append(axial("S_Pod", p_out + Vector((0.7, 0, 0)), p_out + Vector((-0.8, 0, 0)),
                         [(0.0, 0.08), (0.3, 0.3), (1.2, 0.3), (1.5, 0.1)], m["copper"], coll, seg=10))
        out += propeller("S_PropSide", p_out + Vector((-0.95, 0, 0)), (-1, 0, 0), 1.05, m, coll)
    # gears on the port flank, near the bow
    for (x, z, r, t) in ((4.1, DECK_Z - 0.35, 0.58, 12), (5.1, DECK_Z + 0.05, 0.4, 9)):
        out += gear("S_Gear", (x, -(hull_y(x, z) + 0.1), z), (0, 1, 0), r, t, m["brass"], coll)
    # the crystal pods: one hanging off the port quarter by the gangway, one standing on the foredeck
    pa = Vector((-1.5, -3.05, DECK_Z - 1.0))      # between the port outrigger (x -3.4, its propeller) and the gangway
    out.append(crystal("S_PodCrystalA", pa + Vector((0, 0, -1.25)), (0, 0, 1), 2.9, 0.55, m["blue"], coll))
    out.append(crystal("S_PodCrystalA2", pa + Vector((0, 0, -0.9)), (0, 0, -1), 0.9, 0.45, m["violet"], coll))
    for dz in (-0.55, 0.45):
        out.append(ring("S_PodRing", pa + Vector((0, 0, dz)), (0, 0, 1), 0.66, 0.16, 0.08, m["brass"], coll, seg=12))
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        e = Vector((math.cos(a), math.sin(a), 0)) * 0.7
        out.append(beam("S_PodBar", pa + e + Vector((0, 0, -0.6)), pa + e + Vector((0, 0, 0.6)), 0.08, 0.08, m["brass"], coll))
    out.append(beam("S_PodArm", pa + Vector((0, 0.65, 0.45)), Vector((pa.x, -(hull_y(pa.x, DECK_Z - 0.2) - 0.05), DECK_Z - 0.2)),
                    0.16, 0.16, m["copper"], coll))
    pb = Vector((5.0, 0.35, DECK_Z))
    out.append(lathe("S_PodBase", [(0.75, 0.0), (0.75, 0.2), (0.5, 0.3)], tuple(pb), m["brass"], coll, seg=12))
    out.append(crystal("S_PodCrystalB", pb + Vector((0, 0, 0.25)), (0, 0, 1), 2.8, 0.6, m["blue"], coll))
    for dz in (0.6, 1.7):
        out.append(ring("S_PodRing", pb + Vector((0, 0, dz)), (0, 0, 1), 0.72, 0.16, 0.08, m["brass"], coll, seg=12))
    for k in range(4):
        a = k * math.pi / 2
        e = Vector((math.cos(a), math.sin(a), 0)) * 0.76
        out.append(beam("S_PodBar", pb + e + Vector((0, 0, 0.3)), pb + e + Vector((0, 0, 1.9)), 0.08, 0.08, m["brass"], coll))
    return out


def rigging(m, coll):
    """The suspension ropes from the envelope down to the gunwale, and the gangway to the landing deck."""
    out = []
    for x in (-4.4, -1.5, 1.6, 4.3):
        w, d, sh = _hull_shape(x)
        for side in (-1, 1):
            top = Vector((x, side * 2.1, ENV_Z - env_r(x) * 0.86))
            bot = Vector((x, side * (w - 0.06), DECK_Z + 0.62 + sh))
            out.append(beam("S_Rope", top, bot, 0.07, 0.07, m["rope"], coll))
    # the copper pipe from the cabin roof into the envelope
    out.append(cyl("S_Pipe", (2.0, 0.5, DECK_Z + 2.4), (2.0, 0.5, ENV_Z - env_r(2.0) + 0.3), 0.12, m["copper"], coll, seg=8))
    # the gangway: landing deck's back edge -> the gunwale by the cabin door
    lx = LAND[0]
    p0 = Vector((lx, LAND[1] + 3.0, LAND_Z + 0.02))
    w, d, sh = _hull_shape(lx)
    p1 = Vector((lx, -(w - 0.05), DECK_Z + 0.62 + sh))
    out.append(beam("S_Gangway", p0, p1, 1.25, 0.08, m["wood"], coll))
    M, L = _frame(p0, p1)
    n_ = int(L / 0.42)
    for i in range(1, n_):
        c = p0.lerp(p1, i / n_)
        out.append(beam("S_Cleat", c + Vector((-0.55, 0, 0.05)), c + Vector((0.55, 0, 0.05)), 0.07, 0.05, m["wood"], coll))
    for s in (-0.62, 0.62):
        out.append(beam("S_GangRail", p0 + Vector((s, 0, 0.95)), p1 + Vector((s, 0, 0.95)), 0.06, 0.06, m["rope"], coll))
        for t in (0.0, 0.5, 1.0):
            c = p0.lerp(p1, t) + Vector((s, 0, 0))
            out.append(beam("S_GangPost", c, c + Vector((0, 0, 1.0)), 0.08, 0.08, m["wood"], coll))
    return out


def ship(into="SHIP"):
    c = coll(into)
    m = _mats()
    out = hull(m, c) + envelope(m, c) + gondola_kit(m, c) + rigging(m, c)
    return out


# ---------------------------------------------------------------- the port: landing deck and mast

def landing(m, into):
    """The landing quay (Raphael, 2026-12-11: "rather than a wooden platform I'd prefer a stone one"): a battered
    fieldstone block on a base course, paved on top, a pier at each corner, a parapet with capstones between the piers,
    and a solid stone stair along the front (-y) face. The stair rises to the west, so the game's camera (it looks from
    +x, -y) sees the risers. The parapet is open where the stair comes up (front, west end) and where the gangway leaves
    (back, middle). Same centre, size and height as the wooden deck on stilts it replaces (LAND, 6 x 6 m, top at LAND_Z),
    so the gangway and the ship are where they were."""
    c = coll(into)
    out = []
    stone, block = m["stone"], m["block"]
    rng = random.Random(22)
    lx, ly = LAND
    x0, x1, y0, y1 = lx - 3, lx + 3, ly - 3, ly + 3
    # the body: a base course, the battered wall, the paving slab (it overhangs the wall a little)
    out.append(box("P_QuayBase", (7.0, 7.0, 0.45), (lx, ly, 0.0), block, c, taper=0.975))
    out.append(box("P_QuayBody", (6.6, 6.6, LAND_Z - 0.18), (lx, ly, 0.0), stone, c, taper=0.93))
    out.append(box("P_QuayPaving", (6.4, 6.4, 0.2), (lx, ly, LAND_Z - 0.2), block, c))
    # a pier at each corner, from the ground to above the parapet
    pier_h = LAND_Z + 1.15
    for sx in (-1, 1):
        for sy in (-1, 1):
            px, py = lx + sx * 3.05, ly + sy * 3.05
            out.append(box("P_QuayPier", (1.05, 1.05, pier_h), (px, py, 0.0), stone, c, taper=0.74))
            out.append(box("P_QuayPierCap", (0.95, 0.95, 0.16), (px, py, pier_h), block, c, taper=0.8))
    # the parapet: a low wall on the paving's edge, hand-laid capstones on it, a post at each open end
    par_h, par_t, par_r = 0.8, 0.4, 2.95

    def parapet(a, b, side, along_x):
        """A run from a to b (metres from the quay's middle) on the side at +-par_r."""
        mid, length = (a + b) / 2, b - a
        if along_x:
            out.append(box("P_Parapet", (length, par_t, par_h), (lx + mid, ly + side * par_r, LAND_Z), stone, c))
        else:
            out.append(box("P_Parapet", (par_t, length, par_h), (lx + side * par_r, ly + mid, LAND_Z), stone, c))
        n = max(1, round(length / 0.85))
        for k in range(n):
            t = a + length * (k + 0.5) / n
            size = (length / n - 0.03, par_t + 0.12, rng.uniform(0.12, 0.17))
            off = rng.uniform(-0.015, 0.015)
            if along_x:
                out.append(box("P_Capstone", size, (lx + t, ly + side * par_r + off, LAND_Z + par_h), block, c,
                               rot=rng.uniform(-1.5, 1.5)))
            else:
                out.append(box("P_Capstone", size, (lx + side * par_r + off, ly + t, LAND_Z + par_h), block, c,
                               rot=90 + rng.uniform(-1.5, 1.5)))

    def post(x, y):
        out.append(box("P_GapPost", (0.52, 0.52, par_h + 0.22), (lx + x, ly + y, LAND_Z), stone, c, taper=0.9))
        out.append(box("P_GapPostCap", (0.6, 0.6, 0.13), (lx + x, ly + y, LAND_Z + par_h + 0.22), block, c, taper=0.8))

    stair_gap = -0.85                       # the front run starts here; west of it the stair comes up
    gang = 1.15                             # the gangway's gap is 2 x this, less the posts
    parapet(stair_gap, 2.7, -1, True)       # front
    parapet(-2.7, -gang, 1, True)           # back, west of the gangway
    parapet(gang, 2.7, 1, True)             # back, east of it
    parapet(-2.7, 2.7, -1, False)           # west
    parapet(-2.7, 2.7, 1, False)            # east
    post(stair_gap, -par_r)
    post(-gang, par_r)
    post(gang, par_r)
    # the stair: solid steps along the front face, the top landing at the west end, flush with the paving
    steps, run = 12, 0.34
    rise = LAND_Z / steps
    ya, yb = y0 - 1.8, y0 - 0.05            # the stone under the treads; its inner edge is in the quay's wall
    ta, tb = y0 - 1.83, y0 - 0.2            # the treads stop at the paving's edge (no two tops in one plane)
    xl0, xl1 = lx - 2.7, lx - 1.0           # the top landing
    out.append(box("P_StairLanding", (xl1 - xl0, yb - ya, LAND_Z - 0.1), ((xl0 + xl1) / 2, (ya + yb) / 2, 0.0), stone, c))
    out.append(box("P_StairLandingTop", (xl1 - xl0 + 0.04, tb - ta, 0.1), ((xl0 + xl1) / 2 + 0.02, (ta + tb) / 2, LAND_Z - 0.1),
                   block, c))
    for i in range(1, steps):
        xa = xl1 + (i - 1) * run
        top = LAND_Z - i * rise
        out.append(box("P_Step", (run, yb - ya, top - 0.1), (xa + run / 2, (ya + yb) / 2, 0.0), stone, c))
        out.append(box("P_Tread", (run + 0.04, tb - ta, 0.1), (xa + run / 2 + 0.02, (ta + tb) / 2, top - 0.1), block, c))
    # cargo (clear of the way from the stair to the gangway)
    out.append(place("Prop_Crate", lx - 1.9, ly + 1.8, LAND_Z, 12, into=into))
    out.append(place("Prop_Crate", lx - 2.0, ly + 0.7, LAND_Z, -8, into=into))
    out += barrel(c, (lx + 2.0, ly + 1.8, LAND_Z), name="P_Barrel")
    out += barrel(c, (lx + 2.1, ly - 1.8, LAND_Z), name="P_Barrel")
    out += coil("P_Coil", (lx + 1.1, ly - 1.7, LAND_Z), 0.45, m["rope"], c)
    out += coil("P_Coil", (lx + 1.9, ly + 0.3, LAND_Z), 0.38, m["rope"], c)
    # a lantern post inside the parapet, east of the gangway
    lp = Vector((lx + 1.9, ly + 2.45, LAND_Z))
    out.append(beam("P_LampPost", lp, lp + Vector((0, 0, 2.3)), 0.1, 0.1, m["iron"], c))
    out.append(beam("P_LampArm", lp + Vector((0, 0, 2.2)), lp + Vector((-0.45, 0, 2.2)), 0.06, 0.06, m["iron"], c))
    out.append(box("P_Lantern", (0.22, 0.22, 0.32), (lp.x - 0.45, lp.y, LAND_Z + 1.82), m["lamp"], c))
    out.append(box("P_LanternCap", (0.3, 0.3, 0.06), (lp.x - 0.45, lp.y, LAND_Z + 2.14), m["iron"], c))
    return out


def mast(m, into):
    c = coll(into)
    out = []
    mx, my = MAST
    base = Vector((mx, my, 0.0))
    out.append(box("P_MastFoot", (2.6, 2.6, 0.4), (mx, my, 0.0), m["block"], c, taper=0.96))
    out.append(box("P_MastFootUpper", (2.0, 2.0, 0.4), (mx, my, 0.4), m["stone"], c, taper=0.86))
    up = Vector((0, 0, 1))
    out.append(_grain(lathe("P_Mast", [(0.5, 0.6), (0.47, 5.0), (0.42, 10.0), (0.38, MAST_H)], (mx, my, 0.0), m["wood"],
                            c, seg=8, cap_bottom=False), base, base + up))       # one trunk: the grain runs up it
    for z in (1.6, 4.4, 8.2, 11.6, 13.6):
        r = 0.5 - 0.12 * z / MAST_H
        out.append(ring("P_MastBand", (mx, my, z), (0, 0, 1), r - 0.02, 0.36, 0.08, m["brass"], c, seg=8))
    # the crystal lantern on top
    top = MAST_H
    out.append(lathe("P_LanternBase", [(0.62, top), (0.62, top + 0.16), (0.45, top + 0.22)], (mx, my, 0.0), m["brass"],
                     c, seg=10))
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        e = Vector((math.cos(a), math.sin(a), 0)) * 0.42
        out.append(beam("P_LanternBar", base + e + Vector((0, 0, top + 0.2)), base + e + Vector((0, 0, top + 1.6)),
                        0.08, 0.08, m["brass"], c))
    out.append(lathe("P_LanternTop", [(0.55, top + 1.6), (0.5, top + 1.75), (0.2, top + 1.95), (0.0, top + 2.05)],
                     (mx, my, 0.0), m["brass"], c, seg=10, cap_bottom=True))
    out.append(crystal("P_LanternCrystal", base + Vector((0, 0, top + 0.25)), (0, 0, 1), 1.35, 0.27, m["blue"], c))
    # the crossarm toward the ship, its brace, the pulley and the mooring line to the tail
    arm0 = base + Vector((0.3, 0, 12.6))
    arm1 = base + Vector((3.4, 0, 12.6))
    out.append(_grain(beam("P_Arm", arm0, arm1, 0.3, 0.32, m["wood"], c), arm0, arm1))
    br0, br1 = base + Vector((0.3, 0, 10.6)), base + Vector((2.2, 0, 12.5))
    out.append(_grain(beam("P_ArmBrace", br0, br1, 0.2, 0.2, m["wood"], c), br0, br1))
    out.append(ring("P_ArmBand", arm1 - Vector((0.3, 0, 0)), (1, 0, 0), 0.19, 0.2, 0.05, m["brass"], c, seg=8))
    pul = arm1 + Vector((-0.2, 0, -0.45))
    out.append(axial("P_Pulley", pul - Vector((0, 0.1, 0)), pul + Vector((0, 0.1, 0)),
                     [(0.0, 0.32), (0.05, 0.36), (0.15, 0.36), (0.2, 0.32)], m["brass"], c, seg=12))
    out.append(beam("P_Mooring", pul, Vector((ENV_TAIL + 1.0, -1.2, ENV_Z - 0.9)), 0.07, 0.07, m["rope"], c))
    # hanging ropes: the hook line and the winch line
    out.append(beam("P_HookLine", arm1 + Vector((-1.2, 0, -0.1)), arm1 + Vector((-1.2, 0, -4.4)), 0.05, 0.05, m["rope"], c))
    out.append(box("P_Hook", (0.12, 0.12, 0.35), tuple(arm1 + Vector((-1.2, 0, -4.75))), m["iron"], c))
    winch = base + Vector((0.9, 0, 7.4))
    out.append(beam("P_WinchLine", pul + Vector((0, 0, -0.3)), winch + Vector((0.3, 0, 0.35)), 0.05, 0.05, m["rope"], c))
    for wz, gr in ((7.4, 0.75), (1.55, 0.6)):
        w0 = base + Vector((0.9, -0.7, wz))
        w1 = base + Vector((0.9, 0.7, wz))
        out.append(_grain(cyl("P_WinchDrum", w0, w1, 0.36, m["wood"], c, seg=10), w0, w1, WOOD_DARK))
        out.append(cyl("P_WinchAxle", w0 - Vector((0, 0.3, 0)), w1 + Vector((0, 0.15, 0)), 0.07, m["iron"], c, seg=6))
        out += gear("P_WinchGear", w0 - Vector((0, 0.12, 0)), (0, 1, 0), gr, 12, m["brass"], c)
        out.append(beam("P_Crank", w0 - Vector((0, 0.32, 0)), w0 - Vector((0, 0.32, 0.6)), 0.08, 0.08, m["iron"], c))
        out.append(beam("P_CrankGrip", w0 - Vector((0, 0.32, 0.6)), w0 - Vector((0, 0.6, 0.6)), 0.08, 0.08, m["wood"], c))
        for s in (-0.6, 0.6):           # brackets from the mast to both ends of the drum
            b0, b1 = base + Vector((0.2, s, wz - 0.45)), base + Vector((0.95, s, wz - 0.1))
            out.append(_grain(beam("P_WinchBracket", b0, b1, 0.12, 0.22, m["wood"], c), b0, b1))
    return out


def port(into="PORT"):
    m = _mats()
    return mast(m, into) + landing(m, into)


def build(into_port="PORT", into_ship="SHIP"):
    clear(into_port)
    clear(into_ship)
    a = port(into_port)
    b = ship(into_ship)
    return a, b


# ---------------------------------------------------------------- finishing

KIT_BASES = ("MI_WoodTrim", "MI_RockTrim", "MI_Plaster", "MI_Brick", "MI_RedBrick", "MI_UnevenBrick", "MI_RoundTiles",
             "MI_WoodTrim_Wear", "MI_WindowGlass")


def _kit_base(name):
    for b in KIT_BASES:
        if name == b or (name.startswith(b + ".") and name[len(b) + 1:].isdigit()):
            return b
    return None


def join(cname, name):
    """Join every mesh of a collection into one object (kit duplicates made single-user first), one material per kit
    base name (MI_WoodTrim.012 -> MI_WoodTrim), transforms applied."""
    c = bpy.data.collections[cname]
    objs = [o for o in c.objects if o.type == "MESH"]
    for o in objs:
        o.data = o.data.copy()
        # bmesh-made parts call their UV layer "Float2", kit pieces "UVMap": one name, or the join keeps two layers
        # and the kit pieces lose their UVs on the one the material reads
        if o.data.uv_layers:
            o.data.uv_layers[0].name = "UVMap"
    canon = {}
    for mt in bpy.data.materials:
        b = _kit_base(mt.name)
        if b and (b not in canon or mt.name == b):
            canon[b] = mt
    for o in objs:
        for i, mt in enumerate(o.data.materials):
            b = _kit_base(mt.name) if mt else None
            if b:
                o.data.materials[i] = canon[b]
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = name
    ob.data.name = name
    _merge_slots(ob)
    return ob


def _merge_slots(ob):
    """One slot per material (the join leaves a slot per source object): faces move to the first slot holding their
    material, then Blender's own operator drops the emptied slots and renumbers (me.materials.clear() would reset
    every face to slot 0)."""
    me = ob.data
    first = {}
    remap = []
    for i, mt in enumerate(me.materials):
        key = mt.name if mt else None
        first.setdefault(key, i)
        remap.append(first[key])
    for p in me.polygons:
        p.material_index = remap[p.material_index]
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.material_slot_remove_unused()


def tris(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


CLEAN = ("P_CrystalBlue", "P_CrystalViolet", "P_LampGlow", "P_PortGlass")   # never grimed


def _ss(e0, e1, x):
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


def _grime(ob, ship, seed=0):
    """Weathering as a vertex colour (glTF COLOR_0; Godot multiplies it into the albedo): an all-over mottle, and for
    the ship rain streaks and underside dirt on the canvas, soot from the stacks drifting back onto the envelope, and
    grime climbing the hull; for the port, mud splashed up the posts and the stairs. Build coordinates (before the
    centring shift). The crystals, the lamp and the glass stay clean."""
    from mathutils import noise
    me = ob.data
    off = Vector((seed * 7.3, seed * 3.1, 11.0))
    vals = []
    for v in me.vertices:
        p = v.co
        g = 0.84 + 0.16 * max(-1.0, min(1.0, noise.fractal(p * 0.45 + off, 0.5, 2.0, 3)))
        if ship:
            if p.z < DECK_Z + 0.7:                                  # the hull: dirt from the keel up, streaked
                low = _ss(DECK_Z + 0.4, DECK_Z - 2.2, p.z)
                st = noise.noise(Vector((p.x * 2.2, p.y * 2.2, p.z * 0.25)) + off)
                g *= 1.0 - 0.45 * low - 0.18 * max(0.0, st) * low
            elif p.z > DECK_Z + 2.6:                                # the envelope (and what's on it)
                under = max(0.0, (ENV_Z - p.z) / ENV_R)
                st = noise.noise(Vector((p.x * 1.3, p.y * 1.3, p.z * 0.12)) + off * 0.7)
                g *= 1.0 - 0.30 * under - 0.22 * max(0.0, st)
            soot = 0.0                                              # the stacks' smoke, drifting aft and up
            for k in range(6):
                c = Vector((-4.4 - 1.3 * k, 0.0, DECK_Z + 3.3 + 0.9 * k))
                d2 = (p - c).length_squared
                soot = max(soot, math.exp(-d2 / (2 * 1.9 ** 2)))
            g *= 1.0 - 0.7 * soot
        else:
            g *= 0.62 + 0.38 * _ss(0.0, 1.0, p.z)                   # mud on everything near the ground
        vals.append(max(0.3, min(1.0, g)))
    attr = me.color_attributes.get("Grime") or me.color_attributes.new("Grime", "BYTE_COLOR", "CORNER")
    clean = {i for i, mt in enumerate(me.materials) if mt and mt.name in CLEAN}
    for poly in me.polygons:
        keep = poly.material_index in clean
        for li in poly.loop_indices:
            g = 1.0 if keep else vals[me.loops[li].vertex_index]
            attr.data[li].color = (g, g * 0.96, g * 0.9, 1.0)
    me.color_attributes.active_color = attr
    me.color_attributes.render_color_index = me.color_attributes.active_color_index


def finish(port_coll="PORT", ship_coll="SHIP", rough=True, grime=True, seed=22):
    """Join each part into one object (E22_port, E22_airship), give it the kit town's hand-made wobble (qrough's
    densify + deform with only tilt and noise: no roof sag on a ship), smooth by angle (crystals stay faceted), then
    put the compound's bottom-centre on the origin. The airship's own origin goes to its centre, for the bob.
    Needs qrough.py exec'd. Returns (port, ship)."""
    po = join(port_coll, "E22_port")
    so = join(ship_coll, "E22_airship")
    if rough:
        for ob, s in ((po, seed), (so, seed + 1)):
            densify(ob.data, max_len=1.6, rounds=2)
            deform(ob.data, 10.0, 10.0, 1, s, sag=0.0, kick=0.0, bow=0.0, lean=0.0, tilt=0.004, wob=0.06, wob_f=0.35)
    for ob in (po, so):
        renormal(ob, 40.0)
    if grime:
        _grime(po, ship=False, seed=seed)
        _grime(so, ship=True, seed=seed + 1)
    # the compound's bottom-centre onto the origin
    pts = [ob.matrix_world @ v.co for ob in (po, so) for v in ob.data.vertices]
    cx = (min(p.x for p in pts) + max(p.x for p in pts)) / 2
    cy = (min(p.y for p in pts) + max(p.y for p in pts)) / 2
    shift = Matrix.Translation((-cx, -cy, 0.0))
    for ob in (po, so):
        ob.data.transform(shift)
        ob.data.update()
    # the airship's origin at its own centre (the envelope's axis above the gondola's middle)
    pivot = Vector(((HULL_X0 + HULL_X1) / 2 - cx, -cy, (DECK_Z + ENV_Z) / 2))
    so.data.transform(Matrix.Translation(-pivot))
    so.location = pivot
    return po, so
