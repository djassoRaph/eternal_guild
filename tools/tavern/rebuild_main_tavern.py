# rebuild_main_tavern.py — the tavern rebuild (2026-11-29, layout C2: Raphael's pick, refined in three passes; the
# sketches in eternal_guild_art/shots/tavern/layout/). Re-runnable: it always starts from the copy of MainTavern.tscn
# taken before the rebuild (eternal_guild_art/backups/tavern_rebuild_2026-11-29/) and writes scenes/MainTavern.tscn,
# editing scene blocks one by one (nodes removed with their children, nodes moved, new nodes added, resources that
# nothing uses any more dropped). Then bake_tavern_navmesh.gd + patch_navmesh.py re-bake the floor.
#
#   - the back room, the partition and its railing go; the guild dais (GuildDais.tscn) spans the back wall, with
#     the guild desk on the pillar's axis, the mission board, the Codex and Sleep (at the foot of the stairs) on it;
#   - the bard's stage (BardStage.tscn) on the west wall, eight tables fanned out in front of it, every chair facing it;
#   - the fireside: two curved benches and two armchairs round the hearth (the cat's basket stays, at the south
#     bench's feet; Den Fa's walk to the bar keeps a clear gap);
#   - the old tables, chairs, benches and kegs go (a clean slate); the floor inside the door stays clear for the
#     visitors, the King's messenger and the bard to wait on.
# A re-run drops what was added to MainTavern.tscn since: Furniture/MemorialWall (Story 19.3, 2026-12-03: one ext_resource,
# one node) must be put back by hand.
# python tools/tavern/rebuild_main_tavern.py   (from the project root)
import math
import os
import re

BASE = r"F:\GAME I AM MAKING\eternal_guild_art\backups\tavern_rebuild_2026-11-29\MainTavern.tscn"
OUT = "scenes/MainTavern.tscn"
TN = "SubViewportContainer/SubViewport/TavernNavigation"
FURN_OFF = (0.0134249, -0.0343782, 0.00465202)     # TavernNavigation/Furniture's own offset
INTER_SX = 1.10804                                # TavernNavigation/Interactive's x scale
FIRE = (-3.4, -9.3)                               # the hearth's fire opening (faces +x)
STAGE_C, STAGE_FOCUS = (-5.0, -1.2), (-4.0, -1.2)

text = open(BASE, encoding="utf-8").read()
blocks = re.split(r'(?m)^(?=\[)', text)


def f(v):
    v = round(v, 5)
    return str(int(v)) if v == int(v) else ("%.5f" % v).rstrip("0").rstrip(".")


def path_of(b):
    if not b.strip():
        return None
    h = b.splitlines()[0]
    if not h.startswith("[node"):
        return None
    name = re.search(r'name="([^"]+)"', h).group(1)
    par = re.search(r'parent="([^"]+)"', h)
    if not par:
        return ""
    return name if par.group(1) == "." else par.group(1) + "/" + name


def idx(path):
    for i, b in enumerate(blocks):
        if path_of(b) == path:
            return i
    raise KeyError(path)


def remove(path):
    global blocks
    keep, n = [], 0
    for b in blocks:
        p = path_of(b)
        if p is not None and (p == path or p.startswith(path + "/")):
            n += 1
            continue
        keep.append(b)
    if n == 0:
        raise KeyError("nothing to remove at " + path)
    blocks = keep
    return n


def set_line(path, key, value):
    i = idx(path)
    lines = blocks[i].rstrip("\n").split("\n")
    for k, l in enumerate(lines):
        if l.startswith(key + " = "):
            lines[k] = "%s = %s" % (key, value)
            break
    else:
        lines.append("%s = %s" % (key, value))
    blocks[i] = "\n".join(lines) + "\n\n"


def basis_of(path):
    m = re.search(r"^transform = Transform3D\(([^)]*)\)", blocks[idx(path)], re.M)
    if not m:
        return ["1", "0", "0", "0", "1", "0", "0", "0", "1"]
    return [s.strip() for s in m.group(1).split(",")][:9]


def set_origin(path, x, y, z, basis=None):
    b = basis or basis_of(path)
    set_line(path, "transform", "Transform3D(%s, %s, %s, %s)" % (", ".join(b), f(x), f(y), f(z)))


def yaw_basis(deg):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    return [f(c), "0", f(s), "0", "1", "0", f(-s), "0", f(c)]


def furn(x, y, z):
    """World -> TavernNavigation/Furniture local."""
    return x - FURN_OFF[0], y - FURN_OFF[1], z - FURN_OFF[2]


new_ext = []


def add_ext(path, rid, typ="PackedScene"):
    new_ext.append('[ext_resource type="%s" path="%s" id="%s"]\n' % (typ, path, rid))


def insert_after(path, new_blocks):
    i = idx(path)
    # after the node's whole subtree
    j = i + 1
    while j < len(blocks):
        p = path_of(blocks[j])
        if p is None or not p.startswith(path + "/"):
            break
        j += 1
    blocks[j:j] = new_blocks


# ---------------------------------------------------------------- 1. the back room and the old furniture go
for p in ["Architecture/Shell/Partition", "Architecture/IndoorNorthwall", "Architecture/Barrier", "Architecture/Barrier2",
          "Architecture/Barrier3", "Architecture/BarrierColumHalf", "Architecture/PillarDecorated", "Architecture/WallDoorwayDoor",
          "Furniture/StairsWoodDecorated", "Props/barrel2", "Props/barrel3", "Props/BarrelSmall", "Props/BarrelSmall2", "Props/BottleBGreen",
          # the clean slate: the old tables, chairs, bench, stool and kegs
          "Furniture/Chairs", "Furniture/bench2", "Furniture/table1", "Furniture/TableLongTableclothDecoratedA",
          "Furniture/TableMediumTablecloth", "Furniture/TableSmall", "Furniture/TableSmallDecoratedA", "Furniture/Stool",
          "Furniture/KegDecorated", "Furniture/CoinStackMedium", "Props/Keg", "Props/BottleBGreen2",
          "Architecture/CoinStackMedium"]:   # the white coins on the desk hid the Quest Dealer's face; the desk has its own chest (2026-12-26)
    remove(TN + "/" + p)

# ---------------------------------------------------------------- 2. the dais and the stage
add_ext("res://scenes/game/GuildDais.tscn", "t1_dais")
add_ext("res://scenes/game/BardStage.tscn", "t1_stage")
insert_after(TN + "/Architecture", [
    '[node name="GuildDais" parent="%s/Architecture" instance=ExtResource("t1_dais")]\n\n' % TN,
    '[node name="BardStage" parent="%s/Architecture" instance=ExtResource("t1_stage")]\n\n' % TN,
])

# ---------------------------------------------------------------- 3. onto the dais (world -> parent-local)
DESK = (7.74, 0.7, -16.25)
set_origin(TN + "/Furniture/GuildDesk", *furn(*DESK))
set_origin(TN + "/Furniture/DeskRuneCue", *furn(DESK[0], 0.712, DESK[2] + 1.2))
set_origin(TN + "/Interactive/RecruitmentDesk", DESK[0] / INTER_SX, 0.6, DESK[2] + 1.2)
BOARD = (3.3, 0.7, -17.1)          # the map table stands free on the dais (B4 v2, 2026-12-30)
set_origin(TN + "/Furniture/GuildNoticeBoard", *furn(*BOARD))
set_origin(TN + "/Furniture/BoardRuneCue", *furn(BOARD[0], 0.712, BOARD[2] + 1.75))
set_origin(TN + "/Interactive/MissionBoard", BOARD[0] / INTER_SX, 0.6, BOARD[2] + 0.2)
TRUNK = (13.0, 0.7, -16.4)
set_origin(TN + "/Props/TrunkLargeA", *TRUNK)
set_origin(TN + "/Furniture/CodexLectern", *furn(TRUNK[0] + 0.3793, TRUNK[1] + 1.0, TRUNK[2] + 0.0047))
SLEEP = (-0.6, -18.3)                               # the foot of the stairs to the guildmaster's room
set_origin(TN + "/Interactive/NextDayArea", SLEEP[0] / INTER_SX, 0.6, SLEEP[1])
set_origin(TN + "/Interactive/NextDayArea/CollisionShape3D", 0.0, 1.30703, 0.0)
set_origin(TN + "/Furniture/BedroomRuneCue", *furn(SLEEP[0], 0.712, SLEEP[1]))
set_origin(TN + "/Props/TorchMounted", 14.1831, 2.5758, -19.13)                                   # off the partition
set_origin(TN + "/Environment/CandleLights/TorchNorthEast", 14.18, 3.22, -18.58)
for s in ("ShaftNorthWest", "ShaftNorthEast", "ShaftWestFar"):                                    # window light on the dais
    pth = TN + "/Environment/WindowLights/" + s
    o = re.search(r"^transform = Transform3D\(([^)]*)\)", blocks[idx(pth)], re.M).group(1).split(",")
    set_origin(pth, float(o[9]), float(o[10]) + 0.6, float(o[11]))
# the Quest Dealer walks up the door lane, round the bar's east side, up the steps, round the desk's west end to
# her approach point behind it (as her old route did: her stool is behind the desk, so she comes at it from the west)
route = [(9.6, -0.33, 6.2), (9.6, 0.1, 3.4), (9.6, 0.1, -3.0), (12.6, 0.1, -4.6), (12.6, 0.1, -12.3), (10.7, 0.1, -13.1),
         (10.7, 0.7, -14.3), (6.0, 0.7, -15.0), (6.0, 0.7, -17.45), (DESK[0] - 0.6, 0.7, DESK[2] - 1.2)]
set_line(TN + "/Staff/QuestDealer", "arrive_route", "PackedVector3Array(%s)" % ", ".join("%s, %s, %s" % (f(a), f(b), f(c)) for a, b, c in route))

# ---------------------------------------------------------------- 4. the stage's side: its torches and candle
set_origin(TN + "/Furniture/TorchMounted", -4.81856, 2.01981, 1.05)                                # beside the curtain
set_origin(TN + "/Environment/CandleLights/TorchWestNear", -4.25, 2.62, 1.05)
set_origin(TN + "/Props/CandleThinLit", -3.25, 0.45, 0.45)                                         # a candle on the stage's edge
set_origin(TN + "/Environment/CandleLights/CandleThin", -3.25, 1.51, 0.45)

# ---------------------------------------------------------------- 5. the seating (a container that cancels Furniture's offset)
add_ext("res://scenes/game/tavern/FiresideBench.tscn", "t1_bench")
add_ext("res://scenes/game/tavern/FiresideArmchair.tscn", "t1_armchair")
add_ext("res://scenes/game/tavern/TableChair.tscn", "t1_chair")
add_ext("res://scenes/game/tavern/RoundTable.tscn", "t1_table")
SEAT = TN + "/Furniture/Seating"
seat_blocks = ['[node name="Seating" type="Node3D" parent="%s/Furniture"]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, %s, %s, %s)\n'
               'metadata/_note = "The tavern rebuild (2026-11-29): world coordinates below (this node cancels Furniture\'s offset)."\n\n'
               % (TN, f(-FURN_OFF[0]), f(-FURN_OFF[1]), f(-FURN_OFF[2]))]


def place(name, rid, x, z, yaw, y=0.1):
    seat_blocks.append('[node name="%s" parent="%s" instance=ExtResource("%s")]\ntransform = Transform3D(%s, %s, %s, %s)\n\n'
                       % (name, SEAT, rid, ", ".join(yaw_basis(yaw)), f(x), f(y), f(z)))


def facing(fx, fz, x, z):
    return math.degrees(math.atan2(fx - x, fz - z))


def on_circle(c, r, deg):
    a = math.radians(deg)
    return c[0] + r * math.cos(a), c[1] + r * math.sin(a)


# the fireside: north bench (r 2.95, -69 deg), armchairs at -34 and 0, the south bench out at r 3.4 (60 deg) so the cat's
# basket (r 2.52) lies at its feet and Den Fa's walk keeps 0.8 m past its end
for name, rid, r, a in [("FiresideBenchNorth", "t1_bench", 2.95, -69.0), ("FiresideArmchairWest", "t1_armchair", 2.95, -34.0),
                        ("FiresideArmchairEast", "t1_armchair", 2.95, 0.0), ("FiresideBenchSouth", "t1_bench", 3.4, 60.0)]:
    x, z = on_circle(FIRE, r, a)
    place(name, rid, x, z, facing(FIRE[0], FIRE[1], x, z))

# the stage's tables: two arcs round the stage, an aisle up the middle; three chairs on each table's far side, facing it
fan = [(4.0, a) for a in (-50, -20, 20, 50)] + [(6.4, a) for a in (-33, -11, 11, 33)]
for i, (r, a) in enumerate(fan):
    tx, tz = on_circle(STAGE_C, r, a)
    place("StageTable%d" % (i + 1), "t1_table", tx, tz, 0.0)
    away = math.atan2(tz - STAGE_FOCUS[1], tx - STAGE_FOCUS[0])
    for k, d in enumerate((-55, 0, 55)):
        t = away + math.radians(d)
        cx, cz = tx + 0.92 * math.cos(t), tz + 0.92 * math.sin(t)
        place("StageTable%dChair%d" % (i + 1, k + 1), "t1_chair", cx, cz, facing(tx, tz, cx, cz))

# (no tables by the door: the floor inside it is where the visitors, the King's messenger and the bard wait, and a
# waiting patron within 3 m of the player takes E, so it stays 4.55 m clear of every seat; 44 seats remain.
# 2026-12-26: DoorTable, EntrancePlanter and PlantStand were added to the scene by hand, 46 seats: the messenger waits
# at (13.9, -2.74) since the wider bar of 2026-12-26, the same 4.55 m clear)
insert_after(TN + "/Furniture", seat_blocks)
# every table has chairs with seat markers now: the hall's spawner keeps none of the script's fallback table spots
set_line(TN + "/PatronSpawner", "table_positions", "[]")

# ---------------------------------------------------------------- 6. resources: add the new, drop the ones nothing uses
last_ext = max(i for i, b in enumerate(blocks) if b.startswith("[ext_resource"))
blocks[last_ext + 1:last_ext + 1] = new_ext
changed = True
dropped = 0
while changed:
    changed = False
    body = "".join(blocks)
    for i, b in enumerate(blocks):
        if b.startswith("[ext_resource"):
            rid = re.search(r' id="([^"]+)"', b.splitlines()[0]).group(1)
            if body.count('ExtResource("%s")' % rid) == 0:
                del blocks[i]
                changed, dropped = True, dropped + 1
                break
        elif b.startswith("[sub_resource"):
            rid = re.search(r' id="([^"]+)"', b.splitlines()[0]).group(1)
            if body.count('SubResource("%s")' % rid) == 0:
                del blocks[i]
                changed, dropped = True, dropped + 1
                break
out = "".join(blocks)
res = len(re.findall(r'(?m)^\[(ext_resource|sub_resource) ', out))
out = re.sub(r"^\[gd_scene load_steps=\d+", "[gd_scene load_steps=%d" % (res + 1), out, count=1)
with open(OUT + ".tmp", "wb") as fh:
    fh.write(out.encode("utf-8"))
os.replace(OUT + ".tmp", OUT)
print("wrote %s: %d resources (%d unused dropped), %d seating nodes" % (OUT, res, dropped, len(seat_blocks) - 1))
