"""Build and export the farm pieces in a background Blender (never the open one):

  blender -b --factory-startup --python tools/blender/village_kit/export_farm.py -- [render_dir]

Writes assets/environment/village_kit/ S_barn, S_cartshed, S_hopyard, S_garden, S_haybale, P_wagon (.gltf + .bin) of
the repo this file is in. The kit textures already in kit_textures/ are kept: the exporter's re-encoded copies go to a
temporary folder and the glTFs point at the shared ones.
"""
import bpy
import json
import math
import os
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
OUT = os.path.join(REPO_ROOT, "assets", "environment", "village_kit")
TEX = os.path.join(REPO_ROOT, "assets", "environment", "kit_textures")
argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
RENDER = argv[0] if argv else ""

for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
G = globals()
for f in ("qkit", "qhouse", "qprops", "qrough", "qshops", "qmill", "qfarm", "qbarn"):
    exec(compile(open(os.path.join(HERE, f + ".py"), encoding="utf-8").read(), f + ".py", "exec"), G)


def wagon(into):
    place("Prop_Wagon", 0.0, 0.0, 0.0, 0, into=into)


def merge_slots(ob):
    """One slot per kit material (the kit import numbers its copies: MI_Plaster.004), so the asset has few surfaces."""
    me = ob.data
    keep, remap = {}, {}
    for i, m in enumerate(me.materials):
        base = m.name
        k = base.rfind(".")
        if k > 0 and base[k + 1:].isdigit():
            base = base[:k]
        if base not in keep:
            keep[base] = (len(keep), m)
        remap[i] = keep[base][0]
    for p in me.polygons:
        p.material_index = remap[p.material_index]
    mats = [m for _, m in sorted(keep.values(), key=lambda t: t[0])]
    idx = [p.material_index for p in me.polygons]
    me.materials.clear()
    for m in mats:
        me.materials.append(m)
    for p, i in zip(me.polygons, idx):
        p.material_index = i


def flat(builder, name):
    clear("TMP")
    coll("TMP")
    builder("TMP")
    bpy.context.view_layer.update()
    ob = join_collection("TMP", name)
    out = coll("ROUGH")
    for c in list(ob.users_collection):
        c.objects.unlink(ob)
    out.objects.link(ob)
    return ob


LOOK = dict(sag=0.8, kick=0.6, bow=0.10, lean=0.12, tilt=0.02, wob=0.08)
built = []
ob, a, b = bake_with(barn, clear, coll, "S_barn", 6, 10, 1, 291, max_len=0.9, **LOOK)
built.append(ob)
ob, a, b = bake_with(cartshed, clear, coll, "S_cartshed", 6, 6, 1, 292, max_len=0.9, **LOOK)
built.append(ob)
built += [flat(hopyard, "S_hopyard"), flat(garden, "S_garden"), flat(haybale, "S_haybale"), flat(wagon, "P_wagon")]

tmp = os.path.join(bpy.app.tempdir, "farm_export")
os.makedirs(os.path.join(tmp, "village_kit"), exist_ok=True)
for im in bpy.data.images:
    if im.source == "FILE" and (im.size[0] > 1024 or im.size[1] > 1024):
        im.scale(min(1024, im.size[0]), min(1024, im.size[1]))
have = set(os.listdir(TEX))
for ob in built:
    merge_slots(ob)
    bpy.context.view_layer.update()
    path = os.path.join(tmp, "village_kit", ob.name + ".gltf")
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLTF_SEPARATE", export_texture_dir="../kit_textures",
                              use_selection=True, export_yup=True, export_apply=False, export_image_format="AUTO",
                              export_lights=False, export_cameras=False)
    g = json.load(open(path, encoding="utf-8"))
    for im in g.get("images", []):
        name = os.path.basename(im["uri"])
        if name not in have:      # a kit texture the town did not use yet (the barn door's iron)
            shutil.copyfile(os.path.join(tmp, "kit_textures", name), os.path.join(TEX, name))
            have.add(name)
            print("NEW TEXTURE", name)
    shutil.copyfile(path[:-5] + ".bin", os.path.join(OUT, ob.name + ".bin"))
    with open(os.path.join(OUT, ob.name + ".gltf"), "w", encoding="utf-8", newline="\n") as f:
        json.dump(g, f, indent="\t")
        f.write("\n")
    ob.data.calc_loop_triangles()
    xs = [v.co.x for v in ob.data.vertices]; ys = [v.co.y for v in ob.data.vertices]; zs = [v.co.z for v in ob.data.vertices]
    print("EXPORT %-12s tris %6d  x %.2f..%.2f  y %.2f..%.2f  z %.2f..%.2f  mats %s" % (
        ob.name, len(ob.data.loop_triangles), min(xs), max(xs), min(ys), max(ys), min(zs), max(zs), [m.name for m in ob.data.materials]))

if RENDER:
    os.makedirs(RENDER, exist_ok=True)
    sc = bpy.context.scene
    for engine in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE", "BLENDER_WORKBENCH"):
        try:
            sc.render.engine = engine
            break
        except TypeError:
            continue
    sc.render.resolution_x, sc.render.resolution_y = 1400, 800
    for i, ob in enumerate(built):
        ob.location = ((i % 3) * 13.0, -(i // 3) * 13.0, 0.0)
    for c in ("KIT", "TMP"):
        cc = bpy.data.collections.get(c)
        if cc:
            cc.hide_render = True
    bpy.ops.mesh.primitive_plane_add(size=90, location=(12, -6, -0.02))
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3.5
    sun.rotation_euler = (math.radians(40), math.radians(15), math.radians(20))
    sc.collection.objects.link(sun)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 48
    cam.rotation_euler = (math.radians(52), 0, math.radians(38))
    cam.location = (12 + 40 * math.sin(math.radians(38)) * 0.8, -6 - 40 * math.cos(math.radians(38)) * 0.8, 26)
    sc.collection.objects.link(cam)
    sc.camera = cam
    sc.render.filepath = os.path.join(RENDER, "farm_pieces.png")
    bpy.ops.render.render(write_still=True)
    print("RENDER", sc.render.filepath)
