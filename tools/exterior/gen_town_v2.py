"""Town v2: rewrites scenes/world/ExteriorWorld.tscn as the spread-out town (documentation/design/11_TOWN_LAYOUT_PLAN.md).

Input: the scene as it was before (git BASE_REV, or --from REV), so a re-run never stacks on its own output. Kept from
it: the environment, sun, camera, spawn point, tavern, its entrance zone, Scatter, Yard, the candles, the cat's stroll
(its parent moved to the new square). Added here: the Cemetery (Story 19.2), in its clearing. Dropped and rebuilt: Terrain, Village, Forest, Bounds,
Villagers, Props (the two brown boxes that were the farm plots). New: Farms, Landmarks, Backdrop, Dressing.
2026-12-24, toward "Town 2" (the redraw Raphael picked): our own firs, round trees, bushes and stones (town_kit,
build_town_pieces.py) instead of most of the nature kit; the terrace under the tavern (terrace.py); haystacks, beehives,
log piles, a landing and a boat; Dressing = the reeds, pebbles and grass as multimeshes and the chimneys that smoke.
Run terrain_v2.py first: pieces are seated by the fixture it writes (the same heights Test 9 checks).
Hand edits made to the rebuilt nodes after BASE_REV are lost on a re-run unless they are made here.
Usage: python tools/exterior/gen_town_v2.py [--dry]
"""
import json
import math
import os
import random
import re
import subprocess
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import town_v2_plan as T                                                       # noqa: E402

DRY = "--dry" in sys.argv
BASE_REV = sys.argv[sys.argv.index("--from") + 1] if "--from" in sys.argv else "93c38ff"
SCENE = T.ROOT + "scenes/world/ExteriorWorld.tscn"
CUSTOM = "res://assets/environment/custom/"
TK = CUSTOM + "town_kit/"
DRESSING = "res://scripts/world/town_dressing.gd"
PROPS = "res://assets/environment/hexagons/props/"
WATER_WHEEL = "res://scripts/world/water_wheel.gd"
FOUNTAIN_WATER = "res://scripts/world/fountain_water.gd"
VILLAGER = "res://scenes/npcs/Villager.tscn"
rng = random.Random(T.SEED + 20)
T.place_town()
placed = T.placed
HF = json.load(open(T.ROOT + "test/fixtures/exterior_heightfield.json", encoding="utf-8"))


def gy(x, z):
    """The ground as the fixture (and so Test 9) interpolates it."""
    fx, fz = (x - HF["x0"]) / HF["step"], (z - HF["z0"]) / HF["step"]
    i = min(max(int(math.floor(fx)), 0), HF["nx"] - 2)
    j = min(max(int(math.floor(fz)), 0), HF["nz"] - 2)
    tx, tz = min(max(fx - i, 0.0), 1.0), min(max(fz - j, 0.0), 1.0)
    H = HF["heights"]
    a = H[j][i] + (H[j][i + 1] - H[j][i]) * tx
    b = H[j + 1][i] + (H[j + 1][i + 1] - H[j + 1][i]) * tx
    return a + (b - a) * tz


# ================================================================ the base scene's blocks
src = subprocess.check_output(["git", "-C", T.ROOT, "show", BASE_REV + ":scenes/world/ExteriorWorld.tscn"]).decode("utf-8")
assert "\r\n" not in src, "CRLF scene"
parts = [x for x in re.split(r"(?m)^(?=\[)", src) if x]
# a multi-line value can hold a line that starts with "[": glue those back on
blocks = []
for x in parts[1:]:
    if re.match(r"\[(ext_resource|sub_resource|node|editable|connection)\b", x):
        blocks.append(x)
    else:
        blocks[-1] += x
head = parts[0]
assert head.startswith("[gd_scene")


def block_key(b):
    m = re.match(r'\[node name="([^"]+)"(?:[^\]]*?parent="([^"]*)")?', b)
    if not m:
        return None
    name, parent = m.group(1), m.group(2)
    return "." if parent is None else name if parent == "." else parent + "/" + name


def xf_of(b):
    m = re.search(r"transform = Transform3D\(([^)]*)\)", b)
    return [float(v) for v in m.group(1).split(",")] if m else None


DROP = ["Terrain", "Village", "Forest", "Bounds", "Villagers", "Props", "Farms", "Landmarks", "Backdrop", "Dressing"]
kept, dropped = [], 0
for b in blocks:
    k = block_key(b) if b.startswith("[node") else None
    if k and any(k == p or k.startswith(p + "/") for p in DROP):
        dropped += 1
        continue
    if b.startswith("[ext_resource") or b.startswith("[sub_resource"):
        kept.append(b)
        continue
    if k == "barrel2":                  # a lone barrel by the stream: it stays, in the tavern's yard since the terrace
        v = xf_of(b)
        v[9], v[11] = -14.4, 7.4
        v[10] = round(gy(v[9], v[11]), 3)
        b = re.sub(r"transform = Transform3D\([^)]*\)", "transform = Transform3D(" + ", ".join("%.6g" % x for x in v) + ")", b, count=1)
    if k == "CatStroll":
        assert "transform" not in b
        b = b.rstrip("\n") + "\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, %s, %s, %s)\n\n" % T.CAT_SHIFT
    kept.append(b)

# ================================================================ resources
ext_by_path = {}
for b in kept:
    if b.startswith("[ext_resource"):
        m = re.search(r'path="([^"]+)" id="([^"]+)"', b)
        ext_by_path[m.group(1)] = m.group(2)
new_ext, new_subs, nodes = [], [], []
sub_ids = {}


def uid_of(res):
    for suffix in (".import", ".uid"):
        try:
            t = open(T.ROOT + res[len("res://"):] + suffix, encoding="utf-8").read()
        except FileNotFoundError:
            continue
        m = re.search(r"uid://[a-z0-9]+", t)
        if m:
            return m.group(0)
    return None


def ext_id(res, kind="PackedScene"):
    if res not in ext_by_path:
        rid = "tv2_%d" % (len(new_ext) + 1)
        uid = uid_of(res)
        new_ext.append('[ext_resource type="%s"%s path="%s" id="%s"]\n' % (kind, ' uid="%s"' % uid if uid else "", res, rid))
        ext_by_path[res] = rid
    return ext_by_path[res]


def sub(kind, name, body):
    sid = "%s_tv2_%s" % (kind, name)
    if sid in sub_ids:
        assert sub_ids[sid] == body, sid
        return sid
    sub_ids[sid] = body
    new_subs.append('[sub_resource type="%s" id="%s"]\n%s\n' % (kind, sid, body))
    return sid


def fmt(v):
    return "%.5g" % v if abs(v) > 1e-9 else "0"


def xform(x, y, z, yaw=0.0, s=1.0):
    c, sn = math.cos(yaw), math.sin(yaw)
    rows = [c * s, 0, sn * s, 0, s, 0, -sn * s, 0, c * s]
    return "Transform3D(" + ", ".join(fmt(v) for v in rows) + ", " + ", ".join("%.6g" % v if abs(v) > 1e-9 else "0" for v in (x, y, z)) + ")"


def holder(name, parent=".", props=""):
    nodes.append('[node name="%s" type="Node3D" parent="%s"]\n%s\n' % (name, parent, props))


def inst(name, parent, res, x, y, z, yaw=0.0, s=1.0, groups=(), props=""):
    g = " groups=[%s]" % ", ".join('"%s"' % q for q in groups) if groups else ""
    nodes.append('[node name="%s" parent="%s"%s instance=ExtResource("%s")]\ntransform = %s\n%s\n'
                 % (name, parent, g, ext_id(res), xform(x, y, z, yaw, s), props))


def body(path, boxes, tag):
    """A StaticBody3D under a node: boxes [(cx, cy, cz, sx, sy, sz)] in its own space."""
    nodes.append('[node name="Body" type="StaticBody3D" parent="%s"]\n\n' % path)
    for i, (cx, cy, cz, sx, sy, sz) in enumerate(boxes):
        sid = sub("BoxShape3D", "%s_%d" % (tag, i), "size = Vector3(%s, %s, %s)\n" % (fmt(sx), fmt(sy), fmt(sz)))
        nodes.append('[node name="CollisionShape3D%s" type="CollisionShape3D" parent="%s/Body"]\n'
                     'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, %s, %s, %s)\nshape = SubResource("%s")\n\n'
                     % ("" if i == 0 else str(i + 1), path, fmt(cx), fmt(cy), fmt(cz), sid))


def bounds_box(res):
    lo, hi = T.glb_bounds(res)
    return [((lo[0] + hi[0]) / 2, (max(lo[1], 0) + hi[1]) / 2, (lo[2] + hi[2]) / 2, hi[0] - lo[0], hi[1] - max(lo[1], 0), hi[2] - lo[2])]


# ================================================================ the ground
holder("Terrain")
inst("TerrainMesh", "Terrain", CUSTOM + "a6_exterior_terrain.gltf", 0, 0, 0)
inst("Bridge", "Terrain", CUSTOM + "a6_bridge_main.gltf", (T.BRIDGE["x0"] + T.BRIDGE["x1"]) / 2, T.VALLEY, T.BRIDGE["z"])
# the mill bridge (Raphael 2026-12-03: the mill house on a wide stone bridge, room to walk past it): export_bridge.py
inst("MillBridge", "Terrain", T.VK + "S_millbridge.gltf", (T.MILLBRIDGE["x0"] + T.MILLBRIDGE["x1"]) / 2, T.VALLEY, T.MILLBRIDGE["z"],
     groups=("farm_kit",))
inst("Streets", "Terrain", CUSTOM + "a6_town_streets.gltf", 0, 0, 0)
inst("Terrace", "Terrain", CUSTOM + "a6_terrace.gltf", 0, 0, 0, groups=("farm_kit",))
_jx = T.stream_x(T.JETTY) - T.river_half(T.JETTY) - 1.7
inst("Jetty", "Terrain", TK + "jetty.gltf", round(_jx, 3), T.VALLEY + 0.16, T.JETTY, math.radians(82), 1.0, ("farm_kit",))
_bz, _bo, _by = T.ROWBOAT
inst("Rowboat", "Terrain", TK + "rowboat.gltf", round(T.stream_x(_bz) + _bo, 3), T.WATER_Y + 0.02, _bz, math.radians(_by), 1.0, ("farm_kit",))

# ================================================================ the buildings
BOXES = {
    "S_smithy": [(-2.0, 1.5, 0.0, 6.2, 3.0, 6.2), (3.1, 0.5, -0.15, 2.0, 1.0, 1.4)],
    "S_pottery": [(-2.0, 1.5, 0.0, 4.2, 3.0, 6.2), (3.4, 2.35, -1.4, 3.5, 4.7, 3.5), (0.75, 0.85, 0.0, 0.5, 1.7, 2.3)],
    "S_millhouse": [(0.0, 3.0, 0.0, 6.2, 6.0, 6.2), (1.97, 0.55, 3.85, 2.2, 1.1, 1.4), (4.2, 0.6, -0.62, 1.5, 6.8, 6.6)],     # the crates, the wheel
    "S_fountain_v2": [(0.0, 0.5, 0.0, 3.5, 1.0, 3.5), (0.06, 0.5, 2.095, 1.52, 1.0, 0.54)],     # the basin, the animals' trough
    "S_barn": [(0.0, 1.6, 0.0, 6.2, 3.2, 10.2), (4.15, 0.7, 1.75, 1.5, 1.4, 3.4)],
    "S_cartshed": [(0.0, 1.6, 0.0, 6.2, 3.2, 6.2)],
    "S_garden": [(0.0, 0.5, 0.43, 5.9, 1.0, 5.8)],
    "S_hopyard": [(0.0, 1.5, 0.0, 5.8, 3.0, 5.8)],
}
lamps, braziers = T.lamp_points()
vec2s = lambda pts: "PackedVector2Array(%s)" % ", ".join("%s, %s" % (fmt(round(x, 2)), fmt(round(z, 2))) for x, z in pts)
holder("Village", props="metadata/square_center = Vector2(%s, %s)\nmetadata/lamp_posts = %s\nmetadata/braziers = %s\n"
       % (fmt(T.SQUARE[0]), fmt(T.SQUARE[1]), vec2s(lamps), vec2s(braziers)))
holder("Street", "Village")
farm_nodes = []
COL_AABBS = []         # every building collider's world box, axis-aligned as Test 9 reads it: the forest keeps off them
for name, res, x, z, yaw, r, roof, parent in placed:
    kind = os.path.basename(res)[:-5]
    y = round(gy(x, z) - 0.02, 4)
    if kind == "S_millhouse":
        y = round(T.VALLEY + T.MILLBRIDGE["deck"] - 0.02, 4)
    props = ""
    if kind == "S_millhouse":
        props += 'script = ExtResource("%s")\n' % ext_id(WATER_WHEEL, "Script")
    if kind == "S_fountain_v2":
        props += 'script = ExtResource("%s")\n' % ext_id(FOUNTAIN_WATER, "Script")
    if roof:
        props += "metadata/roof_tint = Color(%s, %s, %s, 1)\n" % roof
    if kind.startswith("H"):
        w, d, fl = T.HOUSES[kind]
        props += "metadata/glow = Vector3(0, 1.3, %s)\n" % fmt(d / 2.0 + 1.2)
    elif kind in ("S_smithy", "S_pottery", "S_millhouse"):
        props += "metadata/glow = Vector3(-2, 1.3, 4.2)\n"
    at = len(nodes)
    inst(name, parent, res, round(x, 3), y, round(z, 3), yaw, 1.0, ["village_kit"], props)
    boxes = BOXES.get(kind)
    if boxes is None:
        w, d, fl = T.HOUSES[kind]
        boxes = [(0.0, 1.5 * fl, 0.0, w + 0.2, 3.0 * fl, d + 0.2)]
    body(parent + "/" + name, boxes, kind)
    c_, s_ = math.cos(yaw), math.sin(yaw)
    for cx, cy, cz, sx, sy, sz in boxes:
        pts = [(cx + a * sx / 2, cz + b * sz / 2) for a in (-1, 1) for b in (-1, 1)]
        wx_ = [x + c_ * lx + s_ * lz for lx, lz in pts]
        wz_ = [z - s_ * lx + c_ * lz for lx, lz in pts]
        COL_AABBS.append((min(wx_), max(wx_), min(wz_), max(wz_)))
    if kind in ("S_smithy", "S_pottery"):
        lp = (3.1, 1.2, -0.15) if kind == "S_smithy" else (3.4, 0.7, 0.9)
        nodes.append('[node name="FireLight" type="OmniLight3D" parent="%s/%s"]\n'
                     'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, %s, %s, %s)\nlight_color = Color(1, 0.55, 0.25, 1)\n'
                     'light_energy = 2.0\nomni_range = 6.0\n\n' % (parent, name, *map(fmt, lp)))
    if parent == "Farms":
        farm_nodes += nodes[at:]
        del nodes[at:]

# ================================================================ the market on the square
blocked = []           # (x, z, radius): pieces the forest and the villagers keep off
for k, (x, z, deg) in enumerate(T.tents()):
    # E35 (Spellcast3D, art batch 03): the counter (+Z) faces the square
    inst("StallTent%d" % (k + 1), "Village/Street", CUSTOM + "e35_market_stall_spellcast.gltf", round(x, 3), round(gy(x, z) - 0.02, 3), round(z, 3), math.radians(deg), 1.0)
    body("Village/Street/StallTent%d" % (k + 1), [(0, 0.55, 0, 2.2, 1.1, 2.4)], "tent")
    blocked.append((x, z, 1.6))
GOODS = [("StallCrate", "crate_open", 0, (0.066, 0.097, 0, 0.3316, 0.2056, 0.2)), ("StallBarrel", "barrel", 1, (0, 0.106, 0, 0.2015, 0.2117, 0.2015)),
         ("StallSacks", "sack", 2, (0, 0.03, 0, 0.1065, 0.0647, 0.1595)), ("StallCrateBig", "crate_A_big", 3, (0, 0.105, 0, 0.21, 0.21, 0.21)),
         ("StallBarrow", "wheelbarrow", 4, (0, 0.094, 0.04, 0.238, 0.1884, 0.5057)), ("StallBarrel2", "barrel", 5, (0, 0.106, 0, 0.2015, 0.2117, 0.2015))]
for nm, piece, k, box in GOODS:
    tx, tz, _ = T.tents()[k]
    a = math.atan2(tz - T.SQUARE[1], tx - T.SQUARE[0]) + 0.27
    x, z = T.SQUARE[0] + math.cos(a) * 6.9, T.SQUARE[1] + math.sin(a) * 6.9
    yaw = rng.uniform(0, 6.28)
    inst(nm, "Village/Street", PROPS + piece + ".gltf", round(x, 3), round(gy(x, z) + 0.06, 3), round(z, 3), yaw, 3.0)
    if nm == "StallBarrow":
        barrow = (round(x, 3), round(gy(x, z) + 0.06, 3), round(z, 3), yaw)
    body("Village/Street/" + nm, [box], piece)
    blocked.append((x, z, 0.6))

# ================================================================ the farms
holder("Farms")
inst("Fields", "Farms", CUSTOM + "a6_farm_fields.gltf", 0, 0, 0, groups=["farm_kit"])
nodes += farm_nodes
for k, (x, z, deg) in enumerate(T.HAY):
    inst("Hay%02d" % (k + 1), "Farms", T.VK + "S_haybale.gltf", x, round(gy(x, z) - 0.03, 3), z, math.radians(deg), 1.0, ["village_kit"])
    body("Farms/Hay%02d" % (k + 1), bounds_box(T.VK + "S_haybale.gltf"), "S_haybale")
    blocked.append((x, z, 1.0))
for k, (x, z, deg) in enumerate(T.WAGONS):
    inst("Wagon%d" % (k + 1), "Farms", T.VK + "P_wagon.gltf", x, round(gy(x, z) - 0.02, 3), z, math.radians(deg), 1.0, ["village_kit"])
    lo, hi = T.glb_bounds(T.VK + "P_wagon.gltf")
    body("Farms/Wagon%d" % (k + 1), [(0, 0.6, -0.4, 1.8, 1.2, 2.5)], "P_wagon")
    blocked.append((x, z, 2.6))

YARD_BOX = {"haystack": (0, 1.0, 0, 2.0, 2.0, 2.0), "beehive": (0, 0.6, 0, 0.8, 1.2, 0.7), "log_pile": (0, 0.6, 0, 2.2, 1.2, 1.4)}


def yard_piece(nm, piece, x, z, yaw, s=1.0):
    inst(nm, "Farms", TK + piece + ".gltf", round(x, 3), round(gy(x, z) - 0.03, 3), round(z, 3), yaw, s, ["village_kit"])
    body("Farms/" + nm, [YARD_BOX[piece]], piece)
    blocked.append((x, z, 1.5 * s if piece != "beehive" else 0.8))


for k, (x, z, deg, s) in enumerate(T.HAYSTACKS):
    yard_piece("Haystack%d" % (k + 1), "haystack", x, z, math.radians(deg), s)
for k, (x, z, deg) in enumerate(T.BEEHIVES):
    yard_piece("Beehive%d" % (k + 1), "beehive", x, z, math.radians(deg))
logs = 0
for p in placed:                                                                  # firewood against a side wall of every third house
    if p[0].startswith("House") and int(p[0][5:]) % 3 == 0:
        r = p[5]
        w, d, fl = T.HOUSES[os.path.basename(p[1])[:-5]]
        for side in (1, -1):
            wx, wz = r.to_world(side * (w / 2 + 1.05), -0.2)
            if T.road_gap(wx, wz, 1.2) or T.river_edge(wx, wz) < T.BANK + 1.5 or any(q is not p and q[5].outside(wx, wz) < 1.6 for q in placed) \
                    or math.hypot(wx - T.SQUARE[0], wz - T.SQUARE[1]) < T.SQUARE[2] + 1.6 or any(math.hypot(wx - lx, wz - lz) < 1.6 for lx, lz in lamps):
                continue
            logs += 1
            yard_piece("LogPile%d" % logs, "log_pile", wx, wz, p[4] + side * math.pi / 2)
            break

holder("Landmarks")
for nm, res, x, z, deg, s in T.LANDMARKS:
    lo, hi = T.glb_bounds(res)
    inst(nm, "Landmarks", res, x, round(gy(x, z) - 0.05 - T.LANDMARK_SINK.get(nm, 0.0), 3), z, math.radians(deg), s, ["farm_kit"])
    body("Landmarks/" + nm, [((lo[0] + hi[0]) / 2, hi[1] * 0.4, (lo[2] + hi[2]) / 2, (hi[0] - lo[0]) * 0.8, hi[1] * 0.8, (hi[2] - lo[2]) * 0.8)], nm)
    blocked.append((x, z, 1.2 + s * max(hi[0] - lo[0], hi[2] - lo[2]) / 2))

# ================================================================ the walls of the play area
px0, px1, pz0, pz1 = T.PLAY
nodes.append('[node name="Bounds" type="StaticBody3D" parent="."]\n\n')
for nm, cx, cz, sx, sz in (("North", (px0 + px1) / 2, pz0 - 1, px1 - px0 + 4, 2), ("South", (px0 + px1) / 2, pz1 + 1, px1 - px0 + 4, 2),
                           ("West", px0 - 1, (pz0 + pz1) / 2, 2, pz1 - pz0 + 4), ("East", px1 + 1, (pz0 + pz1) / 2, 2, pz1 - pz0 + 4)):
    sid = sub("BoxShape3D", "bounds_" + nm, "size = Vector3(%s, 40, %s)\n" % (fmt(sx), fmt(sz)))
    nodes.append('[node name="%s" type="CollisionShape3D" parent="Bounds"]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, %s, 8, %s)\n'
                 'shape = SubResource("%s")\n\n' % (nm, fmt(cx), fmt(cz), sid))

# ================================================================ the villagers
SX, SZ, SR = T.SQUARE


def on_sq(deg, r):
    a = math.radians(deg)
    return SX + math.cos(a) * r, SZ + math.sin(a) * r


def along(road, s0, s1, step=6.0):
    poly, sl = T.ROAD_S[road], T.ROAD_L[road]
    n = max(1, int(round(abs(s1 - s0) / step)))
    return [T.at(poly, sl, s0 + (s1 - s0) * k / n)[0] for k in range(n + 1)]


def there_and_back(pts):
    return pts + pts[-2:0:-1]


L = T.ROAD_L


def s_near(road, x, z):
    """Metres along the road to its point nearest (x, z)."""
    return min(zip(L[road], T.ROAD_S[road]), key=lambda t: math.dist(t[1], (x, z)))[0]


def wy(x, z):
    """What a villager walks on there: the mill bridge's road or the ground."""
    y = T.bridge_y(x, z)
    return gy(x, z) if y is None else y


posts = [("Guard", "guard", (21.6, 12.9), (9.0, 12.0)), ("Merchant", "merchant", on_sq(100, 7.4), (SX, SZ)), ("OldWoman", "old_woman", on_sq(220, 4.0), (SX, SZ))]
walks = [
    ("Local", "local", [on_sq(k * 30 + 15, 9.9) for k in range(12)], None),
    ("Farmer", "farmer", there_and_back(along("south_lane", 11, 25.5) + along("farm_track", 1.5, L["farm_track"][-1] - 2)), None),
    ("Traveller", "traveller", there_and_back(along("tavern_road", L["tavern_road"][-1] - 4.0, 4.4)), (0.3, 1.2)),
    # over his bridge, past his own door, and back (the house leaves the road free)
    ("Miller", "local", there_and_back(along("mill_lane", 3.0, s_near("mill_lane", 24.4, -24.6))
                                       + along("river_path", L["river_path"][-1] - 3.0, s_near("river_path", -2.0, -24.5), 4.0)), None),
    ("Neighbour", "old_woman", there_and_back(along("main_east", 8.0, 46.0)), None),
]
holder("Villagers")
walk_pts = []
for nm, var, (x, z), (fx, fz) in posts:
    yaw = math.atan2(fx - x, fz - z)
    inst(nm, "Villagers", VILLAGER, round(x, 3), round(gy(x, z) + 0.09, 3), round(z, 3), yaw, 1.0, (), 'variant_id = "%s"\n' % var)
    walk_pts.append((x, z))
for nm, var, pts, pause in walks:
    wp = ", ".join("%s, %s, %s" % (fmt(round(x, 2)), fmt(round(wy(x, z) + 0.09, 3)), fmt(round(z, 2))) for x, z in pts)
    props = ('variant_id = "%s"\n' % var if var != "local" else "") + "waypoints = PackedVector3Array(%s)\n" % wp
    if pause:
        props += "pause_range = Vector2(%s, %s)\n" % pause
    x, z = pts[0]
    inst(nm, "Villagers", VILLAGER, round(x, 3), round(gy(x, z) + 0.09, 3), round(z, 3), 0.0, 1.0, (), props)
    for (ax, az), (bx, bz) in zip(pts, pts[1:] + pts[:1]):
        n = max(1, int(math.hypot(bx - ax, bz - az) / 0.7))
        walk_pts += [(ax + (bx - ax) * t / n, az + (bz - az) * t / n) for t in range(n)]

# More people in town (2026-12-25): somebody behind each stall the Merchant doesn't stand by, two who do their shopping
# round the fountain, three who come through the square, and five who stand about: two friends at the fountain, two
# travellers by the smithy, one by the lamp on the bridge road. 23 with the first eight (the budget is 24). Quiet (no bark, nothing to tell); the clothes' colour and the
# height tell them from the others of their body. The fifth stall is the cabbage man's, below.
KEEPERS = [(1, "farmer", (1.0, 0.85, 0.7), 1.0), (3, "adventurer_healer", (0.72, 0.82, 1.0), 0.97), (4, "old_woman", (0.95, 0.74, 0.56), 1.03),
           (6, "merchant", (1.0, 0.68, 0.62), 0.96)]


def look_props(var, dye, tall):
    return ('variant_id = "%s"\n' % var if var != "local" else "") + "quiet = true\nclothes = Color(%s, %s, %s, 1)\n" % tuple(map(fmt, dye)) \
        + ("height = %s\n" % fmt(tall) if tall != 1.0 else "")


for k, var, dye, tall in KEEPERS:
    tx, tz, _ = T.tents()[k - 1]
    a = math.degrees(math.atan2(tz - SZ, tx - SX))
    x, z = on_sq(a, 6.8 + 1.55)                       # behind the counter, facing the square
    inst("Keeper%d" % k, "Villagers", VILLAGER, round(x, 3), round(gy(x, z) + 0.09, 3), round(z, 3), math.atan2(SX - x, SZ - z), 1.0, (), look_props(var, dye, tall))
    walk_pts.append((x, z))


# The cabbage man (idea C9) minds the fifth stall from behind his barrow, beside the lane everybody takes into the square.
x, z = 34.2, -4.35
inst("CabbageMan", "Villagers", VILLAGER, x, round(gy(x, z) + 0.09, 3), z, math.atan2(barrow[0] - x, barrow[2] - z), 1.0, (), look_props("local", (0.98, 0.86, 0.56), 1.02))
walk_pts.append((x, z))

# (name, body, colour, height, where, who or what they face)
STANDING = [("FriendA", "old_woman", (0.72, 0.8, 1.0), 0.98, on_sq(20, 2.85), on_sq(42, 2.6)), ("FriendB", "adventurer_rogue", (1.0, 0.7, 0.64), 0.97, on_sq(42, 2.85), on_sq(20, 2.6)),
            ("TravellerA", "adventurer_fighter", (0.8, 0.86, 1.0), 1.0, on_sq(208, 11.4), on_sq(215, 11.6)), ("TravellerB", "adventurer_barbarian", (0.95, 0.88, 0.8), 1.03, on_sq(215, 11.4), on_sq(208, 11.6)),
            ("Onlooker", "farmer", (0.78, 0.92, 0.78), 0.98, on_sq(172, 11.2), (SX, SZ))]
for nm, var, dye, tall, (x, z), (fx, fz) in STANDING:
    inst(nm, "Villagers", VILLAGER, round(x, 3), round(gy(x, z) + 0.09, 3), round(z, 3), math.atan2(fx - x, fz - z), 1.0, (), look_props(var, dye, tall))
    walk_pts.append((x, z))


def way(pts, *halts):
    """There and back along `pts`, stopping at the points numbered in `halts` (and at both ends)."""
    n = len(pts)
    st = [k in halts or k in (0, n - 1) for k in range(n)]
    both = list(zip(pts, st))
    return both + both[-2:0:-1]


RX = T.ROAD_S["river_lane"]
CROWD = [
    # (angle, distance from the fountain's middle, stops there): up to each counter from the fountain's side
    ("ShopperEast", "adventurer_healer", (1.0, 0.8, 0.62), 1.0, [(on_sq(a, r), s) for a, r, s in (
        (-115, 5.05, True), (-85, 4.7, False), (-67, 4.4, False), (-55, 5.05, True), (-20, 4.8, False), (2, 4.4, False), (14, 5.05, True), (47, 4.6, False), (62, 4.4, False),
        (74, 5.05, True), (47, 4.6, False), (14, 4.7, False), (-20, 4.8, False), (-67, 4.6, False), (-85, 4.7, False))], (4.0, 9.0)),
    ("ShopperWest", "adventurer_rogue", (0.95, 0.88, 0.72), 1.0, [(on_sq(a, r), s) for a, r, s in (
        (113, 4.3, False), (125, 5.05, True), (150, 4.7, False), (174, 4.6, False), (186, 5.05, True), (150, 4.7, False))], (4.0, 9.0)),
    # from the north lane, round the fountain's east side, out to the main road, and home again
    ("PasserNorth", "traveller", (0.62, 0.74, 1.0), 1.0, way(along("north_lane", 13.0, 1.5) + [on_sq(-82, 8.6), on_sq(-82, 3.2), on_sq(-60, 3.1), on_sq(-30, 3.1), on_sq(-15, 3.4), on_sq(-15, 9.0)]
                                                             + along("main_east", 0.5, 4.5)), (2.0, 5.0)),
    # up the river lane for water at the fountain
    ("PasserWest", "local", (0.95, 0.76, 0.58), 0.96, way([T.at(RX, T.ROAD_L["river_lane"], s)[0] for s in (15.0, 9.0, 4.5)] + [(22.6, 15.6), on_sq(153, 12.0), on_sq(158, 8.5), on_sq(158, 5.05), on_sq(146, 3.1)]), (3.0, 7.0)),
    # up the south lane to the fountain
    ("PasserSouth", "adventurer_ranger", (0.95, 0.8, 0.7), 1.02, way(along("south_lane", 7.5, 0.5) + [on_sq(62, 10.9), on_sq(47, 8.4), on_sq(47, 5.4), on_sq(66, 3.2), on_sq(94, 3.1)]), (3.0, 7.0)),
]
for nm, var, dye, tall, pts, pause in CROWD:
    wp = ", ".join("%s, %s, %s" % (fmt(round(x, 2)), fmt(round(wy(x, z) + 0.09, 3)), fmt(round(z, 2))) for (x, z), _ in pts)
    props = look_props(var, dye, tall) + "waypoints = PackedVector3Array(%s)\npause_range = Vector2(%s, %s)\nstops = PackedInt32Array(%s)\n" % (
        (wp,) + tuple(map(fmt, pause)) + (", ".join(str(k) for k, (_, s) in enumerate(pts) if s),))
    x, z = pts[0][0]
    inst(nm, "Villagers", VILLAGER, round(x, 3), round(gy(x, z) + 0.09, 3), round(z, 3), 0.0, 1.0, (), props)

# ================================================================ the forest
FIRS = ["fir_a", "fir_a", "fir_b", "fir_b", "fir_c", "fir_d"]
OAKS = ["oak_a", "oak_b"]
TREES = FIRS + ["oak_b"]
PINES, BROAD = FIRS, OAKS
ODD = ["DeadTree_1", "DeadTree_2"]
ROCKS = ["boulder_a", "boulder_b", "boulder_c"]
UNDER = ["bush_a", "bush_a", "bush_b", "Fern_1", "tuft_a", "tuft_b"]
OURS = set(FIRS + OAKS + ROCKS + UNDER + ["apple_a"]) - {"Fern_1"}
trees, counts = [], {}
FARMS = [f[0] for f in T.FIELDS.values()] + [p[0] for p in T.PASTURES.values()]
FENCE_LINES = [T.catmull(f, 0.5) for f in T.YARD_FENCES.values()]
KEPT_POINTS = []
for b in kept:
    k = block_key(b) if b.startswith("[node") else None
    if k and k.count("/") == 1 and k.split("/")[0] in ("Yard", "Scatter") or k == "barrel2":
        v = xf_of(b)
        if v:
            KEPT_POINTS.append((v[9], v[11]))


def free(x, z, r, orchard=False):
    """Nothing stands within r of (x, z)."""
    if T.road_gap(x, z, 0.8 + r):
        return False
    if T.river_edge(x, z) < (T.BANK + 0.3 if r < 1.0 else T.BANK + 0.6 + 0.5 * r):
        return False
    if abs(x - T.stream_x(z)) < 4.4 + 0.4:
        return False
    for b in (T.BRIDGE, T.MILLBRIDGE):
        if b["x0"] - 2.5 - r < x < b["x1"] + 2.5 + r and abs(z - b["z"]) < 3.0 + r:
            return False
    t, off = T.stair_at(x, z)
    if -3.0 < t < 11.0 and abs(off) < 3.2 + r:                                    # the stair, its top and its foot
        return False
    d = T.terrace_d(x, z)
    if d is not None and T.terrace_k(z) > 0.0 and -0.6 - r < d < 1.9 + r:         # the wall
        return False
    if r > 1.2 and -22.0 < x < 2.0 and -8.0 < z < 34.0:                           # nothing tall between the tavern and the river
        return False
    if any(T.dist_poly(x, z, f) < 0.7 + r for f in FENCE_LINES):
        return False
    if abs(x - _jx - 1.5) < 4.0 + r and abs(z - T.JETTY) < 2.0 + r:
        return False
    if T.in_rect(x, z, T.TAVERN_RECT, 2.5 + r) or T.in_rect(x, z, (-24, -15.5, 5.5, 14.5), r):
        return False
    if math.hypot(x - SX, z - SZ) < SR + 1.2 + r or math.hypot(x - T.CEMETERY[0], z - T.CEMETERY[1]) < T.CEMETERY[2] + 0.8 + r:
        return False
    if any(T.near_polygon(x, z, f, 1.0 + r) for f in FARMS):
        return False
    if not orchard and any(o[0] - 2 - r < x < o[1] + 2 + r and o[2] - 2 - r < z < o[3] + 2 + r for o in T.ORCHARDS):
        return False
    if any(p[5].outside(x, z) < 0.5 + r for p in placed):
        return False
    if any(a[0] - 0.55 < x < a[1] + 0.55 and a[2] - 0.55 < z < a[3] + 0.55 for a in COL_AABBS):   # a turned house's box corners
        return False
    if any(math.hypot(x - bx, z - bz) < br + r for bx, bz, br in blocked):
        return False
    if any(math.hypot(x - bx, z - bz) < 1.2 + r for bx, bz in KEPT_POINTS):
        return False
    if any(math.hypot(x - wx, z - wz) < 0.9 + r for wx, wz in walk_pts):
        return False
    if any(math.hypot(x - cx, z - cz) < 1.8 + r for cx, cz in T.CAT):
        return False
    if any(math.hypot(x - lx, z - lz) < 1.0 + r for lx, lz in lamps + braziers):
        return False
    return True


def plant(x, z, pool, scale=(0.75, 1.1), parent="Forest", gap=0.8, yaw=None, force=False, **kw):
    piece = rng.choice(pool)
    s = round(rng.uniform(*scale), 3)
    kind = "Rock" if piece in ROCKS else "Bush" if piece in UNDER else "Tree"
    r = (1.5 if kind == "Rock" else 0.75 if kind == "Bush" else 1.9) * s
    ex0, ex1, ez0, ez1 = T.EXTENT
    if not (ex0 + 2 < x < ex1 - 2 and ez0 + 2 < z < ez1 - 2):
        return False
    if not force and not free(x, z, r, **kw):
        return False
    if not force and any(abs(x - tx) < 6 and math.hypot(x - tx, z - tz) < gap * (r + tr) for tx, tz, tr in trees):
        return False
    n = len(trees)
    nm = "%s_%03d" % (kind, n)
    inst(nm, parent, (TK if piece in OURS else T.NK) + piece + ".gltf", round(x, 3), round(gy(x, z) - 0.05, 3), round(z, 3), rng.uniform(0, math.tau) if yaw is None else yaw, s, ["nature_kit"])
    if parent == "Forest":                     # every piece the player can reach blocks them (Test 9)
        shape = {"Tree": ("trunk", "height = 4.0\nradius = 0.45\n", 2.0 / s), "Rock": ("rock", "height = 2.0\nradius = 1.3\n", 0.6),
                 "Bush": ("bush", "height = 1.2\nradius = 0.5\n", 0.6)}[kind]
        sid = sub("CylinderShape3D", shape[0], shape[1])
        nodes.append('[node name="Body" type="StaticBody3D" parent="Forest/%s"]\n\n' % nm)
        nodes.append('[node name="CollisionShape3D" type="CollisionShape3D" parent="Forest/%s/Body"]\n'
                     'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, %s, 0)\nshape = SubResource("%s")\n\n' % (nm, fmt(shape[2]), sid))
    trees.append((x, z, r))
    counts[parent + "/" + kind] = counts.get(parent + "/" + kind, 0) + 1
    return True


holder("Forest")
# 0) the rocks that frame the waterfall
for side in (-1, 1):
    for dx, z, s in ((5.0, -67.2, 1.25), (5.4, -65.6, 1.05), (6.6, -66.6, 1.4), (7.4, -64.6, 0.8)):
        plant(T.stream_x(z) + side * dx, z, ROCKS, (s, s), force=True)
# 1) orchards: rows of young broad-leaved trees
for x0, x1, z0, z1, step in T.ORCHARDS:
    nx, nz = int((x1 - x0) / step) + 1, int((z1 - z0) / step) + 1
    for i in range(nx):
        for j in range(nz):
            plant(x0 + i * step + rng.uniform(-0.3, 0.3), z0 + j * step + rng.uniform(-0.3, 0.3), ["apple_a"],
                  (0.85, 1.1), orchard=True)
# 2) gardens: a bush or two at each house's corners
for p in placed:
    if not p[0].startswith("House"):
        continue
    r = p[5]
    for lx, lz in ((r.x0 - 0.9, r.z1 - 0.6), (r.x1 + 0.9, r.z1 - 0.8), (r.x0 - 0.9, r.z0 + 0.8), (r.x1 + 0.9, r.z0 + 0.6)):
        if rng.random() < 0.55:
            wx, wz = r.to_world(lx, lz)
            plant(wx, wz, ["bush_a", "bush_b", "Fern_1", "tuft_a"], (0.7, 1.05))
# 3) the clumps: woods at the edges, groves between the farms, a wooded ridge
for cx, cz, cr, kind in T.CLUMPS:
    pool = {"T": TREES, "P": PINES, "B": BROAD}[kind]
    for _ in range(int(cr * cr / 2.6)):
        a, rr = rng.uniform(0, math.tau), cr * math.sqrt(rng.random())
        x, z = cx + rr * math.cos(a), cz + rr * math.sin(a)
        if T.in_rect(x, z, (px0 + 1, px1 - 1, pz0 + 1, pz1 - 1)):
            plant(x, z, pool if rng.random() < 0.93 else ODD, gap=0.95)
    for _ in range(int(cr * 0.9)):
        a, rr = rng.uniform(0, math.tau), cr * rng.uniform(0.7, 1.15)
        x, z = cx + rr * math.cos(a), cz + rr * math.sin(a)
        if T.in_rect(x, z, (px0 + 1, px1 - 1, pz0 + 1, pz1 - 1)):
            plant(x, z, UNDER, (0.7, 1.0))
# 4) the treeline just inside the walls, thick to the north and west
step = 4.2
z = pz0 + 1.5
while z < pz1:
    x = px0 + 1.5
    while x < px1:
        qx, qz = x + rng.uniform(-1.6, 1.6), z + rng.uniform(-1.6, 1.6)
        north_west = min(qx - px0, qz - pz0)
        south_east = min(px1 - qx, pz1 - qz)
        if 0.8 < north_west < 5.0 and rng.random() < 0.8:
            plant(qx, qz, TREES)
        elif 0.8 < south_east < 4.0 and rng.random() < 0.45:
            plant(qx, qz, TREES if rng.random() < 0.5 else UNDER)
        x += step
    z += step
# 5) singles, undergrowth, rocks on the plateau's edge, the cliff's foot and the banks
for _ in range(60):
    plant(rng.uniform(px0 + 4, px1 - 4), rng.uniform(pz0 + 4, pz1 - 4), (FIRS if rng.random() < 0.5 else BROAD) if rng.random() < 0.9 else ODD, (0.7, 1.0), gap=1.6)
for _ in range(230):
    plant(rng.uniform(px0 + 4, px1 - 4), rng.uniform(pz0 + 4, pz1 - 4), UNDER, (0.6, 1.0), gap=1.4)
for z in range(int(pz0) + 3, int(pz1) - 2, 4):
    if rng.random() < 0.6:
        plant(T.plateau_edge(z) + rng.uniform(0.0, 4.5), z + rng.uniform(-1, 1), ROCKS, (0.4, 0.85))
for z in range(int(pz0) + 3, int(pz1) - 2, 3):
    if rng.random() < 0.6:
        side = rng.choice((-1, 1))
        plant(T.stream_x(z) + side * (T.river_half(z) + T.BANK + rng.uniform(1.2, 2.6)), z, ROCKS if rng.random() < 0.6 else UNDER, (0.35, 0.6))
for x in range(-40, 80, 4):
    c = T.cliff_z(x)
    if c is not None and c > pz0 + 2 and rng.random() < 0.7:
        plant(x + rng.uniform(-1, 1), c + rng.uniform(1.0, 3.0), ROCKS, (0.5, 1.0))
in_play = len(trees)

# 6) outside the walls: the woods that close the view (no bodies; dense north and west, where the camera looks)
holder("Backdrop")
ex0, ex1, ez0, ez1 = T.EXTENT
z = ez0 + 3
while z < ez1 - 3:
    x = ex0 + 3
    while x < ex1 - 3:
        qx, qz = x + rng.uniform(-2.2, 2.2), z + rng.uniform(-2.2, 2.2)
        nw = max(px0 - qx, pz0 - qz)
        se = max(qx - px1, qz - pz1)
        out = max(nw, se)
        if out > 0.8:
            if nw >= se and nw < 30:
                p = 0.85 if nw < 18 else 0.5
            else:
                p = 0.4 if se < 12 else 0.12
            if rng.random() < p:
                plant(qx, qz, PINES, (0.95, 1.4), parent="Backdrop")
        x += 6.0
    z += 6.0

# 6b) the dressing: reeds and stones on the river's banks, grass in the meadows, at the wall's foot and on its top
dress = {}
drg = random.Random(T.SEED + 31)


def put(piece, x, z, y=None, s=1.0, yaw=None):
    t, off = T.stair_at(x, z)
    if -2.5 < t < 10.5 and abs(off) < 2.35:                                        # never on the stair or in front of it
        return
    dress.setdefault(piece, []).extend((round(x, 2), round(gy(x, z) if y is None else y, 2), round(z, 2), round(drg.uniform(0, math.tau) if yaw is None else yaw, 2), round(s, 2)))


def by_bridge(x, z, m=1.2):
    return any(b["x0"] - 3 < x < b["x1"] + 3 and abs(z - b["z"]) < b["width"] / 2 + m for b in (T.BRIDGE, T.MILLBRIDGE)) or (abs(z - T.JETTY) < 1.9 and x < T.stream_x(z) + 1)


z = pz0 - 8.0
while z < pz1 + 14.0:
    if -69.5 < z < -64.0:                                                          # the falls keep their own rocks
        z += 0.7
        continue
    for side in (-1, 1):
        thick = 0.5 + 0.5 * math.sin(z * 0.31 + side * 1.9) * math.sin(z * 0.117 + side)   # beds of reeds with gaps between
        half = T.river_half(z) + (0.0 if math.hypot(T.stream_x(z) - T.POOL[0], z - T.POOL[1]) > T.POOL[2] else 3.0)
        edge = lambda o: (T.stream_x(z) + side * (half + o), z + drg.uniform(-0.4, 0.4))
        if thick > 0.62 and drg.random() < 0.95:
            x, zz = edge(drg.uniform(0.2, 1.3))
            if not by_bridge(x, zz):
                put(drg.choice(("reeds_a", "reeds_a", "reeds_b")), x, zz, s=drg.uniform(0.8, 1.15))
        if thick < 0.72 and drg.random() < 0.30:
            x, zz = edge(drg.uniform(-0.7, 1.5))
            if not by_bridge(x, zz):
                put(drg.choice(("boulder_a", "boulder_b", "boulder_b")), x, zz, s=drg.uniform(0.35, 0.9))
        if drg.random() < 0.5:
            x, zz = edge(drg.uniform(1.0, 2.6))
            if not by_bridge(x, zz) and not T.road_gap(x, zz, 0.2):
                put("pebbles_a", x, zz, s=drg.uniform(0.7, 1.2))
        if drg.random() < 0.8:
            x, zz = edge(drg.uniform(1.8, 4.2))
            if free(x, zz, 0.1):
                put(drg.choice(("tuft_a", "tuft_a", "tuft_b")), x, zz, s=drg.uniform(0.8, 1.4))
    z += 0.7
n = 0
for _ in range(9000):                                                             # meadow grass, in patches
    x, z = drg.uniform(px0 + 1, px1 - 1), drg.uniform(pz0 + 1, pz1 - 1)
    if math.sin(x * 0.21 + z * 0.13) + math.sin(x * 0.09 - z * 0.24 + 2.0) + drg.uniform(-0.5, 0.5) < 0.55 or not free(x, z, 0.05):
        continue
    put("tuft_b" if drg.random() < 0.3 else "tuft_a", x, z, s=drg.uniform(0.6, 1.25))
    n += 1
    if n >= 1500:
        break
s_ = 0.4                                                                          # the wall: what grows at its foot and over its top
wl = T.arclen(T.TERRACE_S)
while s_ < wl[-1] - 0.4:
    (x, z), (tx, tz) = T.at(T.TERRACE_S, wl, s_)
    nx, nz = tz, -tx
    t, off = T.stair_at(x, z)
    if T.terrace_k(z) > 0.5 and not (-1.5 < t < 10.0 and abs(off) < 2.7):
        if drg.random() < 0.75:
            d = drg.uniform(1.55, 2.2)
            put(drg.choice(("tuft_a", "tuft_a", "bush_a", "pebbles_a", "boulder_b")), x + nx * d, z + nz * d, s=drg.uniform(0.4, 0.85))
        if drg.random() < 0.5:
            d = drg.uniform(-0.8, -0.35)
            put(drg.choice(("tuft_a", "tuft_b", "bush_a", "bush_b")), x + nx * d, z + nz * d, y=0.0, s=drg.uniform(0.45, 0.85))
    s_ += 0.8


def chimney(res):
    """The middle of a building's chimney top, in its own space: the highest masonry."""
    g = json.load(open(T.ROOT + res[len("res://"):], encoding="utf-8"))
    import struct
    blob = open(os.path.join(T.ROOT, os.path.dirname(res[len("res://"):]), g["buffers"][0]["uri"]), "rb").read()
    pts = []
    for nd in g["nodes"]:
        if "mesh" not in nd or nd["name"].endswith("colonly"):
            continue
        o = nd.get("translation", [0, 0, 0])
        for pr in g["meshes"][nd["mesh"]]["primitives"]:
            if not any(w in g["materials"][pr["material"]]["name"] for w in ("Brick", "RockTrim")):
                continue
            a = g["accessors"][pr["attributes"]["POSITION"]]
            v = g["bufferViews"][a["bufferView"]]
            off, st = v.get("byteOffset", 0) + a.get("byteOffset", 0), v.get("byteStride", 12)
            pts += [tuple(c + q for c, q in zip(struct.unpack_from("<3f", blob, off + k * st), o)) for k in range(a["count"])]
    hi = max(q[1] for q in pts)
    top = [q for q in pts if q[1] > hi - 0.35]
    spread = max(max(q[k] for q in top) - min(q[k] for q in top) for k in (0, 2))
    return (sum(q[0] for q in top) / len(top), hi, sum(q[2] for q in top) / len(top)), spread


smoke = []
cache = {}
for p in placed:
    kind = os.path.basename(p[1])[:-5]
    if not (kind in ("S_smithy", "S_millhouse", "H06", "H03") or p[0].startswith("House") and int(p[0][5:]) % 2 == 0):
        continue
    if kind not in cache:
        cache[kind] = chimney(p[1])
    (cx, cy, cz), spread = cache[kind]
    if spread > 1.8:
        print("no chimney found on", kind, round(spread, 1))
        continue
    c_, s_n = math.cos(p[4]), math.sin(p[4])
    base = T.VALLEY + T.MILLBRIDGE["deck"] if kind == "S_millhouse" else gy(p[2], p[3])
    smoke.append((p[2] + c_ * cx + s_n * cz, base + cy, p[3] - s_n * cx + c_ * cz))
(tx, ty, tz), spread = chimney(CUSTOM + "a1_guild_tavern.gltf")
tv = next(xf_of(b) for b in kept if b.startswith("[node") and block_key(b) == "GuildTavern")
smoke.insert(0, (tv[0] * tx + tv[1] * ty + tv[2] * tz + tv[9], tv[3] * tx + tv[4] * ty + tv[5] * tz + tv[10], tv[6] * tx + tv[7] * ty + tv[8] * tz + tv[11]))
print("chimneys", {k: (tuple(round(q, 1) for q in v[0]), round(v[1], 1)) for k, v in cache.items()}, "tavern", [round(q, 1) for q in smoke[0]], round(spread, 1))
nodes.append('[node name="Dressing" type="Node3D" parent="."]\nscript = ExtResource("%s")\npieces = {\n%s\n}\nsmoke = PackedVector3Array(%s)\n\n' % (
    ext_id(DRESSING, "Script"), ",\n".join('"%s": PackedFloat32Array(%s)' % (k, ", ".join(fmt(q) for q in v)) for k, v in sorted(dress.items())),
    ", ".join(fmt(round(q, 2)) for v in smoke for q in v)))
print("dressing", {k: len(v) // 5 for k, v in dress.items()}, "smoke", len(smoke))

# 7) the cemetery (Story 19.2): its scene in the clearing kept for it (T.CEMETERY); it builds its own stones and wall.
# The base scene (BASE_REV) is older than the cemetery, so it is added here: a re-run keeps it.
if not any(block_key(b) == "Cemetery" for b in kept if b.startswith("[node")):
    inst("Cemetery", ".", "res://scenes/world/Cemetery.tscn", T.CEMETERY[0], 0.0, T.CEMETERY[1])

# 8) the hall's front door moved to the east wall after BASE_REV (263c5c7, 2026-12-03): in from the town you land inside it
# (Test 7). Kept from the base scene, so it is set here: a re-run keeps it.
for i, b in enumerate(kept):
    if b.startswith("[node") and block_key(b) == "TavernEntranceZone":
        kept[i] = re.sub(r"interior_spawn_position = Vector3\([^)]*\)", "interior_spawn_position = Vector3(13.2, 0.5, 1.2)", b)

# 9) the cabbage man's goods (2026-12-25), in the barrow's frame: one child for each way it can stand, and town_chats.gd shows
# today's. Under Village in the farm group: exterior_look gives them the painted look.
nodes.append('[node name="Cabbages" type="Node3D" parent="Village" groups=["farm_kit"]]\ntransform = %s\n\n' % xform(*barrow))
for how in ("heap", "tipped", "arrows", "flat", "one", "turnips"):
    inst(how, "Village/Cabbages", TK + "cabbages_%s.gltf" % how, 0, 0, 0, props="" if how == "heap" else "visible = false\n")

# ================================================================ resources nothing uses any more, then write
body_txt = "".join(b for b in kept if not b.startswith(("[ext_resource", "[sub_resource"))) + "".join(nodes)
subs_kept = [b for b in kept if b.startswith("[sub_resource")]
RID = re.compile(r' id="([^"]+)"')


def rid(b):
    return RID.search(b.split("\n", 1)[0]).group(1)


used = set(re.findall(r'SubResource\("([^"]+)"\)', body_txt))
changed = True
while changed:
    changed = False
    for b in subs_kept:
        if rid(b) in used:
            for s2 in re.findall(r'SubResource\("([^"]+)"\)', b):
                if s2 not in used:
                    used.add(s2)
                    changed = True
subs_kept = [b for b in subs_kept if rid(b) in used]
all_text = body_txt + "".join(subs_kept) + "".join(new_subs)
used_ext = set(re.findall(r'ExtResource\("([^"]+)"\)', all_text))
exts = [b for b in kept if b.startswith("[ext_resource") and rid(b) in used_ext] + new_ext
assert not used_ext - {rid(e) for e in exts}, used_ext - {rid(e) for e in exts}
missing_sub = set(re.findall(r'SubResource\("([^"]+)"\)', all_text)) - {rid(b) for b in subs_kept + new_subs}
assert not missing_sub, missing_sub
exts = [e.rstrip("\n") + "\n" for e in exts]
node_blocks = [b for b in kept if b.startswith(("[node", "[editable", "[connection"))]
names = [re.match(r'\[node name="([^"]+)"[^\]]*parent="([^"]*)"', b).groups() for b in nodes]
assert len(set(names)) == len(names), "duplicate node names"
editable = [b for b in node_blocks if not b.startswith("[node")]
node_blocks = [b for b in node_blocks if b.startswith("[node")]
steps = len(exts) + len(subs_kept) + len(new_subs) + 1
head2 = re.sub(r"load_steps=\d+", "load_steps=%d" % steps, head)
out = (head2 + "".join(exts) + "\n" + "".join(subs_kept) + "".join(new_subs) + "".join(node_blocks).rstrip("\n") + "\n\n"
       + "".join(nodes).rstrip("\n") + "\n" + ("\n" + "".join(editable).rstrip("\n") + "\n" if editable else ""))
print("dropped %d nodes; %d buildings; forest %d in the play area, %d outside; %s" % (dropped, len(placed), in_play, len(trees) - in_play, counts))
print("the cemetery:", re.search(r'\[node name="Cemetery"[^\n]*\ntransform = [^\n]*', out).group(0).replace("\n", "  "))
if not DRY:
    with open(SCENE, "w", encoding="utf-8", newline="\n") as f:
        f.write(out)
    print("written", SCENE, len(out) // 1024, "KB")
