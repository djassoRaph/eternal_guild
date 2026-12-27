# build_seating.py - the tavern's round table, chair and bar stool (T1 v2, "like the counter", 2026-12-27): oak boards, iron
# hoops with rivets, a carved hourglass in the chair's back. One texture sheet for all three.
#   blender -b --factory-startup -P tools/blender/seating/build_seating.py -- <sheet folder> <out folder> [render folder]
# Metres, Z up, the sitter looks at -Y (glTF +Z). The sizes are the old seating's, so no seat, cup or elbow moves: table
# 1.10 across and .76 high, chair seat .45 and back .97, bar stool .72. The sitters' shins stand .45 m from the table's
# middle: its foot stays inside .38.
import bpy, bmesh, json, math, os, sys
from mathutils import Matrix, Vector
A = sys.argv[sys.argv.index("--") + 1:]; SRC, OUT = A[0].rstrip("/") + "/", A[1].rstrip("/") + "/"; SHOT = A[2].rstrip("/") + "/" if len(A) > 2 else ""
bpy.ops.wm.read_factory_settings(use_empty=True); CAM = math.radians(45)
# the mesh and sheet helpers are the round bar's
exec("def P(" + open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "round_bar", "build_bar.py"), encoding="utf-8").read().split("\ndef P(")[1].split("\n# =====")[0])
V = lambda *p: Vector(p); sh = Sheet("t1_seating_atlas", "t1_seating_glow"); sh.mats[0].name = "t1_seating"


def timber(M, a, b, w, t, tile, x=(1, 0, 0), top="end", foot=None, sides="frbl", other={}):
    """a squared piece from a up to b, w wide along x, t deep; its tile stands upright on each side"""
    a, b = V(*a), V(*b); d = (b - a).normalized(); x = V(*x); x = (x - d * x.dot(d)).normalized(); f = x.cross(d); X, F = x * w / 2, f * t / 2
    q = {"f": (F - X, F + X), "r": (X + F, X - F), "b": (X - F, -X - F), "l": (-X - F, -X + F)}
    for k in sides: l, r = q[k]; M.quad([a + l, a + r, b + r, b + l], other.get(k, tile))
    if top: M.quad([b - X + F, b + X + F, b + X - F, b - X - F], top)
    if foot: M.quad([a - X - F, a + X - F, a + X + F, a - X + F], foot)


def slab(M, x0, x1, y0, y1, z0, z1, tile, bev=.007):
    """a board lying flat, its grain front to back, with worn upper edges"""
    lo = [V(x0, y0, z1 - bev), V(x1, y0, z1 - bev), V(x1, y1, z1 - bev), V(x0, y1, z1 - bev)]; hi = [V(x0 + bev, y0 + bev, z1), V(x1 - bev, y0 + bev, z1), V(x1 - bev, y1 - bev, z1), V(x0 + bev, y1 - bev, z1)]
    M.quad([hi[1], hi[2], hi[3], hi[0]], tile); down = V(0, 0, z1 - bev - z0)
    for k in range(4): m = (k + 1) % 4; M.flat([lo[k], lo[m], hi[m], hi[k]], "hi" if k in (0, 1) else "hi_low"); M.quad([lo[k] - down, lo[m] - down, lo[m], lo[k]], "edge", 0, (0, 0, .33, 1) if k % 2 == 0 else (0, 0, 1, 1))


def hooped(M, r, rim, z0, z1, tile, hoop, per, n):
    """a round top of boards inside an iron hoop; z1 the wood, the hoop stands 2 mm proud"""
    p = lambda q, z, k: V(q * math.sin(2 * math.pi * k / n), -q * math.cos(2 * math.pi * k / n), z); x, y, w, h = sh.r[tile]
    M.face([p(r, z1, k) for k in range(n)], [(x + w / 2 + math.sin(2 * math.pi * k / n) * (w / 2 - .2), y + h / 2 + math.cos(2 * math.pi * k / n) * (h / 2 - .2)) for k in range(n)])
    for k in range(n):
        pa = (k % per / per, 0, (k % per + 1) / per, 1); M.quad([p(rim, z0, k), p(rim, z0, k + 1), p(rim, z1 - .003, k + 1), p(rim, z1 - .003, k)], hoop, 0, pa)
        M.flat([p(rim, z1 - .003, k), p(rim, z1 - .003, k + 1), p(r, z1 + .002, k + 1), p(r, z1 + .002, k)], "iron_hi")
    M.flat([p(rim, z0, k) for k in range(n, 0, -1)], "dark")


def table():
    M = Mesh("t1_round_table", sh); hooped(M, .53, .55, .69, .76, "table", "hoop", 8, 32)
    timber(M, (0, 0, .06), (0, 0, .69), .15, .15, "column", top=None)
    for z in (.135, .60): timber(M, (0, 0, z), (0, 0, z + .045), .178, .178, "band", top="iron_hi", foot="dark")
    for k in range(4):                                                        # two crossed beams, their ends cut on the slant
        R = Matrix.Rotation(math.radians(45 + 90 * k), 3, "Z"); q = lambda x, y, z: R @ V(x, y, z); w = .055; x0, x1, xt = .0, .38, .345; h = .10 if k % 2 else .098
        M.quad([q(x0, -w, h), q(xt, -w, h), q(xt, w, h), q(x0, w, h)], "beam"); M.quad([q(x0, -w, 0), q(x1, -w, 0), q(xt, -w, h), q(x0, -w, h)], "beam_side"); M.quad([q(x1, w, 0), q(x0, w, 0), q(x0, w, h), q(xt, w, h)], "beam_side"); M.quad([q(x1, -w, 0), q(x1, w, 0), q(xt, w, h), q(xt, -w, h)], "end")
    return M


def chair():
    M = Mesh("t1_chair", sh); lean = lambda z: .195 + max(0, z - .42) * .10          # the back leans a little
    for s, i in ((-1, 0), (1, 1)):
        X = s * .19; timber(M, (X, -.185, 0), (X, -.185, .41), .054, .054, "leg_%d" % i, top=None)
        timber(M, (X, .195, 0), (X, .195, .43), .054, .054, "leg_%d" % (1 - i), top=None); timber(M, (X, .194, .41), (X, lean(.955), .955), .054, .054, "back_%d" % i, top=None)
        c = lean(.955); timber(M, (X, c - .001, .950), (X, c, .970), .0585, .0585, "iron", top="iron_hi", foot="dark")              # the iron cap
        timber(M, (X, 0.005, .165), (X, 0.005, .205), .330, .030, "rung", x=(0, 1, 0), top="hi_low", sides="fb")
    timber(M, (0, -.185, .235), (0, -.185, .275), .33, .030, "rung", top="hi_low", sides="fb")
    for i in range(3): x = (i - 1) * .147; slab(M, x - .0715, x + .0715, -.22, .166, .41, .452, "seat_%d" % i)
    M.flat([V(-.215, .166, .411), V(.215, .166, .411), V(.215, -.218, .411), V(-.215, -.218, .411)], "dark")
    for z, h, tile in ((.80, .125, "rail_top"), (.585, .068, "rail_low")): timber(M, (0, lean(z) - .004, z), (0, lean(z + h) - .004, z + h), .33, .034, tile, top="hi", foot="dark", sides="fb")
    for x in (-.115, .115): timber(M, (x, lean(.65), .65), (x, lean(.80), .80), .034, .020, "spindle", top=None)
    zc, y = .726, lambda z: lean(z) - .002; o = [(.050, .072), (.050, .052), (.013, 0), (.050, -.052), (.050, -.072)]; t = .012              # the hourglass
    for (xa, za), (xb, zb) in zip(o, o[1:]):
        f = lambda x, z, s: V(x, y(zc + z) + s * t, zc + z); gx, gy, gw, gh = sh.r["glass"]; g = lambda x, z: (gx + gw * (.5 + x / .1 * .98), gy + gh * (.5 - z / .144 * .98))
        M.face([f(-xb, zb, -1), f(xb, zb, -1), f(xa, za, -1), f(-xa, za, -1)], [g(-xb, zb), g(xb, zb), g(xa, za), g(-xa, za)]); M.face([f(xb, zb, 1), f(-xb, zb, 1), f(-xa, za, 1), f(xa, za, 1)], [g(-xb, zb), g(xb, zb), g(xa, za), g(-xa, za)])
        M.flat([f(xb, zb, -1), f(xb, zb, 1), f(xa, za, 1), f(xa, za, -1)], "glass_side"); M.flat([f(-xb, zb, 1), f(-xb, zb, -1), f(-xa, za, -1), f(-xa, za, 1)], "glass_side")
    return M


def stool():
    M = Mesh("t1_bar_stool", sh); hooped(M, .18, .192, .67, .72, "stool", "hoop_s", 4, 20)
    for k in range(4): a = math.radians(45 + 90 * k); u = V(math.cos(a), math.sin(a), 0); timber(M, u * .225, u * .135 + V(0, 0, .67), .046, .046, "leg_%d" % (k % 3), x=(-u.y, u.x, 0), top=None)
    n = 16; p = lambda q, z, k: V(q * math.sin(2 * math.pi * k / n), -q * math.cos(2 * math.pi * k / n), z)
    for k in range(n):
        pa = (k % 4 / 4, 0, (k % 4 + 1) / 4, 1); M.quad([p(.200, .215, k), p(.200, .215, k + 1), p(.200, .245, k + 1), p(.200, .245, k)], "ring", 0, pa); M.quad([p(.180, .215, k + 1), p(.180, .215, k), p(.180, .245, k), p(.180, .245, k + 1)], "ring", 0, pa)
        M.flat([p(.200, .245, k), p(.200, .245, k + 1), p(.180, .245, k + 1), p(.180, .245, k)], "iron_hi")
    return M


made = {f.__name__: f().make() for f in (table, chair, stool)}
if SHOT:
    for (n, o), p in zip(list(made.items()) + [("chair2", made["chair"].copy())], ((-1.18, 0, 12), (-.12, -.05, 32), (1.46, -.02, 8), (.72, -.05, 205))):
        if o.name not in bpy.context.scene.collection.objects: bpy.context.scene.collection.objects.link(o)
        o.location = (p[0], p[1], 0); o.rotation_euler = (0, 0, math.radians(p[2]))
    picture("set.png", 0, 33, 3.85, .36, (2752, 1536)); picture("game.png", 45, 30, 3.85, .36, (1500, 850))
    for o in [o for o in bpy.context.scene.collection.objects if o.type in ("CAMERA", "LIGHT") or o.name.endswith(".001")]: bpy.data.objects.remove(o)
for o in made.values():
    o.location = (0, 0, 0); o.rotation_euler = (0, 0, 0); bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.update()
    bpy.ops.export_scene.gltf(filepath=OUT + o.name + "_v2.gltf", export_format="GLTF_SEPARATE", use_selection=True, export_apply=False, export_animations=False, export_yup=True)
    vs = [v.co for v in o.data.vertices]; print("BUILT", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons), "triangles, materials", len(o.data.materials), "box", [(round(min(v[i] for v in vs), 3), round(max(v[i] for v in vs), 3)) for i in range(3)])
