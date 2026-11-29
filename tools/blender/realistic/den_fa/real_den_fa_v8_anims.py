# real_den_fa_v8_anims.py - Den Fa v8's six clips (real_den_fa_v8: the pick's proportions and the golden dragon wings).
#
# The body poses are 25.10's (real_den_fa_anims: v8 kept his legs and hips, and the seated body clears the bench, the
# wall and the chimney with them), but for two arm poses re-aimed for v8's shorter arms (IDLE_ARMS, SIT_LARM; Point
# rises from v8's Idle arms). Added: the wings.
#   - standing (Idle, Point): STAND_FOLD (0.45) of the way to the seated tuck, with a slow breath; Walk: WALK_FOLD (0.8).
#     The open rest (the pick) does not fit at the hearth: he stands, turns, points and starts his walks at the seat's
#     root, 0.49 m from the chimney face, and there the open wings hang into the bench and the chimney;
#   - seated (Sit): the seated tuck. Behind him the bench runs to the wall (0.29-0.41 m behind his back) and on his left
#     is the chimney face, while the rest wing hangs to ~0.3 m off the floor: each wing bone is AIMED at a target point
#     behind his back (TUCK, in his standing frame: the wing bones are the chest's children, so the tuck rides on any
#     body pose), and the fingers' long lower bones are compressed along their length to reach theirs (a folded
#     membrane gathers up; the bone scale is the GLB's and Godot's), so the folded tips rest above the bench top;
#   - SitDown / StandUp: the wings fold in the first half of sitting down and open in the second half of standing up,
#     so they are tucked whenever the body is low.
# Wing bones carry a bone-local quaternion 'q' (solved against the rig's rest: solve_tuck) instead of 25.10's
# armature-axis 'r' lists; apply_pose / merge / make_action here read both.
#
#   build_actions(rig)   solve the tuck on this rig, then the six clips, stashed like real_den_fa_anims.build_actions
#   seat_report(...)     the seated hits by obstacle and bone for a pose (the tuck's tuning loop; the clips' proof is
#                        real_den_fa_check.clearance())
# The proof (2026-11-29, v8's body): CK.clearance(), CK.log_hits("Sit", t), CK.self_clips(band=real_den_fa_v8.BAND8),
# CK.proofs(band=...), CK.walk_route_clearance(). With 25.10's seat root (SEAT_SIDE None): the seated clips clear, the
# logs clear, but turning in place at the root (after a walk back, before Point) sweeps the wings into the chimney /
# bench (150-330 deg off the seat), and the walk to the bar crosses the chimney corner (his body too, as v6's did:
# deferred-work). With SEAT_SIDE 0.78 (CK.set_root(0.78)) and bar_route's second point at (-3.10, -7.55): every clip,
# every turn in Idle and the walk clear; self-clips: 2 thigh vertices at the coat's front opening seated (the lap's
# seam, nothing seen in the renders). Both are game changes (den_fa.gd SEAT_SIDE, MainTavern's bar_route): chosen by
# Raphael 2026-11-29 and in game since (re-proved headless that day: Point clips only facing 60-120 deg off the seat,
# the pillar is at -20; standing at the root he hides the wood store's back pair of logs, clear seated).
import math

import bpy
from mathutils import Matrix, Quaternion, Vector

import real_den_fa_anims as DA

FPS, CLIPS, SPEC = DA.FPS, DA.CLIPS, DA.SPEC
SIDES = (('L', 1.0), ('R', -1.0))
FINGERS = (1, 2, 3)

# the seated tuck's targets in his STANDING frame (armature space, the rig in rest; x times sx): where each wing bone
# should point (the elbow, the wrist, the three knuckles: aimed, lengths kept) and where each finger's tip should land
# (the lower finger bones: aimed AND compressed to reach it)
# (tuned with seat_report on v8's Sit, 2026-11-29: 0 hits; the wings 4.3 cm off the wall, 10.8 cm over the bench top,
# 2.9 cm inside the chimney face. A first try 6 cm wider put the left wing's outer finger 3.9 cm past the chimney face)
TUCK = {
    "elbow": (0.22, 0.24, 2.10),
    "wrist": (0.27, 0.26, 2.55),
    "k1": (0.29, 0.28, 1.95), "k2": (0.25, 0.27, 1.90), "k3": (0.21, 0.26, 1.88),
    "t1": (0.27, 0.28, 1.20), "t2": (0.23, 0.27, 1.15), "t3": (0.18, 0.25, 1.22),
}
_SOLVED = {}            # {bone: {'q': Quaternion, 's': (1, sy, 1)}}: solve_tuck's result for the rig being built


def _tv(key, sx, tuck):
    x, y, z = tuck[key]
    return Vector((sx * x, y, z))


def solve_tuck(rig, tuck=None):
    """The tuck's bone-local rotations (and the lower fingers' scale) on this rig, by forward kinematics from its rest
    (mathutils only; nothing is posed): each bone in chain order, its posed head from its parent's, the minimal rotation
    that turns its posed direction toward its target. Returns {bone: {'q', 's'}}."""
    tuck = tuck or TUCK
    bones = rig.data.bones
    out = {}
    for s, sx in SIDES:
        G = {'d_chest': bones['d_chest'].matrix_local.to_3x3()}          # posed rotation (armature), the chest at rest
        H = {'d_chest': bones['d_chest'].head_local.copy()}

        def place(name, target, stretch=False):
            b = bones[name]
            p = b.parent.name
            Rp, Rb = bones[p].matrix_local.to_3x3(), b.matrix_local.to_3x3()
            B = G[p] @ Rp.transposed() @ Rb
            head = H[p] + G[p] @ Rp.transposed() @ (b.head_local - bones[p].head_local)
            d0 = (B @ Vector((0, 1, 0))).normalized()
            d1 = (target - head).normalized()
            R = d0.rotation_difference(d1).to_matrix()
            q = (B.transposed() @ R @ B).to_quaternion()
            G[name] = R @ B
            H[name] = head
            sy = (target - head).length / b.length if stretch else 1.0
            out[name] = {'q': q, 's': (1.0, sy, 1.0)}
        place('d_wing_arm.' + s, _tv("elbow", sx, tuck))
        place('d_wing_fore.' + s, _tv("wrist", sx, tuck))
        for n in FINGERS:
            place('d_wing_f%d.%s' % (n, s), _tv("k%d" % n, sx, tuck))
            place('d_wing_f%db.%s' % (n, s), _tv("t%d" % n, sx, tuck), stretch=True)
    return out


def wing_names():
    return ['d_wing_%s.%s' % (b, s) for s, _ in SIDES for b in ['arm', 'fore'] + ['f%d' % n for n in FINGERS]
            + ['f%db' % n for n in FINGERS]]


def wings_rest():
    return {b: {'q': Quaternion()} for b in wing_names()}


def wings_breath(t, amp=1.0):
    """The folded wings at rest with a slow breath: the forearm rocks a degree or two, the fingers follow."""
    out = {}
    for s, sx in SIDES:
        out['d_wing_arm.' + s] = {'q': Quaternion(Vector((0, 0, 1)), math.radians(sx * 1.2 * amp * DA.sin01(t)))}
        out['d_wing_fore.' + s] = {'q': Quaternion(Vector((1, 0, 0)), math.radians(1.5 * amp * DA.sin01(t + 0.15)))}
        for n in FINGERS:
            out['d_wing_f%d.%s' % (n, s)] = {'q': Quaternion(Vector((1, 0, 0)), math.radians(0.8 * amp * DA.sin01(t + 0.3)))}
            out['d_wing_f%db.%s' % (n, s)] = {'q': Quaternion()}
    return out


def wings_tuck():
    assert _SOLVED, "solve_tuck first (build_actions does)"
    return {b: dict(v) for b, v in _SOLVED.items()}


# The standing wings: STAND_FOLD of the way from the open rest (the pick, 0) to the seated tuck (1). He stands idle,
# points and starts and ends his walks at the seat's root (den_fa.gd: stand() -> Idle there, point_at turns there,
# walk_route leaves from and returns to it): there the open wings hang into the bench's front and the left one past
# the chimney face. Measured 2026-11-29 (seat_report at the root, Idle / Point / Walk): 0.3 still hits, 0.4 clears.
STAND_FOLD = 0.45


def wings_stand(t, amp=1.0, fold=None):
    """The standing wings: fold (default STAND_FOLD) toward the tuck, with the slow breath on top (in the folded
    frame)."""
    fold = STAND_FOLD if fold is None else fold
    tuck = wings_tuck()
    breath = wings_breath(t, amp)
    out = {}
    for b in wing_names():
        q = Quaternion().slerp(tuck[b]['q'], fold) @ breath[b]['q']
        s = Vector((1, 1, 1)).lerp(Vector(tuck[b]['s']), fold)
        out[b] = {'q': q, 's': tuple(s)}
    return out


def with_wings(body, wings):
    p = dict(body)
    p.update(wings)
    return p


# ------------------------------------------------------------------ the poses
# v8's arms are a quarter shorter (real_den_fa_v8.ARM_K): 25.10's angles left the Idle hands clasped at his chest,
# held out in front, and the seated left hand floating above his lap. Two arm poses re-aimed (looked at in renders,
# 2026-11-29); everything else is 25.10's.
IDLE_ARMS = (-12.0, -8.0, -52.0, -58.0)      # upper arm X, Y (x sx), forearm X, Z (x sx): hands clasped at the waist
SIT_LARM = (-20.0, -40.0, -70.0)             # the seated left arm: upper arm X, forearm X, Z (25.10: -20, -50, -70):
#                                              the hand down on his lap, none of it inside the coat (check (a))


def _idle_arms(p):
    ux, uy, fx, fz = IDLE_ARMS
    for s, sx in SIDES:
        p['d_upperarm.%s' % s] = {'r': [('X', ux), ('Y', sx * uy)]}
        p['d_forearm.%s' % s] = {'r': [('X', fx), ('Z', sx * fz)]}
    return p


def idle_pose(t):
    return with_wings(_idle_arms(DA.idle_pose(t)), wings_stand(t))


# The seat's root, his right of the marker line (den_fa.gd SEAT_SIDE; 25.10: 0.48). He stands, turns and starts his
# walks there; the Sit clip's hips are placed FROM it (so the seated hips stay where 25.10 put them whatever its value).
# None: 25.10's (0.48). 0.78 (measured 2026-11-29): the 45 % folded wings clear the bench and the chimney facing ANY way
# there (at 0.48 they hit facing 150-330 deg off the seat, even folded 80 %). Chosen by Raphael 2026-11-29 ("move both":
# this root and bar_route's first two points); den_fa.gd SEAT_SIDE matches (the clips and the game must agree).
SEAT_SIDE = 0.78


def sit_pose(t=0.0):
    p = DA.sit_pose(t)
    if SEAT_SIDE is not None:
        x, y, z = p['d_hips']['l']
        p['d_hips'] = dict(p['d_hips'], l=(x + SEAT_SIDE - DA.SEAT_SIDE, y, z))
    ux, fx, fz = SIT_LARM
    p['d_upperarm.L'] = {'r': [('X', ux), ('Y', -6)]}
    p['d_forearm.L'] = {'r': [('X', fx), ('Z', fz)]}
    return with_wings(p, wings_tuck())


# The wings while walking: WALK_FOLD toward the tuck (his walk to the bar leaves the seat's root past the chimney
# corner: at 0.45 the left wing sweeps into it; 0.8 clears it with bar_route's second point moved, real_den_fa_check
# walk_route_clearance, 2026-11-29)
WALK_FOLD = 0.8


def walk_pose(t):
    return with_wings(DA.walk_pose(t), wings_stand(2 * t, amp=1.0, fold=WALK_FOLD))


def point_pose(t):
    """real_den_fa_anims.point_pose from v8's Idle arms (the right arm rises from them to the point and back)."""
    ux, uy, fx, fz = IDLE_ARMS
    p = _idle_arms(DA.idle_pose(0.0))
    up = DA.smooth((t - 0.10) / 0.30) * (1.0 - DA.smooth((t - 0.78) / 0.20))
    p['d_upperarm.R'] = {'r': [('X', ux * (1 - up) - 95 * up), ('Y', -uy * (1 - up))]}
    p['d_forearm.R'] = {'r': [('X', fx * (1 - up)), ('Z', -fz * (1 - up))]}
    p['d_hand.R'] = {'r': [('X', -10 * (1 - up))]}
    p['d_head'] = {'r': [('X', 4 - 6 * up), ('Y', -5 * (1 - up))]}
    p['d_chest'] = {'r': [('X', -2 * up)]}
    return with_wings(p, wings_stand(0.0))


def merge(p, q, w, wing_w=None):
    """real_den_fa_anims.merge, plus the wings' quaternions slerped (and scales lerped) at wing_w (default w)."""
    body_p = {b: v for b, v in p.items() if 'q' not in v}
    body_q = {b: v for b, v in q.items() if 'q' not in v}
    out = DA.merge(body_p, body_q, w)
    ww = w if wing_w is None else wing_w
    for b in set(p) | set(q):
        a, c = p.get(b), q.get(b)
        if (a and 'q' in a) or (c and 'q' in c):
            qa = a['q'] if a and 'q' in a else Quaternion()
            qc = c['q'] if c and 'q' in c else Quaternion()
            sa = Vector(a.get('s', (1, 1, 1)) if a else (1, 1, 1))
            sc = Vector(c.get('s', (1, 1, 1)) if c else (1, 1, 1))
            out[b] = {'q': qa.slerp(qc, ww), 's': tuple(sa.lerp(sc, ww))}
    return out


def sit_down_pose(t):
    """Standing to seated: the wings fold in the first half, before the body is low."""
    return merge(idle_pose(0.0), sit_pose(0.0), DA.smooth(t), wing_w=DA.smooth(2.0 * t))


def stand_up_pose(t):
    """Seated to standing: the wings open in the second half, once the body is up."""
    return merge(sit_pose(0.0), idle_pose(0.0), DA.smooth(t), wing_w=DA.smooth(2.0 * t - 1.0))


POSE_FNS = {"Sit": sit_pose, "Idle": idle_pose, "Walk": walk_pose, "Point": point_pose, "StandUp": stand_up_pose,
            "SitDown": sit_down_pose}


# ------------------------------------------------------------------ posing and the actions

def apply_pose(rig, pose):
    """real_den_fa_anims.apply_pose, plus 'q' (a bone-local quaternion) for the wing bones."""
    for pb in rig.pose.bones:
        spec = pose.get(pb.name, {})
        pb.rotation_quaternion = spec['q'] if 'q' in spec else DA.local_quat(rig, pb.name, spec.get('r', []))
        pb.location = rig.data.bones[pb.name].matrix_local.to_3x3().inverted() @ Vector(spec.get('l', (0, 0, 0)))
        pb.scale = Vector(spec.get('s', (1, 1, 1)))


def make_action(rig, name, frames, step, pose_fn, loop=True):
    """real_den_fa_anims.make_action with this module's apply_pose."""
    old = bpy.data.actions.get(name)
    if old:
        bpy.data.actions.remove(old)
    act = bpy.data.actions.new(name)
    if rig.animation_data is None:
        rig.animation_data_create()
    rig.animation_data.action = act
    keys = list(range(0, frames + 1, step))
    if keys[-1] != frames:
        keys.append(frames)
    for f in keys:
        t = f / frames
        apply_pose(rig, pose_fn(0.0 if (loop and f == frames) else t))
        for pb in rig.pose.bones:
            pb.keyframe_insert('rotation_quaternion', frame=f, group=pb.name)
            pb.keyframe_insert('location', frame=f, group=pb.name)
            pb.keyframe_insert('scale', frame=f, group=pb.name)
    act.use_fake_user = True
    return act


def build_actions(rig, tuck=None):
    """Solve the tuck on this rig, then the six clips, stashed on muted NLA tracks (use_fake_user), the action slot
    left empty and the rig in rest (real_den_fa_anims.build_actions' layout)."""
    _SOLVED.clear()
    _SOLVED.update(solve_tuck(rig, tuck))
    bpy.context.scene.render.fps = FPS
    acts = [make_action(rig, n, SPEC[n][0], SPEC[n][1], POSE_FNS[n], loop=SPEC[n][2]) for n in CLIPS]
    ad = rig.animation_data
    for tr in list(ad.nla_tracks):
        ad.nla_tracks.remove(tr)
    for a in acts:
        tr = ad.nla_tracks.new()
        tr.name = a.name
        tr.strips.new(a.name, 0, a)
        tr.mute = True
    ad.action = None
    for pb in rig.pose.bones:
        pb.matrix_basis.identity()
    return [a.name for a in acts]


def seat_report(rig, ob, pose):
    """The pose at the seat (real_den_fa_check's tavern): hits per obstacle and per vertex's main bone, and the worst
    depths. The tuck's tuning loop (the clips themselves are proved with real_den_fa_check.clearance)."""
    import numpy as np
    import real_den_fa_check as CK
    CK.place(rig, True)
    try:
        rig.animation_data.action = None
        apply_pose(rig, pose)
        bpy.context.view_layer.update()
        _, w, _ = CK._world_verts(ob)
        n, worst, bad = CK.world_hits(w)
        groups = CK._groups_of(ob, bad)
        gx, gy, gz = w[:, 0], w[:, 2], -w[:, 1]
        gname = {g.index: g.name for g in ob.vertex_groups}
        wing = np.array([any(gname[g.group].startswith('d_wing') and g.weight > 0.3 for g in v.groups) for v in ob.data.vertices])
        margins = {"wall": round(float(gx[wing].min() - CK.WALL_X), 3),
                   "bench_top": round(float(gy[wing].min() - CK.BENCH[1][1]), 3),
                   "chimney": round(float(gz[wing & (gy > CK.CHIMNEY_Y)].min() - CK.CHIMNEY_Z), 3)}
    finally:
        CK.restore()
    return n, {k: round(v, 3) for k, v in worst.items()}, groups, margins
