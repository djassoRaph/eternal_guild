# patch_navmesh.py — copies the vertices and polygons of tools/tavern/_baked_navmesh.tres (bake_tavern_navmesh.gd)
# into MainTavern.tscn's NavigationMesh sub-resource; every other line of the scene stays as it is.
# python tools/tavern/patch_navmesh.py   (from the project root)
import os
import re
import sys

SCENE = "scenes/MainTavern.tscn"
BAKED = "tools/tavern/_baked_navmesh.tres"

baked = open(BAKED, encoding="utf-8").read()
v = re.search(r"^vertices = (PackedVector3Array\([^)]*\))$", baked, re.M)
p = re.search(r"^polygons = (\[.*\])$", baked, re.M)
if not v or not p:
    sys.exit("no vertices / polygons in %s" % BAKED)

path = os.path.abspath(SCENE)
t = open(path, encoding="utf-8", newline="").read()
head = re.search(r'\[sub_resource type="NavigationMesh" id="([^"]+)"\]\n', t)
if not head:
    sys.exit("no NavigationMesh sub-resource in %s" % SCENE)
start = head.end()
end = t.find("\n[", start)
block = t[start:end]
assert block.count("\nvertices = ") + block.startswith("vertices = ") == 1, "expected one vertices line"
block2 = re.sub(r"^vertices = PackedVector3Array\([^)]*\)$", lambda m: "vertices = " + v.group(1), block, count=1, flags=re.M)
block2 = re.sub(r"^polygons = \[.*\]$", lambda m: "polygons = " + p.group(1), block2, count=1, flags=re.M)
if block2 == block:
    print("navmesh unchanged")
else:
    t = t[:start] + block2 + t[end:]
    tmp = path + ".tmp"
    with open(tmp, "wb") as fh:
        fh.write(t.encode("utf-8"))
    os.replace(tmp, path)
    print("patched %s (%s): %d -> %d characters" % (SCENE, head.group(1), len(block), len(block2)))
