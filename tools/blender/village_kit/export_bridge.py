"""Build and export the town's mill bridge (Raphael 2026-12-03: "a house on the bridge with the mill thing", "we need the
space to let people walk past the house") in a background Blender (never the open one):

  blender -b --factory-startup --python tools/blender/village_kit/export_bridge.py

Writes assets/environment/village_kit/
  S_millbridge.gltf + .bin  a three-arch stone bridge, its road's ends at y = 0, its length along x, and on its north side
                            (Godot -z) a stone platform on its own arch in the middle of the river; with its colliders
                            (Godot's -colonly / -convcolonly)
  S_millhouse.gltf + .bin   the mill house for that platform, from S_watermill.gltf: no trough, its crates beside the door
                            instead of before it, and a bigger wheel ("Wheel", its own node, the axle along x) whose foot
                            is in the river. Origin = the house's middle on the platform, its door to +z (the road).
The glTFs point at the kit textures already in kit_textures/. tools/exterior/town_v2_plan.py holds the same numbers
(MILLBRIDGE, MILL_HOUSE) and Test 72 checks the two fit.
"""
import bpy
import bmesh
import json
import math
import os
import shutil
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ENV = os.path.abspath(os.path.join(HERE, "..", "..", "..", "assets", "environment"))
OUT, TEX = os.path.join(ENV, "village_kit"), os.path.join(ENV, "kit_textures")
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
exec(compile(open(os.path.join(HERE, "qbridge.py"), encoding="utf-8").read(), "qbridge.py", "exec"), globals())
sc = bpy.context.scene

bpy.ops.import_scene.gltf(filepath=os.path.join(OUT, "S_watermill.gltf"))
house = next(o for o in bpy.data.objects if o.name.startswith("S_watermill"))
for o in [o for o in bpy.data.objects if o is not house]:
    bpy.data.objects.remove(o, do_unlink=True)
base = lambda m: m.name.split(".")[0]
kit = lambda prefix: next(m for m in house.data.materials if base(m) == prefix)
mats = [kit("MI_UnevenBrick"), kit("MI_RockTrim"), kit("MI_Brick")]

# ---------------------------------------------------------------- the bridge
LENGTH, WIDTH, HUMP, FLAT = 21.0, 5.2, 1.7, 4.0
SPAN, PIER = 4.3, 1.2
ABUT = (LENGTH - 3 * SPAN - 2 * PIER) / 2
PLAT_W, PLAT_D, SINK = 6.8, 7.0, 0.01                  # the platform: across the river, up the river
HOUSE_Y = WIDTH / 2 + 3.3                              # the house's middle, from the road's middle
DEPTH, WATER = 1.7, -0.28
bridge = stone_bridge("S_millbridge", LENGTH, WIDTH, 3, mats, depth=DEPTH, hump=HUMP, spring=-0.45, rise=(1.25, 1.65, 1.25),
                      pier=PIER, abut=ABUT, parapet=0.7, flat=FLAT, gap=(-PLAT_W / 2, PLAT_W / 2))
plat = stone_bridge("platform", PLAT_W, PLAT_D, 1, mats, depth=DEPTH + HUMP, hump=0.0, spring=-0.45 - HUMP, rise=1.65,
                    abut=(PLAT_W - SPAN) / 2, parapet=0.0)
for o in (bridge, plat):
    sc.collection.objects.link(o)
plat.data.transform(Matrix.Translation((0, WIDTH / 2 + PLAT_D / 2, HUMP - SINK)))
bpy.ops.object.select_all(action="DESELECT")
for o in (bridge, plat):
    o.select_set(True)
bpy.context.view_layer.objects.active = bridge
bpy.ops.object.join()


def mesh(name, verts, faces):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    o = bpy.data.objects.new(name, me)
    sc.collection.objects.link(o)
    return o


def hull(name, x0, x1, y0, y1, z0, z1):
    v = [(x, y, z) for x in (x0, x1) for y in (y0, y1) for z in (z0, z1)]
    return mesh(name, v, [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (1, 5, 7, 3), (0, 2, 6, 4)])


n, hw, hl = 30, WIDTH / 2, LENGTH / 2
xs = [-hl + LENGTH * i / n for i in range(n + 1)]
cols = [mesh("bridge_deck_col-colonly", [(x, y, deck_height(x, LENGTH, HUMP, FLAT)) for x in xs for y in (-hw, hw)],
             [(2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1) for i in range(n)])]
top = HUMP + 1.2
cols.append(hull("bridge_rail_s-convcolonly", -hl, hl, -hw - 0.1, -hw + 0.3, -0.6, top))
cols.append(hull("bridge_rail_nw-convcolonly", -hl, -3.05, hw - 0.3, hw + 0.1, -0.6, top))       # up to the house's walls
cols.append(hull("bridge_rail_ne-convcolonly", 3.05, hl, hw - 0.3, hw + 0.1, -0.6, top))
cols.append(hull("bridge_platform-convcolonly", -PLAT_W / 2, PLAT_W / 2, hw, hw + PLAT_D, -DEPTH, HUMP - SINK))

# ---------------------------------------------------------------- the mill house: no trough, its crates beside the door
bm = bmesh.new()
bm.from_mesh(house.data)
names = [base(m) for m in house.data.materials]
kill, moved = [], []
for slot in range(len(names)):                          # each piece has its own slot in this file
    faces = [f for f in bm.faces if f.material_index == slot]
    vs = {v for f in faces for v in f.verts}
    if not vs:
        continue
    lo, hi = ([fn(v.co[i] for v in vs) for i in range(3)] for fn in (min, max))
    if lo[0] > 3.0 and lo[2] < -0.5:                    # the trough, its posts, the axle's block
        kill += list(vs)
    elif hi[2] < 1.2 and hi[1] < -3.2:                  # the crates: out of the door's way, under the right-hand window
        moved += list(vs)
for v in moved:
    v.co.x += 4.0
    v.co.y += 0.12
print("MILL trough verts removed %d, crate verts moved %d" % (len(kill), len(moved)))
assert len(kill) > 60 and len(moved) > 60
bmesh.ops.delete(bm, geom=kill, context="VERTS")
bm.to_mesh(house.data)
bm.free()

# the wheel (and its outer bearing), from the house's own floor: the foot 0.55 m in the river
WR, WX, WY = 3.0, 4.2, 0.62
WZ = WATER - HUMP + 2.72
wood = kit("MI_WoodTrim")
DARK, LIGHT = 0.41, 0.73                                 # the wood texture's two bands of grain (v)


def beam(bm, p, q, w, d, across=Vector((1, 0, 0)), v=DARK):
    """A box from p to q: w across, d thick; its grain along it, from the texture's band v."""
    p, q = Vector(p), Vector(q)
    u = (q - p).normalized()
    a = (across - u * across.dot(u)).normalized()
    b = u.cross(a)
    c = [bm.verts.new(e + a * (sa * w / 2) + b * (sb * d / 2)) for e in (p, q) for sa, sb in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    uvl = bm.loops.layers.uv.active or bm.loops.layers.uv.new("UVMap")
    ln = (q - p).length
    for idx in ((3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
        f = bm.faces.new([c[i] for i in idx])
        long_side = idx not in ((3, 2, 1, 0), (4, 5, 6, 7))
        for lp, (s, t) in zip(f.loops, ((0, 0), (1, 0), (1, 1), (0, 1))):
            lp[uvl].uv = (p.y * 0.13 + t * ln * 0.45, v + s * 0.22) if long_side else (0.05 + s * 0.1, v + t * 0.1)


def wheel_mesh():
    bm = bmesh.new()
    bm.loops.layers.uv.new("UVMap")
    P = lambda r, t, x: Vector((x, r * math.cos(t), r * math.sin(t)))
    N = 18
    for side in (-0.48, 0.48):
        for i in range(N):
            a0, a1 = 2 * math.pi * i / N, 2 * math.pi * (i + 1) / N
            beam(bm, P(WR, a0, side), P(WR, a1, side), 0.12, 0.24)
            beam(bm, P(WR * 0.6, a0, side), P(WR * 0.6, a1, side), 0.10, 0.16)
        for i in range(9):
            t = 2 * math.pi * i / 9
            beam(bm, P(0.1, t, side), P(WR - 0.05, t, side), 0.11, 0.15, v=LIGHT)
    for i in range(N):
        t = 2 * math.pi * (i + 0.5) / N
        beam(bm, P(WR - 0.45, t, 0), P(WR + 0.27, t, 0), 1.06, 0.07, v=LIGHT)
    for k in range(6):                                  # the axle, an eight-sided log is enough at this size
        t0, t1 = math.pi * k / 3, math.pi * (k + 1) / 3
        beam(bm, P(0.13, (t0 + t1) / 2, -0.95), P(0.13, (t0 + t1) / 2, 0.95), 0.24, 0.24, across=P(1, (t0 + t1) / 2 + math.pi / 2, 0))
    bm.normal_update()
    me = bpy.data.meshes.new("Wheel")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(wood)
    return me


wheel = bpy.data.objects.new("Wheel", wheel_mesh())
sc.collection.objects.link(wheel)
house.name = "S_millhouse"

bm = bmesh.new()                                        # the posts that carry the axle's outer end, in the river
bm.loops.layers.uv.new("UVMap")
out, foot = 0.82, WATER - HUMP - 1.2
for s in (-1, 1):
    beam(bm, (WX + out, WY + s * 1.15, foot), (WX + out, WY + s * 0.08, WZ + 0.22), 0.22, 0.22)
beam(bm, (WX + out, WY - 0.75, WZ - 1.35), (WX + out, WY + 0.75, WZ - 1.35), 0.16, 0.18)
beam(bm, (3.0, WY - 0.0, WZ - 0.42), (3.55, WY - 0.0, WZ - 0.42), 0.6, 0.5, across=Vector((0, 1, 0)))     # its inner block, on the wall
me = bpy.data.meshes.new("posts")
bm.normal_update()
bm.to_mesh(me)
bm.free()
me.materials.append(wood)
posts = bpy.data.objects.new("posts", me)
sc.collection.objects.link(posts)
bpy.ops.object.select_all(action="DESELECT")
for o in (posts, house):
    o.select_set(True)
bpy.context.view_layer.objects.active = house
bpy.ops.object.join()
wheel.parent = house
wheel.location = (WX, WY, WZ)
house.location = (0, 0, 0)

# one slot per kit material, so the house has few surfaces
for ob in (house, wheel, bridge):
    me = ob.data
    keep, remap = {}, {}
    for i, m in enumerate(me.materials):
        if base(m) not in keep:
            keep[base(m)] = (len(keep), m)
        remap[i] = keep[base(m)][0]
    idx = [remap[p.material_index] for p in me.polygons]
    kept = [m for _, m in sorted(keep.values(), key=lambda t: t[0])]
    me.materials.clear()
    for m in kept:
        me.materials.append(m)
    for p, i in zip(me.polygons, idx):
        p.material_index = i
by_base = {}
for ob in (house, wheel, bridge):
    for i, m in enumerate(ob.data.materials):
        ob.data.materials[i] = by_base.setdefault(base(m), m)
for m in list(bpy.data.materials):
    if m.users == 0 or m not in by_base.values():
        bpy.data.materials.remove(m)
for b, m in by_base.items():
    m.name = b

# ---------------------------------------------------------------- export
tmp = os.path.join(bpy.app.tempdir, "bridge_export")
os.makedirs(os.path.join(tmp, "village_kit"), exist_ok=True)
for im in bpy.data.images:
    if im.source == "FILE" and (im.size[0] > 1024 or im.size[1] > 1024):
        im.scale(min(1024, im.size[0]), min(1024, im.size[1]))
for name, objs in (("S_millbridge", [bridge] + cols), ("S_millhouse", [house, wheel])):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    path = os.path.join(tmp, "village_kit", name + ".gltf")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLTF_SEPARATE", export_texture_dir="../kit_textures", use_selection=True,
                              export_yup=True, export_apply=False, export_image_format="AUTO", export_lights=False, export_cameras=False)
    g = json.load(open(path, encoding="utf-8"))
    for im in g.get("images", []):
        assert os.path.exists(os.path.join(TEX, os.path.basename(im["uri"]))), "not a kit texture: " + im["uri"]
    shutil.copyfile(path[:-5] + ".bin", os.path.join(OUT, name + ".bin"))
    with open(os.path.join(OUT, name + ".gltf"), "w", encoding="utf-8", newline="\n") as f:
        json.dump(g, f, indent="\t")
        f.write("\n")
    for o in objs:
        o.data.calc_loop_triangles()
    print("EXPORT %s tris %s nodes %s mats %s" % (name, [len(o.data.loop_triangles) for o in objs], [o["name"] for o in g["nodes"]],
                                                  [m["name"] for m in g["materials"]]))
print("NUMBERS deck %.2f house %.2f wheel r %.2f axle (%.2f, %.2f) foot %.2f below the water" % (HUMP, HOUSE_Y, WR, WX, WZ, WR + 0.27 - (WZ + HUMP - WATER)))
