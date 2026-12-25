# build_dark_land.py: the Demon Lord's land on the world map (2026-12-24, Raphael: "build the 'evil' part of the land on an
# extra strech of land for the demon lord and his lair"), after his pick "Fortress 4" (n8n job D26_demon_fortress; a war
# fortress: no Prior pillar, hourglass or ruins in it, his word) and the dark corner of the redraw K8 "Map 1".
#   blender -b --python tools/blender/map_landmarks/build_dark_land.py -- assets/environment/custom/dark_land [preview.png]
# then import once (godot --headless --import). One glb each, placed by scripts/world/world_gen_v2.gd (_dark_land):
#   demon_fortress          stands over its hex and the six round it (about 7 m across, 5.7 m tall); its gate looks at Godot +Z
#   dark_crag_a..c          a hex of black slabs, all leaning one way
#   dead_wood_a..b          a hex of bare, burnt trees
# No textures: "dark" takes its colours from the vertices (each face a little its own, worn edges lighter, the forge's red
# baked on the stone near a glow), "glow" is emissive. Every shape comes from a fixed seed: the same files each run.
import bpy, bmesh, math, os, random, sys
from mathutils import Matrix, Vector
ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT = ARGS[0]
STONE, IRON, ROCK, CLOTH, SPIKE, BARK = (.215, .204, .222), (.31, .292, .318), (.175, .165, .182), (.5, .15, .11), (.385, .34, .355), (.235, .165, .135)
RED = Vector((.95, .09, .27))
bpy.ops.wm.read_factory_settings(use_empty=True)


def linear(c): return tuple(max(0.0, x) ** 2.2 for x in c)


def material(name, glow):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Roughness"].default_value = 0.85
    if glow:
        b.inputs["Base Color"].default_value = (.35, .01, .05, 1); b.inputs["Emission Color"].default_value = (1.0, .035, .16, 1)
        b.inputs["Emission Strength"].default_value = 2.2
    else:
        a = m.node_tree.nodes.new("ShaderNodeVertexColor"); a.layer_name = "Col"
        m.node_tree.links.new(a.outputs["Color"], b.inputs["Base Color"])
    return m


DARK, GLOW = material("dark", False), material("glow", True)


class Model:
    def __init__(self, name, seed):
        self.name, self.rnd, self.glows = name, random.Random(seed), []   # glows: (point, radius): red baked on the stone near
        self.v, self.f, self.c, self.m = [], [], [], []

    def put(self, bm, colour, bevel=0.0, place=None, glow=False):
        worn = set()
        if bevel:
            r = bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
            worn = {f for f in r["faces"] if len(f.verts) <= 4}
        if place is not None: bmesh.ops.transform(bm, matrix=place, verts=bm.verts)
        bm.normal_update()
        base = len(self.v); bm.verts.index_update()
        self.v += [tuple(v.co) for v in bm.verts]
        zs = [v.co.z for v in bm.verts]; lo, hi = min(zs), max(zs)
        for f in bm.faces:
            tone = self.rnd.uniform(.86, 1.12) * (1.45 if f in worn else 1.0); cs = []
            for v in f.verts:
                k = tone * (.72 + .28 * (v.co.z - lo) / max(hi - lo, .01)); col = Vector(colour) * k
                for p, r in self.glows:
                    d = Vector(p) - v.co
                    lit = max(0.0, 1.0 - d.length / r) * max(0.0, .25 + .75 * f.normal.dot(d.normalized()))
                    col = col.lerp(RED * .75, min(.85, lit * 1.3))
                cs.append((*linear(col), 1.0))
            self.f.append(tuple(base + v.index for v in f.verts)); self.c.append(cs); self.m.append(1 if glow else 0)
        bm.free()

    def frustum(self, colour, x, y, z0, z1, r0, r1, n, rot=0.0, bevel=0.0, jitter=0.0, tilt=None, glow=False):
        bm = bmesh.new(); bmesh.ops.create_cone(bm, cap_ends=True, segments=n, radius1=r0, radius2=max(r1, .002), depth=z1 - z0)
        for v in bm.verts:
            v.co += Vector((self.rnd.uniform(-1, 1), self.rnd.uniform(-1, 1), 0)) * jitter; v.co.z += (z1 - z0) / 2
        place = Matrix.Translation((x, y, z0)) @ (tilt or Matrix()) @ Matrix.Rotation(rot, 4, "Z")
        self.put(bm, colour, bevel, place, glow)

    def box(self, colour, at, size, rot=0.0, bevel=0.0, taper=1.0, tilt=0.0, glow=False):   # `at`: the middle of its foot
        bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
        for v in bm.verts:
            k = taper if v.co.z > 0 else 1.0
            v.co = Vector((v.co.x * size[0] * k, v.co.y * size[1] * k, (v.co.z + .5) * size[2]))
        self.put(bm, colour, bevel, Matrix.Translation(at) @ Matrix.Rotation(rot, 4, "Z") @ Matrix.Rotation(tilt, 4, "X"), glow)

    def tube(self, colour, pts, radii, n=6):   # a horn, a branch: rings along a line, closed at a point
        bm = bmesh.new(); rings = []; pts = [Vector(p) for p in pts]
        for i, (p, r) in enumerate(zip(pts, radii)):
            d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            a = d.orthogonal().normalized() if abs(d.z) < .95 else Vector((1, 0, 0)); b = d.cross(a).normalized(); a = b.cross(d)
            rings.append([bm.verts.new(p + (a * math.cos(k * math.tau / n) + b * math.sin(k * math.tau / n)) * r) for k in range(n)] if r > 0 else [bm.verts.new(p)])
        for q, w in zip(rings, rings[1:]):
            for k in range(n):
                j = (k + 1) % n
                bm.faces.new((q[k], q[j], w[0]) if len(w) == 1 else (q[k], q[j], w[j], w[k]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces); self.put(bm, colour)

    def horn(self, x, y, z, ang, size, curl=1.0, colour=SPIKE):   # out from the wall, then up and back in
        o = Vector((math.cos(ang), math.sin(ang), 0)); p = Vector((x, y, z)); up = Vector((0, 0, 1))
        self.tube(colour, [p - o * .02 * size, p + (o * .26 * curl + up * .2) * size, p + (o * .32 * curl + up * .55) * size, p + (o * .1 * curl + up) * size],
                  [.17 * size, .155 * size, .1 * size, 0])

    def spike(self, x, y, z, ang, lean, size, r=.09, n=5, colour=SPIKE):
        self.frustum(colour, x, y, z, z + size, r * size, 0, n, tilt=Matrix.Rotation(ang, 4, "Z") @ Matrix.Rotation(lean, 4, "Y"))

    def save(self, size):
        me = bpy.data.meshes.new(self.name); me.from_pydata([tuple(k * size for k in v) for v in self.v], [], self.f)
        col = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        me.materials.append(DARK)
        if any(self.m): me.materials.append(GLOW)
        for p, cs, m in zip(me.polygons, self.c, self.m):
            p.material_index = m
            for li, c in zip(p.loop_indices, cs): col.data[li].color = c
        ob = bpy.data.objects.new(self.name, me); bpy.context.scene.collection.objects.link(ob)
        bpy.ops.object.select_all(action="DESELECT"); ob.select_set(True)
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, self.name + ".glb"), export_format="GLB", export_yup=True, use_selection=True,
                                  export_vertex_color="ACTIVE", export_all_vertex_colors=True, export_texcoords=False)
        print("PIECE %-16s tris %5d  size %s" % (self.name, sum(len(p.vertices) - 2 for p in me.polygons), [round(d, 2) for d in ob.dimensions]))
        return ob


def polar(r, deg): return r * math.cos(math.radians(deg)), r * math.sin(math.radians(deg))


def dead_tree(m, x, y, z, H, colour=BARK):
    rnd = m.rnd; lean = Vector((rnd.uniform(-.16, .16), rnd.uniform(-.16, .16), 0)) * H
    p = [Vector((x, y, z - .03)), Vector((x, y, z + H * .3)) + lean * .8, Vector((x, y, z + H * .62)) + lean * .3, Vector((x, y, z + H)) + lean * 1.8]
    m.tube(colour, p, [.075 * H, .05 * H, .034 * H, 0], 5); a = rnd.uniform(0, 6)
    for k in range(4):
        a += math.tau / 4 + rnd.uniform(-.5, .5); t = .34 + k * .15; L = H * rnd.uniform(.3, .42) * (1.15 - t * .5)
        s = p[1].lerp(p[2], (t - .3) / .32) if t < .62 else p[2].lerp(p[3], (t - .62) / .38)
        o = Vector((math.cos(a), math.sin(a), 0)); e = s + o * L * .55 + Vector((0, 0, L * .28)); tip = e + o * L * .25 + Vector((0, 0, L * .62))
        m.tube(colour, [s, e, tip], [.034 * H, .022 * H, 0], 3)
        q = a + rnd.choice((-.9, .9)); m.tube(colour, [e, e + Vector((math.cos(q) * L * .42, math.sin(q) * L * .42, L * .16))], [.018 * H, 0], 3)


def fortress():
    m = Model("demon_fortress", 404); rnd = m.rnd; top, wall = .52, 1.62
    m.glows = [((0, -1.72, .72), .75), ((1.02, 1.06, 2.05), .6)] + [((*polar(1.2, a), .56), .5) for a in range(0, 360, 45)]
    # the crag it stands on: facets that run down like broken columns
    n = 30; bm = bmesh.new(); rings = []
    out = [rnd.uniform(0, .34) if i % 2 else 0.0 for i in range(n)]
    for r, z, k in ((2.12, -.06, 1.0), (2.0, .2, .85), (1.88, .42, .4), (1.8, top, .1)):
        rings.append([bm.verts.new((*polar(r + out[i] * k + rnd.uniform(-.03, .03), i * 360 / n), z + (rnd.uniform(-.06, .06) if .1 < z < .5 else 0))) for i in range(n)])
    for a, b in zip(rings, rings[1:]):
        for i in range(n): bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    bm.faces.new(rings[-1]); m.put(bm, ROCK)
    for i in range(26):
        a = rnd.uniform(-60, 240); x, y = polar(rnd.uniform(1.95, 2.3), a); s = rnd.uniform(.2, .52)
        m.frustum(ROCK, x, y, -.05, s, rnd.uniform(.12, .22), .05, 5, rnd.uniform(0, 6), jitter=.03, tilt=Matrix.Rotation(math.radians(a), 4, "Z") @ Matrix.Rotation(rnd.uniform(-.35, 0), 4, "Y"))
    # the yard, red with the forge's light
    m.frustum((.3, .09, .11), 0, 0, top - .02, top + .012, 1.55, 1.55, 24, glow=False)
    # the curtain wall and its battlements, open at the gate (-Y)
    seg = 24
    for i in range(seg):
        a = -90 + (i + .5) * 360 / seg
        if i in (0, seg - 1): continue
        L = 2 * wall * math.sin(math.pi / seg) + .03; x, y = polar(wall, a); r = math.radians(a + 90)
        m.box(STONE, (x, y, top - .04), (L, .17, .5), r, .014)
        for k in (-.27, .27): m.box(STONE, (x + math.cos(r) * L * k, y + math.sin(r) * L * k, top + .45), (L * .3, .18, .1), r, .01)
    for i, a in enumerate((-38, 16, 62, 118, 164, 218)):   # its towers, crowned with spikes
        x, y = polar(wall + .06, a); h = 1.34 + .1 * (i % 2)
        m.frustum(STONE, x, y, top - .4, h, .3, .2, 10, bevel=.012); m.frustum(STONE, x, y, h, h + .16, .235, .26, 10, bevel=.014)
        m.frustum((.12, .115, .125), x, y, h + .1, h + .165, .2, .2, 10)
        for k in range(8):
            q = k * math.tau / 8; m.spike(x + math.cos(q) * .225, y + math.sin(q) * .225, h + .13, q, .16, .3, .13)
            if k % 2: m.spike(x + math.cos(q) * .24, y + math.sin(q) * .24, h + .06, q, 1.45, .12, .2, 4)
    # the gatehouse: two horned towers, the arch, the portcullis, the glow behind it
    for s in (-1, 1):
        x, y = .36 * s, -1.7
        m.frustum(STONE, x, y, top - .45, 1.42, .23, .185, 8, .39, bevel=.012); m.frustum(IRON, x, y, 1.2, 1.27, .215, .215, 8, .39, bevel=.01)
        m.frustum(STONE, x, y, 1.42, 1.56, .22, .245, 8, .39, bevel=.014)
        for a in (20, 90, 160, 235, 305): m.horn(x + .19 * math.cos(math.radians(a)), y + .19 * math.sin(math.radians(a)), 1.52, math.radians(a), .34, .7)
        m.box(CLOTH, (x, y - .222, .82), (.13, .012, .36), 0, 0, 1.0)
    m.box(STONE, (0, -1.7, 1.08), (.5, .22, .2), 0, .014)
    for k in (-.16, 0, .16): m.box(STONE, (k, -1.7, 1.28), (.09, .23, .09), 0, .01)
    m.box((1, 1, 1), (0, -1.6, top), (.42, .02, .58), glow=True)
    for k in range(5): m.box((.1, .09, .1), (-.14 + k * .07, -1.74, .78), (.018, .018, .32))
    m.box((.1, .09, .1), (0, -1.74, .92), (.36, .016, .018))
    for k in range(8): m.box(STONE, (0, -1.86 - k * .1, -.05), (.44, .115, .56 - k * .066), 0, .006)
    for s in (-1, 1):
        for k in range(4): m.box(STONE, (.265 * s, -1.9 - k * .19, -.05), (.08, .2, .68 - k * .125), 0, .01)
        links = [(.31 * s, -1.9 - u * .74, 1.2 - u * .98 - math.sin(u * math.pi) * .16) for u in (k / 7 for k in range(8))]
        m.tube((.36, .34, .36), links, [.02] * 7 + [0], 4)   # a chain from the tower down to the stair's foot
    # the keep: tapered, its corners plated in iron, a crown of horns
    b, t, z0, z1 = .8, .6, top - .03, 2.72
    cuts = (z0, .78, 1.05, 1.62, 2.18, z1)   # its courses of stone: the forge's red stays on the lowest
    for i, (lo, hi) in enumerate(zip(cuts, cuts[1:])):
        w0, w1 = (b + (t - b) * (z - z0) / (z1 - z0) for z in (lo, hi)); m.box(STONE, (0, 0, lo), (w0 * 2, w0 * 2, hi - lo), 0, 0, w1 / w0)
        if i > 1: m.box((.17, .165, .18), (0, 0, lo - .01), (w0 * 2 + .012, w0 * 2 + .012, .02))
    for sx in (-1, 1):
        for sy in (-1, 1):
            for z, h, w, c in ((z0, .5, .36, IRON), (z0 + .5, .72, .29, IRON), (z0 + 1.22, .97, .2, STONE)):
                k = b + (t - b) * (z + h / 2 - z0) / (z1 - z0); m.box(c, (sx * k * .97, sy * k * .97, z), (w, w, h), 0, .016, .94)
    m.box(STONE, (0, 0, z1), (1.36, 1.36, .24), 0, .02, 1.05); m.box((.13, .125, .135), (0, 0, z1 + .22), (1.12, 1.12, .035))
    for s in (-1, 1):
        for k in (-.42, 0, .42):
            m.box(STONE, (k, s * .67, z1 + .2), (.2, .12, .16), 0, .012); m.box(STONE, (s * .67, k, z1 + .2), (.12, .2, .16), 0, .012)
        for k in (-.21, .21):
            m.horn(k, s * .7, z1 + .1, s * math.pi / 2, .66, .75); m.horn(s * .7, k, z1 + .1, 0 if s > 0 else math.pi, .66, .75)
        for q in (-1, 1):
            m.box(IRON, (s * .68, q * .68, z1 - .06), (.26, .26, .46), 0, .02); a = math.atan2(q, s)
            m.horn(s * .7, q * .7, z1 + .36, a, .92, .8)
    m.spike(0, 0, z1 + .2, 0, 0, 1.0, .11, 6); m.frustum(IRON, 0, 0, z1 + .2, z1 + .42, .2, .13, 6, bevel=.014)
    # windows, banners, the door to the yard
    for a in range(4):
        R = Matrix.Rotation(a * math.pi / 2, 4, "Z"); r = a * math.pi / 2
        for x, z, w, h, c, g in ((-.02, 1.92, .07, .34, (1, 1, 1), True), (-.36, 1.55, .15, .58, CLOTH, False), (.36, 1.7, .15, .58, CLOTH, False)):
            k = b + (t - b) * (z + h / 2 - z0) / (z1 - z0) + .03; p = R @ Vector((x, -k, z)); m.box(c, p, (w, .02, h), r, 0, 1.0, -.09, g)
        if a == 0: m.box((1, 1, 1), (0, -.8, top), (.26, .06, .42), glow=True, taper=.8)
    # the forge's chimney, behind
    m.frustum(ROCK, 1.02, 1.06, top - .3, .95, .34, .22, 6, .3, jitter=.03); m.box(STONE, (1.02, 1.06, .9), (.3, .3, .95), .3, .014, .8)
    m.box(STONE, (1.02, 1.06, 1.82), (.3, .3, .1), .3, .012); m.box((1, 1, 1), (1.02, 1.06, 1.91), (.18, .18, .03), .3, glow=True)
    # stakes in the crag, dead trees at its foot
    for a in (-128, -62, -25, 20, 200, 160):
        for k in range(7):
            x, y = polar(1.86 + .07 * (k % 2), a + (k - 3) * 2.6); m.spike(x, y, .36, math.radians(a), .7, .46, .1, 4)
    for a, H in ((-142, .85), (-48, .7), (8, .8), (96, .75), (172, .9)): dead_tree(m, *polar(2.5, a), 0, H)
    return m.save(1.38)


def crag(word, seed, big):
    m = Model("dark_crag_" + word, seed); rnd = m.rnd
    for i in range(big + 5):
        a = i * 2.4 + rnd.uniform(-.4, .4); r = 0.0 if i == 0 else rnd.uniform(.42, .88); H = (2.5 if i == 0 else rnd.uniform(1.3, 1.9)) if i < big else rnd.uniform(.45, .85)
        w = H * rnd.uniform(.2, .27) + .06; tilt = Matrix.Rotation(.5 + rnd.uniform(-.14, .14), 4, "Z") @ Matrix.Rotation(rnd.uniform(.32, .56), 4, "Y")
        x, y = r * math.cos(a), r * math.sin(a)
        bm = bmesh.new(); n = 5; rings = []   # a slab: thin across the lean, broken to a point
        for z, k in ((-.25, 1.0), (.42, .92), (.76, .6)):
            rings.append([bm.verts.new((math.cos(q * math.tau / n + .3) * w * k * .62 + rnd.uniform(-.05, .05) * H * .5, math.sin(q * math.tau / n + .3) * w * k * 1.25 + rnd.uniform(-.05, .05) * H * .5, z * H)) for q in range(n)])
        tip = bm.verts.new((rnd.uniform(-.04, .04) * H, rnd.uniform(-.22, .22) * w, H))
        for p, q in zip(rings, rings[1:]):
            for k in range(n): bm.faces.new((p[k], p[(k + 1) % n], q[(k + 1) % n], q[k]))
        for k in range(n): bm.faces.new((rings[-1][k], rings[-1][(k + 1) % n], tip))
        m.put(bm, ROCK, 0, Matrix.Translation((x * .9, y, 0)) @ tilt)
    return m.save(.8)


def dead_wood(word, seed):
    m = Model("dead_wood_" + word, seed); rnd = m.rnd; pts = []
    for _ in range(900):
        x, y = rnd.uniform(-.85, .85), rnd.uniform(-.95, .95)
        if len(pts) < 7 and math.hypot(x, y) < .95 and all(math.hypot(x - a, y - b) > .42 for a, b in pts): pts.append((x, y))
    for x, y in pts: dead_tree(m, x, y, 0, rnd.uniform(.62, 1.02))
    for _ in range(3):
        x, y = polar(rnd.uniform(.3, .85), rnd.uniform(0, 360)); m.frustum(ROCK, x, y, -.03, rnd.uniform(.08, .16), .1, .05, 5, jitter=.02)
    return m.save(1.0)


os.makedirs(OUT, exist_ok=True)
objs = [fortress()] + [crag(w, s, k) for w, s, k in (("a", 7, 4), ("b", 19, 3), ("c", 31, 5))] + [dead_wood(w, s) for w, s in (("a", 41), ("b", 43))]
if len(ARGS) > 1:   # a look at them, on a grey floor
    for ob, at in zip(objs[1:], ((-4.4, .6), (-4.2, -2.4), (4.3, 1.0), (4.2, -1.8), (2.2, -3.8))): ob.location = (*at, 0)
    s = bpy.context.scene; bpy.ops.mesh.primitive_plane_add(size=60); g = bpy.data.materials.new("floor"); g.use_nodes = True
    next(n for n in g.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (.075, .062, .058, 1); bpy.context.object.data.materials.append(g)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); cam.location = (6.2, -11.5, 9.2); cam.rotation_euler = (Vector((0, -.4, 1.1)) - cam.location).to_track_quat("-Z", "Y").to_euler(); cam.data.lens = 48
    s.collection.objects.link(cam); s.camera = cam; sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 4; sun.data.color = (1, .92, .78); sun.rotation_euler = (.75, 0, -.85); s.collection.objects.link(sun)
    s.world = bpy.data.worlds.new("w"); s.world.use_nodes = True; next(n for n in s.world.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (.5, .5, .55, 1)
    s.render.engine = "CYCLES"; s.cycles.samples = 24; s.cycles.use_denoising = False; s.render.resolution_x, s.render.resolution_y = 1400, 1000; s.view_settings.view_transform = "Standard"
    s.render.filepath = ARGS[1]; bpy.ops.render.render(write_still=True)
