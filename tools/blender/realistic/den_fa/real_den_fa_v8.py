# real_den_fa_v8.py - Den Fa v8: v7b re-proportioned to the pick (Raphael on v7b, 2026-11-29: "Change the look first",
# then "Bigger wings" and "Smaller head"; pick <art>/picked/C_G9_den_fa_v2.png).
#
# The pick, measured at his canon 2.91 m (a height grid over its front and side views): the neckline at ~2.17 m (v7b
# 2.035), the chin on the collar at ~2.30 (v7b 2.21), the mask ~0.34 m tall (v7b 0.43), the ear tips 2.91, the
# fingertips at ~1.20 (v7b 0.83: his arms are a quarter shorter in the pick), the coat's hem ~1.08 (v7b 0.90), the
# wings' leading finger ~0.86 m out (v7b 0.70), their claws down to ~0.3 m. The legs and hips are KEPT as they are:
# his seat on the hearth bench (the hips' drop, the knees over the bench's edge, the feet on the floor) is built on
# them.
#
# v8 builds on v7 without touching v7's results (real_den_fa_v7 takes optional wing / trunk / hem arguments whose
# defaults rebuild v7b vertex for vertex): every v7b part is built as v7b builds it, then moved from the old skeleton
# to the new one, bone by bone (the vertex's weights blend its bones' maps, so the joints stay whole):
#   - the trunk (hips, spine, chest, collar, neck, the clavicles) by height, ZMAP: the identity up to the hips (1.18),
#     the waist and chest longer, the shoulders 1.99 -> 2.12, the head's joint 2.22 -> 2.31;
#   - the head and the mask scaled HEAD_K (0.80) about the head's joint, set on the new joint;
#   - the ears scaled EAR_K about their base (on the scaled head), so the tips stay at 2.91 (canon, check()'s TOP);
#   - the arms: the shoulder joint up with the trunk, the upper arm and the forearm shortened ARM_K below their joints
#     (their girth kept), the hand, index and thumb carried whole (v6's gloves: the seated sightline to the wood store
#     was measured on them);
#   - the legs: unchanged.
# The wings are built in the new space from WING8 (bigger: the pick), not moved.
#
# This is the end of DC-3 for v8: the 30 body bones no longer have 25.10's rest, so real_den_fa_anims.compare cannot
# prove the clips against the 25.10 record. The six clips in the file are still v6's (built on the old rest); they
# are rebuilt and re-proved on v8's skeleton (with the wings' seated tuck) in the next pass, before any export.
#
# One call per step (the realistic README's runner, with tools/blender/realistic/den_fa on sys.path):
#   new_version()        copy v7's .blend to BLEND (refuses an existing BLEND); open BLEND in the NEXT call
#   reproportion_rig()   DenFa_Rig's 30 body bones moved to v8's skeleton, its 16 wing bones to WING8 (once)
#   build()              DenFa_Body: v7b's parts moved to v8's skeleton + v8's wings, joined; real_den_fa.check
#   shots(folder)        renders: rest front / q3 / side / back / gamecam (real_den_fa_check.shots)
#   export()             DenFa_Rig + DenFa_Body -> GLB (a NEW file; never over v7 or older)
import os

import bpy
from mathutils import Vector

import anime_common as C
import anime_kit as K
import anime_merge as MG
import real_den_fa as DF
import real_den_fa_v7 as V

ART = C.ART
BLEND = C.BLEND + "g9_den_fa_real_v8.blend"
V7_BLEND = V.BLEND                                       # read only (copied), never opened for writing here
GLB = "F:/GAME I AM MAKING/shiningsun/assets/characters/custom/g9_den_fa_real_v8.glb"
SHIPPED = V.SHIPPED + ("g9_den_fa_real_v7.glb",)         # never exported over
RIG, BODY, P = DF.RIG, DF.BODY, DF.P
SIDES = DF.SIDES

# ------------------------------------------------------------------ the new skeleton (old -> new maps)
# the trunk by height: (old z, new z), linear between, the identity below the hips, the last slope above
ZMAP = [(0.0, 0.0), (1.18, 1.18), (1.40, 1.52), (1.62, 1.75), (1.99, 2.12), (2.22, 2.31)]
HEAD_K = 0.80                                            # the head and the mask (the pick: 0.34 m / v7b 0.43 m)
ARM_K = {"upperarm": 0.70, "forearm": 0.80}              # below their joints (fingertips ~1.18 m, the pick 1.20)
HEM8 = 1.00                                              # the coat's hem (v7b 0.90; the pick ~1.08 over longer legs)
LAP8 = 0.07          # the front lap past the midline (v7b 0.035): seated, the splayed thighs parted v7b's (check (b))
THIGH_TOP = (1.06, 1.14, 0.12)   # the thighs' tops under the coat drawn in (z from, z full, fraction): seated, v6's
#                                  widest ring (r 0.108 at 1.12) poked 7 mm through the lap (check (b), BAND8)
BAND8 = (0.95, 1.20)             # check (b)'s thigh band for v8's coat (real_den_fa_check's default is v6's knee coat)
EAR_BASE = (0.112, 0.036, 2.455)                         # real_den_fa.build_ear's base (x times sx)
EAR_TURN = 30.0                                          # deg: the ears' opening turned out (the pick's side view)


def zmap(z):
    if z <= ZMAP[1][0]:
        return z
    for (a, A), (b, B) in zip(ZMAP[:-1], ZMAP[1:]):
        if z <= b:
            return A + (B - A) * (z - a) / (b - a)
    (a, A), (b, B) = ZMAP[-2], ZMAP[-1]
    return B + (B - A) / (b - a) * (z - b)


def zinv(z):
    """zmap's inverse (it is strictly increasing)."""
    if z <= ZMAP[1][1]:
        return z
    for (a, A), (b, B) in zip(ZMAP[:-1], ZMAP[1:]):
        if z <= B:
            return a + (b - a) * (z - A) / (B - A)
    (a, A), (b, B) = ZMAP[-2], ZMAP[-1]
    return b + (b - a) / (B - A) * (z - B)


HEAD_OLD = Vector(DF.HEAD['d_head'])
HEAD_NEW = Vector((HEAD_OLD.x, HEAD_OLD.y, zmap(HEAD_OLD.z)))


def t_trunk(co):
    return Vector((co.x, co.y, zmap(co.z)))


def t_head(co):
    return HEAD_NEW + (co - HEAD_OLD) * HEAD_K


EAR_K = (DF.TOP - t_head(Vector(EAR_BASE)).z) / (DF.TOP - EAR_BASE[2])


def t_ear(sx):
    b = Vector((sx * EAR_BASE[0], EAR_BASE[1], EAR_BASE[2]))
    nb = t_head(b)
    return lambda co: nb + (co - b) * EAR_K


def _shorten(old_joint, new_joint, k):
    """A limb segment: moved with its joint, shortened k below it (z only: the arm hangs; its girth kept)."""
    def fn(co):
        d = co - old_joint
        return new_joint + Vector((d.x, d.y, d.z * k if d.z < 0 else d.z))
    return fn


def arm_maps(s):
    hu, hf, hh = (Vector(DF.HEAD['d_%s.%s' % (b, s)]) for b in ("upperarm", "forearm", "hand"))
    t_u = _shorten(hu, t_trunk(hu), ARM_K["upperarm"])
    t_f = _shorten(hf, t_u(hf), ARM_K["forearm"])
    nh = t_f(hh)
    t_h = lambda co: nh + (co - hh)          # noqa: E731
    return {'d_upperarm.' + s: t_u, 'd_forearm.' + s: t_f, 'd_hand.' + s: t_h, 'd_index.' + s: t_h,
            'd_thumb.' + s: t_h}


def bone_maps():
    """{body bone: its old -> new map} (the wing bones are not here: v8's wings are built in the new space)."""
    ident = lambda co: co.copy()             # noqa: E731
    out = {'d_root': ident}
    for b in ('d_hips', 'd_spine', 'd_chest', 'd_collar', 'd_neck'):
        out[b] = t_trunk
    out['d_head'] = out['d_mask'] = t_head
    for s, sx in SIDES:
        out['d_shoulder.' + s] = t_trunk
        out.update(arm_maps(s))
        out['d_ear1.' + s] = out['d_ear2.' + s] = t_ear(sx)
        for b in ('d_thigh', 'd_shin', 'd_foot'):
            out['%s.%s' % (b, s)] = ident
    assert set(out) == set(DF.BONE_NAMES)
    return out


def trunk8(co):
    """real_den_fa_v7.trunk_w on v8's skeleton (the thresholds moved by ZMAP): the wings' membrane edge on the back."""
    return V.trunk_w(Vector((co.x, co.y, zinv(co.z))))


# the bigger wings, in v8's space (the pick: the leading finger ~0.86 m out, the claws down to ~0.3 m, the hooked thumb
# under the ear tips). root: v7b's moved by ZMAP (inside the coat at the shoulder blade); the elbow over the shoulder
WING8 = {
    "root": (0.07, 0.13, 1.99), "elbow": (0.27, 0.26, 2.12), "wrist": (0.48, 0.32, 2.63),
    "k1": (0.86, 0.42, 2.00), "t1": (0.72, 0.40, 0.55),
    "k2": (0.72, 0.44, 1.84), "t2": (0.55, 0.40, 0.32),
    "k3": (0.57, 0.40, 1.74), "t3": (0.40, 0.35, 0.42),
    "body1": (0.22, 0.22, 1.82), "body2": (0.18, 0.18, 1.34),
}


# ------------------------------------------------------------------ the file and the rig

def new_version():
    """v8: copy v7's .blend to BLEND (v7's file is only read). Refuses an existing BLEND and an open file with unsaved
    changes. Open BLEND in the NEXT call (a file load leaves a stale context)."""
    import shutil
    assert not os.path.exists(BLEND), "%s exists: open it instead" % BLEND
    assert not bpy.data.is_dirty, "the open file has unsaved changes: %r" % bpy.data.filepath
    shutil.copyfile(V7_BLEND, BLEND)
    return BLEND, os.path.getsize(BLEND)


def reproportioned(arm=None):
    arm = arm or DF.rig()
    return abs(arm.data.bones['d_upperarm.L'].head_local.z - zmap(1.99)) < 1e-4


def reproportion_rig():
    """DenFa_Rig to v8's skeleton, in edit mode: each body bone's head and tail through its map (bone_maps), the wing
    bones to WING8. Once: refuses a rig already moved. The clips are not touched (they are v6's until the next pass)."""
    assert C.is_open(BLEND), "not g9_den_fa_real_v8.blend: %r" % bpy.data.filepath
    arm = DF.rig()
    assert not reproportioned(arm), "the rig is v8's already"
    assert abs(arm.data.bones['d_upperarm.L'].head_local.z - 1.99) < 1e-4, "not v7's rest"
    DF.rest(arm)
    maps = bone_maps()
    wings = {b[0]: b for b in V.wing_bones(WING8)}
    for o in bpy.context.selected_objects:
        o.select_set(False)
    bpy.context.view_layer.objects.active = arm
    arm.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    eb = arm.data.edit_bones
    for name, h, t, _ in DF.BONES:
        m = maps[name]
        eb[name].head, eb[name].tail = m(Vector(h)), m(Vector(t))
    for name, (_, h, t, _) in wings.items():
        eb[name].head, eb[name].tail = Vector(h), Vector(t)
    bpy.ops.object.mode_set(mode='OBJECT')
    bpy.ops.wm.save_mainfile()
    return {n: (tuple(round(c, 3) for c in arm.data.bones[n].head_local), tuple(round(c, 3) for c in arm.data.bones[n].tail_local))
            for n in ('d_hips', 'd_chest', 'd_neck', 'd_head', 'd_upperarm.L', 'd_hand.L', 'd_ear2.L', 'd_wing_fore.L')}


# ------------------------------------------------------------------ the body

def warp_part(ob, maps):
    """A part built on the old skeleton moved to the new one: each vertex through its bones' maps, by its weights."""
    gname = {g.index: g.name for g in ob.vertex_groups}
    for v in ob.data.vertices:
        co = v.co.copy()
        acc, tot = Vector(), 0.0
        for g in v.groups:
            if g.weight > 1e-6:
                acc += maps[gname[g.group]](co) * g.weight
                tot += g.weight
        v.co = acc / tot if tot > 0 else t_trunk(co)
    ob.data.update()


def draw_in_thigh_top(ob, s):
    """The thigh's top, under the coat, drawn toward the thigh bone's axis (THIGH_TOP): never seen standing (the coat
    covers it), it kept the seated lap from closing over it."""
    z0, z1, k = THIGH_TOP
    a, b = Vector(DF.HEAD['d_thigh.' + s]), Vector(DF.TAIL['d_thigh.' + s])
    ab = b - a
    for v in ob.data.vertices:
        f = K.smoothstep(z0, z1, v.co.z)
        if f <= 0.0:
            continue
        t = max(0.0, min(1.0, (v.co - a).dot(ab) / ab.length_squared))
        ax = a + ab * t
        v.co = ax + (v.co - ax) * (1.0 - k * f)
    ob.data.update()


def build():
    assert C.is_open(BLEND), "not g9_den_fa_real_v8.blend: %r" % bpy.data.filepath
    arm = DF.rig()
    assert reproportioned(arm), "reproportion_rig() first"
    assert os.path.exists(V.BODY_PNG), "paint the v7 atlas first: %s" % V.BODY_PNG
    DF.rest(arm)
    K.S["rig"] = arm
    K.remove(DF.parts_list())
    body, mask = V.materials()
    parts = [DF.build_torso(P + "Coat", body), V.build_collar(P + "Collar", body), V.build_neck(P + "Neck", body),
             DF.build_skull(P + "Skull", body), DF.build_mask(P + "Mask", mask), V.build_fur(P + "Fur", body)]
    for s, sx in SIDES:
        parts += [V.build_skirt_half(P + "Skirt_" + s, body, sx, hem=HEM8, lap=LAP8),
                  DF.build_sleeve(P + "Sleeve_" + s, body, s, sx),
                  DF.build_cuff(P + "Cuff_" + s, body, s, sx), DF.build_glove(P + "Glove_" + s, body, s, sx),
                  V.build_leg(P + "Leg_" + s, body, s, sx), V.build_shoe(P + "Shoe_" + s, body, s, sx),
                  V.build_ear(P + "Ear_" + s, body, s, sx, turn=EAR_TURN)]
    maps = bone_maps()
    for p in parts:
        warp_part(p, maps)
        if p.name.startswith(P + "Leg_"):
            draw_in_thigh_top(p, p.name[-1])
    for s, sx in SIDES:
        parts.append(V.build_wing(P + "Wing_" + s, body, s, sx, wing=WING8, trunk=trunk8))
    counts = {p.name: sum(len(f.vertices) - 2 for f in p.data.polygons) for p in parts}
    out = MG.join(BODY, parts)
    ok, stats = DF.check(out)
    print("parts (tris):", sorted(counts.items(), key=lambda kv: -kv[1]))
    bpy.ops.wm.save_mainfile()
    return ok, stats


def shots(folder, prefix="v8_denfa", clip=None, t=0.0, views=None, ortho=3.4):
    import real_den_fa_check as CK
    kw = {"views": views} if views else {}
    return CK.shots(folder, prefix=prefix, clip=clip, t=t, markers=False, ortho=ortho, **kw)


def export(overwrite_ok=False):
    """DenFa_Rig + DenFa_Body to a NEW GLB (never over v7 or older): saves first, reverts after, in a finally. Not
    before the clips are rebuilt on v8's skeleton (the next pass)."""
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
