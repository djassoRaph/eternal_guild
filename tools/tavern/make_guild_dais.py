# make_guild_dais.py — writes scenes/game/GuildDais.tscn: the guild dais of the tavern rebuild (layout C2, Raphael
# 2026-11-29), in hall coordinates (instanced at the origin under MainTavern's TavernNavigation/Architecture).
#
#   - the dais: 0.6 m above the floor (floor top 0.1, dais top 0.7) along the back wall, x -5..15, z -19.32..-14.2;
#   - three steps (0.2 m rises, 0.3 m treads) facing the round bar, x 4.2..11.3, with an invisible ramp collider so
#     the player walks up (the visible steps have none);
#   - ink trims (2.5-3.5 cm dark bars) on every top edge: the game draws no outlines since 2026-11-29, so the edges
#     carry their own ink;
#   - a railing along the dais edge, open at the steps;
#   - the stairs up to the guildmaster's room in the north-west corner: seven 0.186 m rises from the dais to a landing
#     at 2.0 m, the room's door on the west wall above the landing, a rail on the open side;
#   - the cellar's trapdoor in the floor in front of the dais, chained and boarded until tier 1 opens the cellar.
# Materials: the approved inked planks (assets/environment/hall/planks_ink_2m.png), world-triplanar so every face
# shows boards at the floor's scale, darker for the dais; flat ink for the trims; dark timber for posts and rails.
# python tools/tavern/make_guild_dais.py   (run from the project root)
import math
import os

OUT = "scenes/game/GuildDais.tscn"
FLOOR_TOP = 0.1
DAIS_TOP = 0.7
Z_BACK, Z_FRONT = -19.32, -14.2
X_W, X_E = -5.0, 15.0
STEPS_X = (4.2, 11.3)
INK_T = 0.035          # ink trim thickness (m)

boxes = []             # (name, size(x,y,z), centre(x,y,z), material, rot_y_deg)
shapes = []            # (name, kind, data, centre)   kind "box": size; "convex": points (local, centre at origin)


def box(name, x0, x1, y0, y1, z0, z1, mat, collide=False):
    size = (round(x1 - x0, 4), round(y1 - y0, 4), round(z1 - z0, 4))
    c = (round((x0 + x1) / 2, 4), round((y0 + y1) / 2, 4), round((z0 + z1) / 2, 4))
    boxes.append((name, size, c, mat))
    if collide:
        shapes.append((name + "Col", "box", size, c))


def trim_x(name, x0, x1, y, z):
    box(name, x0, x1, y - INK_T, y + 0.004, z - INK_T / 2, z + INK_T / 2, "ink")


def trim_z(name, z0, z1, y, x):
    box(name, x - INK_T / 2, x + INK_T / 2, y - INK_T, y + 0.004, z0, z1, "ink")


# ---- the dais
box("Dais", X_W, X_E, -0.1, DAIS_TOP, Z_BACK, Z_FRONT, "dais", collide=True)
trim_x("DaisEdgeWest", X_W, STEPS_X[0], DAIS_TOP, Z_FRONT)
trim_x("DaisEdgeEast", STEPS_X[1], X_E, DAIS_TOP, Z_FRONT)
trim_x("DaisFootWest", X_W, STEPS_X[0], FLOOR_TOP + INK_T, Z_FRONT + 0.004)
trim_x("DaisFootEast", STEPS_X[1], X_E, FLOOR_TOP + INK_T, Z_FRONT + 0.004)

# ---- three steps (visual), each running back into the dais; an ink nosing on each
for i, (top, front) in enumerate([(0.3, -13.3), (0.5, -13.6), (DAIS_TOP, -13.9)]):
    box("Step%d" % (i + 1), STEPS_X[0], STEPS_X[1], -0.1, top, Z_FRONT, front, "dais")
    trim_x("StepNose%d" % (i + 1), STEPS_X[0], STEPS_X[1], top, front)
    trim_z("StepSideW%d" % (i + 1), Z_FRONT, front, top, STEPS_X[0])
    trim_z("StepSideE%d" % (i + 1), Z_FRONT, front, top, STEPS_X[1])
# the ramp the player walks (and the navmesh bakes): floor at the first step's front to the dais top at its edge
ramp = [(STEPS_X[0], FLOOR_TOP, -13.2), (STEPS_X[1], FLOOR_TOP, -13.2), (STEPS_X[0], DAIS_TOP, -14.2), (STEPS_X[1], DAIS_TOP, -14.2),
        (STEPS_X[0], FLOOR_TOP, -14.2), (STEPS_X[1], FLOOR_TOP, -14.2)]
shapes.append(("StepsRamp", "convex", ramp, (0, 0, 0)))

# ---- railing along the dais edge, open at the steps (posts every ~1.2 m, a top rail, a mid rail)
RAIL_Z = Z_FRONT - 0.12          # on the dais, 12 cm back from its edge
for side, (x0, x1) in (("W", (X_W + 0.2, STEPS_X[0] - 0.1)), ("E", (STEPS_X[1] + 0.1, X_E - 0.2))):
    n = max(2, int(round((x1 - x0) / 1.2)) + 1)
    for k in range(n):
        x = x0 + (x1 - x0) * k / (n - 1)
        box("RailPost%s%d" % (side, k), x - 0.045, x + 0.045, DAIS_TOP, DAIS_TOP + 0.9, RAIL_Z - 0.045, RAIL_Z + 0.045, "timber")
    box("RailTop" + side, x0 - 0.05, x1 + 0.05, DAIS_TOP + 0.86, DAIS_TOP + 0.94, RAIL_Z - 0.05, RAIL_Z + 0.05, "timber")
    box("RailMid" + side, x0, x1, DAIS_TOP + 0.44, DAIS_TOP + 0.49, RAIL_Z - 0.025, RAIL_Z + 0.025, "timber")
    trim_x("RailInk" + side, x0 - 0.05, x1 + 0.05, DAIS_TOP + 0.94, RAIL_Z + 0.05)

# ---- the stairs to the guildmaster's room: up westward along the north wall to a landing in the corner
ST_Z = (-19.15, -17.95)
LAND = (X_W, -3.8)
LAND_TOP = 2.0
RISES = 7
rise = (LAND_TOP - DAIS_TOP) / RISES
x_bottom = LAND[1] + 0.3 * RISES       # -1.7
for i in range(RISES):
    top = DAIS_TOP + rise * (i + 1)
    front = x_bottom - 0.3 * i          # the tread's east (front) edge
    box("Stair%d" % (i + 1), LAND[1], front, DAIS_TOP - 0.01, top, ST_Z[0], ST_Z[1], "dais")
    box("StairNose%d" % (i + 1), front - INK_T / 2, front + INK_T / 2, top - INK_T, top + 0.004, ST_Z[0], ST_Z[1], "ink")
box("Landing", LAND[0], LAND[1], DAIS_TOP - 0.01, LAND_TOP, Z_BACK, -17.45, "dais", collide=True)
trim_x("LandingEdge", LAND[0], LAND[1], LAND_TOP, -17.45)
trim_z("LandingEdgeE", -17.45, ST_Z[1], LAND_TOP, LAND[1])
stair_ramp = [(x_bottom + 0.05, DAIS_TOP, ST_Z[0]), (x_bottom + 0.05, DAIS_TOP, ST_Z[1]), (LAND[1], LAND_TOP, ST_Z[0]),
              (LAND[1], LAND_TOP, ST_Z[1]), (LAND[1], DAIS_TOP, ST_Z[0]), (LAND[1], DAIS_TOP, ST_Z[1])]
shapes.append(("StairsRamp", "convex", stair_ramp, (0, 0, 0)))
# the stairs' open side: a stringer board and a sloped rail on posts
L = math.hypot(x_bottom - LAND[1], LAND_TOP - DAIS_TOP)
ang = math.degrees(math.atan2(LAND_TOP - DAIS_TOP, x_bottom - LAND[1]))
boxes.append(("Stringer", (round(L, 4), 0.22, 0.06), (round((x_bottom + LAND[1]) / 2, 4), round((DAIS_TOP + LAND_TOP) / 2 - 0.02, 4), ST_Z[1] + 0.03), "timber_slope", -ang))
for k, t in enumerate((0.05, 0.5, 0.95)):
    x = x_bottom + (LAND[1] - x_bottom) * t
    y = DAIS_TOP + (LAND_TOP - DAIS_TOP) * t
    box("StairPost%d" % k, x - 0.045, x + 0.045, y, y + 0.95, ST_Z[1] + 0.02, ST_Z[1] + 0.11, "timber")
boxes.append(("StairRail", (round(L + 0.1, 4), 0.08, 0.09), (round((x_bottom + LAND[1]) / 2, 4), round((DAIS_TOP + LAND_TOP) / 2 + 0.92, 4), ST_Z[1] + 0.065), "timber_slope", -ang))
for k, x in enumerate((LAND[0] + 0.25, LAND[1] - 0.05)):
    box("LandingPost%d" % k, x - 0.045, x + 0.045, LAND_TOP, LAND_TOP + 0.95, -17.55, -17.46, "timber")
box("LandingRail", LAND[0] + 0.2, LAND[1], LAND_TOP + 0.9, LAND_TOP + 0.98, -17.55, -17.46, "timber")
# the room's door on the west wall above the landing: a frame and a plank leaf
DZ = -18.55
box("RoomDoorLeaf", -4.84, -4.76, LAND_TOP, LAND_TOP + 1.85, DZ - 0.48, DZ + 0.48, "door")
box("RoomDoorFrameN", -4.85, -4.72, LAND_TOP, LAND_TOP + 1.95, DZ - 0.58, DZ - 0.48, "timber")
box("RoomDoorFrameS", -4.85, -4.72, LAND_TOP, LAND_TOP + 1.95, DZ + 0.48, DZ + 0.58, "timber")
box("RoomDoorLintel", -4.85, -4.72, LAND_TOP + 1.85, LAND_TOP + 1.97, DZ - 0.58, DZ + 0.58, "timber")
box("RoomDoorRing", -4.74, -4.70, LAND_TOP + 0.9, LAND_TOP + 1.0, DZ + 0.28, DZ + 0.36, "iron")

# ---- the cellar's trapdoor in the floor in front of the dais: planks, an iron frame, boarded across, a chain
TX, TZ = -2.0, -13.45
box("CellarHatch", TX - 0.62, TX + 0.62, FLOOR_TOP, FLOOR_TOP + 0.03, TZ - 0.5, TZ + 0.5, "door")
for nm, (x0, x1, z0, z1) in {"N": (TX - 0.66, TX + 0.66, TZ - 0.54, TZ - 0.48), "S": (TX - 0.66, TX + 0.66, TZ + 0.48, TZ + 0.54),
                             "W": (TX - 0.66, TX - 0.6, TZ - 0.54, TZ + 0.54), "E": (TX + 0.6, TX + 0.66, TZ - 0.54, TZ + 0.54)}.items():
    box("CellarFrame" + nm, x0, x1, FLOOR_TOP, FLOOR_TOP + 0.045, z0, z1, "iron")
for k, ang_b in enumerate((32.0, -32.0)):
    boxes.append(("CellarBoard%d" % k, (1.5, 0.04, 0.16), (TX, FLOOR_TOP + 0.055 + 0.01 * k, TZ), "timber", ang_b))
box("CellarChain", TX - 0.05, TX + 0.05, FLOOR_TOP + 0.07, FLOOR_TOP + 0.12, TZ - 0.42, TZ + 0.42, "iron")
box("CellarLock", TX - 0.09, TX + 0.09, FLOOR_TOP + 0.07, FLOOR_TOP + 0.2, TZ + 0.08, TZ + 0.2, "iron")


# ---- write the scene
def f(v):
    return ("%.4f" % v).rstrip("0").rstrip(".") if v != int(v) else str(int(v))


MATS = {
    "dais": ("StandardMaterial3D", ['albedo_color = Color(0.68, 0.55, 0.46, 1)', 'albedo_texture = ExtResource("1_planks")',
                                    'roughness = 0.86', 'uv1_scale = Vector3(0.5, 0.5, 0.5)', 'uv1_triplanar = true',
                                    'uv1_world_triplanar = true', 'texture_filter = 5', 'resource_name = "guild_dais_wood"']),
    "ink": ("StandardMaterial3D", ['albedo_color = Color(0.17, 0.09, 0.12, 1)', 'roughness = 0.9', 'resource_name = "ink_trim"']),
    "timber": ("StandardMaterial3D", ['albedo_color = Color(0.25, 0.165, 0.11, 1)', 'roughness = 0.9', 'resource_name = "dark_timber"']),
    "door": ("StandardMaterial3D", ['albedo_color = Color(0.55, 0.40, 0.30, 1)', 'albedo_texture = ExtResource("1_planks")',
                                    'roughness = 0.88', 'uv1_scale = Vector3(0.5, 0.5, 0.5)', 'uv1_triplanar = true',
                                    'uv1_world_triplanar = true', 'texture_filter = 5', 'resource_name = "door_planks"']),
    "iron": ("StandardMaterial3D", ['albedo_color = Color(0.16, 0.155, 0.17, 1)', 'roughness = 0.6', 'resource_name = "black_iron"']),
}
MATS["timber_slope"] = MATS["timber"]

mesh_ids, lines_sub, lines_nodes = {}, [], []
for m, (typ, props) in MATS.items():
    if m == "timber_slope":
        continue
    lines_sub.append('[sub_resource type="%s" id="Mat_%s"]\n%s\n' % (typ, m, "\n".join(props)))
mat_id = {m: ("Mat_timber" if m == "timber_slope" else "Mat_" + m) for m in MATS}

for name, size, c, mat, *rot in boxes:
    key = (size, mat_id[mat])
    if key not in mesh_ids:
        mid = "Box_%d" % len(mesh_ids)
        mesh_ids[key] = mid
        lines_sub.append('[sub_resource type="BoxMesh" id="%s"]\nmaterial = SubResource("%s")\nsize = Vector3(%s, %s, %s)\n'
                         % (mid, mat_id[mat], f(size[0]), f(size[1]), f(size[2])))
    r = rot[0] if rot else 0.0
    if mat == "timber_slope":       # sloped along x: a rotation about z
        a = math.radians(r)
        basis = "%s, %s, 0, %s, %s, 0, 0, 0, 1" % (f(round(math.cos(a), 6)), f(round(-math.sin(a), 6)), f(round(math.sin(a), 6)), f(round(math.cos(a), 6)))
    elif r:
        a = math.radians(r)
        basis = "%s, 0, %s, 0, 1, 0, %s, 0, %s" % (f(round(math.cos(a), 6)), f(round(math.sin(a), 6)), f(round(-math.sin(a), 6)), f(round(math.cos(a), 6)))
    else:
        basis = "1, 0, 0, 0, 1, 0, 0, 0, 1"
    lines_nodes.append('[node name="%s" type="MeshInstance3D" parent="Meshes"]\ntransform = Transform3D(%s, %s, %s, %s)\nmesh = SubResource("%s")\n'
                       % (name, basis, f(c[0]), f(c[1]), f(c[2]), mesh_ids[key]))

shape_nodes = []
for name, kind, data, c in shapes:
    sid = "Shape_" + name
    if kind == "box":
        lines_sub.append('[sub_resource type="BoxShape3D" id="%s"]\nsize = Vector3(%s, %s, %s)\n' % (sid, f(data[0]), f(data[1]), f(data[2])))
    else:
        pts = ", ".join("%s, %s, %s" % (f(round(p[0], 4)), f(round(p[1], 4)), f(round(p[2], 4))) for p in data)
        lines_sub.append('[sub_resource type="ConvexPolygonShape3D" id="%s"]\npoints = PackedVector3Array(%s)\n' % (sid, pts))
    shape_nodes.append('[node name="%s" type="CollisionShape3D" parent="Body"]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, %s, %s, %s)\nshape = SubResource("%s")\n'
                       % (name, f(c[0]), f(c[1]), f(c[2]), sid))

head = ('[gd_scene load_steps=%d format=3]\n\n[ext_resource type="Texture2D" path="res://assets/environment/hall/planks_ink_2m.png" id="1_planks"]\n\n'
        % (len(lines_sub) + 2))
body = ('[node name="GuildDais" type="Node3D"]\nmetadata/_note = "Generated by tools/tavern/make_guild_dais.py (tavern rebuild 2026-11-29, layout C2). Edit the script, not this file."\n\n'
        '[node name="Meshes" type="Node3D" parent="."]\n\n' + "\n".join(lines_nodes) +
        '\n[node name="Body" type="StaticBody3D" parent="."]\n\n' + "\n".join(shape_nodes))
text = head + "\n".join(lines_sub) + "\n" + body
os.makedirs(os.path.dirname(OUT), exist_ok=True)
with open(OUT, "wb") as fh:
    fh.write(text.encode("utf-8"))
print("wrote %s: %d meshes (%d distinct), %d collision shapes" % (OUT, len(boxes), len(mesh_ids), len(shapes)))
