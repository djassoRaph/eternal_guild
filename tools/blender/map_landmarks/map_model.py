# map_model.py: what the world map's vertex-coloured models are made with (split out of build_strange_places.py on 2026-12-30, when
# build_history_marks.py needed it too): colours, materials, and Model, which gathers parts, bakes the shade in their corners and
# writes one gltf. The folder to write to is the script's first argument after "--".
import bpy, bmesh, math, os, random, sys
from mathutils import Matrix, Vector, noise
ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT, ONLY = ARGS[0], (ARGS[2] if len(ARGS) > 2 else "")
bpy.ops.wm.read_factory_settings(use_empty=True)
WOOD, WOOD_D, DEAD = (.43, .29, .2), (.31, .21, .16), (.62, .56, .5)
CAP, CAP_IN, CAP_D, LICHEN, GILL, STEM, CRACK = (.8, .41, .25), (.88, .5, .32), (.62, .28, .18), (.78, .72, .6), (.36, .3, .29), (.9, .86, .78), (.3, .25, .23)
SALT, SALT_D, SLATE, SOIL, BLEACHED = (.92, .89, .9), (.82, .77, .83), (.27, .28, .34), (.36, .31, .3), (.86, .82, .8)
VIOLET, VIOLET_L, VIOLET_D, STAIN = (.47, .26, .8), (.72, .53, .96), (.32, .15, .62), (.6, .4, .68)
STONE, STONE_D, MOSS, LEAF, TEAL, TEAL_L, TEAL_D = (.76, .69, .57), (.55, .49, .42), (.45, .52, .2), (.33, .47, .19), (.16, .5, .54), (.62, .88, .88), (.08, .34, .42)


def linear(c): return tuple(max(0.0, x) ** 2.2 for x in c)
def polar(r, deg, z=0.0): return Vector((r * math.cos(math.radians(deg)), r * math.sin(math.radians(deg)), z))
def mix(a, b, t): return tuple(x + (y - x) * t for x, y in zip(a, b))
def soft(v, lo, hi): t = min(1.0, max(0.0, (v - lo) / (hi - lo))); return t * t * (3 - 2 * t)


def material(name):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Roughness"].default_value = {"stone": .88, "water": .3, "rune": .6}[name]
    if name == "rune":
        b.inputs["Base Color"].default_value = (.02, .3, .27, 1); b.inputs["Emission Color"].default_value = (.05, .75, .6, 1); b.inputs["Emission Strength"].default_value = 2.0
    else:
        a = m.node_tree.nodes.new("ShaderNodeVertexColor"); a.layer_name = "Col"; m.node_tree.links.new(a.outputs["Color"], b.inputs["Base Color"])
    return m


MATS = [material(n) for n in ("stone", "water", "rune")]


def frame(p, axis, roll=0.0):   # a matrix with its +Z along `axis`, at p
    return Matrix.Translation(p) @ Vector(axis).to_track_quat("Z", "Y").to_matrix().to_4x4() @ Matrix.Rotation(roll, 4, "Z")


class Model:
    def __init__(self, name, seed, ground=True):   # ground: it stands on a hex (nothing below it, the ground's shade); False: it hangs in the air
        self.name, self.rnd, self.ground = name, random.Random(seed), ground; self.v, self.f, self.c, self.m = [], [], [], []

    # `paint(point, normal)` may give a corner of a face its own colour, so moss and lichen fade in; `fade`: how much darker the foot of a part is than its top
    def put(self, bm, colour, bevel=0.0, place=None, mat=0, paint=None, fade=.2, vary=.09, edge=1.13):   # edge: how much lighter the worn edges are
        worn = set()
        if bevel:
            r = bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
            worn = {f for f in r["faces"] if len(f.verts) <= 4}
        if place is not None: bmesh.ops.transform(bm, matrix=place, verts=bm.verts)
        bm.normal_update(); base = len(self.v); bm.verts.index_update(); self.v += [(v.co.x, v.co.y, max(v.co.z, -.04) if self.ground else v.co.z) for v in bm.verts]
        zs = [v.co.z for v in bm.verts]; lo, hi = min(zs), max(zs)
        for f in bm.faces:
            tone = self.rnd.uniform(1 - vary, 1 + vary) * (edge if f in worn else 1.0)
            self.c.append([(*linear(tuple(min(1.0, x * tone * (1 - fade + fade * (v.co.z - lo) / max(hi - lo, .01))) for x in ((paint(v.co, f.normal) if paint else None) or colour))), 1.0) for v in f.verts])
            self.f.append(tuple(base + v.index for v in f.verts)); self.m.append(mat)
        bm.free()

    def loft(self, colour, rings, cap0=True, cap1=True, **kw):   # rings of points joined one to the next; one point closes it
        bm = bmesh.new(); vs = [[bm.verts.new(p) for p in r] for r in rings]; n = max(len(r) for r in rings)
        for a, b in zip(vs, vs[1:]):
            for i in range(n if n > 2 else 1):   # two points a ring: an open ribbon
                j = (i + 1) % n
                if len(a) == 1: bm.faces.new((a[0], b[j], b[i]))
                elif len(b) == 1: bm.faces.new((a[i], a[j], b[0]))
                else: bm.faces.new((a[i], a[j], b[j], b[i]))
        if cap0 and len(vs[0]) > 2: bm.faces.new(vs[0][::-1])
        if cap1 and len(vs[-1]) > 2: bm.faces.new(vs[-1])
        if cap0 or cap1: bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        self.put(bm, colour, **kw)

    def box(self, colour, at, size, rot=0.0, bevel=0.0, taper=1.0, place=None, **kw):   # `at`: the middle of its foot
        bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
        for v in bm.verts:
            k = taper if v.co.z > 0 else 1.0; v.co = Vector((v.co.x * size[0] * k, v.co.y * size[1] * k, (v.co.z + .5) * size[2]))
        self.put(bm, colour, bevel, place if place is not None else Matrix.Translation(at) @ Matrix.Rotation(rot, 4, "Z"), **kw)

    def beam(self, colour, a, b, w, d=None, **kw):   # a squared timber from a to b
        a, b = Vector(a), Vector(b); self.box(colour, None, (w, d or w, (b - a).length), place=frame(a, b - a), **kw)

    def tube(self, colour, pts, radii, n=6, **kw):   # a branch, a pole: rings along a line; radius 0 closes it to a point
        pts = [Vector(p) for p in pts]; rings = []
        for i, (p, r) in enumerate(zip(pts, radii)):
            d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized(); a = (Vector((1, 0, 0)) if abs(d.x) < .8 else Vector((0, 1, 0))).cross(d).normalized(); b = d.cross(a)
            rings.append([p + (a * math.cos(k * math.tau / n) + b * math.sin(k * math.tau / n)) * r for k in range(n)] if r > 0 else [p])
        self.loft(colour, rings, **kw)

    def rock(self, colour, at, size, points=12, bevel=0.0, rot=0.0, place=None, flat=.3, **kw):   # a chiselled boulder round `at`
        bm = bmesh.new()
        for i in range(points):   # points spread evenly over a ball, each pushed a little
            z = 1 - 2 * (i + .5) / points; t = i * 2.39996 + self.rnd.uniform(-.35, .35); r = math.sqrt(1 - z * z); k = self.rnd.uniform(.86, 1.08)
            bm.verts.new((r * math.cos(t) * size[0] * k, r * math.sin(t) * size[1] * k, z * size[2] * k))
        h = bmesh.ops.convex_hull(bm, input=bm.verts); bmesh.ops.delete(bm, geom=[g for g in h["geom_interior"] if isinstance(g, bmesh.types.BMVert)], context="VERTS")
        bmesh.ops.dissolve_limit(bm, angle_limit=flat, verts=bm.verts, edges=bm.edges)
        self.put(bm, colour, bevel, place if place is not None else Matrix.Translation(at) @ Matrix.Rotation(rot, 4, "Z"), **kw)

    def blob(self, r, n, wob, seed, z=0.0, sx=1.0, sy=1.0, at=(0, 0)):   # a wavy closed line, for shores and patches
        return [Vector((at[0] + math.cos(a) * r * sx * k, at[1] + math.sin(a) * r * sy * k, z)) for a in (i * math.tau / n for i in range(n))
                for k in (1 + wob * noise.noise(Vector((math.cos(a) * 1.6 + seed, math.sin(a) * 1.6, seed * .7))) * 2,)]

    def pool(self, colours, rings, z, **kw):   # water: flat rings, each its own colour from the shore to the middle
        for (a, b), c in zip(zip(rings, rings[1:] + [[sum(rings[-1], Vector()) / len(rings[-1])]]), colours):
            self.loft(c, [[Vector((p.x, p.y, z)) for p in a], [Vector((p.x, p.y, z)) for p in b]], False, False, mat=1, fade=0, vary=.025, **kw)

    def ladder(self, a, b, w, side, rungs):
        a, b, s = Vector(a), Vector(b), Vector(side).normalized() * w / 2
        for k in (-1, 1): self.beam(WOOD_D, a + s * k, b + s * k, .022)
        for i in range(rungs): p = a.lerp(b, (i + .7) / rungs); self.beam(WOOD, p - s * 1.15, p + s * 1.15, .016)

    def stump(self, x, y, r, h, colour=DEAD):
        n = 7; k = [self.rnd.uniform(.85, 1.3) for _ in range(n)]
        self.loft(colour, [[Vector((x, y, 0)) + polar(r * a * (k[i] if a > 1 else 1), i * 360 / n, z + (self.rnd.uniform(0, h * .35) if z == h else 0)) for i in range(n)] for a, z in ((1.6, -.02), (1.05, h * .3), (.9, h))],
                  paint=lambda c, nn: (.76, .68, .56) if nn.z > .75 and c.z > h * .8 else None)

    def sled(self, x, y, rot, load):
        M = Matrix.Translation((x, y, 0)) @ Matrix.Rotation(rot, 4, "Z")
        for s in (-.085, .085):
            self.tube(WOOD_D, [M @ Vector(p) for p in ((.19, s, .025), (-.17, s, .025), (-.22, s, .05), (-.215, s, .085))], [.016] * 4, 4)
        for i in range(4): self.box(WOOD, None, (.07, .23, .018), place=M @ Matrix.Translation((-.13 + i * .09, 0, .045)))
        load(M @ Matrix.Translation((0, 0, .063)))

    def save(self):
        me = bpy.data.meshes.new(self.name); me.from_pydata(self.v, [], self.f)
        for m in MATS: me.materials.append(m)
        col = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER"); shade = me.color_attributes.new("AO", "FLOAT_COLOR", "CORNER")
        for p, cs, m in zip(me.polygons, self.c, self.m):
            p.material_index = m
            for li, c in zip(p.loop_indices, cs): col.data[li].color = c
        ob = bpy.data.objects.new(self.name, me); s = bpy.context.scene; s.collection.objects.link(ob)
        # the shade in the corners, baked into the colours (the map's light alone leaves small things flat)
        bpy.ops.mesh.primitive_plane_add(size=6, location=(0, 0, -.002)); floor = bpy.context.object
        s.render.engine = "CYCLES"; s.cycles.samples = 64; s.cycles.seed = 1; s.world = s.world or bpy.data.worlds.new("w"); s.world.light_settings.distance = .45
        me.color_attributes.active_color = me.color_attributes["AO"]
        bpy.ops.object.select_all(action="DESELECT"); ob.select_set(True); bpy.context.view_layer.objects.active = ob
        if not self.ground: floor.hide_render = True
        bpy.ops.object.bake(type="AO", target="VERTEX_COLORS"); bpy.data.objects.remove(floor)
        col, shade = me.color_attributes["Col"], me.color_attributes["AO"]
        for a, b in zip(col.data, shade.data):
            k = .34 + .66 * min(1.0, b.color[0] * 1.12); a.color = (a.color[0] * k, a.color[1] * k, a.color[2] * k ** .9, 1)
        me.color_attributes.remove(me.color_attributes["AO"]); me.color_attributes.active_color = me.color_attributes["Col"]
        used = sorted(set(self.m))
        for i in reversed(range(len(MATS))):
            if i not in used: me.materials.pop(index=i)
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, self.name + ".gltf"), export_format="GLTF_SEPARATE", export_yup=True, use_selection=True,
                                  export_vertex_color="ACTIVE", export_all_vertex_colors=True, export_texcoords=False)
        lo = [round(min(v[i] for v in self.v), 2) for i in range(3)]; hi = [round(max(v[i] for v in self.v), 2) for i in range(3)]
        print("PLACE %-20s tris %5d  from %s to %s" % (self.name, sum(len(p.vertices) - 2 for p in me.polygons), lo, hi)); return ob


def dead_tree(m, x, y, H, colour, z=0.0):
    rnd = m.rnd; lean = Vector((rnd.uniform(-.12, .12), rnd.uniform(-.1, .1), 0)) * H; o = Vector((x, y, z))
    p = [o + Vector((0, 0, -.03)), o + Vector((0, 0, H * .3)) + lean * .8, o + Vector((0, 0, H * .62)) + lean * .3, o + Vector((0, 0, H)) + lean * 1.8]
    m.tube(colour, p, [.075 * H, .05 * H, .036 * H, 0], 6); a = rnd.uniform(0, 6)
    for k in range(5):
        a += math.tau / 5 * 2 + rnd.uniform(-.4, .4); t = .32 + k * .13; L = H * rnd.uniform(.34, .46) * (1.15 - t * .5)
        s = p[1].lerp(p[2], (t - .3) / .32) if t < .62 else p[2].lerp(p[3], (t - .62) / .38)
        d = Vector((math.cos(a), math.sin(a), 0)); e = s + d * L * .55 + Vector((0, 0, L * .3)); m.tube(colour, [s, e, e + d * L * .25 + Vector((0, 0, L * .62))], [.036 * H, .024 * H, 0], 4)
        for q in (a + .9, a - .9): m.tube(colour, [e, e + Vector((math.cos(q) * L * .4, math.sin(q) * L * .4, L * .24))], [.019 * H, 0], 3)
