# build_table.py - the hall's map table (B4 v2, 2026-12-30; its top 2026-12-31), Raphael's picks: four old stones, oak and iron like
# the quest desk (B4_quest_map_table), a dark walnut frame with a brass line, and in it a big inked parchment with a red wax
# seal for each open quest (B4_quest_map_top_parchment, "2": the little island with its hexagons and flags was "too detailed").
#   blender -b --factory-startup -P tools/blender/map_table/build_table.py -- <sheets folder> <out folder> [render folder]
# Metres, Z up, the front at -Y (glTF +Z). notice_01..notice_08 are the seals (notice_board.gd shows one an open contract).
# map_sheet (cloth, parchment, stones) is an object of its own: the World Map screen hides it and shows the real world there.
import bpy, bmesh, json, math, os, sys
from mathutils import Matrix, Vector
A = sys.argv[sys.argv.index("--") + 1:]; SRC, OUT = A[0].rstrip("/") + "/", A[1].rstrip("/") + "/"; SHOT = A[2].rstrip("/") + "/" if len(A) > 2 else ""
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
bpy.ops.wm.read_factory_settings(use_empty=True)
CAM = math.radians(45); GLOW = json.load(open(SRC + "map_glyphs.json"))
src = lambda *p: open(os.path.join(HERE, "..", *p), encoding="utf-8").read()
exec("def P(" + src("round_bar", "build_bar.py").split("\ndef P(")[1].split("\n# =====")[0])                 # the mesh, sheet and lathe helpers
V = lambda *p: Vector(p)
exec("def side(" + src("quest_desk", "build_desk.py").split("\ndef side(")[1].split("\ndef scroll(")[0])       # side, box, corner_stone
X, Y, H, RIM = 1.30, .85, .80, .845                                            # half width, half depth, the frame's foot, the rim's top
sh = Sheet("map_atlas", "map_glow"); M, G = Mesh("table", sh), Mesh("table_shine", sh)

# ------------------------------------------------------------------ the table: stones, oak walls, iron bands, a dark case behind
BELOW = H - .085; q = .32
for sx in (-1, 1):
    for sy in (-1, 1):
        x0, x1 = sorted((sx * X, sx * (X - q))); y0, y1 = sorted((sy * Y, sy * (Y - q))); f, b, l, r = "s_plain", "s_plain", "s_plain", "s_plain"
        if sx < 0 and sy < 0: f = "s_hour"
        if sx > 0 and sy < 0: f = r = "s_dot"
        if sx > 0 and sy > 0: r = "s_hour"
        corner_stone(M, G, (x0, x1, y0, y1, 0, BELOW), {"f": (f, False), "r": (r, False), "b": (b, True), "l": (l, True)})
ix, iy, d = X - q + .012, Y - q + .012, .055
def oak(k, a0, a1, at, n):
    """one side of the oak case: n pieces of planking (the drawn wall without the shield in its middle), two iron bands"""
    for i in range(n):
        u0, u1 = a0 + (a1 - a0) * i / n, a0 + (a1 - a0) * (i + 1) / n; part = (.005, .02, .335, .98) if i % 2 else (.665, .02, .995, .98)
        b = (u0, u1, at, at, .025, BELOW) if k in "fb" else (at, at, u0, u1, .025, BELOW); side(M, k, b, "wall", part)
    for z in (.106, .574):
        s = -1 if k in "fl" else 1; o = at + s * .016
        b = (a0, a1, min(at, o), max(at, o), z, z + .062) if k in "fb" else (min(at, o), max(at, o), a0, a1, z, z + .062)
        side(M, k, b, "hband", (0, 0, min(1, (a1 - a0) / 1.41 * .75), 1)); side(M, "t", b, "iron_hi")
oak("f", -ix, ix, -Y + d, 4); oak("b", -ix, ix, Y - d, 4); oak("r", -iy, iy, X - d, 2); oak("l", -iy, iy, -X + d, 2)

# ------------------------------------------------------------------ the frame: a dark band, four oak beams, iron corners
box(M, (-X + .03, X - .03, -Y + .03, Y - .03, BELOW, BELOW + .03), "mortar", t=None, u=("dark",))
z0, z1, bv, w = BELOW + .02, RIM, .012, .19; ox, oy = X + .05, Y + .05         # the beams' outer edge; each .19 wide
def beam(sy, ends, tile):
    """a beam along x at y = sy * oy, or along y at x = sy * ox: its drawing twice, the second time mirrored"""
    L, O = (ox, oy) if ends else (oy, ox); at = (lambda u, v, z: V(u, sy * v, z)) if ends else (lambda u, v, z: V(sy * v, u, z)); long = .555 if ends else .36
    def quad(o, v0, za, v1, zb, t, part=None):
        """from (v0, za) up to (v1, zb), seen from the side o"""
        for a, b in ((-L, 0), (0, L)):
            p = [at(a, v0, za), at(b, v0, za), at(b, v1, zb), at(a, v1, zb)]; turned = (p[1] - p[0]).cross(p[3] - p[0]).dot(at(0, o[0], o[1])) < 0
            if turned: p = [p[1], p[0], p[3], p[2]]
            if part: x0, x1 = part if (a < 0) != turned else part[::-1]; M.quad(p, t, 0, (x0, 0, x1, 1))
            else: M.flat(p, t)
    quad((0, 1), O - bv, z1, O - w, z1, tile, (.225, .225 + long)); quad((1, 1), O, z1 - bv, O - bv, z1, "rim_hi"); quad((0, 1), O - w + .030, z1 + .0012, O - w + .016, z1 + .0012, "line")
    quad((1, 0), O, z0, O, z1 - bv, "rim_edge", (.235, .235 + long * .95)); quad((-1, 0), O - w, H - .02, O - w, z1, "rim_edge", (.235, .235 + long * .95)); quad((0, -1), O, z0, O - w, z0, "dark")
for s in (-1, 1): beam(s, True, "rim_0" if s < 0 else "rim_3"); beam(s, False, "rim_2" if s > 0 else "rim_4")
c, e = .135, .014
for sx in (-1, 1):
    for sy in (-1, 1):                                                         # an iron shoe over each corner, a candle standing on it
        x, y = sx * (X - .045), sy * (Y - .045); lo, hi = z0 - .035, RIM + .022
        b = (x - c, x + c, y - c, y + c, lo, hi - e); box(M, b, "cap", t=None, u=("dark",), f=("cap", (0, 0, 1, .8)), r=("cap", (0, 0, 1, .8)), l=("cap", (0, 0, 1, .8)), b=("cap", (0, 0, 1, .8)))
        l4 = [V(b[0], b[2], b[5]), V(b[1], b[2], b[5]), V(b[1], b[3], b[5]), V(b[0], b[3], b[5])]; h4 = [V(p.x - math.copysign(e, p.x - x), p.y - math.copysign(e, p.y - y), hi) for p in l4]
        for k in range(4): M.flat([l4[k], l4[(k + 1) % 4], h4[(k + 1) % 4], h4[k]], "iron_hi")
        M.quad(h4, "cap"); hh = {(-1, 1): .150, (1, 1): .165, (-1, -1): .130, (1, -1): .105}[(sx, sy)]; f = V(x, y, hi)
        lathe(M, f, [(.052, 0), (.060, .012), (.052, .016), (0, .014)], "iron", 9); lathe(M, f + V(0, 0, .012), [(.040, 0), (.030, .012), (.0265, .022), (.0255, hh), (.018, hh + .005), (0, hh + .002)], "wax", 8, turn=CAM, squeeze=.6); flame(G, f + V(0, 0, hh + .012), .019, .070)
for k, (x, y, s) in enumerate(((-1.33, -.80, .05), (-1.05, -.875, .035), (1.05, -.88, .045), (1.33, -.60, .04), (1.335, .60, .05), (1.335, .82, .035))): lathe(M, V(x, y, 0), [(s, 0), (s * .8, s * .5), (0, s * .8)], "moss", 6)

# ------------------------------------------------------------------ the parchment: the approved drawing, laid on from the hall's camera
# The drawing (1536 wide) was made on this table seen by the hall's camera: `drawn` says where a point lies in it, `under` which
# point at a given height a spot of the drawing shows.
PPM = 1536 / 4.6; c45, c30 = math.cos(CAM), math.cos(math.radians(30)); FOOT = H - .012
drawn = lambda p: ((p.x + p.y) * c45 * PPM + 768, 512 - ((p.y - p.x) * c45 / 2 + (p.z - .42) * c30) * PPM)
def under(dx, dy, z): a, b = (dx - 768) / PPM / c45, ((512 - dy) / PPM - (z - .42) * c30) * 2 / c45; return V((a - b) / 2, (a + b) / 2, z)
J = json.load(open(SRC + "map_sheet.json")); K, (AX, AY) = J["k"], J["at"]; paint = Sheet("map_sheet", "map_sheet_glow")
uv = lambda p: ((drawn(p)[0] - AX) * K, (drawn(p)[1] - AY) * K)
I = Mesh("map_sheet", paint)
cloth = [V(-1.19, -.74, FOOT), V(1.19, -.74, FOOT), V(1.19, .74, FOOT), V(-1.19, .74, FOOT)]; I.face(cloth, [uv(p) for p in cloth])
from mathutils.geometry import delaunay_2d_cdt
LINE = [Vector(p) for p in J["outline"]]
def height(x, y):
    """thick old paper: it bellies a little off the cloth, and its right corner stands up"""
    curl = max(0.0, (x - 1085) * .75 - (y - 445) * .66); z = FOOT + .006 + .004 * (1 + math.sin(x * .021) * math.cos(y * .033)) + .0021 * curl
    p = under(x, y, z); k = c30 / c45                                            # higher up, the same spot of the drawing lies nearer: so an edge that would run into the frame leans on it
    if p.y > .704: z += (p.y - .704) / k
    if p.x < -1.154: z += (-1.154 - p.x) / k
    p = under(x, y, z); return z - max(0.0, p.x - 1.154) / k
def inside(x, y): n = len(LINE); return sum((LINE[k].y > y) != (LINE[k - 1].y > y) and x < (LINE[k - 1].x - LINE[k].x) * (y - LINE[k].y) / (LINE[k - 1].y - LINE[k].y) + LINE[k].x for k in range(n)) % 2 == 1
def clear(x, y): return min((Vector((x, y)) - p).length for p in LINE) > 14
grid = [Vector((x, y)) for x in range(370, 1190, 52) for y in range(190, 610, 34) if inside(x, y) and clear(x, y)] + [Vector((x, y)) for x in range(1096, 1160, 16) for y in range(384, 470, 16) if inside(x, y) and clear(x, y)]
pts, _, tris, *_ = delaunay_2d_cdt(LINE + grid, [], [list(range(len(LINE)))], 1, .01); P3 = [under(p.x, p.y, height(p.x, p.y)) for p in pts]
for t in tris: q = [P3[k] for k in t]; q = q if (q[1] - q[0]).cross(q[2] - q[0]).z > 0 else q[::-1]; I.face(q, [uv(p) for p in q])
assert max(abs(p.x) for p in P3) < 1.16 and max(abs(p.y) for p in P3) < .71 and min(p.z for p in P3) > FOOT, ("the paper runs into the frame", [(min(p[k] for p in P3), max(p[k] for p in P3)) for k in range(3)])
def turned(N, dx, dy, prof, n, pick, squash=(1, 1), wob=0.0, seed=0.0):
    """a stone or a seal: rings (radius, height) round a spot of the drawing, painted with the pick's own
    picture of it: pick = the middle, half width and half height of that picture"""
    f = under(dx, dy, height(dx, dy) - .003); u, v = V(c45, c45, 0), V(-c45, c45, 0)                                             # across the screen and away from it
    R = [[f + (u * math.cos(a) * squash[0] + v * math.sin(a) * squash[1]) * r * (1 + wob * math.sin(3 * a + seed) + wob * .7 * math.sin(5 * a + seed * 2)) + V(0, 0, z) for a in (2 * math.pi * k / n for k in range(n))] for r, z in prof]
    D = [drawn(p) for ring in R for p in ring]; lo, hi = [min(q[k] for q in D) for k in (0, 1)], [max(q[k] for q in D) for k in (0, 1)]                  # its outline on the screen goes onto the drawn one
    def w(p): a, b = [((drawn(p)[k] - lo[k]) / (hi[k] - lo[k]) * 2 - 1) * .93 * pick[2 + k] + pick[k] for k in (0, 1)]; return ((a - AX) * K, (b - AY) * K + J["size"] / 2)
    for A_, B_ in zip(R, R[1:]):
        for k in range(n): q = [A_[k], A_[(k + 1) % n], B_[(k + 1) % n], B_[k]]; N.face(q, [w(p) for p in q])
    N.face(R[-1], [w(p) for p in R[-1]]); return f
for k, (dx, dy, sx, sy, up, pick) in enumerate(((676, 223, .97, .62, .72, (676, 216.5, 38, 18)), (432, 343, .78, .95, .95, (432, 336, 30, 28)), (871, 556, 1.0, .66, .75, (871, 550, 39, 20)))):    # three river stones hold it down
    turned(I, dx, dy, [(.108, 0), (.118, .018 * up), (.106, .042 * up), (.072, .062 * up), (.030, .070 * up)], 11, pick, (sx, sy), .03, k * 1.7)
# the quest seals, in the order they go up: the drawing's three first, then five more, clear of the house, the peaks and the stones
SEALS = [(1023, 424), (516, 347), (705, 442), (730, 284), (924, 330), (595, 262), (945, 402), (742, 503)]
for n, (dx, dy) in enumerate(SEALS):
    N = Mesh("notice_%02d" % (n + 1), paint); f = turned(N, dx, dy, [(.080, 0), (.084, .012), (.076, .023), (.062, .024), (.056, .015), (.020, .014)], 14, (705, 441, 27.5, 21), wob=.022, seed=n * 1.3); N.make(loc=f)

M.make(); G.make(smooth=80); I.make(smooth=50)
empty("interact_point", (0, -Y - .9, 0)); empty("candle_point", (X - .045, -Y + .045, 1.12))
vs = [(x, y, z_) for x in (-X, X) for y in (-Y, Y) for z_ in (0, RIM)]; me = bpy.data.meshes.new("table_col-colonly"); me.from_pydata(vs, [], [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]); o = bpy.data.objects.new("table_col-colonly", me); o.hide_render = True; bpy.context.scene.collection.objects.link(o)
for f, az, el, s, zc in (("game.png", 45, 30, 4.4, .5), ("top.png", 0, 89.9, 3.2, .5), ("front.png", 0, 8, 3.2, .6), ("near.png", 45, 38, 2.0, .85)): picture(f, az, el, s, zc)
for o in [o for o in bpy.context.scene.collection.objects if o.type in ("CAMERA", "LIGHT")]: bpy.data.objects.remove(o)
print("triangles", {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.data.objects if o.type == "MESH"})
export("b4_map_table", "b4_map_table.glb")
