# make_second_floor.py — writes scenes/game/SecondFloor.tscn: the hall's second floor as grey boxes (14_TAVERN_UPGRADES.md
# §2c, step 1 of §9; Raphael 2026-12-03 "There's time. Let's build it."), in hall coordinates, instanced at the origin
# under MainTavern's TavernNavigation/Architecture.
#
#   Always there (you see it from the hall): the second flight up the west wall from the landing (2.0 m) to the floor
#     (4.15 m), its rail, and three posts. The sheet had four: its two middle ones stood in the fireside's way in and in
#     the stage's aisle. These stand in the dais' railing, between two stage tables (a spot nobody can walk through)
#     and against the front wall.
#   Fading (under Upper; scripts/game/second_floor.gd fades it as you climb): the floor along the west wall (x -5..-1,
#     z -14.4..4.4), the wall above the hall's, the walk's railing, three rooms, five bunks, three lamps.
#   Body: floor, flight and tall unseen walls along every open edge; not in the baked navmesh (bake_tavern_navmesh.gd
#     leaves it out): nobody but the player comes up yet. PostsBody: the posts and the flight's low end, which are.
# python tools/tavern/make_second_floor.py   (run from the project root)
import math
import os

OUT = "scenes/game/SecondFloor.tscn"
TOP, THICK = 4.15, 0.2
X_W, X_E = -4.84, -1.0
Z_N, Z_S = -14.4, 4.4
WALK_X = -2.4                      # rooms from the wall to here, the walk from here to X_E
LAND_TOP, LAND_Z = 2.0, -17.45     # the landing (make_guild_dais.py)
FL_X = (-4.84, -3.7)               # the flight's two sides
STEPS = 12
GUARD = 2.4                        # unseen walls along the edges (a jump lifts the feet 1.0 m)

boxes, shapes = [], []             # (parent, name, size, centre, mat, rot_x_deg), (name, kind, data, centre)


def box(name, x0, x1, y0, y1, z0, z1, mat, parent="Upper", solid=False, rx=0.0):
    size = tuple(round(v, 4) for v in (x1 - x0, y1 - y0, z1 - z0))
    c = tuple(round(v, 4) for v in ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2))
    boxes.append((parent, name, size, c, mat, rx))
    if solid:
        shapes.append((name + "Col", "box", size, c))


def wall(name, x0, x1, y0, y1, z0, z1):
    shapes.append((name, "box", tuple(round(v, 4) for v in (x1 - x0, y1 - y0, z1 - z0)),
                   tuple(round(v, 4) for v in ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2))))


def convex(name, pts):
    shapes.append((name, "convex", pts, (0, 0, 0)))


# ---- the second flight (always there)
run = Z_N - LAND_Z
rise = TOP - LAND_TOP
tread, riser = run / STEPS, rise / STEPS
for i in range(STEPS):
    z0 = LAND_Z + tread * i
    y = LAND_TOP + riser * (i + 1)
    box("Tread%d" % (i + 1), FL_X[0], FL_X[1] - 0.06, y - 0.06, y, z0 - 0.03, z0 + tread, "dais", "Flight")
L, ang = math.hypot(run, rise), math.degrees(math.atan2(rise, run))
mid = lambda dy: (LAND_TOP + rise / 2 + dy, LAND_Z + run / 2)
for nm, x, dy, h, w, ex in (("StringerE", FL_X[1] - 0.03, -0.12, 0.26, 0.07, 0.0), ("StringerW", FL_X[0] + 0.04, -0.12, 0.26, 0.07, 0.0),
                            ("Rail", FL_X[1] - 0.03, 0.95, 0.08, 0.09, 0.1)):
    y, z = mid(dy)
    boxes.append(("Flight", "Flight" + nm, (w, h, round(L + ex, 4)), (x, round(y, 4), round(z, 4)), "timber", -ang))
for k, t in enumerate((0.0, 0.33, 0.67)):
    z, y = LAND_Z + run * t + 0.04, LAND_TOP + rise * t
    box("FlightPost%d" % k, FL_X[1] - 0.075, FL_X[1] + 0.015, y, y + 1.0, z - 0.045, z + 0.045, "timber", "Flight")
ramp = lambda z: LAND_TOP + rise * (z - LAND_Z) / run
A, B = LAND_Z - 0.02, Z_N
convex("FlightRamp", [(x, y, z) for x in FL_X for (y, z) in ((ramp(A), A), (TOP, B), (ramp(A) - 0.3, A), (TOP - 0.3, B))])
convex("FlightGuard", [(x, y, z) for x in (FL_X[1] - 0.06, FL_X[1] + 0.1) for (y, z) in ((ramp(A), A), (TOP, B), (ramp(A) + GUARD, A), (TOP + GUARD, B))])
wall("FlightWall", -5.0, FL_X[0], LAND_TOP, TOP + GUARD, LAND_Z, Z_N)
# under the flight's low end nobody can walk (head room under 1.7 m): an unseen block from the dais up
low_end = LAND_Z + run * 0.36
convex("FlightUnder", [(x, y, z) for x in FL_X for (y, z) in ((0.7, LAND_Z), (0.7, low_end), (ramp(LAND_Z) - 0.3, LAND_Z), (ramp(low_end) - 0.3, low_end))])
# the landing's east edge, where the first flight's rail ends (a fall from 2 m)
wall("LandingGuard", -3.8, -3.7, LAND_TOP, LAND_TOP + GUARD, -17.9, LAND_Z)

# ---- three posts (always there), a brace to the edge beam on each
POSTS = {"N": (-1.06, -14.32), "Mid": (-1.9, -3.6), "S": (-1.06, 4.32)}
LAMPS = (-13.3, -8.2, -2.9, 2.2)   # along the rooms
for nm, (PX, z) in POSTS.items():
    foot = 0.7 if nm == "N" else 0.1
    box("Post" + nm, PX - 0.11, PX + 0.11, foot, TOP - THICK, z - 0.11, z + 0.11, "timber", "Posts", solid=True)
    box("PostFoot" + nm, PX - 0.16, PX + 0.16, foot, foot + 0.14, z - 0.16, z + 0.16, "timber", "Posts")

# ---- the floor (fades)
box("Boards", X_W, X_E, TOP - THICK, TOP, Z_N, Z_S, "boards", solid=True)
box("EdgeBeamE", X_E - 0.14, X_E + 0.04, TOP - 0.36, TOP + 0.02, Z_N, Z_S, "dark")
box("EdgeBeamN", FL_X[1], X_E, TOP - 0.36, TOP + 0.02, Z_N - 0.04, Z_N + 0.12, "dark")
box("EdgeBeamS", X_W, X_E, TOP - 0.36, TOP + 0.02, Z_S - 0.12, Z_S + 0.04, "dark")
# the wall above the hall's, with a post every 2 m like the hall's bays
box("UpperWall", -5.0, X_W, TOP - 0.15, TOP + 2.3, Z_N, Z_S, "plaster", solid=True)
box("UpperWallTop", -5.02, X_W + 0.1, TOP + 2.2, TOP + 2.36, Z_N, Z_S, "dark")
n = 9
for k in range(n + 1):
    z = Z_N + (Z_S - Z_N) * k / n
    box("UpperStud%d" % k, X_W, X_W + 0.07, TOP, TOP + 2.2, z - 0.06, z + 0.06, "dark")

# ---- the walk's railing: posts every ~1.2 m, a top rail, a mid rail (east edge, then the two short ends)
def railing(tag, a, b, axis, at):
    cnt = max(2, int(round((b - a) / 1.25)) + 1)
    for k in range(cnt):
        p = a + (b - a) * k / (cnt - 1)
        x, z = (at, p) if axis == "z" else (p, at)
        box("Rail%sPost%d" % (tag, k), x - 0.045, x + 0.045, TOP, TOP + 0.95, z - 0.045, z + 0.045, "dark")
    for nm, y0, y1, w in (("Top", 0.91, 0.99, 0.055), ("Mid", 0.46, 0.51, 0.025), ("Low", 0.12, 0.16, 0.025)):
        if axis == "z":
            box("Rail%s%s" % (tag, nm), at - w, at + w, TOP + y0, TOP + y1, a - 0.05, b + 0.05, "dark")
        else:
            box("Rail%s%s" % (tag, nm), a - 0.05, b + 0.05, TOP + y0, TOP + y1, at - w, at + w, "dark")


railing("E", Z_N + 0.08, Z_S - 0.08, "z", X_E - 0.06)
railing("N", FL_X[1] + 0.1, X_E - 0.06, "x", Z_N + 0.08)
railing("S", WALK_X, X_E - 0.06, "x", Z_S - 0.08)
wall("GuardE", X_E - 0.1, X_E + 0.1, TOP, TOP + GUARD, Z_N - 0.1, Z_S + 0.1)
wall("GuardN", FL_X[1], X_E, TOP, TOP + GUARD, Z_N - 0.1, Z_N + 0.1)
wall("GuardS", X_W, X_E, TOP, TOP + GUARD, Z_S - 0.1, Z_S + 0.1)

# ---- three rooms: low cut-away partitions, a way in from the walk, a bed and a chest; then five bunks
#      (the stair's head is the first 1.9 m; the chimney comes up between rooms 1 and 2 and warms both)
R = [-12.4, -9.3, -6.0, -2.9]
PH = 1.1
box("ChimneyUp", X_W, -4.19, TOP, TOP + 2.36, -9.95, -8.64, "room", solid=True)
for k, z in enumerate(R):
    box("Fin%d" % k, X_W, WALK_X, TOP, TOP + PH, z - 0.05, z + 0.05, "room", solid=True)
for k in range(3):
    a, b = R[k] + 0.05, R[k + 1] - 0.05
    door0 = (a + b) / 2 - 0.65
    box("Front%da" % k, WALK_X - 0.1, WALK_X, TOP, TOP + PH, a, door0, "room", solid=True)
    box("Front%db" % k, WALK_X - 0.1, WALK_X, TOP, TOP + PH, door0 + 1.3, b, "room", solid=True)
for k, (z, side) in enumerate([(R[0] + 0.62, 1), (R[2] - 0.62, 1), (R[3] - 0.62, 1)]):
    box("Bed%d" % k, X_W + 0.15, X_W + 2.05, TOP, TOP + 0.42, z - 0.45, z + 0.45, "bed", solid=True)
    box("Pillow%d" % k, X_W + 0.2, X_W + 0.6, TOP + 0.42, TOP + 0.54, z - 0.3, z + 0.3, "linen")
    box("Blanket%d" % k, X_W + 0.95, X_W + 2.06, TOP + 0.4, TOP + 0.46, z - 0.47, z + 0.47, "cloth")
for k, z in enumerate((R[1] - 0.45, R[1] + 0.55, R[2] + 0.55)):
    box("Chest%d" % k, -3.2, -2.65, TOP, TOP + 0.45, z - 0.28, z + 0.28, "bed", solid=True)
for k in range(5):
    z = R[3] + 1.0 + 1.35 * k
    box("Bunk%d" % k, X_W + 0.1, X_W + 2.0, TOP, TOP + 0.4, z - 0.4, z + 0.4, "bed", solid=True)
    box("BunkPillow%d" % k, X_W + 0.15, X_W + 0.5, TOP + 0.4, TOP + 0.5, z - 0.27, z + 0.27, "linen")
    box("BunkBlanket%d" % k, X_W + 0.85, X_W + 2.01, TOP + 0.38, TOP + 0.44, z - 0.42, z + 0.42, "cloth")
for k, z in enumerate(LAMPS):
    box("LampArm%d" % k, X_W, X_W + 1.5, TOP + 2.02, TOP + 2.07, z - 0.025, z + 0.025, "dark")
    box("LampBox%d" % k, X_W + 1.4, X_W + 1.6, TOP + 1.72, TOP + 2.02, z - 0.1, z + 0.1, "glow")

# ---- a lamp that always burns on the landing, so the stair reads from the hall and you see yourself climb
box("StairLampArm", X_W, X_W + 0.42, 3.5, 3.54, -17.72, -17.68, "timber", "Flight")
box("StairLampBox", X_W + 0.3, X_W + 0.48, 3.22, 3.5, -17.79, -17.61, "lamp", "Flight")

# ---- where you lean: spots along the railing
LEANS = [("LeanNorth", -10.6), ("LeanMiddle", -4.6), ("LeanSouth", 1.6)]


# ---- write the scene
def f(v):
    return ("%.4f" % v).rstrip("0").rstrip(".") if v != int(v) else str(int(v))


SHADED = {"boards": ("0.6, 0.49, 0.41", True), "dark": ("0.25, 0.165, 0.11", False), "plaster": ("0.5, 0.46, 0.4", False),
          "room": ("0.47, 0.46, 0.45", False), "bed": ("0.36, 0.35, 0.35", False), "linen": ("0.78, 0.76, 0.72", False),
          "cloth": ("0.42, 0.18, 0.16", False), "glow": ("1, 0.8, 0.45", False)}
sub, nodes, ids = [], [], {}
for m, (c, planks) in SHADED.items():
    sub.append('[sub_resource type="ShaderMaterial" id="Mat_%s"]\nresource_name = "upstairs_%s"\nrender_priority = 0\nshader = ExtResource("2_fade")\n'
               'shader_parameter/tint = Color(%s, 1)\n%sshader_parameter/plank_scale = 0.5\nshader_parameter/reveal = 0.0\n'
               'shader_parameter/glow = %s\nshader_parameter/sweep = 0.9\nshader_parameter/from_z = %s\nshader_parameter/length_z = %s\n'
               % (m, m, c, 'shader_parameter/planks = ExtResource("1_planks")\n' if planks else "", "1.6" if m == "glow" else "0.0", f(Z_N), f(Z_S - Z_N)))
sub.append('[sub_resource type="StandardMaterial3D" id="Mat_dais"]\nresource_name = "guild_dais_wood"\nalbedo_color = Color(0.68, 0.55, 0.46, 1)\n'
           'albedo_texture = ExtResource("1_planks")\nroughness = 0.86\nuv1_scale = Vector3(0.5, 0.5, 0.5)\nuv1_triplanar = true\n'
           'uv1_world_triplanar = true\ntexture_filter = 5\n')
sub.append('[sub_resource type="StandardMaterial3D" id="Mat_timber"]\nresource_name = "dark_timber"\nalbedo_color = Color(0.25, 0.165, 0.11, 1)\nroughness = 0.9\n')
sub.append('[sub_resource type="StandardMaterial3D" id="Mat_lamp"]\nresource_name = "stair_lamp"\nalbedo_color = Color(1, 0.8, 0.45, 1)\nemission_enabled = true\nemission = Color(1, 0.72, 0.36, 1)\nemission_energy_multiplier = 1.6\n')
sub.append('[sub_resource type="ShaderMaterial" id="Mat_dim"]\nrender_priority = 20\nshader = ExtResource("3_dim")\nshader_parameter/amount = 0.0\n'
           'shader_parameter/player = Vector3(0, 0, 0)\nshader_parameter/clear_in = 1.2\nshader_parameter/clear_out = 3.0\n')
sub.append('[sub_resource type="QuadMesh" id="Mesh_dim"]\nmaterial = SubResource("Mat_dim")\nsize = Vector2(2, 2)\n')
for parent, name, size, c, mat, rx in boxes:
    key = (size, mat)
    if key not in ids:
        ids[key] = "Box_%d" % len(ids)
        sub.append('[sub_resource type="BoxMesh" id="%s"]\nmaterial = SubResource("Mat_%s")\nsize = Vector3(%s)\n' % (ids[key], mat, ", ".join(f(v) for v in size)))
    basis = "1, 0, 0, 0, 1, 0, 0, 0, 1"
    if rx:
        a = math.radians(rx)
        basis = "1, 0, 0, 0, %s, %s, 0, %s, %s" % tuple(f(round(v, 6)) for v in (math.cos(a), -math.sin(a), math.sin(a), math.cos(a)))
    nodes.append('[node name="%s" type="MeshInstance3D" parent="%s"]\ntransform = Transform3D(%s, %s)\n%smesh = SubResource("%s")\n'
                 % (name, parent, basis, ", ".join(f(v) for v in c), "cast_shadow = 0\n" if parent == "Upper" else "", ids[key]))
col = []
for name, kind, data, c in shapes:
    sid = "Shape_" + name
    if kind == "box":
        sub.append('[sub_resource type="BoxShape3D" id="%s"]\nsize = Vector3(%s)\n' % (sid, ", ".join(f(v) for v in data)))
    else:
        sub.append('[sub_resource type="ConvexPolygonShape3D" id="%s"]\npoints = PackedVector3Array(%s)\n' % (sid, ", ".join(f(round(v, 4)) for p in data for v in p)))
    col.append((name.startswith("Post") or name == "FlightUnder", '[node name="%s" type="CollisionShape3D" parent="Body"]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, %s)\nshape = SubResource("%s")\n' % (name, ", ".join(f(v) for v in c), sid)))
sub.append('[sub_resource type="BoxShape3D" id="Shape_lean"]\nsize = Vector3(1.4, 2.2, 2.4)\n')

out = ['[gd_scene load_steps=%d format=3]\n' % (len(sub) + 6),
       '[ext_resource type="Texture2D" path="res://assets/environment/hall/planks_ink_2m.png" id="1_planks"]',
       '[ext_resource type="Shader" path="res://assets/shaders/hall_upstairs.gdshader" id="2_fade"]',
       '[ext_resource type="Shader" path="res://assets/shaders/hall_dim.gdshader" id="3_dim"]',
       '[ext_resource type="Script" path="res://scripts/game/second_floor.gd" id="4_script"]',
       '[ext_resource type="PackedScene" path="res://scenes/game/FloorRuneCue.tscn" id="5_cue"]\n']
out += sub
out += ['[node name="SecondFloor" type="Node3D"]\nscript = ExtResource("4_script")\nmetadata/_note = "Generated by tools/tavern/make_second_floor.py. Edit the script, not this file."\n',
        '[node name="Flight" type="Node3D" parent="."]\n', '[node name="Posts" type="Node3D" parent="."]\n',
        '[node name="Upper" type="Node3D" parent="."]\nvisible = false\n']
out += nodes
for k, z in enumerate(LAMPS):
    out.append('[node name="Lamp%d" type="OmniLight3D" parent="Upper"]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, %s, %s, %s)\n'
               'light_color = Color(1, 0.72, 0.42, 1)\nlight_energy = 0.0\nomni_range = 5.6\nomni_attenuation = 1.0\nmetadata/base_energy = 2.2\n'
               % (k, f(-2.0), f(TOP + 1.8), f(z + 0.6)))   # its light over the walk, so the side of you the camera sees is lit
out.append('[node name="Dim" type="MeshInstance3D" parent="."]\nvisible = false\ncast_shadow = 0\nextra_cull_margin = 16384.0\nmesh = SubResource("Mesh_dim")\n')
out.append('[node name="StairLamp" type="OmniLight3D" parent="Flight"]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, %s, 3.36, -17.7)\n'
           'light_color = Color(1, 0.72, 0.42, 1)\nlight_energy = 1.1\nomni_range = 4.2\nomni_attenuation = 1.1\n' % f(X_W + 0.6))
out.append('[node name="Body" type="StaticBody3D" parent="."]\n')
out += [c for low, c in col if not low]
out.append('[node name="PostsBody" type="StaticBody3D" parent="."]\n')      # what people downstairs walk round: baked
out += [c.replace('parent="Body"', 'parent="PostsBody"') for low, c in col if low]
for nm, z in LEANS:
    out.append('[node name="%s" type="Area3D" parent="." groups=["second_floor_lean"]]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -1.7, %s, %s)\n' % (nm, f(TOP + 1.1), f(z)))
    out.append('[node name="Shape" type="CollisionShape3D" parent="%s"]\nshape = SubResource("Shape_lean")\n' % nm)
    out.append('[node name="%sCue" parent="." instance=ExtResource("5_cue")]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -1.7, %s, %s)\nzone_path = NodePath("../%s")\n' % (nm, f(TOP + 0.012), f(z), nm))
with open(OUT, "wb") as fh:
    fh.write("\n".join(out).encode("utf-8"))
print("wrote %s: %d meshes (%d distinct), %d shapes" % (OUT, len(boxes), len(ids), len(shapes)))
