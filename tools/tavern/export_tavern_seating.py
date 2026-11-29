# export_tavern_seating.py — the tavern rebuild's seating (2026-11-29, Raphael: "rework the tavern chairs and
# stools ... a clean slate"), from the approved sample (eternal_guild_art/blender/tavern_seating_sample.blend), each
# piece exported on its own to assets/environment/custom/t1_<piece>.gltf. Run inside Blender (the MCP's exec):
#   exec(open(r"F:\GAME I AM MAKING\shiningsun\tools\tavern\export_tavern_seating.py", encoding="utf-8").read())
# Conventions (08_ASSET_PROMPT_PACK build contract): metres, origin at bottom-centre on the floor, glTF +Y up; the
# sitter faces Blender -Y (Godot +Z, the seat markers' facing). Heights: the bar stool's seat 0.72 with its footrest
# ring at 0.27 (RealisticPatron BAR_STOOL_SEAT / SIT_LIFT); every other seat 0.45 (SIT_CLIP_SEAT). The seat markers
# live in the Godot wrapper scenes (scenes/game/tavern/*.tscn), like BarStool.tscn's SeatPoint.
# Flat colours, two or three tones per piece (the game draws no outlines since 2026-11-29).
import math
import random

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

OUT_DIR = r"F:\GAME I AM MAKING\shiningsun\assets\environment\custom"
rnd = random.Random(5)


def lin(c):
    def f(v):
        v = v / 255.0
        return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4
    return (f(c[0]), f(c[1]), f(c[2]), 1.0)


def mat(name, rgb, rough=0.85):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    p = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    p.inputs["Base Color"].default_value = lin(rgb)
    p.inputs["Roughness"].default_value = rough
    p.inputs["Metallic"].default_value = 0.0
    return m


class Piece:
    def __init__(self, name):
        self.name, self.bm, self.mats = name, bmesh.new(), []

    def _tag(self, before, m):
        if m not in self.mats:
            self.mats.append(m)
        mi = self.mats.index(m)
        for f in set(self.bm.faces) - before:
            f.material_index = mi

    def box(self, c, s, m, rot=(0, 0, 0)):
        before = set(self.bm.faces)
        M = Matrix.Translation(c) @ Euler(rot).to_matrix().to_4x4() @ Matrix.Diagonal((s[0], s[1], s[2], 1.0))
        bmesh.ops.create_cube(self.bm, size=1.0, matrix=M)
        self._tag(before, m)

    def bar(self, a, b, w, d, m):
        a, b = Vector(a), Vector(b)
        z = (b - a).normalized()
        ref = Vector((0, 1, 0)) if abs(z.z) > 0.7 else Vector((0, 0, 1))
        x = ref.cross(z).normalized()
        y = z.cross(x)
        R = Matrix((x, y, z)).transposed().to_4x4()
        M = Matrix.Translation((a + b) / 2) @ R @ Matrix.Diagonal((w, d, (b - a).length, 1.0))
        before = set(self.bm.faces)
        bmesh.ops.create_cube(self.bm, size=1.0, matrix=M)
        self._tag(before, m)

    def cyl(self, c, r, h, segs, m):
        before = set(self.bm.faces)
        bmesh.ops.create_cone(self.bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r, radius2=r, depth=h,
                              matrix=Matrix.Translation(c))
        self._tag(before, m)

    def sector(self, centre, r0, r1, a0, a1, z0, z1, segs, m):
        """A curved slab: radii r0..r1 round `centre` (x, y), angles a0..a1 (deg, from +x toward +y), heights z0..z1."""
        before = set(self.bm.faces)
        ring = []
        for i in range(segs + 1):
            a = math.radians(a0 + (a1 - a0) * i / segs)
            ca, sa = math.cos(a), math.sin(a)
            ring.append([self.bm.verts.new((centre[0] + r * ca, centre[1] + r * sa, z)) for r, z in
                         ((r0, z0), (r1, z0), (r1, z1), (r0, z1))])
        for i in range(segs):
            a, b = ring[i], ring[i + 1]
            for k in range(4):
                self.bm.faces.new((a[k], a[(k + 1) % 4], b[(k + 1) % 4], b[k]))
        self.bm.faces.new(tuple(reversed(ring[0])))
        self.bm.faces.new(tuple(ring[-1]))
        bmesh.ops.recalc_face_normals(self.bm, faces=list(set(self.bm.faces) - before))
        self._tag(before, m)

    def build(self):
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        for m in self.mats:
            me.materials.append(m)
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob


def j(deg=1.5):
    return math.radians(rnd.uniform(-deg, deg))


def bar_stool(M):
    p = Piece("t1_bar_stool")
    p.cyl((0, 0, 0.69), 0.20, 0.06, 10, M["wood_l"])
    tops, bots = [], []
    for k in range(4):
        a = math.radians(45 + 90 * k)
        tops.append(Vector((0.12 * math.cos(a), 0.12 * math.sin(a), 0.665)))
        bots.append(Vector((0.21 * math.cos(a), 0.21 * math.sin(a), 0.0)))
        p.bar(bots[-1], tops[-1], 0.05, 0.05, M["wood_d"])
    ring = [lb + (lt - lb) * (0.27 / 0.665) for lb, lt in zip(bots, tops)]
    for k in range(4):
        p.bar(ring[k], ring[(k + 1) % 4], 0.035, 0.035, M["iron"])
    return p.build()


def low_stool(M):
    p = Piece("t1_low_stool")
    p.cyl((0, 0, 0.425), 0.17, 0.05, 8, M["wood_l"])
    for k in range(3):
        a = math.radians(90 + 120 * k)
        p.bar((0.19 * math.cos(a), 0.19 * math.sin(a), 0.0), (0.09 * math.cos(a), 0.09 * math.sin(a), 0.405), 0.045, 0.045, M["wood_d"])
    return p.build()


def chair(M):
    p = Piece("t1_chair")
    p.box((0, 0, 0.425), (0.44, 0.42, 0.05), M["wood_l"], (j(), j(), 0))
    for sx in (-1, 1):
        p.bar((sx * 0.18, -0.17, 0.0), (sx * 0.18, -0.17, 0.40), 0.05, 0.05, M["wood_d"])
        p.bar((sx * 0.18, 0.17, 0.0), (sx * 0.19, 0.24, 0.98), 0.055, 0.055, M["wood_d"])
        p.bar((sx * 0.18, -0.17, 0.22), (sx * 0.18, 0.17, 0.22), 0.035, 0.035, M["wood_d"])
    tilt = -math.atan2(0.07, 0.98)
    p.box((0, 0.234, 0.895), (0.42, 0.04, 0.11), M["wood_l"], (tilt + j(), 0, j()))
    p.box((0, 0.214, 0.625), (0.38, 0.035, 0.05), M["wood_l"], (tilt, 0, 0))
    for x in (-0.075, 0.075):
        p.bar((x, 0.216, 0.645), (x, 0.231, 0.845), 0.05, 0.025, M["wood_l"])
    p.bar((-0.18, -0.17, 0.14), (0.18, -0.17, 0.14), 0.035, 0.035, M["wood_d"])
    return p.build()


def armchair(M):
    p = Piece("t1_armchair")
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.box((sx * 0.32, sy * 0.28, 0.065), (0.08, 0.08, 0.13), M["wood_d"])
    p.box((0, 0, 0.23), (0.78, 0.70, 0.20), M["wood_d"])
    p.box((0, -0.05, 0.39), (0.56, 0.58, 0.12), M["red"])
    for sx in (-1, 1):
        p.box((sx * 0.33, 0.0, 0.47), (0.13, 0.66, 0.28), M["red"])
        p.box((sx * 0.33, -0.02, 0.625), (0.17, 0.70, 0.05), M["wood_l"], (0, j(), 0))
    p.box((0, 0.30, 0.66), (0.80, 0.13, 0.56), M["red"], (math.radians(-14), 0, 0))
    p.box((0, 0.37, 0.94), (0.84, 0.16, 0.05), M["wood_l"], (math.radians(-14), 0, j()))
    return p.build()


# the fireside bench: a curved bench round the fire, a low back on its outer side; its middle is the origin and its
# arc's centre (the fire) lies 2.95 m in front of the sitters (Blender -Y)
BENCH_R = 2.95
BENCH_SPAN = 36.0


def fireside_bench(M):
    p = Piece("t1_fireside_bench")
    c = (0.0, -BENCH_R)
    a0, a1 = 90 - BENCH_SPAN / 2, 90 + BENCH_SPAN / 2
    p.sector(c, BENCH_R - 0.22, BENCH_R + 0.22, a0, a1, 0.39, 0.45, 10, M["wood_l"])          # the seat (top 0.45)
    p.sector(c, BENCH_R + 0.22, BENCH_R + 0.30, a0, a1, 0.39, 0.88, 10, M["wood_d"])          # the back
    p.sector(c, BENCH_R + 0.20, BENCH_R + 0.32, a0 - 0.6, a1 + 0.6, 0.86, 0.92, 10, M["wood_l"])   # the back's cap
    for a in (a0 + 2.0, 90.0, a1 - 2.0):
        ar = math.radians(a)
        for r in (BENCH_R - 0.16, BENCH_R + 0.16):
            x, y = c[0] + r * math.cos(ar), c[1] + r * math.sin(ar)
            p.box((x, y, 0.195), (0.07, 0.07, 0.39), M["wood_d"])
    return p.build()


def round_table(M):
    p = Piece("t1_round_table")
    p.cyl((0, 0, 0.735), 0.55, 0.05, 12, M["wood_m"])
    p.box((0, 0, 0.37), (0.10, 0.10, 0.70), M["wood_d"])
    for k in range(3):
        a = math.radians(90 + 120 * k)
        p.bar((0, 0, 0.04), (0.38 * math.cos(a), 0.38 * math.sin(a), 0.04), 0.08, 0.07, M["wood_d"])
    return p.build()


def main():
    bpy.ops.wm.read_homefile(use_empty=True)
    M = {"wood_l": mat("t1_wood_light", (168, 112, 66)), "wood_m": mat("t1_wood_mid", (140, 92, 54)),
         "wood_d": mat("t1_wood_dark", (104, 66, 40)), "iron": mat("t1_iron", (64, 62, 68), 0.6),
         "red": mat("t1_cloth_red", (150, 48, 42))}
    pieces = [bar_stool(M), low_stool(M), chair(M), armchair(M), fireside_bench(M), round_table(M)]
    report = {}
    win = bpy.context.window_manager.windows[0]
    area = next((a for a in win.screen.areas if a.type == "VIEW_3D"), win.screen.areas[0])
    for ob in pieces:
        for o in bpy.context.scene.objects:
            o.select_set(o == ob)
        bpy.context.view_layer.objects.active = ob
        path = OUT_DIR + "\\" + ob.name + ".gltf"
        with bpy.context.temp_override(window=win, area=area, scene=bpy.context.scene, view_layer=bpy.context.view_layer,
                                       active_object=ob, selected_objects=[ob]):
            bpy.ops.export_scene.gltf(filepath=path, export_format="GLTF_SEPARATE", use_selection=True, export_yup=True,
                                      export_apply=True, export_materials="EXPORT", export_texcoords=True, export_normals=True)
        report[ob.name] = sum(len(pg.vertices) - 2 for pg in ob.data.polygons)
    bpy.ops.wm.save_as_mainfile(filepath=r"F:\GAME I AM MAKING\eternal_guild_art\blender\tavern_seating_t1.blend")
    print("EXPORTED", report)


main()
