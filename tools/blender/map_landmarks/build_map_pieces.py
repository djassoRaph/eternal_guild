# build_map_pieces.py: the world map's mountains, woods and hills (the "painted" look, 2026-12-24, after the redraw
# K8 "Map 1"; Raphael: "Build look 3"). One glb, no textures; assets/shaders/map_piece.gdshader colours it.
#   blender -b --python tools/blender/map_landmarks/build_map_pieces.py -- assets/environment/custom/map_pieces/map_pieces.glb
# then import once (godot --headless --import). scripts/world/hex_look.gd swaps them in for KayKit's pieces by name:
#   peak_a..d               a mountain hex: a height field on a disc wider than the hex, so neighbours join into a range
#   wood_pine/oak_a..c      a hex of forest, inside the hex stretched along z (the map's rows stand 2.0 apart)
#   hill_pine/oak/bare      a hills hex; knoll_a..b a small mound; copse_pine/oak a few trees; tree_pine/oak one or two
# UV.x = what a face is ((kind + 0.5) / 4: 0 rock, 1 pine, 2 oak, 3 grassy slope). Vertex colour: r = shade (dark low and
# inside), g = a number per tree, b = height 0..1. Every shape comes from a fixed seed: the same file each run.
import bpy, bmesh, math, random, sys
from mathutils import Vector, noise
from mathutils.geometry import delaunay_2d_cdt
OUT = sys.argv[sys.argv.index("--") + 1]
ROCK, PINE, OAK, SLOPE = range(4)
STRETCH = 1.1547
bpy.ops.wm.read_factory_settings(use_empty=True)


class Piece:
    def __init__(self, name):
        self.name = name; self.v = []; self.f = []; self.c = []; self.kind = []; self.smooth = []

    def add(self, verts, cols, faces, kind, smooth):
        b = len(self.v)
        self.v += verts; self.c += cols
        for q in faces:
            self.f.append(tuple(b + i for i in q)); self.kind.append(kind); self.smooth.append(smooth)

    def build(self):
        me = bpy.data.meshes.new(self.name)
        me.from_pydata(self.v, [], self.f)
        col = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        uv = me.uv_layers.new(name="UVMap")
        for poly, kind, smooth in zip(me.polygons, self.kind, self.smooth):
            poly.use_smooth = smooth
            for li in poly.loop_indices:
                col.data[li].color = (*self.c[me.loops[li].vertex_index], 1.0)
                uv.data[li].uv = ((kind + 0.5) / 4.0, 0.5)
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        print("PIECE %-12s tris %4d  size %s" % (self.name, sum(len(p.vertices) - 2 for p in me.polygons), [round(d, 2) for d in ob.dimensions]))


def relief(rnd, tops, R):
    """The height at (x, y): peaks with ridges running down from each, 0 at the disc's rim."""
    spokes = [[rnd.uniform(0, math.tau) for _ in range(rnd.choice([4, 5]))] for _ in tops]

    def h(x, y):
        best = 0.0
        for (tx, ty, H, S), sp in zip(tops, spokes):
            a = math.atan2(y - ty, x - tx)
            near = min(abs((a - s + math.pi) % math.tau - math.pi) for s in sp)
            ridge = max(0.0, 1.0 - near / 0.62)                        # 1 on a ridge line, 0 in a gully
            best = max(best, H * max(0.0, 1.0 - math.hypot(x - tx, y - ty) / (S * (0.8 + 0.42 * ridge))) ** 1.18)
        return best * max(0.0, 1.0 - (math.hypot(x, y) / R) ** 5)
    return h, spokes


def ground(piece, seed, tops, R, n, gap, kind, rough):
    rnd = random.Random(seed)
    h, spokes = relief(rnd, tops, R)
    pts = [(t[0], t[1]) for t in tops]
    for (tx, ty, H, S), sp in zip(tops, spokes):                       # points along the ridges keep them sharp
        for s in sp:
            for k in (0.28, 0.55, 0.8):
                w = s + rnd.uniform(-0.16, 0.16)
                pts.append((tx + math.cos(w) * S * k, ty + math.sin(w) * S * k))
    for _ in range(4000):
        if len(pts) >= n: break
        r = R * math.sqrt(rnd.random()); a = rnd.uniform(0, math.tau)
        q = (r * math.cos(a), r * math.sin(a))
        if all(math.hypot(q[0] - p[0], q[1] - p[1]) > gap for p in pts): pts.append(q)
    pts = [p for p in pts if math.hypot(*p) < R * 0.97] + [(R * math.cos(i * math.tau / 14), R * math.sin(i * math.tau / 14)) for i in range(14)]
    v2, _, tri, *_ = delaunay_2d_cdt([Vector(p) for p in pts], [], [], 0, 0.001)
    top = max(t[2] for t in tops); V = []; C = []
    for v in v2:
        z = h(v.x, v.y)
        if 0.05 < z < top * 0.93: z *= 1.0 + rnd.uniform(-rough, rough)
        V.append((v.x, v.y, z - 0.06)); C.append((0.55 + 0.45 * min(1.0, z / top * 1.6), 0.5, z / top))
    F = [tuple(q) if (v2[q[1]] - v2[q[0]]).cross(v2[q[2]] - v2[q[0]]) > 0 else tuple(reversed(q)) for q in tri]
    piece.add(V, C, F, kind, False)
    return h


def pine(piece, rnd, x, y, z, H):
    r = H * rnd.uniform(0.27, 0.33); t = rnd.random(); a0 = rnd.uniform(0, 6); n = 7
    lx, ly = rnd.uniform(-.03, .03), rnd.uniform(-.03, .03)
    for z0, z1, k in ((0.03, 0.52, 1.0), (0.27, 0.78, 0.78), (0.53, 1.0, 0.54)):   # three skirts
        V = [(x + math.cos(a0 + i * math.tau / n) * r * k, y + math.sin(a0 + i * math.tau / n) * r * k, z + z0 * H) for i in range(n)]
        C = [(0.35 + 0.3 * z0, t, z0)] * n
        piece.add(V + [(x + lx, y + ly, z + z1 * H)], C + [(1.0, t, z1)], [(i, (i + 1) % n, n) for i in range(n)], PINE, False)


def ball(piece, rnd, x, y, z, r, kind, wobble, subdiv):
    t = rnd.random(); lift = r * (rnd.uniform(1.0, 1.25) if kind == OAK else 0.25); rot = rnd.uniform(0, 6)
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)
    V = []; C = []
    for v in bm.verts:
        c = v.co; k = 1.0 + noise.noise(c * 1.7 + Vector((x * 7, y * 7, t * 9))) * wobble
        px, py = c.x * math.cos(rot) - c.y * math.sin(rot), c.x * math.sin(rot) + c.y * math.cos(rot)
        V.append((x + px * r * k, y + py * r * k, z + max(0.0 if kind == OAK else -0.05, lift + c.z * r * k * 1.08)))
        C.append((0.38 + 0.31 * (c.z + 1.0), t, (c.z + 1.0) / 2))
    piece.add(V, C, [tuple(v.index for v in f.verts) for f in bm.faces], kind, kind == OAK)
    bm.free()


def in_hex(x, y, inset):
    y /= STRETCH
    return max(abs(x), abs(x * 0.5 + y * 0.8660254), abs(x * 0.5 - y * 0.8660254)) < 1.0 - inset


def scatter(rnd, gap, most, ok):
    pts = []
    for _ in range(6000):
        if len(pts) >= most: break
        q = (rnd.uniform(-1, 1), rnd.uniform(-1.34, 1.34))
        if ok(*q) and all(math.hypot(q[0] - p[0], q[1] - p[1]) > gap for p in pts): pts.append(q)
    return pts


def tree(piece, rnd, kind, x, y, z, size=1.0):
    if kind == PINE: pine(piece, rnd, x, y, z, rnd.uniform(0.62, 1.02) * size)
    else: ball(piece, rnd, x, y, z, rnd.uniform(0.2, 0.31) * size, OAK, 0.28, 2)


PEAKS = {"a": (3, [(0.05, 0.0, 2.7, 1.45), (-0.72, 0.42, 1.5, 0.95), (0.66, -0.62, 1.25, 0.85)]),
         "b": (11, [(-0.2, 0.1, 2.35, 1.4), (0.68, 0.3, 1.75, 1.0), (-0.35, -0.85, 1.05, 0.75)]),
         "c": (23, [(0.1, -0.12, 2.95, 1.35), (0.6, 0.72, 1.35, 0.9), (-0.82, -0.2, 1.3, 0.85)]),
         "d": (37, [(-0.42, -0.2, 2.1, 1.25), (0.5, 0.05, 2.2, 1.2), (0.0, 0.85, 1.2, 0.8)])}
for k, (seed, tops) in PEAKS.items():
    p = Piece("peak_" + k); ground(p, seed, tops, 1.62, 92, 0.2, ROCK, 0.11); p.build()

for i, seed in enumerate((5, 17, 29)):
    for kind, word, gap, inset, most, s in ((PINE, "pine", 0.36, 0.13, 20, 0), (OAK, "oak", 0.43, 0.15, 15, 100)):
        rnd = random.Random(seed + s); p = Piece("wood_%s_%s" % (word, "abc"[i]))
        for x, y in scatter(rnd, gap, most, lambda x, y: in_hex(x, y, inset)): tree(p, rnd, kind, x, y, 0.0)
        p.build()

HILLS = {"pine": (43, PINE, [(-0.3, 0.12, 0.72, 0.95), (0.42, -0.3, 0.5, 0.8)]), "oak": (47, OAK, [(0.25, 0.2, 0.62, 0.95), (-0.45, -0.25, 0.48, 0.75)]),
         "bare": (53, None, [(-0.1, -0.1, 0.82, 1.0), (0.5, 0.42, 0.5, 0.7), (-0.6, 0.35, 0.4, 0.65)])}
for word, (seed, kind, tops) in HILLS.items():
    p = Piece("hill_" + word); h = ground(p, seed, tops, 1.12, 50, 0.24, SLOPE, 0.1); rnd = random.Random(seed + 1)
    if kind is not None:
        for x, y in scatter(rnd, 0.42, 6, lambda x, y: math.hypot(x, y) < 0.88): tree(p, rnd, kind, x, y, h(x, y) - 0.08, 0.86)
    for x, y in scatter(rnd, 0.5, 2 if kind is not None else 4, lambda x, y: 0.45 < math.hypot(x, y) < 0.95):
        ball(p, rnd, x, y, h(x, y) - 0.05, rnd.uniform(0.1, 0.17), ROCK, 0.5, 1)
    p.build()
for k, seed, tops in (("a", 61, [(0.05, 0.0, 0.3, 0.72)]), ("b", 67, [(-0.15, 0.1, 0.26, 0.6), (0.3, -0.15, 0.2, 0.5)])):
    p = Piece("knoll_" + k); ground(p, seed, tops, 0.8, 26, 0.24, SLOPE, 0.08); p.build()
for word, kind, seed in (("pine", PINE, 71), ("oak", OAK, 73)):
    rnd = random.Random(seed); p = Piece("copse_" + word)
    for x, y in scatter(rnd, 0.4, 5, lambda x, y: math.hypot(x, y) < 0.62): tree(p, rnd, kind, x, y, 0.0)
    p.build()
    rnd = random.Random(seed + 9); p = Piece("tree_" + word)
    tree(p, rnd, kind, -0.08, 0.05, 0.0, 1.1); tree(p, rnd, kind, 0.3, -0.18, 0.0, 0.75); p.build()

bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=True, export_materials="NONE")
