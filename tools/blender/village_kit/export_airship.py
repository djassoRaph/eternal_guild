"""Build and export the airship port (qport.py) in a background Blender (never the open one):

  blender -b --factory-startup --python tools/blender/village_kit/export_airship.py

Writes assets/environment/custom/e22_airship_hand.gltf + .bin of the repo this file is in: two nodes, E22_port (the
mooring mast and the stone landing quay) and E22_airship (its origin at its own centre, for a bob). The asset keeps
its own copies of the kit textures in custom/e22_airship_hand_tex/: a file already there is kept (so Godot does not
re-import it), a texture the asset did not use before is added. It is built in a temporary folder first, so a run that
fails leaves the asset as it was.
"""
import bpy
import json
import os
import shutil

HERE = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
OUT = os.path.join(REPO_ROOT, "assets", "environment", "custom")
NAME = "e22_airship_hand"
TEX_DIR = NAME + "_tex"

for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
G = globals()
for f in ("qkit", "qprops", "qrough", "qport"):
    exec(compile(open(os.path.join(HERE, f + ".py"), encoding="utf-8").read(), f + ".py", "exec"), G)

bpy.context.scene.name = "AirshipHand"
build("PORT", "SHIP")
bpy.context.view_layer.update()
port_ob, ship_ob = finish("PORT", "SHIP")
bpy.context.view_layer.update()

for im in bpy.data.images:
    if im.source == "FILE" and (im.size[0] > 1024 or im.size[1] > 1024):
        im.scale(min(1024, im.size[0]), min(1024, im.size[1]))

tmp = os.path.join(bpy.app.tempdir, "airship_export")
os.makedirs(tmp, exist_ok=True)
path = os.path.join(tmp, NAME + ".gltf")
bpy.ops.object.select_all(action="DESELECT")
for ob in (port_ob, ship_ob):
    ob.hide_set(False)
    ob.select_set(True)
bpy.context.view_layer.objects.active = port_ob
# the grime is the active vertex colour (glTF COLOR_0): Godot multiplies it into the albedo
bpy.ops.export_scene.gltf(filepath=path, export_format="GLTF_SEPARATE", export_texture_dir=TEX_DIR,
                          use_selection=True, export_yup=True, export_apply=False, export_image_format="AUTO",
                          export_vertex_color="ACTIVE", export_lights=False, export_cameras=False)

g = json.load(open(path, encoding="utf-8"))
os.makedirs(os.path.join(OUT, TEX_DIR), exist_ok=True)
have = set(os.listdir(os.path.join(OUT, TEX_DIR)))
used = set()
for im in g.get("images", []):
    name = os.path.basename(im["uri"])
    used.add(name)
    if name not in have:
        shutil.copyfile(os.path.join(tmp, TEX_DIR, name), os.path.join(OUT, TEX_DIR, name))
        print("NEW TEXTURE", name)
for name in sorted(have):
    if not name.endswith(".import") and name not in used:
        print("NOT USED ANY MORE", name)
shutil.copyfile(path[:-5] + ".bin", os.path.join(OUT, NAME + ".bin"))
shutil.copyfile(path, os.path.join(OUT, NAME + ".gltf"))

for ob in (port_ob, ship_ob):
    ob.data.calc_loop_triangles()
    pts = [ob.matrix_world @ v.co for v in ob.data.vertices]
    print("EXPORT %-12s tris %6d  x %.2f..%.2f  y %.2f..%.2f  z %.2f..%.2f  mats %s" % (
        ob.name, len(ob.data.loop_triangles), min(p.x for p in pts), max(p.x for p in pts), min(p.y for p in pts),
        max(p.y for p in pts), min(p.z for p in pts), max(p.z for p in pts), [m.name for m in ob.data.materials]))
