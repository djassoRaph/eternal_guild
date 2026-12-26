# build_bar.py - the round bar (B2 v2) and its inner table (B12 v2), Raphael's design 21 (2026-12-26): old Prior stones,
# candle niches and glowing signs under an oak top, a big flap and two swing doors at the back.
#   blender -b --factory-startup -P tools/blender/round_bar/build_bar.py -- <sheets folder> <out folder> [render folder]
# Metres, Z up, the front at -Y (glTF +Z); an angle p is measured from the front, so x = r sin p, y = -r cos p.
# The hourglass stone sits at +43 degrees: the hall's camera and the front door both look at the bar from there.
import bpy, bmesh, json, math, sys
from mathutils import Matrix, Vector
A = sys.argv[sys.argv.index("--") + 1:]; SRC, OUT = A[0].rstrip("/") + "/", A[1].rstrip("/") + "/"; SHOT = A[2].rstrip("/") + "/" if len(A) > 2 else ""
bpy.ops.wm.read_factory_settings(use_empty=True)
GL = json.load(open(SRC + "glyphs.json")); GLOW, W = GL["glow"], GL["W"]
CAM = math.radians(45)                           # turned things show their drawn side to the hall's camera
FL = 16.3                                        # half the opening's angle
R_IN, R_OUT, TOP = 2.65, 3.40, 1.12              # the oak top
S_IN, S_OUT = 2.72, 3.30                         # the stones' faces


def P(r, a, z): t = math.radians(a); return Vector((r * math.sin(t), -r * math.cos(t), z))


class Mesh:
    """faces with their UVs (in the sheet's pixels) and a material: 0 the sheet, 1 the glow"""
    def __init__(s, name, sheet): s.name, s.sheet, s.v, s.f, s.uv, s.m = name, sheet, [], [], [], []
    def face(s, pts, uvs, mat=0): n = len(s.v); s.v += [Vector(p) for p in pts]; s.f.append(tuple(range(n, n + len(pts)))); s.uv.append([tuple(u) for u in uvs]); s.m.append(mat)
    def flat(s, pts, tile, mat=0): x, y, w, h = s.sheet.r[tile]; s.face(pts, [(x + w / 2, y + h / 2)] * len(pts), mat)
    def quad(s, pts, tile, mat=0, part=(0, 0, 1, 1)):
        """pts: bottom left, bottom right, top right, top left as seen; part: x0, y0, x1, y1 of the tile, y down"""
        x, y, w, h = s.sheet.r[tile]; e = .04; x0, x1 = x + part[0] * w + e, x + part[2] * w - e; y0, y1 = y + part[1] * h + e, y + part[3] * h - e; s.face(pts, [(x0, y1), (x1, y1), (x1, y0), (x0, y0)], mat)
    def make(s, loc=None, rotz=0.0, smooth=32):
        me = bpy.data.meshes.new(s.name); M = (Matrix.Translation(loc) @ Matrix.Rotation(rotz, 4, "Z")).inverted() if loc is not None else Matrix()
        me.from_pydata([M @ v for v in s.v], [], s.f); ul = me.uv_layers.new(name="UVMap"); n = s.sheet.n; k = 0
        for uv in s.uv:
            for u in uv: ul.data[k].uv = (u[0] / n, 1 - u[1] / n); k += 1
        for m in s.sheet.mats: me.materials.append(m)
        for p, m in zip(me.polygons, s.m): p.material_index = m
        bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=2e-5); bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4]); bm.to_mesh(me); bm.free()
        used = sorted({p.material_index for p in me.polygons})
        if used == [1]: me.materials.pop(index=0); [setattr(p, "material_index", 0) for p in me.polygons]
        elif used == [0]: me.materials.pop(index=1)
        for p in me.polygons: p.use_smooth = True
        me.set_sharp_from_angle(angle=math.radians(smooth)); o = bpy.data.objects.new(s.name, me); bpy.context.scene.collection.objects.link(o)
        if loc is not None: o.matrix_world = Matrix.Translation(loc) @ Matrix.Rotation(rotz, 4, "Z")
        return o


class Sheet:
    def __init__(s, f, glow):
        j = json.load(open(SRC + f + ".json")); s.n, s.r = j["size"], j["rects"]; im = bpy.data.images.load(SRC + f + ".png"); s.mats = []
        for name, g in ((f + "_mat", 0), (glow, 1)):
            m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; t = m.node_tree.nodes.new("ShaderNodeTexImage"); t.image = im; b.inputs["Metallic"].default_value = 0
            m.use_backface_culling = True
            m.node_tree.links.new(t.outputs[0], b.inputs["Emission Color" if g else "Base Color"]); b.inputs["Roughness"].default_value = 0.0 if g else .92
            if g: b.inputs["Emission Strength"].default_value = 1.0; b.inputs["Base Color"].default_value = (0, 0, 0, 1)
            s.mats.append(m)


def wall_quad(M, r, a0, a1, z0, z1, tile, out=1, part=(0, 0, 1, 1), mat=0):
    """an upright piece of a round wall, seen from outside (out=1) or from the middle (-1)"""
    if out > 0: M.quad([P(r, a0, z0), P(r, a1, z0), P(r, a1, z1), P(r, a0, z1)], tile, mat, part)
    else: M.quad([P(r, a1, z0), P(r, a0, z0), P(r, a0, z1), P(r, a1, z1)], tile, mat, part)


def strip(M, r, a0, a1, z0, z1, tile, per, out=1, segs=96, rtop=None):
    """a rim running round: the tile repeats every `per` pieces"""
    for k in range(segs):
        x0, x1 = a0 + (a1 - a0) * k / segs, a0 + (a1 - a0) * (k + 1) / segs; q = k % per; pa = (q / per, 0, (q + 1) / per, 1); rt = rtop or r
        if out > 0: M.quad([P(r, x0, z0), P(r, x1, z0), P(rt, x1, z1), P(rt, x0, z1)], tile, 0, pa)
        else: M.quad([P(r, x1, z0), P(r, x0, z0), P(rt, x0, z1), P(rt, x1, z1)], tile, 0, pa)


def lid(M, r0, r1, a0, a1, z, tile, up=True, segs=48):
    """a flat ring in one plain colour"""
    for i in range(segs): x0, x1 = a0 + (a1 - a0) * i / segs, a0 + (a1 - a0) * (i + 1) / segs; q = [P(r1, x0, z), P(r1, x1, z), P(r0, x1, z), P(r0, x0, z)]; M.flat(q if up else q[::-1], tile)


def board(M, r0, r1, a0, a1, z, tile, u0=0.0, u1=1.0, step=3.0):
    """oak lying flat: its grain runs round the ring, row 0 of the tile on the outer edge"""
    n = max(1, round((a1 - a0) / step))
    for i in range(n): x0, x1 = a0 + (a1 - a0) * i / n, a0 + (a1 - a0) * (i + 1) / n; M.quad([P(r1, x0, z), P(r1, x1, z), P(r0, x1, z), P(r0, x0, z)], tile, 0, (u0 + (u1 - u0) * i / n, 1, u0 + (u1 - u0) * (i + 1) / n, 0))


def rims(M, r, out, a0, a1, z0, z1, side, per, hi, step=3.0, b=.012):
    """a board's upright edge and its worn, lighter corner"""
    n = max(1, round((a1 - a0) / step)); strip(M, r, a0, a1, z0, z1 - b, side, per, out, n)
    for i in range(n): x0, x1 = a0 + (a1 - a0) * i / n, a0 + (a1 - a0) * (i + 1) / n; q = [P(r, x0, z1 - b), P(r, x1, z1 - b), P(r - out * b, x1, z1), P(r - out * b, x0, z1)]; M.flat(q if out > 0 else [q[1], q[0], q[3], q[2]], hi)


def tuft(M, r, a, z, s):
    """a small cushion of moss"""
    c = P(r, a, z); n = 6; lo = [c + Vector((s * math.cos(2 * math.pi * k / n) * (1 + .25 * (k % 2)), s * math.sin(2 * math.pi * k / n) * (1 + .25 * (k % 2)), 0)) for k in range(n)]; up = [c + (p - c) * .62 + Vector((0, 0, s * (.62 + .2 * (k % 2)))) for k, p in enumerate(lo)]
    for k in range(n): M.quad([lo[k], lo[(k + 1) % n], up[(k + 1) % n], up[k]], "moss", 0, (k % 3 * .33, 0, k % 3 * .33 + .33, 1))
    x, y, w, h = M.sheet.r["moss"]; M.face(up, [(x + w / 2 + (p - c).x / s * w * .4, y + h / 2 - (p - c).y / s * h * .4) for p in up])


def block(M, r0, r1, a0, a1, z0, z1, front, top=None, segs=1, sides=True):
    """a curved box standing proud of a wall or a top"""
    for i in range(segs):
        x0, x1 = a0 + (a1 - a0) * i / segs, a0 + (a1 - a0) * (i + 1) / segs; pa = (i / segs, 0, (i + 1) / segs, 1); wall_quad(M, r1, x0, x1, z0, z1, front, 1, pa); wall_quad(M, r0, x0, x1, z0, z1, front, -1, pa)
        q = [P(r1, x0, z1), P(r1, x1, z1), P(r0, x1, z1), P(r0, x0, z1)]
        M.quad(q, top or front, 0, pa)
        M.flat([P(r0, x0, z0), P(r0, x1, z0), P(r1, x1, z0), P(r1, x0, z0)], front)
    if sides: M.quad([P(r0, a0, z0), P(r1, a0, z0), P(r1, a0, z1), P(r0, a0, z1)], front); M.quad([P(r1, a1, z0), P(r0, a1, z0), P(r0, a1, z1), P(r1, a1, z1)], front)


def stone(M, G, tile, kind, mid, r, out, wdeg, z0, z1, gap, cham, ppm, zcut=None):
    """one stone of a round wall: rounded rims, a candle niche or a glowing sign; ppm its pixels a metre"""
    x, y, w, h = M.sheet.r[tile]; hw = math.radians(wdeg) * r / 2 - gap / 2; full = w / ppm / 2; dg = lambda s: mid + math.degrees(s / r) * out; hole = kind == "cand"
    n = [.12 * math.cos(math.pi * i / 6) for i in range(6, -1, -1)] if hole else [-hw / 3, hw / 3]; S = [-hw, -hw + cham] + n + [hw - cham, hw]; sill, spring = .281, .578; arch = lambda s: spring + math.sqrt(max(0, .12 ** 2 - s * s))
    uv = lambda s, z: (x + w / 2 + s / full * (w / 2 - .08), min(y + h - .08, max(y + .08, y + h - (z - z0) * h / (z1 - z0))))
    rr = lambda s, z: r - out * (cham * .9 if abs(s) > hw - 1e-6 or z < z0 + 1e-6 or z > z1 - 1e-6 else 0)
    def q(s0, s1, za, zb, zc, zd): pts = [(s0, za), (s1, zb), (s1, zc), (s0, zd)]; M.face([P(rr(s, z), dg(s), z) for s, z in pts], [uv(s, z) for s, z in pts])
    rows = [z0, z0 + cham] + ([sill, spring] if hole else []) + [z1 - cham, z1]
    for s0, s1 in zip(S, S[1:]):
        if hole and s0 >= -.1201 and s1 <= .1201:
            q(s0, s1, z0, z0, z0 + cham, z0 + cham); q(s0, s1, z0 + cham, z0 + cham, sill, sill); q(s0, s1, arch(s0), arch(s1), z1 - cham, z1 - cham); q(s0, s1, z1 - cham, z1 - cham, z1, z1)
        else:
            for a, b in zip(rows, rows[1:]): q(s0, s1, a, a, b, b)
    deep = r - out * .07
    for s in (-hw, hw):                                                        # the sides, into the joint
        p = [P(rr(s, z0), dg(s), z0), P(deep, dg(s), z0), P(deep, dg(s), z1), P(rr(s, z0), dg(s), z1)]; M.face(p if s > 0 else p[::-1], [uv(s * .97, z0 + .3 * (z1 - z0))] * 4)
    M.face([P(rr(0, z1), dg(-hw), z1), P(rr(0, z1), dg(hw), z1), P(deep, dg(hw), z1), P(deep, dg(-hw), z1)], [uv(0, z1)] * 4)
    if hole:
        d = r - out * .15; nx, ny, nw, nh = M.sheet.r["niche"]; nu = lambda s, z: (nx + nw / 2 + s / .12 * (nw / 2 - .1), min(ny + nh - .1, max(ny + .1, ny + nh * (1 - (z - sill) / .417)))); ed = [(-.12, sill)] + [(s, arch(s)) for s in n] + [(.12, sill)]
        for s0, s1 in zip(n, n[1:]): G.face([P(d, dg(s0), sill), P(d, dg(s1), sill), P(d, dg(s1), arch(s1)), P(d, dg(s0), arch(s0))], [nu(s0, sill), nu(s1, sill), nu(s1, arch(s1)), nu(s0, arch(s0))], 1)
        for (s0, a), (s1, b) in zip(ed, ed[1:]): M.face([P(r, dg(s0), a), P(d, dg(s0), a), P(d, dg(s1), b), P(r, dg(s1), b)], [(nx + 4, ny + 8)] * 4)
        M.face([P(r, dg(-.12), sill), P(r, dg(.12), sill), P(d, dg(.12), sill), P(d, dg(-.12), sill)], [(nx + 4, ny + 14)] * 4)
        c = P(r - out * .075, mid, sill); lathe(M, c, [(.047, 0), (.047, .158), (.034, .168), (0, .168)], "cand", 8, turn=CAM); flame(G, c + Vector((0, 0, .165)), .036, .15)
    if tile in GLOW:
        gw, gh, g = GLOW[tile]; done = [[0] * gw for _ in g]; zz = lambda j: z0 + (gh - j) * (z1 - z0) / h; ss = lambda i: (i - gw / 2) * full / (w / 2)
        for j in range(gh):
            for i in range(gw):
                if g[j][i] and not done[j][i]:
                    e = i
                    while e < gw and g[j][e] and not done[j][e] and e - i < 9: e += 1
                    b = j
                    while b < gh and all(g[b][i:e]) and not any(done[b][i:e]) and (i == 0 or not g[b][i - 1] or b == j) and (e == gw or not g[b][e] or b == j): b += 1
                    for k in range(j, b): done[k][i:e] = [1] * (e - i)
                    G.flat([P(r + out * .004, dg(ss(i)), zz(b)), P(r + out * .004, dg(ss(e)), zz(b)), P(r + out * .004, dg(ss(e)), zz(j)), P(r + out * .004, dg(ss(i)), zz(j))], "teal" if "teal" in G.sheet.r else "t_teal", 1)


def lathe(M, c, prof, tile, n=8, axis=None, mat=0, turn=0.0, squeeze=.90, cap=None):
    """a turned thing: prof = (radius, height) from the foot up; its drawing is laid on from the front and, mirrored, from the back"""
    x, y, w, h = M.sheet.r[tile]; H = prof[-1][1] or 1; rm = max(p[0] for p in prof); R = axis or Matrix()
    pt = lambda r, z, k: c + R @ Vector((r * math.sin(2 * math.pi * k / n + turn), -r * math.cos(2 * math.pi * k / n + turn), z)); uv = lambda r, z, k: (x + w / 2 + math.sin(2 * math.pi * k / n) * r / rm * w / 2 * squeeze, y + h - .15 - (z - prof[0][1]) / (H - prof[0][1]) * (h - .3))
    for (r0, a), (r1, b) in zip(prof, prof[1:]):
        for k in range(n):
            if r1 < 1e-6: M.face([pt(r0, a, k), pt(r0, a, k + 1), pt(0, b, 0)], [uv(r0, a, k), uv(r0, a, k + 1), uv(0, b, 0)], mat)
            elif r0 < 1e-6: M.face([pt(0, a, 0), pt(r1, b, k + 1), pt(r1, b, k)], [uv(0, a, 0), uv(r1, b, k + 1), uv(r1, b, k)], mat)
            else: M.face([pt(r0, a, k), pt(r0, a, k + 1), pt(r1, b, k + 1), pt(r1, b, k)], [uv(r0, a, k), uv(r0, a, k + 1), uv(r1, b, k + 1), uv(r1, b, k)], mat)
    if cap:
        cx, cy, cw, ch = M.sheet.r[cap]
        for (r, z, s) in ((prof[-1][0], prof[-1][1], 1), (prof[0][0], prof[0][1], -1)):
            ks = range(n) if s > 0 else range(n - 1, -1, -1); M.face([pt(r, z, k) for k in ks], [(cx + cw / 2 * (1 + .96 * math.sin(2 * math.pi * k / n)), cy + ch / 2 * (1 + .96 * math.cos(2 * math.pi * k / n))) for k in ks], mat)


def flame(G, c, r, h): lathe(G, c, [(r * .5, 0), (r, h * .28), (r * .62, h * .62), (0, h)], "flame" if "flame" in G.sheet.r else "t_flame", 6, mat=1, turn=CAM, squeeze=.98)


def boxx(M, c, size, turn, tile, top=None, z=0):
    sx, sy, sz = size; R = Matrix.Rotation(math.radians(turn), 3, "Z"); V = lambda x, y, zz: c + R @ Vector((x * sx / 2, y * sy / 2, zz * sz))
    for a, b in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))): M.quad([V(*a, 0), V(*b, 0), V(*b, 1), V(*a, 1)], tile)
    M.quad([V(-1, -1, 1), V(1, -1, 1), V(1, 1, 1), V(-1, 1, 1)], top or tile)


def tube(M, pts, rad, tile, n=5, closed=False):
    fr = []
    for i, p in enumerate(pts):
        a, b = pts[i - 1] if i or closed else p, pts[(i + 1) % len(pts)] if i < len(pts) - 1 or closed else p; t = (b - a).normalized(); u = t.cross(Vector((0, 0, 1))); u = u.normalized() if u.length > .1 else Vector((1, 0, 0)); fr.append((p, u, u.cross(t)))
    x, y, w, h = M.sheet.r[tile]                                               # light above, dark below (v points down)
    for i in range(len(pts) - (0 if closed else 1)):
        (p, u, v), (q, s, t) = fr[i], fr[(i + 1) % len(pts)]
        for k in range(n):
            a, b = 2 * math.pi * k / n, 2 * math.pi * (k + 1) / n; f = lambda c, d, e, g: c + rad * (d * math.cos(g) + e * math.sin(g)); yy = lambda g: y + h * (.5 - .4 * -math.sin(g)); z = (math.sin(a) + math.sin(b)) / 2; c = y + h * min(.92, max(.08, .5 - z * .46)); M.face([f(p, u, v, b), f(p, u, v, a), f(q, s, t, a), f(q, s, t, b)], [(x + w / 2, c)] * 4)


def fix_normals(o):
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free()


def empty(n, p, rz=0.0): o = bpy.data.objects.new(n, None); o.location = p; o.rotation_euler = (0, 0, math.radians(rz)); bpy.context.scene.collection.objects.link(o); return o


def collider(name, r0, r1, a0, a1, z, n=48):
    V, F = [], []; full = abs(a1 - a0) >= 359.9
    for i in range(n + 1): V += [P(r0, a0 + (a1 - a0) * i / n, 0), P(r1, a0 + (a1 - a0) * i / n, 0), P(r1, a0 + (a1 - a0) * i / n, z), P(r0, a0 + (a1 - a0) * i / n, z)]
    for i in range(n):
        for j in (1, 2, 3): F.append((i * 4 + j, i * 4 + 4 + j, i * 4 + 4 + (j + 1) % 4, i * 4 + (j + 1) % 4))
    if not full: F += [(0, 1, 2, 3), (n * 4 + 3, n * 4 + 2, n * 4 + 1, n * 4)]
    me = bpy.data.meshes.new(name); me.from_pydata(V, [], F); o = bpy.data.objects.new(name, me); o.hide_render = True; bpy.context.scene.collection.objects.link(o); return o


def export(root_name, f):
    root = empty(root_name, (0, 0, 0)); obs = [o for o in bpy.context.scene.collection.objects if o is not root]
    for o in obs: o.parent = root
    bpy.ops.object.select_all(action="SELECT"); bpy.ops.export_scene.gltf(filepath=OUT + f, export_format="GLB", use_selection=True, export_apply=False, export_animations=False, export_yup=True)
    print("BUILT", f, {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in obs if o.type == "MESH"}, "tris", sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in obs if o.type == "MESH" and "col" not in o.name))


def picture(f, az, el, size, z, res=(1500, 1000)):
    if not SHOT: return
    sc = bpy.context.scene
    if not sc.camera:
        c = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")); c.data.type = "ORTHO"; sc.collection.objects.link(c); sc.camera = c; sc.world = bpy.data.worlds.new("w"); sc.world.use_nodes = True; sc.world.node_tree.nodes["Background"].inputs[0].default_value = (.62, .62, .66, 1); sc.world.node_tree.nodes["Background"].inputs[1].default_value = .75
        l = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN")); l.data.energy = 2.2; l.data.angle = .2; l.rotation_euler = (math.radians(38), math.radians(12), math.radians(30)); sc.collection.objects.link(l); sc.render.engine = "BLENDER_EEVEE_NEXT"; sc.eevee.taa_render_samples = 16; sc.view_settings.view_transform = "Standard"
    c = sc.camera; a, e = math.radians(az), math.radians(el); c.data.ortho_scale = size; c.location = Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e))) * 20 + Vector((0, 0, z)); c.rotation_euler = (math.pi / 2 - e, 0, a); sc.render.resolution_x, sc.render.resolution_y = res; sc.render.filepath = SHOT + f; bpy.ops.render.render(write_still=True)


# ================================================================== the counter
def counter():
    sh = Sheet("bar_atlas", "emissive_bar_glow_mat"); B, G, F, K = Mesh("bar_ring", sh), Mesh("bar_runes", sh), Mesh("bar_flap", sh), Mesh("foot_rail", sh); E = 180 - FL
    signs = {-11: "dot", -9: "wave", -7: "bars", -5: "dia", -3: "ring", -1: "dot", 1: "wave", 3: "hour", 5: "ring", 7: "dia", 9: "bars", 11: "ring"}; used = {}
    for i in range(-11, 12):
        kind = signs.get(i, "cand"); n = used.get(kind, 0); used[kind] = n + 1
        for pre, r, out in (("o", S_OUT, 1), ("i", S_IN, -1)):
            c = sum(1 for q in sh.r if q.startswith("%s_%s_" % (pre, kind))); stone(B, G, "%s_%s_%d" % (pre, kind, n % c), kind, i * W, r, out, W, 0.0, .968, .016, .022, 64)
    straps = [s * e * W for e in (1.5, 5.5, 9.5) for s in (1, -1)]
    for j in range(-11, 11):                                                   # the joints, dark, a line of light in some
        a = (j + .5) * W
        for r, out in ((S_OUT - .05, 1), (S_IN + .05, -1)): wall_quad(B, r, a - .7, a + .7, 0, 1.0, "mortar", out)
        if min(abs(a - s) for s in straps) < 2 or j % 5 == 0: continue
        z0, z1 = [(.30, .93), (.52, .94), (.10, .50), (.14, .70), (.36, .80)][(j * 7 + 40) % 5]
        for r, out in ((S_OUT - .012, 1), (S_IN + .012, -1)): d = math.degrees(.0085 / r); wall_quad(G, r, a - d, a + d, z0, z1, "teal", out, mat=1)
    for k, (a, s) in enumerate(((-78, .10), (-50, .08), (-22.5, .11), (-19, .07), (7, .09), (20, .10), (36, .06), (65, .10), (80, .11), (101, .08), (120, .09), (-101, .09), (-137, .10), (150, .09), (-160, .10), (162, .10))): tuft(B, S_OUT + .015, a, 0, s)
    for a, s in ((-152, .10), (-133, .08), (-92, .07), (92, .09), (134, .08), (161, .10), (-120, .06), (-176 + 20, .07)): tuft(B, S_IN - .012, a, 0, s * .9)
    for s in (-1, 1):                                                          # the wall's two ends, at the way in
        q = [P(S_OUT, s * E, 0), P(S_IN, s * E, 0), P(S_IN, s * E, 1.0), P(S_OUT, s * E, 1.0)]; B.quad(q if s > 0 else [q[1], q[0], q[3], q[2]], "jamb")
    a0 = E - .35; cut = sorted(straps + [-a0, a0])
    for k, (x0, x1) in enumerate(zip(cut, cut[1:])):                           # one long board from strap to strap
        L = min(1, math.radians(x1 - x0) * 3.025 * 64 / 192); u = (0, L) if k % 2 else (1 - L, 1); board(B, R_IN + .012, R_OUT - .012, x0, x1, TOP, "oak_%d" % (k % 4), *u)
        rims(B, R_OUT, 1, x0, x1, 1.03, TOP, "edge", 5, "hi"); rims(B, R_IN, -1, x0, x1, 1.03, TOP, "edge", 5, "hi")
    lid(B, R_IN, R_OUT, -a0, a0, 1.03, "mortar", False)
    for s in (-1, 1): q = [P(R_OUT, s * a0, 1.03), P(R_IN, s * a0, 1.03), P(R_IN, s * a0, TOP), P(R_OUT, s * a0, TOP)]; B.quad(q if s > 0 else [q[1], q[0], q[3], q[2]], "edge")
    strip(B, S_OUT + .045, -E, E, .962, 1.032, "band", 8, 1, 96); strip(B, S_IN - .018, -E, E, .962, 1.032, "band", 8, -1, 96); lid(B, S_OUT - .03, S_OUT + .045, -E, E, .962, "mortar", False)
    for a in straps:                                                           # the iron straps: over the oak, down both walls
        lo, hi = R_IN - .003, R_OUT + .022; d = math.degrees(.074 / 3.4); e = math.degrees(.074 / 2.65); z = TOP + .010
        B.quad([P(hi, a - d, z), P(hi, a + d, z), P(lo, a + e, z), P(lo, a - e, z)], "strap_top")
        for s in (-1, 1): q = [P(hi, a + s * d, 1.0), P(lo, a + s * e, 1.02), P(lo, a + s * e, z), P(hi, a + s * d, z)]; B.flat(q if s > 0 else [q[1], q[0], q[3], q[2]], "mortar")
        wall_quad(B, hi, a - d, a + d, .985, z, "strap", 1, (0, 0, 1, 12 / 74)); wall_quad(B, lo, a - e, a + e, .985, z, "strap", -1, (0, 0, 1, 12 / 74)); B.flat([P(S_OUT, a - d, .985), P(S_OUT, a + d, .985), P(hi, a + d, .985), P(hi, a - d, .985)], "mortar")
        for r, out, q in ((S_OUT + .058, 1, d), (S_IN - .030, -1, e)):
            wall_quad(B, r, a - q, a + q, 0, .985, "strap", out, (0, 12 / 74, 1, 1))
            for s in (-1, 1): m = [P(r, a + s * q, 0), P(r - out * .07, a + s * q, 0), P(r - out * .07, a + s * q, .985), P(r, a + s * q, .985)]; B.flat(m if s * out > 0 else [m[1], m[0], m[3], m[2]], "mortar")
    # the rail for the guests' feet, its brackets between the stools
    tube(K, [P(3.48, -144 + 288 * i / 80, .225) for i in range(81)], .028, "rail", 6)   # it stops where the open doors fold back
    for i in range(-5, 6): block(K, S_OUT - .01, 3.47, i * 2 * W - .5, i * 2 * W + .5, .20, .24, "rail")
    # the flap: hinged on its -x end, away from the game's camera, so it never stands between the camera and whoever
    # comes through (Raphael, 2026-12-26; +x before); the hinges' long straps reach over the joint
    f0, f1 = E + .35, 360 - E - .35; H = 360 - E; ax = P(3.025, H, TOP); fz = 1.045
    board(F, R_IN + .012, R_OUT - .012, f0, f1, TOP, "flap"); rims(F, R_OUT, 1, f0, f1, fz, TOP, "edge", 5, "hi_flap"); rims(F, R_IN, -1, f0, f1, fz, TOP, "edge", 5, "hi_flap"); n = 11   # its underside shows when it stands up: planks and two crossbars, a tone under the top's
    for i in range(n): x0, x1 = f0 + (f1 - f0) * i / n, f0 + (f1 - f0) * (i + 1) / n; F.quad([P(R_IN, x0, fz), P(R_IN, x1, fz), P(R_OUT, x1, fz), P(R_OUT, x0, fz)], "flap", 0, (i / n, 0, (i + 1) / n, 1))
    for a in (f0 + 7, f1 - 7): block(F, R_IN + .06, R_OUT - .06, a - 1.5, a + 1.5, fz - .03, fz, "edge")
    for a, s in ((f0, -1), (f1, 1)): q = [P(R_OUT, a, fz), P(R_IN, a, fz), P(R_IN, a, TOP), P(R_OUT, a, TOP)]; F.quad(q if s > 0 else [q[1], q[0], q[3], q[2]], "edge")
    for r in (2.80, 3.18):                                                      # two long strap hinges
        for M, x0, x1 in ((B, H + .3, H + 4.6), (F, H - 7.5, H - .3)):
            z = TOP + .012; wd = .085; M.quad([P(r, x0, z), P(r + wd, x0, z), P(r + wd, x1, z), P(r, x1, z)], "strap_top", 0, (0, .34 if M is B else .5, 1, 0))
            for q in ([P(r + wd, x0, TOP), P(r + wd, x1, TOP), P(r + wd, x1, z), P(r + wd, x0, z)], [P(r, x1, TOP), P(r, x0, TOP), P(r, x0, z), P(r, x1, z)], [P(r, x0, TOP), P(r + wd, x0, TOP), P(r + wd, x0, z), P(r, x0, z)], [P(r + wd, x1, TOP), P(r, x1, TOP), P(r, x1, z), P(r + wd, x1, z)]): M.flat(q, "mortar")
        tube(B, [P(r - .015, H, TOP + .014), P(r + .10, H, TOP + .014)], .021, "rail", 6)
    hd = P(3.025, E + 3.4, TOP + .014); tube(F, [hd + Vector((.062 * math.cos(2 * math.pi * i / 12), .062 * math.sin(2 * math.pi * i / 12), 0)) for i in range(12)], .013, "rail", 5, True); q = P(2.965, E + 3.4, TOP); boxx(F, q, (.055, .05, .03), FL, "iron")
    doors = []
    for name, s in (("bar_door_a", -1), ("bar_door_b", 1)):                    # two swing doors, each turning at its jamb
        D = Mesh(name, sh); j, c = 180 + s * (FL - .5), 180 + s * .35; n = 7; zt = lambda a: .90 - .035 * (1 - ((a - 180) / FL) ** 2) + .035 * (abs(a - 180) < 1) * 0
        for i in range(n):
            a, b = j + (c - j) * i / n, j + (c - j) * (i + 1) / n; a, b = min(a, b), max(a, b); u = lambda q: .5 - (q - 180) / 31.6; x, y, w, h = sh.r["doors"]; U = lambda q, z: (x + min(.998, max(.002, u(q))) * w, y + (.90 - z) / .74 * h * .996 + .05)
            for r, out in ((3.283, 1), (3.233, -1)): q = [(a, .16), (b, .16), (b, zt(b)), (a, zt(a))]; q = q if out > 0 else [q[1], q[0], q[3], q[2]]; D.face([P(r, p, z) for p, z in q], [U(p, z) for p, z in q])
            D.flat([P(3.283, a, zt(a)), P(3.283, b, zt(b)), P(3.233, b, zt(b)), P(3.233, a, zt(a))], "hi_flap"); D.flat([P(3.233, a, .16), P(3.233, b, .16), P(3.283, b, .16), P(3.283, a, .16)], "cut")
        for a, m in ((min(j, c), -1), (max(j, c), 1)): q = [P(3.283, a, .16), P(3.233, a, .16), P(3.233, a, zt(a)), P(3.283, a, zt(a))]; D.flat(q if m > 0 else q[::-1], "cut")
        for z in (.30, .74): tube(B, [P(3.258, 180 + s * (FL - .25), z - .04), P(3.258, 180 + s * (FL - .25), z + .04)], .02, "rail", 6)
        doors.append((D, P(3.258, j, 0)))
    for o in (B.make(), K.make()): pass
    F.make(ax, math.radians(H + 90)); G.make(smooth=80)
    for D, at in doors: D.make(at)
    for i, a in enumerate((0, 60, 120, 240, 300)): empty("serve_point_%02d" % (i + 1), P(2.10, a, 0), a)
    empty("flap_point", P(3.0, 180, 0), 180); collider("bar_col-colonly", 2.655, 3.30, -E, E, 1.02)
    for n, az, el, s, z in (("counter_game.png", 45, 30, 7.6, .4), ("counter_back.png", 200, 36, 7.6, .4), ("counter_close.png", 45, 30, 3.0, .55)):
        if n == "counter_close.png" and SHOT: bpy.context.scene.camera.data.shift_y = -.62 * 1.0
        picture(n, az, el, s, z)
    for o in [o for o in bpy.context.scene.collection.objects if o.type in ("CAMERA", "LIGHT")]: bpy.data.objects.remove(o)
    export("b2_round_bar_v2", "b2_round_bar_v2.glb")


# ================================================================== the inner table
def table():
    sh = Sheet("table_atlas", "emissive_bar_glow_mat"); T, G = Mesh("back_shelf", sh), Mesh("shelf_glow", sh); g = 30
    strip(T, 1.55, -180, 180, 0, .12, "t_foot", 8, 1, 72)
    for i in range(45): a, b = i * 8, i * 8 + 8; k = i % 9 // 3; f = i % 3; T.quad([P(1.55, a, .12), P(1.55, b, .12), P(1.0, b, .12), P(1.0, a, .12)], "t_slab", 0, ((k + f / 3) / 3, 0, (k + (f + 1) / 3) / 3, 1))
    strip(T, 1.16, -180 + g, 180 - g, .12, .50, "t_dark", 2, 1, 40); lid(T, 1.10, 1.56, -180 + g, 180 - g, .50, "t_mortar", False, 30)
    for k in range(6): a, b = -150 + k * 50, -100 + k * 50; board(T, 1.10, 1.548, a, b, .56, "t_low_%d" % (k % 3)); rims(T, 1.56, 1, a, b, .50, .56, "t_edge", 4, "t_hi", 4); T.flat([P(1.549, b - .3, .562), P(1.549, b + .3, .562), P(1.10, b + .4, .562), P(1.10, b - .4, .562)], "t_mortar") if k < 5 else 0
    strip(T, 1.535, -180 + g, 180 - g, .448, .502, "t_band", 4, 1, 60)
    for i in range(11): a = min(max(-150 + i * 30, -148.1), 148.1); block(T, 1.14, 1.525, a - 1.9, a + 1.9, .12, .452, "t_post")
    for s in (-1, 1): q = [P(1.56, s * 150, .50), P(1.10, s * 150, .50), P(1.10, s * 150, .56), P(1.56, s * 150, .56)]; T.quad(q if s > 0 else [q[1], q[0], q[3], q[2]], "t_edge")
    w = 360 / 14; cyc = ["wave", "dia", "bars", "ring", "dot"]
    for i in range(-6, 8):
        a = i * w; kind = cyc[i % 5]; stone(T, G, "t_" + kind, kind, a, 1.12, 1, w, .56, .915, .012, .016, 66)
        if i % 3 != 1: d = math.degrees(.0075 / 1.1); wall_quad(G, 1.108, a + w / 2 - d, a + w / 2 + d, .60, .88, "t_teal", 1, mat=1)
    for i in range(4): stone(T, G, "t_back_%d" % (i % 2), None, 180 + (i - 1.5) * w, 1.12, 1, w, .12, .55, .012, .016, 66)
    strip(T, 1.066, -180, 180, .10, .95, "t_mortar", 1, 1, 42); strip(T, 1.14, -180, 180, .90, .965, "t_band", 4, 1, 48); lid(T, 1.10, 1.20, -180, 180, .96, "t_mortar", False, 30)
    for k in range(4): a = 45 + k * 90; board(T, .82, 1.188, a, a + 90, 1.02, "t_oak_%d" % (k % 2)); rims(T, 1.20, 1, a, a + 90, .96, 1.02, "t_edge", 4, "t_hi", 5)
    lid(T, .775, .835, -180, 180, 1.034, "t_ironf"); strip(T, .835, -180, 180, 1.0, 1.034, "t_ironh", 1, 1, 48); strip(T, .775, -180, 180, .94, 1.034, "t_band", 4, -1, 48)
    for a in (45, 135, 225, 315):
        n = 3.4; q = [P(1.212, a - n, 1.031), P(1.212, a + n, 1.031), P(.83, a + n * 1.46, 1.031), P(.83, a - n * 1.46, 1.031)]; T.quad(q, "t_strap"); wall_quad(T, 1.212, a - n, a + n, .945, 1.031, "t_iron")
        for s in (-1, 1): q = [P(1.212, a + s * n, .945), P(.83, a + s * n * 1.46, .945), P(.83, a + s * n * 1.46, 1.031), P(1.212, a + s * n, 1.031)]; T.flat(q if s > 0 else [q[1], q[0], q[3], q[2]], "t_mortar")
    BOT = [(.036, 0), (.041, .012), (.041, .165), (.017, .20), (.016, .265), (.019, .268), (.019, .282), (0, .282)]
    def bottle(r, a, z, green, t): lathe(T, P(r, a, z), BOT, "bottle_g" if green else "bottle_b", 8, turn=CAM)
    def jug(r, a, z, t):
        c = P(r, a, z); lathe(T, c, [(.050, 0), (.078, .045), (.076, .09), (.046, .145), (.044, .165), (.056, .192), (.038, .186), (.030, .12), (0, .12)][:6], "jug", 10, turn=CAM); T.flat([c + Vector((.040 * math.cos(q * math.pi / 5), .040 * math.sin(q * math.pi / 5), .176)) for q in range(10)], "t_dark")
        d = Vector((math.cos(t), math.sin(t), 0)); tube(T, [c + d * u + Vector((0, 0, v)) for u, v in ((.050, .180), (.088, .176), (.104, .135), (.094, .085), (.074, .070))], .010, "t_post", 5)
    def mug(r, a, z, t):
        c = P(r, a, z); lathe(T, c, [(.050, 0), (.050, .018), (.045, .03), (.045, .105), (.050, .125)], "mug", 8, turn=CAM); T.flat([c + Vector((.045 * math.cos(q * math.pi / 4), .045 * math.sin(q * math.pi / 4), .104)) for q in range(8)], "t_dark")
        d = Vector((math.cos(t), math.sin(t), 0)); tube(T, [c + d * u + Vector((0, 0, v)) for u, v in ((.044, .105), (.078, .100), (.084, .055), (.046, .035))], .009, "t_post", 5)
    for i, a in enumerate(range(-140, 141, 14)):                               # the lower step, as drawn
        q = i % 7
        if i == 7: c = P(1.38, a, .56); lathe(T, c, [(.066, 0), (.075, .018), (.030, .020), (.028, .022)], "t_iron", 8); lathe(T, c, [(.024, .02), (.024, .14), (0, .145)], "t_wax", 6); flame(G, c + Vector((0, 0, .143)), .022, .085)
        elif i == 13: c = P(1.38, a, .56); lathe(T, c, [(.050, 0), (.062, .03), (.058, .055), (.026, .07)], "t_brass", 8, turn=CAM); lathe(G, c, [(.020, .07), (.036, .105), (.018, .165), (.014, .20), (0, .20)], "t_flame", 7, mat=1, turn=CAM)
        elif q in (2, 5): mug(1.38, a, .56, i * 1.9)
        elif q != 6: bottle(1.38, a, .56, i % 3 != 0, i * .7)
    for i, a in enumerate(range(-170, 175, 20)):                               # the upper step
        if i % 6 == 3: jug(1.03, a, 1.02, i * 1.3)
        elif i % 6 != 5: bottle(1.04, a, 1.02, i % 2 == 0, i * .9)
    for i in range(10):                                                        # the open shelf: one kind of thing in each bay
        a = -150 + (i + .5) * 30; q = i % 5; c = P(1.36, a, .12)
        if q == 0: [mug(1.38, a + d, .12, d) for d in (-5.5, 0, 5.5)]; mug(1.37, a - 2.6, .247, 2)
        elif q == 1: boxx(T, c, (.28, .22, .12), a + 4, "cloth"); 
        elif q == 2: lathe(T, c, [(.09, 0), (.125, .03), (.115, .075), (.06, .105), (0, .11)], "bread", 9, turn=CAM)
        elif q == 3: boxx(T, c, (.26, .20, .16), a - 6, "box"); lathe(T, P(1.42, a + 8.5, .12), [(.036, 0), (.052, .03), (.050, .09), (.034, .115), (.04, .13), (0, .13)], "jar", 8, turn=CAM)
        else: lathe(T, c, [(.078, 0), (.098, .11), (.078, .23)], "keg", 10, cap="keg_end", turn=CAM)
    T.make(); G.make(smooth=80); ax = Matrix.Rotation(math.radians(-90), 3, "X")          # local up -> +Y (the back)
    for name, x in (("keg_beer", .21), ("keg_mead", -.21)):
        Kg = Mesh(name, sh); lathe(Kg, Vector((x, 1.25, .33)), [(.135, 0), (.162, .12), (.168, .245), (.162, .37), (.135, .49)], "keg", 14, axis=ax, cap="keg_end")
        tube(Kg, [Vector((x, 1.73, .30)), Vector((x, 1.805, .30)), Vector((x, 1.812, .265))], .016, "t_brass", 6); tube(Kg, [Vector((x - .034, 1.77, .335)), Vector((x + .034, 1.77, .335))], .009, "t_brass", 5); tube(Kg, [Vector((x, 1.77, .30)), Vector((x, 1.77, .335))], .008, "t_brass", 5); Kg.make()
    Q = Mesh("keg_rack", sh)
    for y in (1.34, 1.62): boxx(Q, Vector((0, y, .06)), (.86, .09, .12), 0, "t_wood")
    for x in (-.40, 0, .40): boxx(Q, Vector((x, 1.47, 0)), (.07, .44, .10), 0, "t_post")
    boxx(Q, Vector((0, 1.47, .055)), (.84, .44, .02), 0, "t_wood")
    for x in (-.405, -.012, .012, .405): boxx(Q, Vector((x, 1.34, .17)), (.03, .08, .08), 0, "t_post"); boxx(Q, Vector((x, 1.62, .17)), (.03, .08, .08), 0, "t_post")
    Q.make()
    empty("work_point", P(2.10, 180, 0)); empty("tap_beer", (.255, 1.718, .30)); empty("tap_mead", (-.255, 1.718, .30)); collider("island_col-colonly", .74, 1.53, 0, 360, 1.0)
    for n, az, el, s, z in (("table_game.png", 45, 30, 3.9, .45), ("table_back.png", 200, 36, 3.9, .45)): picture(n, az, el, s, z)
    for o in [o for o in bpy.context.scene.collection.objects if o.type in ("CAMERA", "LIGHT")]: bpy.data.objects.remove(o)
    export("b12_back_bar_v2", "b12_back_bar_v2.glb")


which = A[3] if len(A) > 3 else "both"
if which in ("both", "counter"): counter()
if which == "both":
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
if which in ("both", "table"): table()
