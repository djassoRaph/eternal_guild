# real_seamstress.py - Tamsin, the village seamstress, on route RL (a TRY, 2026-12-08: the art folder only, never
# assets/): REAL-2 (1.70 m, the KayKit rig and its 76 clips untouched) from Raphael's pick
# eternal_guild_art/picked/C_G28_seamstress.png (1792 x 1024). Voluptuous: a full bust, a narrow waist, wide round
# hips. HER shape is her own params (SHAPE: a copy of real_chain.WOMAN, the README's rule: girth is a character's, never
# the base's); the skeleton is not touched. Thick wavy chestnut hair (a loose bun tied with a dark red ribbon, the rest
# to the shoulder blades), a brown leather choker, a cream off-shoulder blouse with puffed sleeves gathered above the
# elbow (bare forearms), a forest-green bodice laced with cream cord (it SHOWS the bust and the waist: the bust under
# the cloth x 0.97, where the old woman's dress takes 0.55), a long full rust wool skirt to the ankles, a leather pouch
# at her right hip, brown ankle boots. Hands empty.
#
# Built on the townsfolk's and the dealer's helpers (real_townsfolk, real_dealer, real_classes, imported, never
# edited). IN-MEMORY PATCHES of real_townsfolk (so its hair_shell / build_clips / measure / export run on her; nothing
# on disk changes): ROLE, WOMEN, IDLE, WALK_STRIDE, JOG_STRIDE get her entry; cfg() and shape_of() answer for her id
# (see _register).
#
# Two modes, one file:
#   system Python (numpy + Pillow):   python real_seamstress.py paint [--overwrite]   the head crops + the body atlas
#                                     python real_seamstress.py sheet                 the renders joined into sheets
#   Blender 4.5, headless, one call per step (the README's sys.path preamble; a file load is its own call):
#     open_base_as()   REAL-2 saved as <art>/blender/g28_seamstress_real.blend (never the base)
#     build()          her parts joined into Seamstress_Body (the head projection + the body atlas)
#     paint_head()     the painted head pass (real_bake)
#     build_clips()    Idle, Walking_A, Running_A (a jog), the sit clips, Cheer, Interact (the townsfolk's set)
#     measure()        the townsfolk's numbers; floor_check() the lowest vertex per clip (the skirt on the floor)
#     shots()          the renders (Workbench, through a camera) into <art>/spellcast/tamsin/route_rl/
#     export()         Rig + body to <art>/spellcast/tamsin/route_rl/g28_seamstress_real.glb
import math
import os
import sys

ART = "F:/GAME I AM MAKING/eternal_guild_art/"
ID = "seamstress"
ROLE = "Seamstress"
OUT = ART + "spellcast/tamsin/route_rl/"
CFG = {
    "id": ID, "role": ROLE,
    "blend": ART + "blender/g28_seamstress_real.blend",
    "head_png": ART + "textures/realistic/g28_seamstress_real_head.png",
    "head_paint_png": ART + "textures/realistic/g28_seamstress_real_headpaint.png",
    "body_png": ART + "textures/realistic/g28_seamstress_real_body.png",
    "glb": OUT + "g28_seamstress_real.glb",
    "body": ROLE + "_Body",
    "props": [],
}
TRI_BUDGET = 10000

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import real_layout as L  # noqa: E402

# Her pick, registered on the eye line like the townsfolk's (REAL-2: eyes z 1.5855, nose tip y -0.190). Rows read off
# 4x ruler crops (2026-12-08): the front's face midline px 339.5, eyes row 112.5, soles 980; the side view shows her
# RIGHT side (front image-right), nose tip px 962.5, eyes 110, soles 977; the back's midline 1431. Her hair falls to
# the shoulder blades, so the crop windows are 340 px (rows 18-358: z ~1.76 down to ~1.13).
SHEET = L._crops(L.sheet_by_eyes(ART + "picked/C_G28_seamstress.png", 1.70, 1.5855, -0.190,
                                 {"front": (339.5, 112.5, 980.0), "side": (962.5, 110.0, 977.0), "back": (1431.0, None, 980.0)}),
                 340, {"front": 18.0, "side": 18.0, "back": 18.0}, {"front": 169.5, "side": 648.0, "back": 1261.0})
SHEET["face_y"] = 0.06
SHEET["crown_rows"] = {"front": 26.0, "side": 32.0, "back": 29.0}          # the drawn hair's top per view
SHEET["top_from_back"] = {"nz": 0.55, "z_min": 1.66, "y": (-0.16, 0.07), "rows": (38.0, 92.0)}
BG = 170                                                                   # the sheet's grey

try:
    import bpy
    IN_BLENDER = True
except ImportError:
    IN_BLENDER = False

if IN_BLENDER:
    import bmesh
    from mathutils import Matrix, Vector

    import anime_anims as AN
    import anime_common as C
    import anime_kit as K
    import anime_merge as MG
    import anime_retarget as RT
    import real_bartender as RBT
    import real_body as RB
    import real_chain as RC
    import real_classes as CL
    import real_player as RP
    import real_townsfolk as T

    CFG["chain"] = RC.REAL_2
    CFG["sheet"] = SHEET
    W = RC.WOMAN

    # ---------------------------------------------------------------- HER shape (REAL-2's rig, its metres)
    # real_chain.WOMAN with: a fuller bust (amp x 1.30, a little wider and longer), the waist 0.120 -> 0.111, the hips
    # 0.165 -> 0.188 with a rounder seat (the back +0.02), fuller thighs, the arms a little softer. The skeleton, the
    # trunk's bottom (0.785: the seat on the chair) and the heights are REAL-2's.
    SHAPE = dict(W, name="Tamsin (REAL-2, her own girth)")
    SHAPE["trunk"] = [(0.785, 0.090, -0.052, 0.070, 2.1, 2.1), (0.815, 0.146, -0.086, 0.122, 2.2, 2.2),
                      (0.860, 0.176, -0.098, 0.146, 2.2, 2.2), (0.900, 0.188, -0.100, 0.146, 2.2, 2.2),
                      (0.940, 0.184, -0.100, 0.130, 2.2, 2.2), (0.980, 0.166, -0.097, 0.104, 2.2, 2.2),
                      (1.020, 0.136, -0.092, 0.082, 2.2, 2.2), (1.060, 0.112, -0.088, 0.072, 2.2, 2.2),
                      (1.100, 0.114, -0.093, 0.076, 2.2, 2.2), (1.140, 0.130, -0.102, 0.085, 2.2, 2.2),
                      (1.180, 0.141, -0.109, 0.091, 2.2, 2.2), (1.220, 0.149, -0.113, 0.094, 2.2, 2.2),
                      (1.260, 0.154, -0.112, 0.096, 2.2, 2.2), (1.300, 0.155, -0.107, 0.096, 2.2, 2.2)] + \
        [r for r in W["trunk"] if r[0] > 1.31]
    SHAPE["bust"] = dict(W["bust"], amp=W["bust"]["amp"] * 1.30, x=0.084, z=1.222, rx=0.088, rz_up=0.100, rz_down=0.060)
    SHAPE["leg"] = [(0.925, 0.062, 0.062, 0.000), (0.880, 0.092, 0.088, 0.002), (0.840, 0.094, 0.088, 0.002),
                    (0.760, 0.084, 0.080, -0.002), (0.680, 0.071, 0.066, -0.003), (0.580, 0.057, 0.053, -0.002),
                    (0.500, 0.047, 0.045, 0.000), (0.450, 0.045, 0.043, 0.004), (0.400, 0.048, 0.045, 0.010),
                    (0.350, 0.046, 0.043, 0.010), (0.300, 0.039, 0.037, 0.006), (0.250, 0.032, 0.030, 0.003)]
    SHAPE["upperarm"] = [(t, a * 1.10, b * 1.10) for t, a, b in W["upperarm"]]
    SHAPE["forearm"] = [(t, a * 1.06, b * 1.06) for t, a, b in W["forearm"]]
    HEAD = dict(W["head"], width=0.96, jaw=0.06)          # REAL-2's head, a rounder, fuller face (her pick)
    BOOT = {"length": 0.82, "width": 0.90, "height": 0.92, "girth": 0.94, "top": 0.28, "cuff": False}
    # the bust under each cloth (the old woman's dress: amp x 0.55; hers is kept)
    BUST_BLOUSE = dict(SHAPE["bust"], rx=SHAPE["bust"]["rx"] * 1.03)
    BUST_BODICE = dict(SHAPE["bust"], amp=SHAPE["bust"]["amp"] * 0.97, rx=SHAPE["bust"]["rx"] * 1.06)

    def head_shape(p):
        """REAL-2's analytic head placement (real_dealer.head_shape with HER face)."""
        sc, wd, jaw = HEAD["scale"], HEAD["width"], HEAD["jaw"]
        q = p.copy()
        q.x *= 1.0 - jaw * K.smoothstep(1.71, 1.61, p.z)
        q = q - RB.HEAD_PIVOT_SRC
        return K.H("head") + Vector((q.x * sc * wd, q.y * sc, q.z * sc))

    # ---------------------------------------------------------------- the in-memory registration (nothing on disk)
    def _register():
        """real_townsfolk's per-variant tables get her entry and its cfg() / shape_of() answer for her id, so
        T.hair_shell, T.head_ring_at, T.build_clips, T.measure and T.export run on her unchanged. In memory only."""
        if getattr(T, "_seamstress_registered", False):
            return
        T.ROLE[ID] = ROLE
        T.WOMEN = tuple(T.WOMEN) + (ID,)
        T.IDLE[ID] = ((0.290, -0.030, 0.800), 0.0)     # her hands outside the skirt at the hips (0.226 half-width)
        T.WALK_STRIDE[ID] = 0.62
        T.JOG_STRIDE[ID] = 0.36
        cfg0, shape0 = T.cfg, T.shape_of
        T.cfg = lambda v: CFG if v == ID else cfg0(v)
        T.shape_of = lambda v: head_shape if v == ID else shape0(v)
        T._seamstress_registered = True

    _register()

    # ---------------------------------------------------------------- rings
    def her_ring(z, grow=0.0):
        """HER trunk at z, grown by `grow`: (half-width, front y, back y)."""
        tab = SHAPE["trunk"]
        w, yf, yb = (RB.pchip(RB._col(tab, j), z) for j in (1, 2, 3))
        return w + grow, yf - grow, yb + grow

    def _push(p, bust):
        """The bust's push on a front point (real_body.build_trunk's)."""
        if bust and p.y < 0.0:
            d, dx = RB.bust_dome(Vector((p.x, p.y, p.z)), bust)
            f = K.clamp01(-p.y / 0.06)
            p.y -= d * f
            p.x += dx * f
        return p

    def _deg(th):
        a = abs(math.degrees(th)) % 360.0
        return 360.0 - a if a > 180.0 else a

    def band_shell(name, mat, ring, top, bot, region, cols=36, rows=7, bust=None, n=2.2, grow=0.012, rim=0.010,
                   weights=None, flare=0.0):
        """A closed band of cloth round the trunk whose edges vary round her: column k at theta 2 pi k / cols (0 her
        front, + her left), rows from bot(a) up to top(a) (a: degrees off her front, 0..180); ring(z, grow) the trunk
        under it, grow(a, t) or a number the cloth's ease; the bust pushed out under it; rim: the top edge turned in
        (a hem's thickness); flare: the top row eased out (a ruffle). u 0.5 is her front, v 0 the lower edge."""
        bm = bmesh.new()
        params, grid = {}, []
        for j in range(rows + 1):
            t = j / rows
            row = []
            for k in range(cols):
                th = 2 * math.pi * k / cols
                a = _deg(th)
                z = bot(a) + (top(a) - bot(a)) * t
                g = grow(a, t) if callable(grow) else grow
                if flare and j == rows:
                    g += flare
                p = RP._contour(ring(z, 0.0), th, n=n, grow=g)
                p.z = z
                vv = bm.verts.new(_push(p, bust))
                params[vv] = ((k / cols + 0.5) % 1.0, t)
                row.append(vv)
            grid.append(row)
        if rim:
            row = []
            for k, vv in enumerate(grid[-1]):
                c = Vector((0.0, vv.co.y * 0.3, vv.co.z))
                d = (c - vv.co)
                d.z = 0.0
                q = bm.verts.new(vv.co + d.normalized() * rim + Vector((0, 0, -0.004)))
                params[q] = (params[vv][0], 1.0)
                row.append(q)
            grid.append(row)
        for a_, b_ in zip(grid[:-1], grid[1:]):
            for k in range(cols):
                bm.faces.new((a_[k], a_[(k + 1) % cols], b_[(k + 1) % cols], b_[k]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        RB.param_uvs(bm, params, region, wrap_u=True)
        return RB.finish(name, bm, mat, weights or RB._trunk_w())

    # ---------------------------------------------------------------- her body under the clothes
    def chest(name, mat):
        """Her bare chest, shoulders and upper back (skin, the "seat" region): HER trunk from under the blouse's edge
        (1.26) to the neck base, the bust kept."""
        z0, z1, step = 1.26, 1.44, 0.03
        nz = int(round((z1 - z0) / step))
        rings = [(z0 + (z1 - z0) * i / nz, ) for i in range(nz + 1)]
        rings = [(z, ) + her_ring(z) + (2.2, 2.2) for (z, ) in rings]
        bm = bmesh.new()
        rv, params = RB.loft(bm, rings, 28, cap_top=True)
        for vv in bm.verts:
            _push(vv.co, SHAPE["bust"])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        RB.param_uvs(bm, params, "seat", wrap_u=True)
        return RB.finish(name, bm, mat, RB._trunk_w())

    def leg(name, mat, s):
        """Her legs under the skirt (wool stockings, the "trousers" region): SHAPE's thigh, knee and calf to the boot
        (real_dealer.build_leg on her rows)."""
        hip, knee, ank = K.H("upperleg." + s), K.T("upperleg." + s), K.T("lowerleg." + s)
        sx = 1 if s == "l" else -1

        def at(z):
            if z >= knee.z:
                return hip.lerp(knee, (hip.z - z) / (hip.z - knee.z))
            return knee.lerp(ank, (knee.z - z) / (knee.z - ank.z))
        pts, rads = [], []
        for z, rf, rs, dy in SHAPE["leg"]:
            pts.append(at(z) + Vector((0.002 * sx, dy, 0.0)))
            rads.append((rf, rs))
        bm = bmesh.new()
        params, _ = RB.tube(bm, pts, rads, 12, up=lambda p, d: Vector((0, -1, 0)), cap0=True, cap1=False)
        RB.param_uvs(bm, params, "trousers", wrap_u=True)
        return RB.finish(name, bm, mat, RB._leg_w(s))

    # ---------------------------------------------------------------- her clothes
    def _blouse_top(a):
        return RB._interp([(0, 1.316), (20, 1.326), (45, 1.336), (90, 1.338), (180, 1.338)], a)

    def blouse(name, mat):
        """The cream linen blouse, OFF the shoulders: a gathered band over the bust from under the bodice (1.19) to its
        neckline (a shallow dip at the front, level round the arms and the back), the edge a small ruffle."""
        return band_shell(name, mat, her_ring, _blouse_top, lambda a: 1.19, "bib", cols=36, rows=5, bust=BUST_BLOUSE,
                          grow=0.008, rim=0.008, flare=0.004)

    def _bodice_top(a):
        return RB._interp([(0, 1.270), (14, 1.284), (35, 1.297), (58, 1.303), (90, 1.292), (125, 1.342), (150, 1.366),
                           (180, 1.370)], a)

    def _bodice_bot(a):
        return 1.076 - 0.046 * max(0.0, 1.0 - a / 34.0) ** 1.3          # the point at her front

    def _bodice_grow(a, t):
        # snug at the waist (the waist reads), eased over the bust; the front point stands off the skirt's gathers
        return 0.011 + 0.006 * K.smoothstep(0.25, 0.75, t) + 0.010 * max(0.0, 1.0 - a / 34.0) * (1.0 - t) ** 2

    def bodice(name, mat):
        """The forest-green bodice: from the point at her front (1.03; 1.076 round the sides and back) up over the
        bust (a sweetheart edge at 1.27-1.30, the blouse above it), high at the back (1.37). It follows HER waist and
        HER bust (x 0.97 under the cloth): the figure reads through it. The lacing is painted (u 0.5)."""
        return band_shell(name, mat, her_ring, _bodice_top, _bodice_bot, "apron", cols=36, rows=8, bust=BUST_BODICE,
                          grow=_bodice_grow, rim=0.010)

    def _surf(x, z, grow, front, n=2.2):
        """A point on HER trunk at half-width x and height z (the front or the back surface)."""
        w, yf, yb = her_ring(z, grow)
        cy, d = (yf + yb) / 2.0, (yb - yf) / 2.0
        sn = min(0.999, abs(x) / w) ** (n / 2.0)
        cs = math.sqrt(max(0.0, 1.0 - sn * sn)) ** (2.0 / n)
        return Vector((x, cy - d * cs if front else cy + d * cs, z))

    def straps(name, mat, x0=0.116, grow=0.013):
        """The bodice's two shoulder straps: from its front edge up over her bare shoulders to its back edge."""
        lo, hi = 1.34, 1.44
        for _ in range(30):                                   # the trunk's height where its half-width is x0
            mid = (lo + hi) / 2
            if her_ring(mid, grow)[0] > x0 + 0.003:
                lo = mid
            else:
                hi = mid
        ztop = lo
        bm = bmesh.new()
        for sx in (1.0, -1.0):
            pts = [_push(_surf(x0 * sx, z, grow, True), BUST_BODICE) for z in (1.285, 1.310, 1.335, 1.358, min(1.378, ztop - 0.012))]
            cyt = sum(her_ring(ztop)[1:]) / 2.0
            pts.append(Vector((x0 * sx, cyt - 0.022, ztop + 0.004)))
            pts.append(Vector((x0 * sx, cyt + 0.022, ztop + 0.004)))
            pts += [_surf(x0 * sx, z, grow, False) for z in (min(1.378, ztop - 0.012), 1.358, 1.340)]
            RB.tube(bm, pts, [(0.005, 0.019)] * len(pts), 4, up=lambda p, d: d.cross(Vector((1, 0, 0))), cap0=True, cap1=True)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        RB.flat_uvs(bm, L.misc_uv("metal_dark"))              # the bodice's green (her misc cell)
        return RB.finish(name, bm, mat, RB._trunk_w())

    def sleeve(name, mat, s):
        """A puffed blouse sleeve, off the shoulder: it starts 3 cm down the upper arm, puffs (fuller on top than
        against her side) and gathers just above the elbow in a small ruffle; the forearm is bare."""
        S, E, Wr = RB.arm_frame(s)
        du = (E - S).normalized()
        ln = (E - S).length
        up = Vector((0, 0, 1))
        rows = [(0.026, 0.049, 0.000), (0.044, 0.064, 0.008), (0.085, 0.076, 0.013), (0.140, 0.079, 0.014),
                (0.190, 0.072, 0.010), (ln - 0.052, 0.058, 0.004), (ln - 0.036, 0.046, 0.000), (ln - 0.022, 0.051, 0.000),
                (ln - 0.008, 0.059, 0.000)]
        pts = [S + du * d + up * lift for d, r, lift in rows]
        rads = [(r, r * 0.96) for d, r, lift in rows]
        bm = bmesh.new()
        params, rings = RB.tube(bm, pts, rads, 14, up=RB.up_z, cap0=True, cap1=False)
        for j, ring in enumerate(rings[1:5]):                 # soft gathers round the puff
            for k, vv in enumerate(ring):
                c = pts[j + 1]
                vv.co += (vv.co - c).normalized() * 0.004 * math.sin(k * 2 * math.pi * 5 / 14 + j)
        RB.param_uvs(bm, params, "sleeve", wrap_u=True)
        return RB.finish(name, bm, mat, RB._arm_w(s))

    # the skirt: (z, half-width, front y, back y); the top under the bodice, gathered, full over HER hips and seat
    SKIRT = [(1.092, 0.119, -0.091, 0.083), (1.050, 0.140, -0.099, 0.102), (1.000, 0.178, -0.117, 0.130),
             (0.940, 0.212, -0.136, 0.164), (0.880, 0.226, -0.148, 0.180), (0.800, 0.240, -0.162, 0.192),
             (0.680, 0.258, -0.182, 0.206), (0.540, 0.276, -0.202, 0.222), (0.400, 0.292, -0.218, 0.236),
             (0.280, 0.304, -0.229, 0.246), (0.205, 0.310, -0.234, 0.250)]
    SKIRT_TOP, SKIRT_HEM = 1.04, 0.205
    # (front_follow, legs, back, shin): the robes' lesson (real_classes.robe_w): the front follows the thighs fully
    # and high up, and below the knee the cloth goes over to the shins, so seated it hangs along them instead of
    # standing out like a board; the back follows too (0.85, the old woman's fix: a hips-led back hem went 0.10 m
    # through the floor when she sat)
    SKIRT_W = (0.22, 1.0, 0.85, 1.0)

    SHIN_BACK = 0.55           # the back's shin share (the front's is 1): at 1 the back hem flew up with the trailing shin

    def skirt_w():
        """real_classes.robe_w with the back's shin share cut to SHIN_BACK."""
        ff, legs, back, shin = SKIRT_W
        kz = K.T("upperleg.l").z

        def fn(co):
            h = K.clamp01((SKIRT_TOP - co.z) / (SKIRT_TOP - SKIRT_HEM))
            sd = K.clamp01(0.5 + co.x / 0.24)
            front = K.clamp01(0.5 - co.y / 0.20)
            wl = legs * h ** ff * (back + (1.0 - back) * front)
            k = shin * K.smoothstep(kz + 0.05, kz - 0.15, co.z) * (SHIN_BACK + (1.0 - SHIN_BACK) * front)
            return {"hips": 1 - wl, "upperleg.l": wl * sd * (1 - k), "upperleg.r": wl * (1 - sd) * (1 - k),
                    "lowerleg.l": wl * sd * k, "lowerleg.r": wl * (1 - sd) * k}
        return fn

    def skirt(name, mat, segs=44, step=0.055, folds=11):
        """The long full rust skirt: one closed loft from the waist to the ankles, soft vertical folds growing toward
        the hem."""
        zs = []
        z = SKIRT[0][0]
        while z > SKIRT_HEM + 0.5 * step:
            zs.append(z)
            z -= step
        zs.append(SKIRT_HEM)
        rings = [(z, ) + tuple(RB.pchip(RB._col(SKIRT, j), z) for j in (1, 2, 3)) + (2.2, 2.2) for z in zs]
        rings.sort(key=lambda r: r[0])
        bm = bmesh.new()
        rv, params = RB.loft(bm, rings, segs)
        for ring, r in zip(rv, rings):
            t = K.clamp01((SKIRT[0][0] - r[0]) / (SKIRT[0][0] - SKIRT_HEM))
            cy = (r[2] + r[3]) / 2.0
            for k, vv in enumerate(ring):
                d = Vector((vv.co.x, vv.co.y - cy, 0.0))
                if d.length > 1e-5:
                    th = 2 * math.pi * k / segs
                    vv.co += d.normalized() * (0.004 + 0.012 * t ** 0.7) * math.sin(th * folds + 0.6) * K.smoothstep(0.0, 0.12, t)
        for k, vv in enumerate(rv[0]):
            vv.co.z += 0.006 * ((k * 5) % 3 - 1)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        RB.param_uvs(bm, params, "shirt", wrap_u=True)
        sk = skirt_w()
        tw = RB._trunk_w()
        return RB.finish(name, bm, mat, lambda co: tw(co) if co.z >= SKIRT_TOP else sk(co))

    def choker(name, mat):
        """The narrow brown leather choker (over the drawn one, which the neck's projection puts at z ~1.474)."""
        def ring(z):
            nk = W["neck"]
            return tuple(RB._interp([(r[0], r[i]) for r in nk], z) for i in (1, 2, 3))
        return T.band(name, mat, ring, 1.474, 0.024, region="belt", grow=0.004, segs=20, buckle=False, n=2.0, weights=RB._neck_w())

    def pouch(name, mat):
        """The small leather pouch at her right hip, hanging from a short strap under the bodice (on the body, worn)."""
        th = math.radians(-64.0)
        z = 0.925
        ring = tuple(RB.pchip(RB._col(SKIRT, j), z) for j in (1, 2, 3))
        p = RP._contour(ring, th, n=2.2, grow=0.030)
        c = Vector((p.x, p.y, z))
        out = Vector((p.x, p.y - (ring[1] + ring[2]) / 2.0, 0.0)).normalized()
        R = Vector((0, -1, 0)).rotation_difference(out).to_matrix()
        bm = bmesh.new()
        body_v = T.box(bm, c, (0.100, 0.046, 0.112), R)
        for vv in body_v:                                      # a rounded bottom
            if vv.co.z < z:
                q = vv.co - c
                vv.co = c + Vector((q.x * 0.86, q.y * 0.86, q.z))
        RB.flat_uvs(bm, L.misc_uv("knot"))
        fb = bmesh.new()
        T.box(fb, c + R @ Vector((0, -0.027, 0.022)), (0.106, 0.010, 0.070), R)               # the flap
        T.box(fb, c + R @ Vector((0, 0.010, 0.062)), (0.034, 0.020, 0.030), R)                # its belt loop
        RB.flat_uvs(fb, L.misc_uv("strap_dark"))
        CL._join_bm(bm, fb)
        kb = bmesh.new()
        T.box(kb, c + R @ Vector((0, -0.034, -0.006)), (0.016, 0.006, 0.020), R)              # the brass catch
        RB.flat_uvs(kb, L.misc_uv("buckle"))
        CL._join_bm(bm, kb)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        sk = skirt_w()(c)      # it rides the skirt where it hangs (one rigid piece)
        return RB.finish(name, bm, mat, lambda co: dict(sk))

    # ---------------------------------------------------------------- her hair (the head material: her pick's drawing)
    # the hairline by column angle (unshaped head z); low at the sides: her hair covers her ears (no ear mesh: the side
    # view's ear projected onto one read as a hand on her cheek)
    HAIR_LOW = [(0, 1.812), (20, 1.802), (40, 1.776), (58, 1.730), (75, 1.668), (100, 1.652), (130, 1.650), (180, 1.646)]
    HAIR_THICK = [(0, 0.024), (40, 0.034), (90, 0.036), (140, 0.028), (180, 0.022)]

    def _fall_point(th, z, t=0.5):
        """The hair's fall at angle th (0 her front) and height z: round the head (above the neck), then out over the
        neck to her shoulders and down her back, always outside them."""
        zz = min(z, 1.385)
        p_body = RP._contour(her_ring(zz), th, n=2.2, grow=0.032 + 0.012 * t)
        if z > 1.44:
            zu = min(1.80, T.unshape_z(ID, z))
            hp = head_shape(RB.head_point(th, zu))
            c = Vector((0.0, K.H("head").y, z))
            d = Vector((hp.x - c.x, hp.y - c.y, 0.0))
            g = 0.018 + 0.016 * K.smoothstep(1.58, 1.50, z)
            p_head = c + d * (1.0 + g / max(d.length, 1e-4))
            k = K.smoothstep(1.44, 1.53, z)
            return Vector((p_head.x * k + p_body.x * (1 - k), p_head.y * k + p_body.y * (1 - k), z))
        return Vector((p_body.x, p_body.y, z))

    def hair_fall(name, mat, cols=18, rows=9):
        """The loose half of her hair: thick waves from under the bun round the sides of her face and neck, resting on
        her shoulders, down her back to the shoulder blades (z 1.215). (A first pass carried two locks forward over her
        shoulders: flat flaps beside the neck; dropped.)"""
        zh = K.H("head").z
        top = 1.605
        grid = []
        for j in range(rows + 1):
            t = j / rows
            row = []
            for i in range(cols + 1):
                u = i / cols
                th = math.radians(86.0 + (274.0 - 86.0) * u)
                e = abs(u - 0.5) * 2.0                              # 0 her back's centre, 1 beside her neck
                tip = RB._interp([(0.0, 1.215), (0.45, 1.238), (0.80, 1.400), (1.0, 1.412)], e)
                z = top + (tip - top) * t
                p = _fall_point(th, z, t)
                c = Vector((0.0, K.H("head").y, z))
                d = Vector((p.x - c.x, p.y - c.y, 0.0))
                if d.length > 1e-5:                                 # waves, fuller toward the tips
                    p += d.normalized() * (0.011 * math.sin(i * 1.9 + j * 1.15) * t ** 0.6 + 0.010 * t)
                if j == rows:
                    p.z += 0.014 * ((i * 7) % 3 - 1)
                row.append(p)
            grid.append(row)
        bm = bmesh.new()
        RB.grid_slab(bm, grid, 0.014, lambda p: Vector((-p.x, -(p.y - K.H("head").y), 0)).normalized())
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        print("hair fall views", RB.projection_uvs(bm, sheet=SHEET))
        return RB.finish(name, bm, mat, lambda co: K.blend("chest", "head", K.clamp01((co.z - (zh - 0.02)) / 0.10)))

    BUN_Z, BOW_Z = 1.632, 1.592

    def bun(name, mat):
        """The loose bun: the top half of her hair gathered at the back of her crown."""
        _, _, yb, _ = T.head_ring_at(ID, BUN_Z)
        c = Vector((0.0, yb + 0.042, BUN_Z))
        bm = bmesh.new()
        for k, vv in enumerate(K.ellipsoid(bm, c, 0.043, 0.039, 0.037, 12, 7)):
            vv.co += (vv.co - c).normalized() * 0.003 * math.sin(k * 1.7)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        print("bun views", RB.projection_uvs(bm, sheet=SHEET))
        return RB.finish(name, bm, mat, RB.head_w)

    def ribbon(name, mat):
        """The dark red ribbon under the bun: a knot, two loops and two tails down the hair (the red is her pick's own:
        the back and side views draw it there)."""
        _, _, yb, _ = T.head_ring_at(ID, BOW_Z)
        y0 = max(yb + 0.046, _fall_point(math.pi, BOW_Z).y + 0.016)
        bm = bmesh.new()
        K.ellipsoid(bm, Vector((0.0, y0, BOW_Z)), 0.014, 0.012, 0.014, 6, 4)
        for sx in (1.0, -1.0):
            c = Vector((0.036 * sx, y0 - 0.004, BOW_Z + 0.003))
            R = Matrix.Rotation(math.radians(-14.0 * sx), 3, "Y")
            for vv in K.ellipsoid(bm, c, 0.031, 0.009, 0.019, 8, 4):
                vv.co = c + R @ (vv.co - c)
            grid = []
            for j in range(5):                                 # a tail: down the hair, widening, a cut end
                t = j / 4.0
                z = BOW_Z - 0.008 - 0.100 * t
                x = sx * (0.012 + 0.026 * t)
                y = max(y0 - 0.004, _fall_point(math.pi - 0.3 * x / 0.1, z).y + 0.014)
                hw = 0.010 + 0.006 * t
                a, b = Vector((x - hw * sx, y, z)), Vector((x + hw * sx, y, z - (0.012 if j == 4 else 0.0)))
                grid.append([a, b] if sx > 0 else [b, a])
            RB.grid_slab(bm, grid, 0.005, lambda p: Vector((0, -1, 0)))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        print("ribbon views", RB.projection_uvs(bm, sheet=SHEET))
        return RB.finish(name, bm, mat, RB.head_w)

    # ---------------------------------------------------------------- build
    def open_base_as(overwrite_ok=False):
        """REAL-2's base saved as HER file (anime_common.open_base_as: refuses the base's own path and an existing
        file unless overwrite_ok). The base is opened and never saved."""
        assert C.norm_path(CFG["blend"]) != C.norm_path(RC.REAL_2["base_blend"])
        return RC.open_base_as(CFG["blend"], RC.REAL_2, overwrite_ok=overwrite_ok)

    def build():
        assert C.is_open(CFG["blend"]), "open_base_as() first (%r)" % bpy.data.filepath
        for p in (CFG["head_png"], CFG["body_png"]):
            assert os.path.exists(p), "%s is missing: python real_seamstress.py paint (system Python) first" % p
        RT.rest_pose()
        K.remove(["Base_Body"])
        m = bpy.data.materials.get("AN_BaseSkin")
        if m and m.users == 0:
            bpy.data.materials.remove(m)
        K.setup()
        P = "RT_"
        old = [o.name for o in bpy.data.objects if o.type == "MESH" and (o.name.startswith(P) or o.name.startswith(ROLE + "_"))]
        K.remove(old)
        head, body = T._materials(CFG)
        for z in (1.50, 1.55, 1.5855, 1.63, 1.68):
            print("head ring at %.3f (half-width, front y, back y, centre y): %s" % (z, [round(x, 3) for x in T.head_ring_at(ID, z)]))
        nb = bmesh.new()
        RB.loft(nb, [(z, w, f, b, 2.0, 2.0) for z, w, f, b in W["neck"]], 14)
        bmesh.ops.recalc_face_normals(nb, faces=nb.faces)
        print("neck views", RB.projection_uvs(nb, sheet=SHEET))
        parts = [RB.build_head(P + "Head", head, sheet=SHEET, face=HEAD, shape=head_shape), RB.finish(P + "Neck", nb, head, RB._neck_w()),
                 T.hair_shell(P + "Hair", head, ID, T._hair_low(HAIR_LOW), top=1.856, apex=1.897,
                              thick=lambda a: RB._interp(HAIR_THICK, a), mess=1.3, part=True),
                 hair_fall(P + "HairFall", head), bun(P + "Bun", head), ribbon(P + "Ribbon", head),
                 chest(P + "Chest", body), blouse(P + "Blouse", body), bodice(P + "Bodice", body), straps(P + "Straps", body),
                 skirt(P + "Skirt", body), choker(P + "Choker", body), pouch(P + "Pouch", body)]
        for s in ("l", "r"):
            parts += [CL.bare_arm(P + "Arm_" + s, body, s, SHAPE, woman=True), sleeve(P + "Sleeve_" + s, body, s),
                      RB.build_hand_real(P + "Hand_" + s, body, s, scale=0.86), leg(P + "Leg_" + s, body, s),
                      RB.build_boot(P + "Boot_" + s, body, s, BOOT)]
        counts = {p.name: sum(len(f.vertices) - 2 for f in p.data.polygons) for p in parts}
        out = MG.join(CFG["body"], parts)
        C.drop_cached_clouds()
        ok, stats = MG.check(out, props=[], tri_budget=TRI_BUDGET)
        print("parts (tris):", sorted(counts.items(), key=lambda kv: -kv[1]))
        print("her shape: bust amp %.3f (REAL-2 %.3f), waist %.3f, hips %.3f (half-widths)" % (
            SHAPE["bust"]["amp"], W["bust"]["amp"], min(her_ring(z)[0] for z in (1.04, 1.06, 1.08, 1.10)),
            max(her_ring(z)[0] for z in (0.86, 0.88, 0.90, 0.92, 0.94))))
        return ok, stats

    def paint_head(overwrite_ok=False):
        return T.paint_head(ID, overwrite_ok=overwrite_ok)

    def skeleton():
        """Her rig's rest against REAL-2's base file's (read from the base, nothing saved): the largest difference of
        any bone's rest matrix, and the two bone counts. 0.0 = the skeleton is the base's."""
        arm = C.rig()
        mine = {b.name: [list(r) for r in b.matrix_local] + [b.length] for b in arm.data.bones}
        with bpy.data.libraries.load(RC.REAL_2["base_blend"], link=False) as (src, dst):
            dst.armatures = list(src.armatures)
        worst, n = 0.0, 0
        for a in dst.armatures:
            if "hips" not in a.bones:
                continue
            n = len(a.bones)
            for b in a.bones:
                ref = [list(r) for r in b.matrix_local]
                m = mine[b.name]
                worst = max(worst, abs(m[4] - b.length), max(abs(m[i][j] - ref[i][j]) for i in range(4) for j in range(4)))
        for a in dst.armatures:
            bpy.data.armatures.remove(a)
        out = {"bones": len(mine), "base_bones": n, "max_rest_diff": worst, "actions": len(bpy.data.actions)}
        print("skeleton", out)
        return out

    # ---------------------------------------------------------------- clips
    ARMS_MAX_DEG = 12.0        # the townsfolk's 6: her hips and skirt are 0.06 m wider than the base the arm pass fitted

    def build_clips():
        """real_townsfolk.build_clips on her (Idle, Walking_A, Running_A as a jog from the SRC_* copies), the arms
        turned out of her skirt up to ARMS_MAX_DEG (its 6 degrees were for bodies about as wide as their base)."""
        assert C.is_open(CFG["blend"])
        T._ensure_run_src()
        RBT._SOLES["pts"] = C.sole_points(C.rig(), [bpy.data.objects[CFG["body"]]])
        src = bpy.data.actions[T.SRC_RUN]
        run_s = (src.frame_range[1] - src.frame_range[0]) / AN.FPS
        out = AN.build_clips([("Idle", AN.IDLE_S, T.pose_idle_of(ID), True), ("Walking_A", AN.WALKING_A_S, T.pose_walk_of(ID), True),
                              ("Running_A", run_s, T.pose_jog_of(ID), True)])
        for n in ("Idle", "Walking_A", "Running_A"):
            bpy.data.actions[n].use_fake_user = True
        for clip in T.ARMS_OUT:
            if clip != "Running_A":
                RP.restore_from(clip, T.SRC_OF[clip])
            out.append((clip + " arms out", RP.arms_out(clip, body_name=CFG["body"], gap=0.02, max_deg=ARMS_MAX_DEG)))
        print("clips", out)
        return out

    def measure():
        return T.measure(ID)

    CHECK_CLIPS = ("Idle", "Walking_A", "Running_A", "Sit_Chair_Down", "Sit_Chair_Idle", "Sit_Chair_StandUp", "Cheer", "Interact")

    def floor_check(clips=CHECK_CLIPS, step=2):
        """The body's lowest vertex and the skirt's lowest vertex on every `step`-th frame of each clip (the floor is
        z 0; the old woman's seated hem went 0.10 m through it before her fix)."""
        body = bpy.data.objects[CFG["body"]]
        arm = C.rig()
        sk = T._region_verts(body, ("shirt",))
        out = {}
        for clip in clips:
            act = bpy.data.actions[clip]
            arm.animation_data.action = act
            low, low_sk, at = 9.0, 9.0, None
            f0, f1 = (int(round(x)) for x in act.frame_range)
            for f in range(f0, f1 + 1, step):
                bpy.context.scene.frame_set(f)
                dg = bpy.context.evaluated_depsgraph_get()
                ev = body.evaluated_get(dg)
                me = ev.to_mesh()
                zs = [vv.co.z for vv in me.vertices]
                ev.to_mesh_clear()
                m = min(zs[i] for i in sk)
                if m < low_sk:
                    low_sk, at = m, f
                low = min(low, min(zs))
            out[clip] = {"body_low": round(low, 4), "skirt_low": round(low_sk, 4), "frame": at}
        arm.animation_data.action = None
        RT.rest_pose()
        print("floor check (z 0 = the floor):")
        for k, v in out.items():
            print("  %-18s %s" % (k, v))
        return out

    def export(overwrite_ok=False):
        """Rig + body to the art folder's GLB (real_townsfolk.export through real_chain.export_glb: refuses an
        existing file unless overwrite_ok, drops the SRC_* sources, reverts the file in a finally)."""
        assert "/assets/" not in CFG["glb"].replace("\\", "/"), "a try: never into the game's assets"
        return T.export(ID, overwrite_ok=overwrite_ok)

    # ---------------------------------------------------------------- renders (Workbench, through a camera)
    def _shot(path, target, yaw, elev, ortho, res, lit=True, clay=False):
        C.shot(path, target, yaw, elev, ortho, res)            # the pipeline's camera and flat-texture settings
        if not lit:
            return path
        sc = bpy.context.scene
        sh = sc.display.shading
        sh.light = "STUDIO"
        sh.color_type = "SINGLE" if clay else "TEXTURE"
        sh.single_color = (0.78, 0.74, 0.70)
        sh.show_cavity = True
        sh.cavity_type = "BOTH"
        sh.show_shadows = False
        sh.show_specular_highlight = False
        w = sc.world
        w.color = (0.42, 0.42, 0.44)
        bpy.ops.render.render(write_still=True)
        return path

    SHOTS = (("idle_front", "Idle", 0, 0, 0, False), ("idle_side", "Idle", 0, -90, 0, False), ("idle_back", "Idle", 0, 180, 0, False),
             ("idle_q3", "Idle", 0, 35, 8, False), ("walk_side", "Walking_A", 6, -90, 0, False), ("walk_q3", "Walking_A", 6, 35, 8, False),
             ("sit_side", "Sit_Chair_Idle", 10, -90, 0, False), ("sit_q3", "Sit_Chair_Idle", 10, 35, 8, False),
             ("sit_front", "Sit_Chair_Idle", 10, 0, 0, False), ("jog_side", "Running_A", 4, -90, 0, False),
             ("clay_front", "Idle", 0, 0, 0, True), ("clay_side", "Idle", 0, -90, 0, True), ("clay_back", "Idle", 0, 180, 0, True),
             ("clay_q3", "Idle", 0, 35, 8, True), ("head_front", "Idle", 0, 0, 0, False), ("head_q3", "Idle", 0, 35, 5, False),
             ("head_back", "Idle", 0, 180, 0, False), ("rest_front", None, 0, 0, 0, False))

    def shots(folder=OUT, names=None, res=(720, 1040)):
        """The renders: each (name, clip, frame, yaw, elevation, clay). Nothing is saved to the .blend (the caller
        does not save after this step). The seated frames get a plain 0.45 m seat block for scale."""
        arm = C.rig()
        body = bpy.data.objects[CFG["body"]]
        seat = None
        out = []
        for name, clip, frame, yaw, elev, clay in SHOTS:
            if names and name not in names:
                continue
            if clip:
                arm.animation_data.action = bpy.data.actions[clip]
                bpy.context.scene.frame_set(frame)
            else:
                RT.rest_pose()
            bpy.context.view_layer.update()
            hips = arm.matrix_world @ arm.pose.bones["hips"].head
            if clip and clip.startswith("Sit") and seat is None:
                bm = bmesh.new()
                T.box(bm, Vector((hips.x, hips.y - 0.02, 0.225)), (0.42, 0.42, 0.45))
                seat = K.new_obj("TMP_Seat", bm, K.mat("TMP_SeatMat", "6A5444"), uv=False)
            if seat is not None:
                seat.hide_render = not (clip and clip.startswith("Sit"))
            if name.startswith("head"):
                hd = arm.matrix_world @ arm.pose.bones["head"].head
                p = _shot(folder + "tamsin_%s.png" % name, (hd.x, hd.y, hd.z + 0.08), yaw, elev, 0.62, (720, 720))
            else:
                p = _shot(folder + "tamsin_%s.png" % name, (0.0, hips.y if clip and clip.startswith("Sit") else 0.0, 0.87),
                          yaw, elev, 1.95 if clip else 2.0, res, clay=clay)
            out.append(p)
        arm.animation_data.action = None
        RT.rest_pose()
        if seat is not None:
            K.remove(["TMP_Seat"])
        print("shots", out)
        return out


# -------------------------------------------------------------------- the textures (system Python: numpy + Pillow)

PALETTE = {
    "skin": (216, 170, 134), "skin_dark": (172, 122, 94), "hair": (78, 48, 32), "ink": (34, 24, 22),
    "shirt": (126, 62, 40), "shirt_dark": (82, 40, 27),                   # the rust wool skirt
    "bodice": (50, 66, 44), "bodice_dark": (28, 38, 26), "bodice_lit": (66, 84, 56),
    "blouse": (226, 208, 180), "blouse_dark": (176, 154, 126),
    "stocking": (168, 152, 130), "stocking_dark": (120, 106, 90),
    "boots": (96, 66, 48), "boots_dark": (56, 40, 30), "sole": (30, 24, 20),
    "belt": (88, 54, 38), "buckle": (150, 124, 78), "laces": (214, 198, 170),
    "pouch": (104, 64, 42), "pouch_dark": (64, 40, 28), "apron_dark": (60, 44, 36), "apron_edge": (40, 30, 26),
}


def paint(overwrite=False):
    import numpy as np
    from PIL import Image, ImageDraw, ImageFilter

    import real_paint as P
    import real_townsfolk_paint as TP
    from real_paint import col, fbm, fold_strokes, lines_layer, mix, tint
    for p in (CFG["head_png"], CFG["body_png"]):
        if os.path.exists(p) and not overwrite:
            sys.exit("%s exists (--overwrite)" % p)
        os.makedirs(os.path.dirname(p), exist_ok=True)

    def vv(h, w):
        return np.linspace(1, 0, h)[:, None] * np.ones((1, w))               # v: 1 at the tile's top row

    def uu(h, w):
        return np.ones((h, 1)) * np.linspace(0, 1, w, endpoint=False)[None, :]

    def skirt(cv):
        w, h = cv.pw, cv.ph
        img = TP.fabric(cv, base="shirt", dark="shirt_dark", seed=2811, folds=30, hem=True, fray=False, grime=0.45)
        long_f = lines_layer(w, h, fold_strokes(w, h, 30, h * 0.55, True, 0.10, 2812, (0.0, 0.55)), 3.0, True, 1.6)
        img = mix(img, long_f, col("shirt_dark"), 0.55)                       # the long folds of a full skirt
        lit = lines_layer(w, h, fold_strokes(w, h, 22, h * 0.50, True, 0.10, 2813, (0.0, 0.55)), 2.5, True, 2.0)
        img = mix(img, lit, col("shirt") * 1.22, 0.30)
        v = vv(h, w)
        gath = lines_layer(w, h, fold_strokes(w, h, 90, h * 0.06, True, 0.08, 2814, (0.0, 0.05)), 1.4, True, 0.5)
        img = mix(img, gath * (v > 0.86), col("shirt_dark"), 0.8)            # gathers under the waist
        img = mix(img, (v < 0.012).astype(float), col("ink"), 0.7)
        cv.put(img)

    def bodice(cv):
        w, h = cv.pw, cv.ph
        img = TP.fabric(cv, base="bodice", dark="bodice_dark", seed=2821, folds=8, grime=0.35)
        u, v = uu(h, w), vv(h, w)
        for us in (0.0, 0.25, 0.375, 0.625, 0.75):                            # the seams: back, sides, princess lines
            d = np.minimum(np.abs(u - us), 1.0 - np.abs(u - us))
            img = mix(img, (d < 0.004).astype(float), col("bodice_dark"), 0.9)
            img = mix(img, ((d >= 0.004) & (d < 0.010)).astype(float), col("bodice_lit"), 0.35)
        img = mix(img, ((v > 0.955) | (v < 0.035)).astype(float), col("bodice_dark"), 0.85)      # the bound edges
        img = mix(img, ((v > 0.985) | (v < 0.012)).astype(float), col("ink"), 0.6)
        # the lacing down her front (u 0.5): the blouse showing in a narrow gap, eyelets, the cream cord crossed
        gap = 0.016
        d = np.abs(u - 0.5)
        img = mix(img, (d < gap).astype(float), col("blouse_dark"), 1.0)
        img = mix(img, ((d >= gap) & (d < gap + 0.006)).astype(float), col("bodice_dark"), 0.9)
        lace = Image.new("L", (w, h), 0)
        dr = ImageDraw.Draw(lace)
        eye = Image.new("L", (w, h), 0)
        de = ImageDraw.Draw(eye)
        n = 7
        xl, xr = (0.5 - gap - 0.016) * w, (0.5 + gap + 0.016) * w
        ys = [h * (0.07 + 0.86 * i / n) for i in range(n + 1)]
        for i in range(n):
            dr.line([(xl, ys[i]), (xr, ys[i + 1])], fill=255, width=3)
            dr.line([(xr, ys[i]), (xl, ys[i + 1])], fill=255, width=3)
        for y in ys:
            for x in (xl, xr):
                de.ellipse([x - 3, y - 3, x + 3, y + 3], fill=255)
        dr.line([(0.5 * w - 2, ys[-1]), (0.5 * w - 9, ys[-1] + 0.05 * h)], fill=255, width=3)     # the bow's ends
        dr.line([(0.5 * w + 2, ys[-1]), (0.5 * w + 9, ys[-1] + 0.05 * h)], fill=255, width=3)
        img = mix(img, np.asarray(eye, dtype=float) / 255, col("bodice_dark"), 1.0)
        img = mix(img, np.asarray(lace.filter(ImageFilter.GaussianBlur(0.5)), dtype=float) / 255, col("laces"), 1.0)
        cv.put(img)

    def linen(cv, seed, folds, vfold=True, edge_top=False, band_v=None):
        w, h = cv.pw, cv.ph
        img = tint(col("blouse"), fbm(w, h, 6, 4, (cv.wrap_u, cv.wrap_v), seed), 0.05)
        img = mix(img, np.clip((fbm(w, h, 7, 3, (cv.wrap_u, cv.wrap_v), seed + 1) - 0.55) * 2.5, 0, 1), col("blouse_dark"), 0.35)
        st = lines_layer(w, h, fold_strokes(w, h, folds, (h if vfold else w) * 0.30, vfold, 0.18, seed + 2), 1.6, cv.wrap_u, 0.8)
        img = mix(img, st, col("blouse_dark"), 0.65)
        v = vv(h, w)
        if edge_top:                                                           # the gathered neckline: a ruffle's shade
            img = mix(img, ((v > 0.80) & (v < 0.86)).astype(float), col("blouse_dark"), 0.7)
            pl = lines_layer(w, h, fold_strokes(w, h, 70, h * 0.25, True, 0.06, seed + 3, (0.0, 0.3)), 1.2, cv.wrap_u, 0.4)
            img = mix(img, pl * (v > 0.55), col("blouse_dark"), 0.7)
        if band_v:                                                             # the sleeve's gather above the elbow
            a, b = band_v
            img = mix(img, ((v > a) & (v < b)).astype(float), col("blouse_dark"), 0.8)
            pl = lines_layer(w, h, fold_strokes(w, h, 60, h * 0.10, True, 0.06, seed + 4, (0.0, 0.30)), 1.2, cv.wrap_u, 0.4)
            img = mix(img, pl, col("blouse_dark"), 0.6)
        return img

    def skin_plain(cv, seed=2861, cleavage=False):
        w, h = cv.pw, cv.ph
        img = tint(col("skin"), fbm(w, h, 5, 3, (cv.wrap_u, False), seed), 0.05)
        img = mix(img, np.clip((fbm(w, h, 4, 3, (cv.wrap_u, False), seed + 1) - 0.5) * 2, 0, 1), col("skin_dark"), 0.12)
        if cleavage:
            u, v = uu(h, w), vv(h, w)
            d = np.abs(u - 0.5)
            img = mix(img, np.clip(1 - d / 0.012, 0, 1) * np.clip((0.62 - v) / 0.25, 0, 1), col("skin_dark"), 0.85)
            img = mix(img, np.clip(1 - d / 0.10, 0, 1) * np.clip((0.50 - v) / 0.5, 0, 1), col("skin_dark"), 0.25)
        cv.put(img)

    def stocking(cv):
        cv.put(TP.fabric(cv, base="stocking", dark="stocking_dark", seed=2871, folds=10, vfold=False, grime=0.3))

    painters = [("shirt", True, False, skirt), ("apron", True, False, bodice),
                ("bib", True, False, lambda cv: cv.put(linen(cv, 2831, 26, edge_top=True))),
                ("sleeve", True, False, lambda cv: cv.put(linen(cv, 2841, 22, vfold=False, band_v=(0.72, 0.80)))),
                ("forearm", True, False, skin_plain), ("seat", True, False, lambda cv: skin_plain(cv, 2866, cleavage=True)),
                ("hand", False, False, P.hands), ("trousers", True, False, stocking), ("boots", True, False, P.boots),
                ("belt", True, True, P.belt)]
    cells = TP.flat_cells({"knot": "pouch", "strap_dark": "pouch_dark", "metal_dark": "bodice", "stitch": "apron_edge",
                           "buckle": "buckle", "laces": "laces", "skin": "skin"})
    P.head_texture(CFG["head_png"], SHEET, skin_rgb=PALETTE["skin"], bg_value=BG)
    P.body_texture(CFG["body_png"], painters=painters, palette=PALETTE, ground="apron_dark", misc_fn=cells)


def sheet():
    """The renders joined: tamsin_sheet.png (front | side | back, then Idle 3/4 | Walk | Sit) and tamsin_form.png (the
    untextured figure: front | side | back | 3/4)."""
    from PIL import Image

    def row(names):
        ims = [Image.open(OUT + "tamsin_%s.png" % n).convert("RGB") for n in names]
        h = min(i.height for i in ims)
        ims = [i.resize((int(i.width * h / i.height), h)) for i in ims]
        out = Image.new("RGB", (sum(i.width for i in ims), h), (107, 107, 112))
        x = 0
        for i in ims:
            out.paste(i, (x, 0))
            x += i.width
        return out
    a, b = row(["idle_front", "idle_side", "idle_back"]), row(["idle_q3", "walk_q3", "sit_q3"])
    out = Image.new("RGB", (max(a.width, b.width), a.height + b.height), (107, 107, 112))
    out.paste(a, (0, 0))
    out.paste(b, (0, a.height))
    out.save(OUT + "tamsin_sheet.png")
    row(["clay_front", "clay_side", "clay_back", "clay_q3"]).save(OUT + "tamsin_form.png")
    row(["walk_side", "jog_side", "sit_side", "sit_front"]).save(OUT + "tamsin_clips.png")
    row(["head_front", "head_q3", "head_back"]).save(OUT + "tamsin_head.png")
    print("sheets ->", OUT)


if __name__ == "__main__" and not IN_BLENDER:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if args == ["paint"]:
        paint("--overwrite" in sys.argv)
    elif args == ["sheet"]:
        sheet()
    else:
        sys.exit("usage: python real_seamstress.py paint [--overwrite] | sheet")
