# build_fountain.py - the town square's fountain (E21 v2, 2026-12-30): an ordinary village fountain, one iron pipe, two bars
# to rest a bucket on, a notch in the rim whose overflow fills a trough for the animals.
#   blender -b --factory-startup -P tools/blender/fountain/build_fountain.py -- <sheet folder> <out folder> [render folder]
# Metres, Z up, the pipe and the trough look at -Y (glTF +Z: lower left on the town's screen). It keeps the old fountain's
# place: everything stands inside 2.45 m of the middle, so nobody's walk moves.
import bpy, bmesh, json, math, os, sys
from mathutils import Matrix, Vector
A = sys.argv[sys.argv.index("--") + 1:]; SRC, OUT = A[0].rstrip("/") + "/", A[1].rstrip("/") + "/"; SHOT = A[2].rstrip("/") + "/" if len(A) > 2 else ""
bpy.ops.wm.read_factory_settings(use_empty=True); CAM = math.radians(45)
exec("def P(" + open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "round_bar", "build_bar.py"), encoding="utf-8").read().split("\ndef P(")[1].split("\n# =====")[0])      # the bar's mesh and sheet helpers
V = lambda *p: Vector(p); sh = Sheet("e21_fountain_atlas", "e21_glow"); sh.mats[0].name = "fountain_stone"
WATER = bpy.data.materials.new("fountain_water"); WATER.use_nodes = True; b_ = WATER.node_tree.nodes["Principled BSDF"]; b_.inputs["Base Color"].default_value = (.045, .115, .150, 1); b_.inputs["Roughness"].default_value = .3

RO, RI, N = 1.80, 1.44, 16                                                      # the basin outside and inside, its stones (it stands on the square's own paving)
Z0, ZB, ZC, TOP, WL = .08, .47, .50, .62, .47                                    # the square's paving, wall top (iron band above it), coping, rim, water
NOTCH, HALF = 14.0, 3.0                                                         # where the overflow is (degrees from the front) and half its width
ORDER = [0, 1, 3, 1, 3, 1, 0, 3, 1, 1, 0, 1, 2, 0, 2, 2]                          # which colour of stone stands where
SHADY = range(3, 10)                                                            # the mossy side, away from the sun


def basin(M):
    st = 360 / N; seg = 3; lathe(M, V(0, 0, -.10), [(RO - .03, 0), (RO - .03, Z0 + .10)], "dark", 48)
    for k in range(N):
        a0, c = NOTCH + k * st, ORDER[k]; q = lambda i: a0 + st * i / seg; pt = lambda i: (i / seg, 0, (i + 1) / seg, 1); d = ORDER[(k * 5 + 3) % N]
        for i in range(seg):
            wall_quad(M, RO - .03, q(i), q(i + 1), Z0, ZB, ("wallm_%d" if k in SHADY else "wall_%d") % c, 1, pt(i)); wall_quad(M, RI + .02, q(i), q(i + 1), Z0 + .10, ZC, "inner", -1, pt(i))
            b = (i / seg, 0, (i + 1) / seg, 1); wall_quad(M, RO - .012, q(i), q(i + 1), ZB - .045, ZB + .005, "band", 1, b); M.flat([P(RO - .012, q(i), ZB + .005), P(RO - .012, q(i + 1), ZB + .005), P(RO - .05, q(i + 1), ZB + .005), P(RO - .05, q(i), ZB + .005)], "iron_hi")
            M.flat([P(RO - .03, q(i + 1), ZB + .004), P(RO - .03, q(i), ZB + .004), P(RI + .02, q(i), ZB + .004), P(RI + .02, q(i + 1), ZB + .004)][::-1], "dark")
        b0, b1 = a0 + (HALF if k == 0 else .22), a0 + st - (HALF if k == N - 1 else .22); r = lambda i: b0 + (b1 - b0) * i / seg; ch = .028; dz = (.0, .006, -.004, .003)[(k * 7) % 4]; T = TOP + dz      # the coping stones, not quite level
        for i in range(seg):
            x0, x1 = r(i), r(i + 1); p = pt(i)
            M.quad([P(RO, x0, ZC - .02), P(RO, x1, ZC - .02), P(RO, x1, T - ch), P(RO, x0, T - ch)], "cop_%d" % d, 0, p); M.flat([P(RO, x0, T - ch), P(RO, x1, T - ch), P(RO - ch, x1, T), P(RO - ch, x0, T)], "hi")
            M.quad([P(RO - ch, x0, T), P(RO - ch, x1, T), P(RI + ch, x1, T), P(RI + ch, x0, T)], ("topm_%d" if k in SHADY and k % 3 else "top_%d") % d, 0, p); M.flat([P(RI + ch, x0, T), P(RI + ch, x1, T), P(RI, x1, T - ch), P(RI, x0, T - ch)], "hi_low")
            wall_quad(M, RI, x0, x1, ZC - .10, T - ch, "cop_%d" % d, -1, p); M.flat([P(RO, x0, ZC - .02), P(RI, x0, ZC - .02), P(RI, x1, ZC - .02), P(RO, x1, ZC - .02)], "dark")
        for a, s in ((b0, 1), (b1, -1)): f = [P(RI, a, ZC - .10), P(RO, a, ZC - .02), P(RO, a, T - ch), P(RO - ch, a, T), P(RI + ch, a, T), P(RI, a, T - ch)]; M.flat(f if s > 0 else f[::-1], "hi_low")
    a0, a1 = NOTCH - HALF - .3, NOTCH + HALF + .3; M.quad([P(RO + .02, a0, .475), P(RO + .02, a1, .475), P(RI, a1, .475), P(RI, a0, .475)], "inner"); M.flat([P(RO + .02, a0, .44), P(RO + .02, a1, .44), P(RO + .02, a1, .475), P(RO + .02, a0, .475)], "hi_low")


def frustum(M, w0, z0, w1, z1, tiles, plain=False):
    """four sides of a square pillar, w0 wide below and w1 above"""
    a, b = w0 / 2, w1 / 2; c0 = [V(-a, -a, z0), V(a, -a, z0), V(a, a, z0), V(-a, a, z0)]; c1 = [V(-b, -b, z1), V(b, -b, z1), V(b, b, z1), V(-b, b, z1)]
    for k in range(4):
        q = [c0[k], c0[(k + 1) % 4], c1[(k + 1) % 4], c1[k]]; t = tiles[k % len(tiles)]
        M.flat(q, t) if plain else M.quad(q, t)


def pillar(M):
    frustum(M, .80, .28, .80, .68, ["plinth", "shaft_m", "shaft_m", "plinth"]); frustum(M, .80, .68, .60, .76, ["slope", "slope_m"])
    frustum(M, .56, .76, .54, 2.08, ["shaft_0", "shaft_1"])
    for w0, z0, w1, z1, t, p in ((.54, 2.08, .65, 2.12, ["dark"], 1), (.65, 2.12, .65, 2.20, ["mould_low"], 0), (.65, 2.20, .76, 2.24, ["dark"], 1), (.76, 2.24, .76, 2.33, ["mould"], 0), (.76, 2.33, .53, 2.41, ["slope", "slope_m"], 0), (.53, 2.41, .53, 2.48, ["mould"], 0), (.53, 2.48, .24, 2.54, ["slope", "slope_m"], 0)): frustum(M, w0, z0, w1, z1, t, bool(p))
    r, zc = .195, 2.705; lathe(M, V(0, 0, zc - r), [(r * math.sin(math.pi * i / 8) if 0 < i < 8 else 0, r - r * math.cos(math.pi * i / 8)) for i in range(9)], "ball", 14, turn=CAM); lathe(M, V(0, 0, 2.51), [(.13, 0), (.10, .03), (.12, .06)], "mould", 10)


def beam(M, a, b, w, t):
    """a square iron bar from a to b"""
    d = (b - a).normalized(); x = d.cross(V(0, 0, 1)).normalized() * w / 2; u = x.cross(d).normalized() * t / 2
    if u.z < 0: u = -u
    M.flat([a - x + u, a + x + u, b + x + u, b - x + u], "iron_hi"); M.flat([a + x - u, b + x - u, b + x + u, a + x + u], "iron"); M.flat([b - x - u, a - x - u, a - x + u, b - x + u], "iron"); M.flat([b - x - u, b + x - u, a + x - u, a - x - u], "dark"); M.flat([b - x - u, b - x + u, b + x + u, b + x - u], "iron"); M.flat([a + x - u, a + x + u, a - x + u, a - x - u], "iron")


MOUTH = V(0, -.80, 1.27); DROP = V(0, -.93, WL); SPILL = P(RO + .235, NOTCH, .30)
def irons_(M):
    pts = [V(0, -.26, 1.45), V(0, -.40, 1.485), V(0, -.55, 1.485), V(0, -.685, 1.44), V(0, -.765, 1.37), V(0, -.80, 1.27)]; tube(M, pts, .050, "pipe", 8)
    n = 8; M.flat([MOUTH + V(.050 * math.cos(2 * math.pi * k / n), .050 * math.sin(2 * math.pi * k / n), 0) for k in range(n, 0, -1)], "dark")
    R = Matrix.Rotation(math.radians(90), 3, "X"); lathe(M, V(0, -.268, 1.45), [(.085, 0), (.085, .025), (.055, .045), (0, .045)], "iron", 10, axis=R)
    for x in (-.15, .15): beam(M, V(x, -.37, .60), V(x, -1.60, TOP + .022), .042, .042)


TX, TY, TL, TW, TH, TWALL, TWL = .06, -2.095, 1.52, .54, .41, .085, .335
def trough(M):
    x0, x1, y0, y1 = TX - TL / 2, TX + TL / 2, TY - TW / 2, TY + TW / 2; c = .025; z0, z1 = Z0, TH - c
    o = [V(x0, y0, 0), V(x1, y0, 0), V(x1, y1, 0), V(x0, y1, 0)]; t = [V(x0 + c, y0 + c, TH), V(x1 - c, y0 + c, TH), V(x1 - c, y1 - c, TH), V(x0 + c, y1 - c, TH)]
    w = TWALL; i_ = [V(x0 + w, y0 + w, TH), V(x1 - w, y0 + w, TH), V(x1 - w, y1 - w, TH), V(x0 + w, y1 - w, TH)]; dn = V(0, 0, .28)
    for k in range(4):
        m = (k + 1) % 4; tile = "trough_long" if k % 2 == 0 else "trough_m" if k == 1 else "trough_end"; M.quad([o[k] + V(0, 0, z0), o[m] + V(0, 0, z0), o[m] + V(0, 0, z1), o[k] + V(0, 0, z1)], tile); M.flat([o[k] + V(0, 0, z1), o[m] + V(0, 0, z1), t[m], t[k]], "hi")
        M.quad([t[k], t[m], i_[m], i_[k]], "top_%d" % (0 if k % 2 == 0 else 1), 0, (.12, .30, .88, .62)); M.quad([i_[m] - dn, i_[k] - dn, i_[k], i_[m]], "trough_in")
    M.quad([p - dn for p in i_], "trough_in")


def sheet_of_water(name, faces, uvs):
    me = bpy.data.meshes.new(name); vs = []; fs = []
    for f in faces: fs.append(tuple(range(len(vs), len(vs) + len(f)))); vs += f
    me.from_pydata(vs, [], fs); ul = me.uv_layers.new(name="UVMap"); k = 0
    for u in uvs:
        for q in u: ul.data[k].uv = (q[0], 1 - q[1]); k += 1                        # glTF turns v over again
    me.materials.append(WATER); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); return o


def stream(pts, w0, w1):
    """a falling stream: two crossed ribbons along pts; u across, v the metres fallen"""
    F, U = [], []; run = 0
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]; l = (b - a).length; wa, wb = (w0 + (w1 - w0) * k / (len(pts) - 1) for k in (i, i + 1))
        for d in (V(1, 1, 0).normalized(), V(1, -1, 0).normalized()): F.append([b - d * wb / 2, b + d * wb / 2, a + d * wa / 2, a - d * wa / 2]); U.append([(0, run + l), (1, run + l), (1, run), (0, run)])
        run += l
    return F, U


M = Mesh("Stone", sh); basin(M); pillar(M); irons_(M); trough(M); stone = M.make(smooth=30)
n = 48; sheet_of_water("WaterPool", [[P(RI + .03, 360 * k / n, WL) for k in range(n)]], [[(0, 0)] * n])
x0, x1, y0, y1 = TX - TL / 2 + TWALL, TX + TL / 2 - TWALL, TY - TW / 2 + TWALL, TY + TW / 2 - TWALL; sheet_of_water("WaterTrough", [[V(x0, y0, TWL), V(x1, y0, TWL), V(x1, y1, TWL), V(x0, y1, TWL)]], [[(0, 0)] * 4])
arc = [MOUTH + V(0, -.13 * (i / 7), -(MOUTH.z - WL) * (i / 7) ** 1.7) for i in range(8)]; F, U = stream(arc, .085, .070); sheet_of_water("FallPipe", F, U)
lip = P(RO + .025, NOTCH, .487); F, U = stream([lip + (V(SPILL.x, SPILL.y, TWL) - lip) * t + V(0, 0, .05 * math.sin(math.pi * t)) for t in (0, .2, .4, .6, .8, 1)], .12, .09)
F.append([P(RO + .03, NOTCH - HALF + .3, .487), P(RO + .03, NOTCH + HALF - .3, .487), P(RI, NOTCH + HALF - .3, .487), P(RI, NOTCH - HALF + .3, .487)]); U.append([(0, .36), (1, .36), (1, 0), (0, 0)]); sheet_of_water("FallNotch", F, U)
empty("DropPool", DROP); empty("DropTrough", (SPILL.x, SPILL.y, TWL)); empty("DropNotch", P(RI - .03, NOTCH, WL))
vs = [v.co for v in stone.data.vertices]; print("BUILT triangles", sum(len(p.vertices) - 2 for p in stone.data.polygons), "box", [(round(min(v[i] for v in vs), 3), round(max(v[i] for v in vs), 3)) for i in range(3)], "furthest", round(max(math.hypot(v.x, v.y) for v in vs), 3))
if SHOT: picture("f_game.png", 45, 30, 5.4, .95, (1400, 1300)); picture("f_front.png", 0, 12, 5.4, 1.1, (1400, 1000)); picture("f_back.png", 215, 32, 5.4, .95, (1400, 1300)); picture("f_top.png", 0, 89, 5.4, 0, (1300, 1300))
for o in [o for o in bpy.context.scene.collection.objects if o.type in ("CAMERA", "LIGHT")]: bpy.data.objects.remove(o)
bpy.ops.object.select_all(action="SELECT"); bpy.ops.export_scene.gltf(filepath=OUT + "S_fountain_v2.gltf", export_format="GLTF_SEPARATE", use_selection=True, export_apply=False, export_animations=False, export_yup=True); print("BUILT written")
