"""The hall's yard: the piece of ground outside the guild hall's front door (MainTavern's east wall, 2026-12-03).

  python tools/tavern/gen_hall_yard.py        (from the project root, or anywhere)

Writes assets/environment/custom/hall_yard.gltf + .bin (meshes named as the town's, so exterior_look.gd's ground
materials fit them: `terrain` = grass, `terrain_paths` = the town's cobbles, as outside the tavern's door) and scenes/game/HallYard.tscn (the ground, the stone
step, the town kit's plants, a lamp post as on the square, the daylight). World coordinates are MainTavern's: the scene
is instanced at the origin under Architecture. The floor to walk on is MainTavern's FloorEntrance collider (top
y -0.332, x 15.22..19.22, z -1.8..4.2); nothing here collides.
"""
import math
import os
import random
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..")).replace("\\", "/") + "/"
sys.path.insert(0, os.path.join(HERE, "..", "exterior"))
import terrain_v2 as V                                                          # noqa: E402

TOP = -0.335                 # the ground, just under the porch collider's top (-0.332)
C = (16.3, 1.5)              # the blob's middle (x, z); its west half lies under the hall's floor
RX, RZ = 4.9, 6.3
DOOR = (15.0, 1.2)
N = 112
# (fraction of the outline, drop below TOP): the flat top, a rounded lip, the earth under it
PROFILE = [(0.0, 0), (0.15, 0), (0.3, 0), (0.45, 0), (0.6, 0), (0.72, 0), (0.82, 0), (0.9, 0.0), (0.95, 0.015), (0.985, 0.06),
           (1.0, 0.16), (0.995, 0.34), (0.965, 0.58), (0.90, 0.80)]


def outline(a):
    """The blob's radius along angle `a`: an ellipse with a ragged edge."""
    e = 1.0 / math.sqrt((math.cos(a) / RX) ** 2 + (math.sin(a) / RZ) ** 2)
    return e * (1.0 + 0.045 * math.sin(3 * a + 0.7) + 0.03 * math.sin(5 * a + 2.1) + 0.016 * math.sin(11 * a + 0.4)
                + 0.010 * math.sin(19 * a + 1.9))


def path_dist(x, z):
    return min(math.hypot(x - p[0], z - p[1]) for p in PATH)


def bump(x, z):
    """Soft hollows away from the door and the path (3 cm at most: the collider under it is flat)."""
    k = max(0.0, min(1.0, (path_dist(x, z) - 1.0) / 1.2))
    return 0.028 * k * (math.sin(1.7 * x + 0.6 * z) + math.sin(1.1 * z - 0.9 * x + 1.3)) * 0.5


def bez(p, t):
    u = 1 - t
    return tuple(u ** 3 * p[0][k] + 3 * u * u * t * p[1][k] + 3 * u * t * t * p[2][k] + t ** 3 * p[3][k] for k in (0, 1))


CTRL = [(DOOR[0] + 0.05, DOOR[1]), (17.4, 1.15), (18.9, 1.5), (21.9, 3.4)]      # the path: straight out, then toward the road
PATH = [bez(CTRL, i / 60.0) for i in range(61)]


def frac(x, z):
    a = math.atan2(z - C[1], x - C[0])
    return math.hypot(x - C[0], z - C[1]) / outline(a)


def ground(x, z):
    """The ground's height at (x, z) on the top and the lip (frac <= 1)."""
    f = frac(x, z)
    drop = 0.0
    for (f0, d0), (f1, d1) in zip(PROFILE, PROFILE[1:]):
        if f0 <= f <= f1 and f1 > f0:
            drop = d0 + (d1 - d0) * (f - f0) / (f1 - f0)
            break
    return TOP + bump(x, z) - drop


def smooth(m):
    """Vertex normals from the faces (shared vertices)."""
    acc = [[0.0, 0.0, 0.0] for _ in m.pos]
    for i in range(0, len(m.idx), 3):
        a, b, c = (m.pos[k] for k in m.idx[i:i + 3])
        u = [b[k] - a[k] for k in range(3)]
        v = [c[k] - a[k] for k in range(3)]
        n = (u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0])
        for k in m.idx[i:i + 3]:
            for q in range(3):
                acc[k][q] += n[q]
    for k, n in enumerate(acc):
        L = math.sqrt(sum(q * q for q in n)) or 1.0
        m.nrm[k] = tuple(q / L for q in n)


def build_ground():
    m = V.Mesh("terrain", "grass")
    m.vert((C[0], TOP + bump(*C), C[1]))
    rings = []
    for f, drop in PROFILE[1:]:
        ring = []
        for i in range(N):
            a = math.tau * i / N
            r = outline(a) * f
            x, z = C[0] + r * math.cos(a), C[1] + r * math.sin(a)
            ring.append(m.vert((x, TOP + (bump(x, z) if drop < 0.3 else 0.0) - drop, z)))
        rings.append(ring)
    for i in range(N):
        j = (i + 1) % N
        m.idx += [0, rings[0][j], rings[0][i]]
        for a, b in zip(rings, rings[1:]):
            m.idx += [a[i], a[j], b[j], a[i], b[j], b[i]]
    smooth(m)
    return m


def build_path():
    m = V.Mesh("terrain_paths", "cobble")
    rows = []
    pts = [p for p in PATH if frac(*p) <= 1.08]
    for k, p in enumerate(pts):
        q0, q1 = PATH[max(0, k - 1)], PATH[min(len(PATH) - 1, k + 1)]
        tx, tz = q1[0] - q0[0], q1[1] - q0[1]
        L = math.hypot(tx, tz)
        nx, nz = -tz / L, tx / L                       # to the south side of the path
        hw = 1.30 + 0.12 * math.sin(k * 0.21)
        row = []
        for s in range(9):
            t = s / 8.0
            x, z = p[0] + nx * hw * (2 * t - 1), p[1] + nz * hw * (2 * t - 1)
            f = frac(x, z)
            if f > 0.99:                               # past the lip: pulled back onto it, so no stone hangs in the air
                x, z = C[0] + (x - C[0]) * 0.99 / f, C[1] + (z - C[1]) * 0.99 / f
            y = ground(x, z)
            row.append(m.vert((x, y + 0.014, z), (0, 1, 0), (t, k * 0.1)))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for s in range(8):
            m.idx += [a[s], a[s + 1], b[s + 1], a[s], b[s + 1], b[s]]
    smooth(m)
    if m.nrm[0][1] < 0:
        m.idx = [k for i in range(0, len(m.idx), 3) for k in (m.idx[i], m.idx[i + 2], m.idx[i + 1])]
        smooth(m)
    return m


def build_step():
    m = V.Mesh("yard_step", "stone")
    for x0, x1, z0, z1, top in ((15.12, 15.56, 0.05, 2.35, -0.14), (15.52, 15.92, 0.2, 2.2, -0.255)):
        a, b = -0.6, top
        e = 0.03                                        # a small chamfer, so the edge catches the light
        m.face([(x0, b, z0 + e), (x0, b, z1 - e), (x1 - e, b, z1 - e), (x1 - e, b, z0 + e)])
        m.face([(x1 - e, b, z0 + e), (x1 - e, b, z1 - e), (x1, b - e, z1 - e), (x1, b - e, z0 + e)])
        m.face([(x1, b - e, z0 + e), (x1, b - e, z1 - e), (x1, a, z1 - e), (x1, a, z0 + e)])
        m.face([(x0, b, z1 - e), (x0, b - e, z1), (x1 - e, b - e, z1), (x1 - e, b, z1 - e)])
        m.face([(x0, b - e, z1), (x0, a, z1), (x1, a, z1), (x1 - e, b - e, z1)])
        m.face([(x0, b, z0 + e), (x1 - e, b, z0 + e), (x1 - e, b - e, z0), (x0, b - e, z0)])
    return m


PLANTS = [  # piece, x, z, scale, yaw: round the rim and at the wall's foot, off the path and out of the door's sight line
    ("Bush_Common", 16.2, -3.3, 0.55, 0.4), ("Fern_1", 17.6, -3.5, 0.55, 1.2), ("Grass_Wispy_Tall", 15.6, -2.3, 0.5, 2.0),
    ("Rock_Medium_2", 19.6, -2.2, 0.30, 0.6), ("Grass_Wispy_Tall", 19.0, -2.7, 0.55, 0.1), ("Grass_Wispy_Tall", 20.1, -1.0, 0.45, 3.0),
    ("Fern_1", 20.2, 0.2, 0.4, 0.5), ("Rock_Medium_1", 19.9, 5.0, 0.22, 2.2), ("Plant_1_Big", 19.0, 5.2, 0.32, 0.9),
    ("Grass_Wispy_Tall", 17.9, 5.6, 0.5, 1.7), ("Bush_Common", 16.4, 6.1, 0.5, 2.6), ("Fern_1", 15.3, 5.5, 0.5, 4.0),
    ("Grass_Wispy_Tall", 13.6, 5.4, 0.5, 5.0), ("Rock_Medium_3", 14.3, 6.2, 0.2, 1.0), ("Grass_Wispy_Tall", 15.5, 3.5, 0.4, 0.8),
    ("Grass_Wispy_Tall", 15.5, -0.6, 0.3, 4.4),
]
LAMP = (16.3, -1.1)          # beside the door, north of the path (south of it the post hides a door leaf on screen)
NK = "res://assets/environment/nature_kit/"


def xf(x, y, z, s=1.0, yaw=0.0):
    c, n = math.cos(yaw) * s, math.sin(yaw) * s
    return "Transform3D(%s)" % ", ".join("%g" % round(v, 5) for v in (c, 0, n, 0, s, 0, -n, 0, c, x, y, z))


def write_scene():
    pieces = sorted({p[0] for p in PLANTS})
    out = ["[gd_scene load_steps=%d format=3]" % (2 + len(pieces) + 11), ""]
    out.append('[ext_resource type="Script" path="res://scripts/game/hall_yard.gd" id="1_yard"]')
    out.append('[ext_resource type="PackedScene" path="res://assets/environment/custom/hall_yard.gltf" id="2_ground"]')
    for i, p in enumerate(pieces):
        out.append('[ext_resource type="PackedScene" path="%s%s.gltf" id="p_%d"]' % (NK, p, i))
    out += ["",
            '[sub_resource type="StandardMaterial3D" id="wood"]\nalbedo_color = Color(0.14, 0.1, 0.07, 1)\nroughness = 0.9\n',
            '[sub_resource type="StandardMaterial3D" id="iron"]\nalbedo_color = Color(0.08, 0.075, 0.07, 1)\nroughness = 0.7\n',
            '[sub_resource type="StandardMaterial3D" id="glass"]\nalbedo_color = Color(1, 0.7, 0.4, 1)\nemission_enabled = true\nemission = Color(1, 0.7, 0.4, 1)\nemission_energy_multiplier = 2.4\n',
            '[sub_resource type="BoxMesh" id="post"]\nmaterial = SubResource("wood")\nsize = Vector3(0.12, 2.5, 0.12)\n',
            '[sub_resource type="BoxMesh" id="arm"]\nmaterial = SubResource("iron")\nsize = Vector3(0.06, 0.06, 0.5)\n',
            '[sub_resource type="BoxMesh" id="lit"]\nmaterial = SubResource("glass")\nsize = Vector3(0.17, 0.24, 0.17)\n',
            '[sub_resource type="CylinderMesh" id="cap"]\nmaterial = SubResource("iron")\ntop_radius = 0.03\nbottom_radius = 0.14\nheight = 0.08\nradial_segments = 8\n',
            '[sub_resource type="CylinderMesh" id="base"]\nmaterial = SubResource("iron")\ntop_radius = 0.11\nbottom_radius = 0.09\nheight = 0.04\nradial_segments = 8\n']
    out[0] = "[gd_scene load_steps=%d format=3]" % (1 + 2 + len(pieces) + 8)
    out += ['[node name="HallYard" type="Node3D"]', 'script = ExtResource("1_yard")', "",
            '[node name="Ground" parent="." instance=ExtResource("2_ground")]', "",
            '[node name="Forest" type="Node3D" parent="."]', ""]
    for i, (p, x, z, s, yaw) in enumerate(PLANTS):
        y = ground(x, z) - 0.03
        out += ['[node name="%s_%d" parent="Forest" groups=["nature_kit"] instance=ExtResource("p_%d")]' % (p, i, pieces.index(p)),
                "transform = " + xf(x, y, z, s, yaw), ""]
    lx, lz = LAMP
    ly = ground(lx, lz)
    out += ['[node name="LampPost" type="Node3D" parent="."]', "transform = " + xf(lx, ly, lz), "",
            '[node name="Post" type="MeshInstance3D" parent="LampPost"]', "transform = " + xf(0, 1.25, 0), 'mesh = SubResource("post")', "",
            '[node name="Arm" type="MeshInstance3D" parent="LampPost"]', "transform = " + xf(0, 2.42, 0.22), 'mesh = SubResource("arm")', "",
            '[node name="Glass" type="MeshInstance3D" parent="LampPost" groups=["tavern_candle_flame"]]', "transform = " + xf(0, 2.13, 0.42), "cast_shadow = 0", 'mesh = SubResource("lit")', "",
            '[node name="Cap" type="MeshInstance3D" parent="LampPost"]', "transform = " + xf(0, 2.29, 0.42), 'mesh = SubResource("cap")', "",
            '[node name="Base" type="MeshInstance3D" parent="LampPost"]', "transform = " + xf(0, 1.99, 0.42), 'mesh = SubResource("base")', "",
            '[node name="Light" type="OmniLight3D" parent="LampPost" groups=["tavern_candle"]]', "transform = " + xf(0.25, 1.95, 0.5),
            "visible = false", "light_color = Color(1, 0.66, 0.36, 1)", "light_energy = 1.2", "omni_range = 3.5", "metadata/base_energy = 1.2", "",
            # straight down on the yard, so little of it falls back over the low wall into the hall
            '[node name="Daylight" type="SpotLight3D" parent="." groups=["tavern_window"]]',
            "transform = Transform3D(1, 0, 0, 0, 0, 1, 0, -1, 0, 18.1, 6.4, 1.6)",
            "visible = false", "light_color = Color(1, 0.95, 0.85, 1)", "light_energy = 4.5", "spot_range = 9.5", "spot_attenuation = 0.5",
            "spot_angle = 34.0", "spot_angle_attenuation = 0.6", "metadata/base_energy = 4.5", ""]
    with open(ROOT + "scenes/game/HallYard.tscn", "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(out).rstrip("\n") + "\n")
    print("  HallYard.tscn          %d plants" % len(PLANTS))


if __name__ == "__main__":
    V.write_gltf("hall_yard", [build_ground(), build_path(), build_step()],
                 {"grass": V.plain((0.28, 0.37, 0.19)), "cobble": V.plain((0.42, 0.38, 0.34)), "stone": V.plain((0.115, 0.108, 0.10))})
    write_scene()
