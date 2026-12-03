"""The farm buildings of the spread-out town (documentation/design/11_TOWN_LAYOUT_PLAN.md E29; exec'd after qkit,
qhouse, qprops, qrough, qshops, qfarm).

  barn(into)     - a 6 x 10 timber barn, one storey, its door on the front gable, hay bales along the east wall
  cartshed(into) - an open 6 x 6 shed on posts with hay and logs under it, for the small east farm
Both face -y (Blender) = +Z in Godot, like the houses. Origin = the building's centre on the ground.
Every wall, roof and door is a CC0 Quaternius kit piece; the hay is qfarm.haybale.
"""
import math
import random


def _bale(into, x, y, rot=0.0, z=0.0):
    b = haybale(into)
    objs = [o for o in coll(into).objects if o.name.startswith(("F_HayBale", "F_HayTwine")) and not o.get("placed")]
    for o in objs:
        o["placed"] = 1
        o.rotation_mode = "XYZ"
        ox, oy, oz = o.location
        a = math.radians(rot)
        o.location = (x + ox * math.cos(a) - oy * math.sin(a), y + ox * math.sin(a) + oy * math.cos(a), z + oz)
        o.rotation_euler = (math.radians(90), 0.0, a)
    return b


def barn(into):
    c = coll(into)
    hx, hy = 3.0, 5.0

    def P(name, x, y, z=0.0, r=0.0):
        place(name, x, y, z, r, into=into)

    # walls: plaster with a wood grid all round; the door in the middle of the front gable
    for y in range(-4, 5, 2):
        P("Wall_Plaster_WoodGrid", hx, y, 0, 90)
        P("Wall_Plaster_WoodGrid", -hx, y, 0, -90)
    for x in (-2, 0, 2):
        P("Wall_Plaster_WoodGrid", x, hy, 0, 180)
    for x in (-2, 2):
        P("Wall_Plaster_WoodGrid", x, -hy, 0, 0)
    P("Wall_Plaster_Door_Flat", 0, -hy, 0, 0)
    P("Door_8_Flat", -0.53, -hy, 0, 0)
    for x in (-hx, hx):
        for y in (-hy, hy):
            P("Corner_Exterior_Wood", x, y, 0)
    for x in (-2, 0, 2):
        for y in (-4, -2, 0, 2, 4):
            P("Floor_WoodDark", x, y, 0)
    P("Roof_RoundTiles_6x10", 0, 0, 3.0)
    P("Roof_Front_Brick6", 0, -hy, 3.0, 0)
    P("Roof_Front_Brick6", 0, hy, 3.0, 180)
    # a lean-to of hay along the east wall, crates and a barrel by the door
    _bale(into, 4.1, -2.6, 8)
    _bale(into, 4.2, -0.9, -6)
    _bale(into, 4.15, -1.7, 4, z=1.15)
    P("Prop_Crate", -2.4, -5.8, 0, 14)
    barrel(c, (2.3, -5.7, 0.0), name="P_Barrel")


def cartshed(into):
    c = coll(into)
    for px in (-3, 3):
        for py in (-3, 0, 3):
            place("Corner_Exterior_Wood", px, py, 0.0, 0, into=into)
    for x in (-2, 0, 2):
        place("Wall_Plaster_WoodGrid", x, 3, 0.0, 180, into=into)
        for y in (-2, 0, 2):
            place("Floor_UnevenBrick", x, y, 0.0, 0, into=into)
        place("Wall_BottomCover", x, -3, 2.95, 0, into=into)
    for y in (-2, 0, 2):
        place("Wall_BottomCover", 3, y, 2.95, 90, into=into)
        place("Wall_BottomCover", -3, y, 2.95, -90, into=into)
    place("Roof_RoundTiles_6x6", 0, 0, 3.0, 0, into=into)     # not 6x4: that piece's ridge is off its origin
    place("Roof_Front_Brick6", 0, 3, 3.0, 180, into=into)
    place("Roof_Front_Brick6", 0, -3, 3.0, 0, into=into)
    _bale(into, -1.9, 1.6, 90)
    _bale(into, -0.4, 1.7, 84)
    logpile(c, (2.0, 1.6, 0.0))
