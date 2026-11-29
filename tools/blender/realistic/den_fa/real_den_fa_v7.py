# real_den_fa_v7.py - Den Fa v7: the 2026-11-28 redesign (Raphael: "Keep the spider-chest decoration black suit.
# Instead of bone wings, make them more golden/dragonic"; pick <art>/picked/C_G9_den_fa_v2.png, Nano Banana 2.1, a
# front / side / back turnaround after his 2015 art). It reopens R-8: the golden dragon wings come back.
#
# v7 builds ON v6 without touching it: real_den_fa.py (v6's builder), real_den_fa_paint.py, v6's .blend and GLB stay as
# they are. v7 is a file copy of v6's .blend (the 30 d_ bones and the six clips carried), plus:
#   - 16 wing bones (WING_BONES: per side the wing's upper arm and forearm, three two-bone fingers), added to
#     DenFa_Rig; the 30 body bones' rest is untouched (real_den_fa_anims.compare still proves them against 25.10).
#   - the body: v6's parts from real_den_fa.py (coat, skirt, collar, sleeves, cuffs, gloves, legs, skull, mask, ears)
#     over a new atlas (real_den_fa_v7_paint.py: the black coat, the webs, the red collar and cuffs, gold buttons,
#     white gloves, light-brown fur, pink inner ears), the knee boots replaced by trousers over black dress shoes
#     (build_shoe), a fur tuft on the skull (build_tuft), and the folded golden dragon wings (build_wing).
#   - still one DenFa_Body, 2 surfaces (the atlas + den_fa_mask), 1 texture: the wings paint into the atlas' boxes
#     Den Fa never used ("cloth" the scaled bones, "straps" the membrane, "belt" the claws).
# v7b (2026-11-29, the refine pass: Raphael "can you refine den fa even more?"), closer to the pick: a short red collar
# (build_collar: v6's reached the mask's jaw) over a fur ruff (build_neck) with cheek tufts framing the mirror mask and
# a nape over the collar (build_fur, was build_tuft), broader bat ears (build_ear), each trouser leg one straight tube
# to a break over a fuller dress shoe (build_leg, build_shoe), and heavier wings (thicker scaled bones, the upper arm
# arching over the shoulder blade, knuckle and wrist knobs, bigger claws, pleated membranes). The rig is unchanged.
# The gloves stay v6's (real_den_fa.build_glove): his seated right hand sits in the camera's sightline to the wood
# store, and every fuller glove tried (a broader palm, thicker or curled fingers) hid log 7 or 8 at Sit t 0 / 0.5,
# where v6's hides none (v6's own hides log 7 at t 0.25 only: real_den_fa_check.log_hits).
# The wings are folded at rest (the pick's pose). The clips do not move them yet: the seated tuck (the hearth bench
# leaves 0.29-0.41 m between his back and the wall and nothing beside the chimney on his left) is the next pass, proved
# with real_den_fa_check (its clearance counts every vertex of DenFa_Body, the wings included).
#
# One call per step (the realistic README's runner, with tools/blender/realistic/den_fa on sys.path):
#   new_version()      copy v6's .blend to BLEND (refuses an existing BLEND); open BLEND in the NEXT call
#   add_wing_bones()   the 16 wing bones on DenFa_Rig (refuses if they exist)
#   (system Python)    python den_fa/real_den_fa_v7_paint.py [--overwrite]  -> BODY_PNG
#   build()            DenFa_Body (the parts joined) and real_den_fa.check (RL budgets, metal only on the mask)
#   shots(folder)      renders: rest front / q3 / side / back / gamecam (real_den_fa_check.shots)
#   export()           DenFa_Rig + DenFa_Body -> GLB (a NEW file; never over v6 or older)
import math
import os

import bmesh
import bpy
from mathutils import Vector

import anime_common as C
import anime_kit as K
import anime_merge as MG
import real_body as RB
import real_den_fa as DF

ART = C.ART
BLEND = C.BLEND + "g9_den_fa_real_v7.blend"
V6_BLEND = DF.BLEND                                     # read only (copied), never opened for writing here
BODY_PNG = ART + "textures/realistic/g9_den_fa_real_v7_body.png"
GLB = "F:/GAME I AM MAKING/shiningsun/assets/characters/custom/g9_den_fa_real_v7.glb"
SHIPPED = ("g9_den_fa.glb", "g9_den_fa_real.glb", "g9_den_fa_real_v6.glb")   # never exported over
IMAGE = "g9_den_fa_real_v7_body"
RIG, BODY, BODY_MAT, MASK_MAT, P = DF.RIG, DF.BODY, DF.BODY_MAT, DF.MASK_MAT, DF.P
SIDES = DF.SIDES

# ------------------------------------------------------------------ the wing skeleton (folded, the pick's rest)
# Per side (sx +1: his left). Blender axes: front -Y, up +Z. The wing's upper arm leaves the shoulder blade (inside the
# coat) for the elbow on top of the shoulder, behind the deltoid; the forearm rises to the wrist behind and outside
# the ear (the hooked thumb claw above it, under the 2.91 m ear tips); three fingers fan down from the wrist, each
# bent at a knuckle (two bones: the seated tuck folds the lower half), the leading finger outermost.
WING = {
    "root": (0.07, 0.13, 1.86), "elbow": (0.22, 0.25, 1.98), "wrist": (0.44, 0.30, 2.62),
    "k1": (0.70, 0.38, 1.85), "t1": (0.66, 0.36, 0.95),
    "k2": (0.58, 0.40, 1.70), "t2": (0.50, 0.38, 0.55),
    "k3": (0.42, 0.36, 1.60), "t3": (0.33, 0.33, 0.30),
    # the innermost membrane's body edge: from the elbow down the back to the waist (not bones)
    "body1": (0.21, 0.21, 1.62), "body2": (0.17, 0.17, 1.24),
}
# the hooked thumb claw from the wrist (x times sx): curling in toward the head (the pick), under the 2.91 m ear tips
THUMB = [(0.0, 0.0, 0.02), (0.02, 0.0, 0.09), (0.0, -0.01, 0.17), (-0.05, -0.02, 0.215), (-0.10, -0.025, 0.20),
         (-0.13, -0.03, 0.17)]


def wp(key, sx, wing=None):
    x, y, z = (wing or WING)[key]
    return Vector((sx * x, y, z))


def wing_bones(wing=None):
    """The 16 wing bones (name, head, tail, parent) of a wing layout (default WING; real_den_fa_v8 passes its own)."""
    out = []
    for s, sx in SIDES:
        out += [
            ('d_wing_arm.%s' % s, wp("root", sx, wing), wp("elbow", sx, wing), 'd_chest'),
            ('d_wing_fore.%s' % s, wp("elbow", sx, wing), wp("wrist", sx, wing), 'd_wing_arm.%s' % s),
        ]
        for n in (1, 2, 3):
            out += [
                ('d_wing_f%d.%s' % (n, s), wp("wrist", sx, wing), wp("k%d" % n, sx, wing), 'd_wing_fore.%s' % s),
                ('d_wing_f%db.%s' % (n, s), wp("k%d" % n, sx, wing), wp("t%d" % n, sx, wing), 'd_wing_f%d.%s' % (n, s)),
            ]
    return out


WING_BONES = wing_bones()
WING_NAMES = [b[0] for b in WING_BONES]
assert len(WING_NAMES) == 16 and not set(WING_NAMES) & set(DF.BONE_NAMES)
HEAD = dict(DF.HEAD, **{b[0]: Vector(b[1]) for b in WING_BONES})
TAIL = dict(DF.TAIL, **{b[0]: Vector(b[2]) for b in WING_BONES})


def chain(bones, blend_m=0.06, head=None, tail=None):
    """real_den_fa.chain over v7's bones (the wing bones included); head / tail: another layout's (real_den_fa_v8)."""
    HEAD_, TAIL_ = head or HEAD, tail or TAIL

    def fn(co):
        best, bi, bt = 1e9, 0, 0.0
        for i, n in enumerate(bones):
            a, b = HEAD_[n], TAIL_[n]
            ab = b - a
            t = DF.clamp01((co - a).dot(ab) / ab.length_squared)
            d = (a + ab * t - co).length
            if d < best:
                best, bi, bt = d, i, t
        n = bones[bi]
        L = (TAIL_[n] - HEAD_[n]).length
        if bi + 1 < len(bones) and (1 - bt) * L < blend_m:
            return DF.blend(n, bones[bi + 1], 0.5 - (1 - bt) * L / (2 * blend_m))
        if bi > 0 and bt * L < blend_m:
            return DF.blend(bones[bi - 1], n, 0.5 + bt * L / (2 * blend_m))
        return {n: 1.0}
    return fn


def mixw(a, b, t):
    """Two weight dicts mixed (t 0 -> a, 1 -> b)."""
    t = DF.clamp01(t)
    out = {}
    for k, v in a.items():
        out[k] = out.get(k, 0.0) + v * (1 - t)
    for k, v in b.items():
        out[k] = out.get(k, 0.0) + v * t
    return out


# ------------------------------------------------------------------ the file and the rig

def new_version():
    """v7: copy v6's .blend to BLEND (rig and clips carried; v6's file is only read). Refuses an existing BLEND and an
    open file with unsaved changes. Open BLEND in the NEXT call (a file load leaves a stale context)."""
    import shutil
    assert not os.path.exists(BLEND), "%s exists: open it instead" % BLEND
    assert not bpy.data.is_dirty, "the open file has unsaved changes: %r" % bpy.data.filepath
    shutil.copyfile(V6_BLEND, BLEND)
    return BLEND, os.path.getsize(BLEND)


def add_wing_bones():
    """The 16 wing bones on DenFa_Rig, in edit mode; the 30 body bones are not touched. Refuses a rig that has them."""
    assert C.is_open(BLEND), "not g9_den_fa_real_v7.blend: %r" % bpy.data.filepath
    arm = DF.rig()
    assert not any(b.name in WING_NAMES for b in arm.data.bones), "the wing bones exist"
    DF.rest(arm)
    for o in bpy.context.selected_objects:
        o.select_set(False)
    bpy.context.view_layer.objects.active = arm
    arm.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    eb = arm.data.edit_bones
    for name, h, t, par in WING_BONES:
        b = eb.new(name)
        b.head, b.tail, b.roll = Vector(h), Vector(t), 0.0
        b.parent = eb[par]
        b.use_connect = False
    bpy.ops.object.mode_set(mode='OBJECT')
    for n in WING_NAMES:
        arm.pose.bones[n].rotation_mode = 'QUATERNION'
    bpy.ops.wm.save_mainfile()
    return len(arm.data.bones)


# ------------------------------------------------------------------ the wings

def curve(pts):
    """A polyline's point at t in [0, 1] by arc length, and the knot params."""
    pts = [Vector(p) for p in pts]
    seg = [(b - a).length for a, b in zip(pts[:-1], pts[1:])]
    tot = sum(seg)
    knots = [0.0]
    for s in seg:
        knots.append(knots[-1] + s / tot)

    def at(t):
        t = DF.clamp01(t)
        for i in range(len(seg)):
            if t <= knots[i + 1] or i == len(seg) - 1:
                f = (t - knots[i]) / max(knots[i + 1] - knots[i], 1e-9)
                return pts[i].lerp(pts[i + 1], DF.clamp01(f))
    return at, knots


def finger_w(n, s, knot):
    """A finger's weight at param t: its first bone, its second past the knuckle (blended over +-0.08)."""
    a, b = 'd_wing_f%d.%s' % (n, s), 'd_wing_f%db.%s' % (n, s)
    return lambda t: DF.blend(a, b, 0.5 + (t - knot) / 0.16)


def trunk_w(co):
    """The coat body's weights by height only (real_den_fa.torso_w without its shoulder-cap share of the arms)."""
    z = co.z
    if z < 1.30:
        return {'d_hips': 1.0}
    if z < 1.46:
        return DF.blend('d_hips', 'd_spine', (z - 1.30) / 0.16)
    if z < 1.62:
        return DF.blend('d_spine', 'd_chest', (z - 1.46) / 0.16)
    return {'d_chest': 1.0}


def body_w(s, at, trunk=None):
    """The innermost membrane's body edge (the elbow down the back to the waist): the wing's upper arm at the elbow,
    then the trunk by height (trunk: another skeleton's trunk weights, real_den_fa_v8; default trunk_w)."""
    trunk = trunk or trunk_w

    def fn(t):
        co = at(t)
        if t < 0.15:
            return mixw({'d_wing_arm.' + s: 1.0}, trunk(co), t / 0.15)
        return trunk(co)
    return fn


PLEAT = 0.016       # v7b: the folded membrane's pleats (m, out and in along N, alternate columns; none at the wrist)


def build_membrane(bm, idx, A, B, wA, wB, sx, depth, cols=6, rows=9, billow=0.05, thick=0.006, seed=0, t0=0.05,
                   pleat=PLEAT):
    """One membrane panel between two edge curves (A, B: at(t), t 0 at the wrist), rows down from the wrist, the
    trailing edge scalloped up between the two (depth) and ragged; it billows back and out between its edges. Weights
    (wA, wB: t -> {bone: w}) blend across the panel; recorded by position in idx (outer and inner sheets). The top row
    starts t0 down the edges (two fingers meet at the wrist: a row there would collapse to a point; the wrist's knob
    covers the gap). v7b: 6 columns (v7 4), the inner ones pleated out / in alternately (odd columns the ridges: the
    painter's light bands at u 1/6, 1/2, 5/6), the pleats growing from nothing at the wrist."""
    rnd = __import__("random").Random(seed)
    N = Vector((sx * 0.35, 1.0, 0.0)).normalized()
    grid, wts = [], []
    jag = [0.0] + [rnd.uniform(-0.035, 0.02) for _ in range(cols - 1)] + [0.0]
    for j in range(rows + 1):
        s = j / rows
        row, wrow = [], []
        for i in range(cols + 1):
            c = i / cols
            t_end = 1.0 - depth * math.sin(math.pi * c) + (jag[i] if j == rows else 0.0)
            t = (t0 + (1.0 - t0) * s) * t_end
            fold = 0.0 if i in (0, cols) else pleat * (1.0 if i % 2 else -1.0) * min(1.0, s * 1.6)
            p = A(t).lerp(B(t), c) + N * (billow * math.sin(math.pi * c) * math.sin(math.pi * min(1.0, s * 1.2)) ** 0.5 + fold)
            row.append(p)
            wrow.append(mixw(wA(t), wB(t), c))
        grid.append(row)
        wts.append(wrow)
    before = set(bm.verts)
    params = RB.grid_slab(bm, grid, thick, lambda p: -N)
    for v in set(bm.verts) - before:
        # the slab's outer vertex sits on a grid point; the inner one thick behind it: find its grid cell by position
        q = v.co + N * thick
        for j, row in enumerate(grid):
            for i, p in enumerate(row):
                if (p - v.co).length < 1e-7 or (p - q).length < 1e-7:
                    idx[tuple(round(c_, 6) for c_ in v.co)] = wts[j][i]
                    break
    return params


def build_wing(name, mat, s, sx, wing=None, trunk=None):
    """One folded golden dragon wing: the scaled upper arm and forearm, the hooked thumb claw at the wrist, three
    fingers with a claw each, and three membrane panels (finger 1-2, 2-3, finger 3 to the back). One object, its
    weights per piece by position (the pieces are disjoint).
    v7b (the refine pass, 2026-11-29): heavier bones (the pick's thick scaled forearm), the upper arm arching up over
    the shoulder blade, knuckle and wrist knobs, bigger claws, and the membranes pleated (folded, the pick).
    wing / trunk: another layout and its trunk weights (real_den_fa_v8's skeleton); default WING / trunk_w."""
    wing = wing or WING
    bones = wing_bones(wing)
    H = dict(DF.HEAD, **{b[0]: Vector(b[1]) for b in bones})
    T = dict(DF.TAIL, **{b[0]: Vector(b[2]) for b in bones})
    bm = bmesh.new()
    idx = {}
    uvp = {}
    W = {k: wp(k, sx, wing) for k in wing}
    # the bones: tubes, scaled gold ("cloth"); the claws ("belt")
    pieces = []

    def piece(pts, rads, sides, region, wfn, pole=False):
        before = set(bm.verts)
        params, _ = RB.tube(bm, pts, rads, sides, up=lambda p, d: Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((0, -1, 0)),
                            cap0=True, cap1=not pole, pole_tip=pole)
        new = set(bm.verts) - before
        for v in new:
            uvp[v] = (region, params[v])
            idx[tuple(round(c_, 6) for c_ in v.co)] = wfn(v.co)
        pieces.append(new)

    root, elbow, wrist = W["root"], W["elbow"], W["wrist"]
    up_arm = chain(['d_wing_arm.' + s, 'd_wing_fore.' + s], 0.05, H, T)

    def humerus_w(co):
        k = DF.clamp01((co - root).length / 0.07)
        return mixw({'d_chest': 1.0}, up_arm(co), k)
    d_e = (elbow - root).normalized()
    # v7b: the upper arm arches up over the shoulder blade (the pick's back view), thicker to the elbow's knob
    arch = root.lerp(elbow, 0.55) + Vector((0, -0.01, 0.045))
    piece([root, root.lerp(elbow, 0.25) + Vector((0, 0, 0.025)), arch, elbow, elbow + d_e * 0.03],
          [0.046, 0.058, 0.066, 0.074, 0.054], 10, "cloth", humerus_w)
    d_f = (wrist - elbow).normalized()
    piece([elbow - d_f * 0.035, elbow, elbow.lerp(wrist, 0.3), elbow.lerp(wrist, 0.7), wrist, wrist + d_f * 0.04],
          [0.058, 0.068, 0.054, 0.046, 0.058, 0.040], 10, "cloth", up_arm)
    # the hooked thumb claw over the wrist, curling in toward the head (the pick); under the ear tips (TOP)
    fore = {'d_wing_fore.' + s: 1.0}
    thumb = [wrist + Vector((sx * x, y, z)) for x, y, z in THUMB]
    piece(thumb, [0.042, 0.036, 0.026, 0.017, 0.008, 0.0], 8, "belt", lambda co: fore, pole=True)
    # the fingers and their claws
    fingers = {}
    for n in (1, 2, 3):
        k, t = W["k%d" % n], W["t%d" % n]
        at, knots = curve([wrist, k, t])
        fingers[n] = (at, knots[1])
        fw = chain(['d_wing_f%d.%s' % (n, s), 'd_wing_f%db.%s' % (n, s)], 0.06, H, T)

        def finger_pw(co, fw=fw):
            d = (co - wrist).length
            return mixw(fore, fw(co), d / 0.06)
        r0 = 0.030 - 0.003 * n                    # v7b: heavier fingers (v7 0.024 - 0.002 n), a knob at the knuckle
        piece([wrist + (k - wrist).normalized() * 0.02, wrist.lerp(k, 0.5), k, k.lerp(t, 0.5), t],
              [r0, r0 * 0.78, r0 * 1.02, r0 * 0.64, r0 * 0.46], 6, "cloth", finger_pw)
        d = (t - k).normalized()
        hook = Vector((-sx * 0.3, -1.0, 0.0)).normalized()
        tipw = {'d_wing_f%db.%s' % (n, s): 1.0}
        piece([t - d * 0.01, t + d * 0.045, t + d * 0.075 + hook * 0.025, t + d * 0.09 + hook * 0.058],
              [0.016, 0.013, 0.008, 0.0], 6, "belt", lambda co, tipw=tipw: tipw, pole=True)
    # the membranes ("straps"): 1-2, 2-3, then 3 to the back (elbow -> waist)
    body_at, _ = curve([elbow, W["body1"], W["body2"]])
    panels = [(1, 2, 0.20, 0.075), (2, 3, 0.22, 0.075), (3, None, 0.32, 0.045)]
    for a, b, depth, billow in panels:
        A, ka = fingers[a]
        wA = finger_w(a, s, ka)
        if b is None:
            B, wB = body_at, body_w(s, body_at, trunk)
        else:
            B, kb = fingers[b]
            wB = finger_w(b, s, kb)
        before = set(bm.verts)
        params = build_membrane(bm, idx, A, B, wA, wB, sx, depth, billow=billow, seed=31 * a + (7 if sx > 0 else 3))
        for v in set(bm.verts) - before:
            uvp[v] = ("straps", params[v])
    # UVs per piece (the loops of a face share a piece and a region)
    lay = bm.loops.layers.uv.get("UVMap") or bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        region = uvp[f.loops[0].vert][0]
        wrap = region != "straps"
        uvs = [uvp[l.vert][1] for l in f.loops]
        us = [p[0] for p in uvs]
        if wrap and max(us) - min(us) > 0.5:
            us = [u + 1.0 if u < 0.5 else u for u in us]
        for l, u, (_, v) in zip(f.loops, us, uvs):
            l[lay].uv = RB.region_uv(region, u, v, wrap)
    ob = RB.finish(name, bm, mat, lambda co: {'d_wing_fore.' + s: 1.0})
    for g in list(ob.vertex_groups):
        ob.vertex_groups.remove(g)
    groups = {}
    for v in ob.data.vertices:
        ws = idx.get(tuple(round(c_, 6) for c_ in v.co)) or {'d_wing_fore.' + s: 1.0}
        ws = dict(sorted(((b, w) for b, w in ws.items() if w > 1e-4), key=lambda kv: -kv[1])[:4])
        tot = sum(ws.values()) or 1.0
        for bone, w in ws.items():
            g = groups.get(bone) or ob.vertex_groups.get(bone) or ob.vertex_groups.new(name=bone)
            groups[bone] = g
            g.add([v.index], w / tot, "REPLACE")
    return ob


# ------------------------------------------------------------------ the skirt, the shoes and the tuft

HEM = 0.90      # v7: the pick's frock coat stops at mid-thigh (v6's skirt reached past the knee, HEM 0.46)


def skirt_gap(z, over, hem=None, lap=0.035):
    """v7's front: the right half laps over the left (the side placket, lap m past the midline) down to a short
    split at the hem."""
    hem = hem or HEM
    if over:
        return DF.interp([(hem, 0.045), (hem + 0.10, -lap), (1.32, -lap)], z)[0]
    return DF.interp([(hem, 0.045), (hem + 0.10, 0.0), (1.32, 0.0)], z)[0]


def build_skirt_half(name, mat, sx, cols=12, rows=9, thick=0.010, hem=None, lap=0.035):
    """real_den_fa.build_skirt_half with v7's mid-thigh hem (a clean, pressed hem: no fray jag) and front split; the
    same A-line (real_den_fa.SKIRT), lap, back vent and weights (real_den_fa.skirt_w). hem: another hem height, lap
    a wider front lap (real_den_fa_v8); the defaults are v7b's."""
    hem = hem or HEM
    grid = []
    over = sx < 0
    back_gap = -0.030 if not over else 0.0
    for j in range(rows + 1):
        z = DF.SKIRT_TOP + (hem - DF.SKIRT_TOP) * j / rows
        rx0, yf0, yb0 = DF.interp(DF.SKIRT, z)
        g = math.asin(max(-0.99, min(0.99, skirt_gap(z, over, hem, lap) / rx0)))
        gb = math.asin(max(-0.99, min(0.99, back_gap / rx0)))
        row = []
        for i in range(cols + 1):
            th = g + (math.pi - gb - g) * i / cols
            f = DF.clamp01(th / math.pi)
            k_in = (1.0 - 0.015 * f) if over else (0.985 + 0.015 * f)
            x, y = DF.contour(rx0 * k_in, yf0 * k_in, yb0 * k_in, DF.SKIRT_N, th)
            row.append(Vector((x * sx, y, z)))
        grid.append(row)
    if sx < 0:
        grid = [list(reversed(r)) for r in grid]
    bm = bmesh.new()
    params = RB.grid_slab(bm, grid, thick, lambda p: Vector((-p.x, -p.y, 0)).normalized())
    RB.param_uvs(bm, params, "apron")
    return RB.finish(name, bm, mat, DF.skirt_w(sx))

def build_leg(name, mat, s, sx):
    """v7b: the whole trouser leg in one tube, from inside the skirt (v6's thicker thighs) down to a slight break over
    the shoe (the pick's straight trousers). v7 ended the leg at the knee and let the shoe's shaft carry the shin: the
    two tubes' meeting read as a boot top at every knee, whichever was wider. Weights real_den_fa.leg_w (the thigh,
    shin and foot chain: the knee bends inside this one tube, as v6's did above its boot)."""
    pts = [Vector((sx * 0.100, 0.0, 1.24)), Vector((sx * 0.104, 0.0, 1.12)), Vector((sx * 0.110, 0.0, 1.00)),
           Vector((sx * 0.115, 0.0, 0.88)), Vector((sx * 0.118, 0.0, 0.76)), Vector((sx * 0.120, 0.0, 0.66)),
           Vector((sx * 0.121, 0.010, 0.52)), Vector((sx * 0.122, 0.016, 0.38)), Vector((sx * 0.122, 0.020, 0.24)),
           Vector((sx * BOOT_X, 0.022, 0.13))]
    bm = bmesh.new()
    params, rings = RB.tube(bm, pts, [0.098, 0.108, 0.104, 0.098, 0.092, 0.087, 0.082, 0.079, 0.077, 0.079], 12,
                            up=lambda p, d: Vector((0, -1, 0)))
    RB.param_uvs(bm, params, "trousers", wrap_u=True)
    return RB.finish(name, bm, mat, DF.leg_w(s))


BOOT_X = 0.122


def build_shoe(name, mat, s, sx):
    """A black dress shoe (the pick) on the "boots" box, below v 0.40 (real_den_fa_v7_paint.shoes). v7b: the shoe
    alone, the trouser leg (build_leg) comes down over its instep; v7 had a shaft here carrying the shin's cloth."""
    bm = bmesh.new()
    bx = BOOT_X
    # (y, half-width, height, toe spring): v7b a fuller dress shoe (v7's read as a slipper under the trouser): wider
    # than the trouser hem, a taller instep, the toe lifting off the floor
    foot = [(0.104, 0.060, 0.104, 0.0), (0.074, 0.073, 0.142, 0.0), (0.000, 0.079, 0.128, 0.0),
            (-0.090, 0.083, 0.098, 0.0), (-0.165, 0.080, 0.078, 0.004), (-0.225, 0.066, 0.062, 0.012),
            (-0.262, 0.036, 0.048, 0.022)]
    segs = 12
    frings = []
    for y, hw, h, lift in foot:
        ring = []
        for k in range(segs):
            a = 2 * math.pi * k / segs
            ca, sa = math.cos(a), math.sin(a)
            zc = h / 2.0
            ring.append(bm.verts.new((sx * bx + hw * sa, y, lift + max(0.0, zc + (h / 2.0) * RB.se(ca, 2.6)))))
        frings.append(ring)
    for a_, b_ in zip(frings[:-1], frings[1:]):
        for k in range(segs):
            bm.faces.new((a_[k], a_[(k + 1) % segs], b_[(k + 1) % segs], b_[k]))
    bm.faces.new(frings[0])
    bm.faces.new(list(reversed(frings[-1])))
    params = {v: (((math.atan2(v.co.x - sx * bx, -v.co.y) / (2 * math.pi)) + 0.5) % 1.0,
                  0.02 + 0.36 * min(1.0, v.co.z / 0.135)) for v in bm.verts}
    RB.param_uvs(bm, params, "boots", wrap_u=True)

    def w(co):
        if co.z > 0.16:
            return {'d_shin.' + s: 1.0}
        return DF.blend('d_shin.' + s, 'd_foot.' + s, (0.02 - co.y) / 0.08 + (0.12 - co.z) / 0.10)
    return RB.finish(name, bm, mat, w)


def build_fur(name, mat, n=24, seed=5):
    """His fur outside the mask, spiky cones on the fur box ("forearm"):
      - the shag over the back and top of the skull (the pick's back view: a fur ball, no mask in sight; it also hides
        the mask's top rim, which stands 3 cm above the skull): n cones leaning back and out, on d_head (v7 13 small
        ones on top);
      - v7b the cheek tufts: six a side from behind the mask's edge, pointing out and down past it, so the fur frames
        the mirror from the front (the pick: the light-brown ruff round the mask's jaw), on d_head;
      - v7b the nape: six round the back of the neck over the collar's back, on the neck / head chain."""
    rnd = __import__("random").Random(seed)
    bm = bmesh.new()
    allp, idx = {}, {}
    c, r = DF.SKULL_C, DF.SKULL_R
    head = DF.fixed('d_head')
    neck = chain(['d_neck', 'd_head'], 0.06)

    def spike(base, tip, r0, wfn):
        before = set(bm.verts)
        params, _ = RB.tube(bm, [base, base.lerp(tip, 0.5), tip], [r0, r0 * 0.58, 0.0], 5, cap0=True, cap1=False,
                            pole_tip=True)
        allp.update({v: (u, 0.36 + 0.6 * vv) for v, (u, vv) in params.items()})
        for v in set(bm.verts) - before:
            idx[tuple(round(c_, 6) for c_ in v.co)] = wfn(v.co)

    for i in range(n):
        # stratified round the back half (th 105-255 deg from the front) and down from the crown to the nape (ph 12-100)
        th = math.radians(105.0 + 150.0 * (i + rnd.random()) / n)
        ph = math.radians(rnd.uniform(12.0, 100.0))
        d = Vector((math.sin(ph) * math.sin(th), -math.sin(ph) * math.cos(th), math.cos(ph)))
        base = c + Vector((d.x * r.x, d.y * r.y, d.z * r.z)) * 0.92
        out = (d + Vector((0, 0.30, 0.10 if ph < math.radians(50.0) else -0.25))).normalized()
        ln = rnd.uniform(0.065, 0.10)
        spike(base, base + out * ln + Vector((0, 0, -0.01)), 0.030, head)
    # the cheeks: from the skull's side just behind the mask's edge (y >= 0), out and down; tips ~0.19-0.23 m out
    for sx in (1.0, -1.0):
        for k in range(6):
            z = 2.205 + 0.042 * k + rnd.uniform(-0.01, 0.01)
            y = 0.012 + rnd.uniform(0.0, 0.03)
            half = max(0.112, r.x * math.sqrt(max(0.0, 1.0 - ((z - c.z) / r.z) ** 2)))   # the skull, or the ruff below it
            base = Vector((sx * half * 0.94, y, z))
            out = Vector((sx * 1.0, 0.25, -0.50 - 0.07 * (5 - k))).normalized()
            spike(base, base + out * rnd.uniform(0.095, 0.125), 0.034, head)
    # the nape: round the back of the neck above the collar, down and back over it
    for k in range(6):
        th = math.radians(135.0 + 90.0 * k / 5 + rnd.uniform(-6.0, 6.0))
        z = 2.20 + rnd.uniform(-0.01, 0.03)
        base = Vector((0.090 * math.sin(th), 0.0 - 0.095 * math.cos(th), z))
        out = Vector((math.sin(th) * 0.8, -math.cos(th) * 0.8, -0.6)).normalized()
        spike(base, base + out * rnd.uniform(0.07, 0.09), 0.028, neck)
    RB.param_uvs(bm, allp, "forearm", wrap_u=True)
    ob = RB.finish(name, bm, mat, head)
    for g in list(ob.vertex_groups):
        ob.vertex_groups.remove(g)
    for v in ob.data.vertices:
        ws = idx.get(tuple(round(c_, 6) for c_ in v.co)) or {'d_head': 1.0}
        tot = sum(ws.values()) or 1.0
        for bone, w in ws.items():
            if w > 1e-4:
                g = ob.vertex_groups.get(bone) or ob.vertex_groups.new(name=bone)
                g.add([v.index], w / tot, "REPLACE")
    return ob


# ------------------------------------------------------------------ v7b: the collar, the neck, the ears

COLLAR_TOP, COLLAR_DIP = 2.19, 0.020     # (2.165 left a long fur neck under the mask from the front)


def build_collar(name, mat, segs=24):
    """v7b (the pick): a SHORT red stand collar, ~0.15 m above the coat's neckline (v6's reached the mask's jaw, 2.25 m,
    and read as a neck brace); the fur ruff (build_neck, build_fur) shows between it and the mask. The outer wall, then
    a lip folding inside; v by ring for the painter: 0 the foot, 0.70 the top edge, 0.80 / 1.0 the lip (inside)."""
    rows = [(1.930, 0.160, -0.118, 0.112, 2.3, 2.3), (2.050, 0.126, -0.114, 0.108, 2.2, 2.2),
            (COLLAR_TOP, 0.128, -0.122, 0.116, 2.2, 2.2), (COLLAR_TOP - 0.010, 0.113, -0.107, 0.101, 2.2, 2.2),
            (2.070, 0.101, -0.095, 0.089, 2.2, 2.2)]
    bm = bmesh.new()
    rings, params = RB.loft(bm, rows, segs, cap_top=False, cap_bottom=False)
    for k in range(segs):                       # the top edge dips a little under the chin
        dip = COLLAR_DIP * max(0.0, math.cos(2 * math.pi * k / segs)) ** 1.5
        for ri in (2, 3):
            rings[ri][k].co.z -= dip
    for k in range(segs):                       # the lip's lower edge closed to the outer wall's foot: one shell
        bm.faces.new((rings[4][k], rings[4][(k + 1) % segs], rings[0][(k + 1) % segs], rings[0][k]))
    ring_v = (0.0, 0.30, 0.70, 0.80, 1.0)
    of = {v: ri for ri, ring in enumerate(rings) for v in ring}
    params = {v: (u, ring_v[of[v]]) for v, (u, _) in params.items()}
    RB.param_uvs(bm, params, "bib", wrap_u=True)
    return RB.finish(name, bm, mat, lambda co: DF.blend('d_chest', 'd_neck', (co.z - 2.02) / 0.30 * 0.6))


def build_neck(name, mat):
    """v7b: the fur neck, a ruff: inside the short collar's lip, widening above it to under the mask's jaw (the mask
    narrows there, so the fur shows at the jaw's sides, the pick), into the skull. The fur box's lower band."""
    bm = bmesh.new()
    pts = [Vector((0, -0.004, 1.96)), Vector((0, -0.006, 2.08)), Vector((0, -0.002, 2.15)), Vector((0, 0.004, 2.21)),
           Vector((0, 0.008, 2.27)), Vector((0, 0.008, 2.33))]
    # (front-back, lateral) radii: inside the lip (0.095 / 0.101 at 2.07) and its top (0.107 / 0.113 at 2.155)
    rads = [(0.072, 0.076), (0.086, 0.090), (0.096, 0.104), (0.104, 0.120), (0.100, 0.114), (0.078, 0.092)]
    params, rings = RB.tube(bm, pts, rads, 12, up=lambda p, d: Vector((0, -1, 0)))
    params = {v: (u, 0.02 + 0.30 * vv) for v, (u, vv) in params.items()}
    RB.param_uvs(bm, params, "forearm", wrap_u=True)
    return RB.finish(name, bm, mat, chain(['d_neck', 'd_head'], 0.06))


def build_ear(name, mat, s, sx, turn=0.0):
    """real_den_fa.build_ear, v7b broader (the pick's bat ears are wide leaves, v7's read as a rabbit's): the same
    base, mid and 2.91 m tip, ~20 % wider across; the inner bowl (the ring's front, u 0.75) pressed back as before.
    turn (deg, real_den_fa_v8): the ear's opening turned out from the front by this much (the pick's ears face forward
    and out, so the side view sees a broad leaf, not a spike); 0 is v7b's ear, vertex for vertex."""
    base = Vector((sx * 0.112, 0.036, 2.455))
    mid = Vector((sx * 0.200, 0.044, 2.680))
    tip = Vector((sx * 0.290, 0.052, 2.910))
    pts = [base, base.lerp(mid, 0.5), mid, mid.lerp(tip, 0.45), mid.lerp(tip, 0.80), tip]
    rads = [(0.072, 0.034), (0.082, 0.031), (0.074, 0.026), (0.054, 0.020), (0.029, 0.013), (0.0, 0.0)]
    a = math.radians(turn)
    across = Vector((math.cos(a), sx * math.sin(a), 0.0))      # the ring's first axis: +X at turn 0 (u 0.75 the front)
    facing = Vector((sx * math.sin(a), -math.cos(a), 0.0))     # the bowl's opening: -Y at turn 0
    bm = bmesh.new()
    params, rings = RB.tube(bm, pts, rads, 10, up=lambda p, d: across, cap0=True, pole_tip=True)
    for ring in rings[1:-1]:
        c = sum((v.co for v in ring), Vector()) / len(ring)
        for v in ring:
            d = v.co - c
            df = d.dot(facing)
            if df > 0:
                v.co -= facing * (0.55 * df * max(0.0, 1.0 - abs(d.dot(across)) / 0.072))
    RB.param_uvs(bm, params, "seat", wrap_u=True)
    return RB.finish(name, bm, mat, chain(['d_ear1.' + s, 'd_ear2.' + s], 0.05))


# ------------------------------------------------------------------ materials, the build, the export

def materials():
    body = K.mat(BODY_MAT, "222226", BODY_PNG if os.path.exists(BODY_PNG) else None)
    tex = next((n for n in body.node_tree.nodes if n.type == "TEX_IMAGE"), None)
    if tex and tex.image:
        tex.image.name = IMAGE
        tex.image.reload()
    mask = bpy.data.materials.get(MASK_MAT) or bpy.data.materials.new(MASK_MAT)
    mask.use_nodes = True
    mask.use_backface_culling = False
    bsdf = next(n for n in mask.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    lin = K.srgb_to_lin("D8DDE3")
    bsdf.inputs["Base Color"].default_value = (lin[0], lin[1], lin[2], 1.0)
    bsdf.inputs["Metallic"].default_value = 1.0
    bsdf.inputs["Roughness"].default_value = 0.10
    bsdf.inputs["Alpha"].default_value = 1.0
    bsdf.inputs["Emission Strength"].default_value = 0.0
    mask.diffuse_color = (lin[0], lin[1], lin[2], 1.0)
    mask.metallic, mask.roughness = 1.0, 0.10
    return body, mask


def build():
    assert C.is_open(BLEND), "not g9_den_fa_real_v7.blend: %r" % bpy.data.filepath
    arm = DF.rig()
    assert all(n in arm.data.bones for n in WING_NAMES), "add_wing_bones() first"
    assert os.path.exists(BODY_PNG), "paint the v7 atlas first: %s" % BODY_PNG
    DF.rest(arm)
    K.S["rig"] = arm
    K.remove(DF.parts_list())
    body, mask = materials()
    parts = [DF.build_torso(P + "Coat", body), build_collar(P + "Collar", body), build_neck(P + "Neck", body),
             DF.build_skull(P + "Skull", body), DF.build_mask(P + "Mask", mask), build_fur(P + "Fur", body)]
    for s, sx in SIDES:
        parts += [build_skirt_half(P + "Skirt_" + s, body, sx), DF.build_sleeve(P + "Sleeve_" + s, body, s, sx),
                  DF.build_cuff(P + "Cuff_" + s, body, s, sx), DF.build_glove(P + "Glove_" + s, body, s, sx),
                  build_leg(P + "Leg_" + s, body, s, sx), build_shoe(P + "Shoe_" + s, body, s, sx),
                  build_ear(P + "Ear_" + s, body, s, sx), build_wing(P + "Wing_" + s, body, s, sx)]
    counts = {p.name: sum(len(f.vertices) - 2 for f in p.data.polygons) for p in parts}
    out = MG.join(BODY, parts)
    ok, stats = DF.check(out)
    print("parts (tris):", sorted(counts.items(), key=lambda kv: -kv[1]))
    bpy.ops.wm.save_mainfile()
    return ok, stats


def shots(folder, prefix="v7_denfa", clip=None, t=0.0, views=None, ortho=3.4):
    import real_den_fa_check as CK
    kw = {"views": views} if views else {}
    return CK.shots(folder, prefix=prefix, clip=clip, t=t, markers=False, ortho=ortho, **kw)


def export(overwrite_ok=False):
    """DenFa_Rig + DenFa_Body to a NEW GLB (never over v6 or older): saves first, reverts after, in a finally."""
    assert C.is_open(BLEND)
    assert os.path.basename(GLB) not in SHIPPED, "never over a shipped body: %s" % GLB
    assert overwrite_ok or not os.path.exists(GLB), "%s exists: export(overwrite_ok=True) to re-export it" % GLB
    arm = DF.rig()
    DF.rest(arm)
    body = bpy.data.objects[BODY]
    for o in bpy.context.selected_objects:
        o.select_set(False)
    for o in (arm, body):
        o.hide_set(False)
        o.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.wm.save_mainfile()
    try:
        bpy.ops.export_scene.gltf(filepath=GLB, use_selection=True, export_apply=False, export_skins=True,
                                  export_animations=True, export_yup=True)
        size = os.path.getsize(GLB)
    finally:
        bpy.ops.wm.revert_mainfile()
    return GLB, size
