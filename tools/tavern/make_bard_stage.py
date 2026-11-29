# make_bard_stage.py — writes scenes/game/BardStage.tscn: the bard's stage of the tavern rebuild (layout C2, Raphael
# 2026-11-29: "there also needs to be a stage for the bard to come in and play"), in hall coordinates (instanced at the
# origin under MainTavern's TavernNavigation/Architecture).
#   - a half-round platform against the west wall, centred at (STAGE_X, STAGE_Z), radius 2.2, top 0.45 (0.35 above
#     the floor), with a step ring round it (radius 2.55, top 0.275) and ink rims on both edges (the game draws no
#     outlines since 2026-11-29). The cylinders are whole: their west halves sit behind the full-height west wall,
#     which the camera never sees past;
#   - a collider that is a sloped half-frustum (floor at radius 2.85 up to the top at 2.2, about 29 degrees), so the
#     player walks up and the navmesh bakes the bard a way on (bard_npc.gd walks the navmesh to his spot);
#   - a red curtain of pleats on the west wall behind it;
#   - the bard's mark: a Marker3D in group bard_perform_point (bard.gd prefers it over bard.json's perform_spot),
#     facing the room (+x, yaw 90).
# python tools/tavern/make_bard_stage.py   (from the project root)
import math
import os

OUT = "scenes/game/BardStage.tscn"
STAGE_X, STAGE_Z = -5.0, -1.2
FLOOR = 0.1
TOP, R_TOP = 0.45, 2.2
STEP_TOP, R_STEP = 0.275, 2.55
R_FOOT = 2.85
CURTAIN = (-3.1, 0.7)          # z range on the west wall
CURTAIN_TOP = 2.35


def f(v):
    return ("%.4f" % v).rstrip("0").rstrip(".") if abs(v - round(v)) > 1e-9 else str(int(round(v)))


subs, nodes = [], []
subs.append('[sub_resource type="StandardMaterial3D" id="Mat_stage"]\nresource_name = "stage_wood"\nalbedo_color = Color(0.56, 0.42, 0.34, 1)\n'
            'albedo_texture = ExtResource("1_planks")\nroughness = 0.86\nuv1_scale = Vector3(0.5, 0.5, 0.5)\nuv1_triplanar = true\n'
            'uv1_world_triplanar = true\ntexture_filter = 5\n')
subs.append('[sub_resource type="StandardMaterial3D" id="Mat_ink"]\nresource_name = "ink_trim"\nalbedo_color = Color(0.17, 0.09, 0.12, 1)\nroughness = 0.9\n')
subs.append('[sub_resource type="StandardMaterial3D" id="Mat_cloth_a"]\nresource_name = "curtain_red"\nalbedo_color = Color(0.50, 0.10, 0.11, 1)\nroughness = 0.95\n')
subs.append('[sub_resource type="StandardMaterial3D" id="Mat_cloth_b"]\nresource_name = "curtain_red_dark"\nalbedo_color = Color(0.36, 0.06, 0.08, 1)\nroughness = 0.95\n')
subs.append('[sub_resource type="StandardMaterial3D" id="Mat_brass"]\nresource_name = "curtain_rod"\nalbedo_color = Color(0.55, 0.42, 0.22, 1)\nroughness = 0.5\n')


def cyl(name, r, y0, y1, mat, segs=40):
    sid = "Cyl_" + name
    subs.append('[sub_resource type="CylinderMesh" id="%s"]\nmaterial = SubResource("%s")\ntop_radius = %s\nbottom_radius = %s\nheight = %s\nradial_segments = %d\nrings = 1\n'
                % (sid, mat, f(r), f(r), f(y1 - y0), segs))
    nodes.append('[node name="%s" type="MeshInstance3D" parent="."]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, %s, %s, %s)\nmesh = SubResource("%s")\n'
                 % (name, f(STAGE_X), f((y0 + y1) / 2), f(STAGE_Z), sid))


cyl("StepRing", R_STEP, -0.05, STEP_TOP, "Mat_stage")
cyl("StepRim", R_STEP + 0.025, STEP_TOP - 0.035, STEP_TOP - 0.002, "Mat_ink")
cyl("Platform", R_TOP, -0.05, TOP, "Mat_stage")
cyl("PlatformRim", R_TOP + 0.025, TOP - 0.035, TOP - 0.002, "Mat_ink")

# the curtain: pleats alternating in depth and shade, a rod above
z0, z1 = CURTAIN
n = 15
w = (z1 - z0) / n
subs.append('[sub_resource type="BoxMesh" id="Box_pleat_a"]\nmaterial = SubResource("Mat_cloth_a")\nsize = Vector3(0.08, %s, %s)\n' % (f(CURTAIN_TOP - TOP), f(w * 1.05)))
subs.append('[sub_resource type="BoxMesh" id="Box_pleat_b"]\nmaterial = SubResource("Mat_cloth_b")\nsize = Vector3(0.06, %s, %s)\n' % (f(CURTAIN_TOP - TOP), f(w * 1.05)))
for i in range(n):
    z = z0 + w * (i + 0.5)
    deep = i % 2 == 0
    x = -4.78 + (0.07 if deep else 0.0)
    nodes.append('[node name="Pleat%d" type="MeshInstance3D" parent="."]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, %s, %s, %s)\nmesh = SubResource("%s")\n'
                 % (i + 1, f(x), f((TOP + CURTAIN_TOP) / 2), f(z), "Box_pleat_a" if deep else "Box_pleat_b"))
subs.append('[sub_resource type="BoxMesh" id="Box_rod"]\nmaterial = SubResource("Mat_brass")\nsize = Vector3(0.05, 0.05, %s)\n' % f(z1 - z0 + 0.3))
nodes.append('[node name="CurtainRod" type="MeshInstance3D" parent="."]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -4.72, %s, %s)\nmesh = SubResource("Box_rod")\n'
             % (f(CURTAIN_TOP + 0.04), f((z0 + z1) / 2)))

# the sloped collider: a half-frustum from the floor at R_FOOT to the top at R_TOP, toward +x (the room)
pts = []
for k in range(13):
    a = math.radians(-90 + 180 * k / 12)
    pts.append((STAGE_X + R_FOOT * math.cos(a), FLOOR, STAGE_Z + R_FOOT * math.sin(a)))
    pts.append((STAGE_X + R_TOP * math.cos(a), TOP, STAGE_Z + R_TOP * math.sin(a)))
pts.append((STAGE_X - 0.2, FLOOR, STAGE_Z - R_FOOT))
pts.append((STAGE_X - 0.2, FLOOR, STAGE_Z + R_FOOT))
subs.append('[sub_resource type="ConvexPolygonShape3D" id="Shape_stage"]\npoints = PackedVector3Array(%s)\n'
            % ", ".join("%s, %s, %s" % (f(round(p[0], 4)), f(round(p[1], 4)), f(round(p[2], 4))) for p in pts))
nodes.append('[node name="Body" type="StaticBody3D" parent="."]\n')
nodes.append('[node name="Shape" type="CollisionShape3D" parent="Body"]\nshape = SubResource("Shape_stage")\n')

# the bard's mark: on the stage, 1.4 m in from the wall (its 0.4 m ring on the baked navmesh), facing the room (yaw 90)
nodes.append('[node name="BardMark" type="Marker3D" parent="." groups=["bard_perform_point"]]\n'
             'transform = Transform3D(0, 0, 1, 0, 1, 0, -1, 0, 0, %s, %s, %s)\n' % (f(STAGE_X + 1.4), f(TOP), f(STAGE_Z)))

head = ('[gd_scene load_steps=%d format=3]\n\n[ext_resource type="Texture2D" path="res://assets/environment/hall/planks_ink_2m.png" id="1_planks"]\n\n'
        % (len(subs) + 2))
root = ('[node name="BardStage" type="Node3D"]\nmetadata/_note = "Generated by tools/tavern/make_bard_stage.py (tavern rebuild 2026-11-29, layout C2). Edit the script, not this file."\n\n')
text = head + "\n".join(subs) + "\n" + root + "\n".join(nodes)
with open(OUT, "wb") as fh:
    fh.write(text.encode("utf-8"))
print("wrote %s: %d sub-resources, %d nodes" % (OUT, len(subs), len(nodes)))
