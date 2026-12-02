"""The world map's monuments and mission landmarks (Raphael 2026-11-08: "work on 3D models of world map monuments and
towns", then the mission landmarks), built from primitives in Blender 4.5, run headless; name the sets to build:

    "F:/Blender Foundation/Blender 4.5/blender.exe" --background --python tools/blender/map_landmarks/build_map_landmarks.py -- monuments missions

Writes (08_ASSET_PROMPT_PACK §5 D size spec and §6 rules: metres, origin bottom-centre on 0,0,0, +Y up on export, the
KayKit atlas by swatch, glowing parts their own emissive material at roughness 0, glTF Separate):
  monuments:
  assets/environment/custom/d20_prior_pillar.gltf     an old Prior pillar, its hourglass glowing teal (~1.3 m)
  assets/environment/custom/d21_standing_stones.gltf  a ring of seven stones round an altar with one teal rune
  assets/environment/custom/d8_hermit_tower.gltf      Den Fa's Hermit Tower (D8): stone, a blue roof, a teal lantern
  missions (08 §5 cards D2-D7; D2 after its picked concept, D3-D7 after the cards' words, no concepts yet):
  assets/environment/custom/d2_demon_crypt.gltf       a ruined black crypt, its open door and stairs glowing magenta
  assets/environment/custom/d3_dragon_lair.gltf       a rocky crag round a dark cave, a horned skull, a glint of gold
  assets/environment/custom/d4_bandit_hideout.gltf    a palisade, two tents, a campfire, a lookout, a torn red flag
  assets/environment/custom/d5_goblin_warren.gltf     a burrowed mound, stick-and-hide huts, a painted totem
  assets/environment/custom/d6_slime_bog.gltf         murky pools, reeds, dead trees, three glowing slimes (own objects)
  assets/environment/custom/d7_herb_glade.gltf        flowers, a mossy standing stone, a stream across a corner
  hexes_v2 (2026-12-01, after the picked n8n concepts, 08 §5-F; World Gen v2's MONUMENTS_LATE / LANDMARKS_LATE):
  assets/environment/custom/d9_refugee_camp.gltf      patched tents, two wagons, a campfire, a washing line, by a road
  assets/environment/custom/d10_broken_caravan.gltf   an ambushed caravan on a road: a tipped wagon, spilled cargo
  assets/environment/custom/d22_master_dojo.gltf      the master's walled dojo on a hill: hall, sand yard, gong
  assets/environment/custom/d23_cult_altar.gltf       seven black stones round a chained altar on a glowing sigil
  assets/environment/custom/d24_fallen_colossus.gltf  a giant Prior statue fallen in three pieces, a hand raised
  assets/environment/custom/d25_cold_hearth.gltf      a burned-out older guild tavern round its glowing Prior pillar
plus preview renders on a KayKit hex in <art>/shots/map_landmarks/ and the working files <art>/blender/<set>.blend.
Front faces Blender -Y (Godot +Z, toward the map cameras).
"""
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

PROJECT = "F:/GAME I AM MAKING/shiningsun"
ART = "F:/GAME I AM MAKING/eternal_guild_art"
ATLAS = PROJECT + "/assets/environment/hexagons/base/hexagons_medieval.png"
HEX_REF = PROJECT + "/assets/environment/hexagons/base/hex_grass.gltf"
OUT = PROJECT + "/assets/environment/custom"
SHOTS = ART + "/shots/map_landmarks"
BLEND = ART + "/blender/map_landmarks.blend"

# 08 §6.3's swatch table (row, col of hexagons_medieval.png, 8 x 4 swatches), plus KayKit's team blue
SWATCH = {
    "charcoal": (0, 0), "bone_white": (0, 1), "stone_light": (0, 2), "stone_dark": (0, 3), "iron": (0, 4),
    "wood_light": (0, 5), "wood_dark": (0, 6), "ember": (0, 7), "water_light": (1, 0), "water_deep": (1, 1),
    "gold_straw": (1, 3), "grass": (1, 4), "sand_plaster": (1, 5), "stone_warm": (1, 6), "stone_brown": (1, 7),
    "moss": (2, 0), "prior_teal": (2, 1), "parchment": (2, 5), "roof_red": (3, 1), "candle_amber": (3, 2),
    "stone_beige": (3, 5), "stone_taupe": (3, 6), "wood_old": (3, 7), "kaykit_blue": (3, 0),
    "cloth_red": (3, 1), "demon_red": (2, 6),
}
EMISSIVE = {   # 08 §6.3's emissive colours
    "emissive_prior_teal": (0x3F / 255.0, 0xE0 / 255.0, 0xC8 / 255.0),
    "emissive_window": (1.0, 0xC2 / 255.0, 0x66 / 255.0),
    "emissive_demon": (0xE0 / 255.0, 0x30 / 255.0, 0x6A / 255.0),
    "emissive_embers": (1.0, 0x8A / 255.0, 0x2B / 255.0),
    "emissive_gold": (1.0, 0xD6 / 255.0, 0x5C / 255.0),
    "emissive_slime": (0x9B / 255.0, 0xE8 / 255.0, 0x4A / 255.0),
}
BEVEL = 0.012


# ── Scene ─────────────────────────────────────────────────────────────────────

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.unit_settings.system = "METRIC"
    s.unit_settings.scale_length = 1.0


def collection(name):
    c = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(c)
    return c


# ── Parts: one primitive, one swatch ──────────────────────────────────────────

def _object(name, bm, swatch, coll, parent, bevel):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = False
    ob = bpy.data.objects.new(name, me)
    ob["swatch"] = swatch
    coll.objects.link(ob)
    ob.parent = parent
    if bevel and not swatch.startswith("emissive_"):
        m = ob.modifiers.new("bevel", "BEVEL")
        m.width = BEVEL
        m.segments = 1
        m.limit_method = "ANGLE"
        m.angle_limit = math.radians(35)
    return ob


def cyl(name, swatch, coll, parent, r1, r2, z0, z1, sides=8, x=0.0, y=0.0, rot=0.0, bevel=True, jitter=0.0, seed=0):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=sides, radius1=r1, radius2=max(r2, 0.0001),
                          depth=z1 - z0)
    if r2 <= 0.0:
        # a point: merge the top ring
        top = [v for v in bm.verts if v.co.z > 0.0]
        bmesh.ops.pointmerge(bm, verts=top, merge_co=Vector((0.0, 0.0, (z1 - z0) * 0.5)))
    if jitter > 0.0:
        rnd = random.Random(seed)
        for v in bm.verts:
            v.co.x += rnd.uniform(-jitter, jitter)
            v.co.y += rnd.uniform(-jitter, jitter)
    bmesh.ops.rotate(bm, verts=bm.verts, matrix=Matrix.Rotation(rot, 3, "Z"))
    bmesh.ops.translate(bm, verts=bm.verts, vec=Vector((x, y, (z0 + z1) * 0.5)))
    return _object(name, bm, swatch, coll, parent, bevel)


def box(name, swatch, coll, parent, sx, sy, sz, x=0.0, y=0.0, z0=0.0, rot=0.0, taper=1.0, tilt=(0.0, 0.0), bevel=True):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= sx
        v.co.y *= sy
        v.co.z = (v.co.z + 0.5) * sz
        if v.co.z > sz * 0.5 and taper != 1.0:
            v.co.x *= taper
            v.co.y *= taper
    m = Euler((tilt[0], tilt[1], rot), "XYZ").to_matrix()
    bmesh.ops.rotate(bm, verts=bm.verts, matrix=m)
    bmesh.ops.translate(bm, verts=bm.verts, vec=Vector((x, y, z0)))
    return _object(name, bm, swatch, coll, parent, bevel)


def prism(name, swatch, coll, parent, w, d, h, x=0.0, y=0.0, z0=0.0, rot=0.0, ridge_x=False, bevel=True):
    """A gable: a w (x) by d (y) base at z0, its ridge h above along y (along x with ridge_x)."""
    bm = bmesh.new()
    if ridge_x:
        pts = [(-w / 2, -d / 2, 0), (-w / 2, d / 2, 0), (-w / 2, 0, h), (w / 2, -d / 2, 0), (w / 2, d / 2, 0), (w / 2, 0, h)]
    else:
        pts = [(-w / 2, -d / 2, 0), (w / 2, -d / 2, 0), (0, -d / 2, h), (-w / 2, d / 2, 0), (w / 2, d / 2, 0), (0, d / 2, h)]
    v = [bm.verts.new(Vector(p)) for p in pts]
    for f in ((0, 1, 2), (3, 5, 4), (0, 3, 4, 1), (1, 4, 5, 2), (0, 2, 5, 3)):
        bm.faces.new([v[i] for i in f])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.rotate(bm, verts=bm.verts, matrix=Matrix.Rotation(rot, 3, "Z"))
    bmesh.ops.translate(bm, verts=bm.verts, vec=Vector((x, y, z0)))
    return _object(name, bm, swatch, coll, parent, bevel)


def sphere(name, swatch, coll, parent, rad, x=0.0, y=0.0, z0=0.0, squash=1.0, segs=(8, 5)):
    """A low sphere sitting on z0, squashed in z."""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs[0], v_segments=segs[1], radius=rad)
    for vt in bm.verts:
        vt.co.z *= squash
    bmesh.ops.translate(bm, verts=bm.verts, vec=Vector((x, y, z0 + rad * squash)))
    return _object(name, bm, swatch, coll, parent, False)


def root(asset_id, coll):
    e = bpy.data.objects.new(asset_id, None)
    e.empty_display_type = "PLAIN_AXES"
    coll.objects.link(e)
    return e


# ── Materials and the atlas ───────────────────────────────────────────────────

def atlas_material():
    m = bpy.data.materials.get("kaykit_atlas_mat")
    if m:
        return m
    img = bpy.data.images.load(ATLAS, check_existing=True)
    img.name = "hexagons_medieval"
    m = bpy.data.materials.new("kaykit_atlas_mat")
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.interpolation = "Closest"
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Metallic"].default_value = 0.0
    bsdf.inputs["Roughness"].default_value = 1.0
    return m


def emissive_material(name):
    m = bpy.data.materials.get(name)
    if m:
        return m
    c = EMISSIVE[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*c, 1.0)
    bsdf.inputs["Emission Color"].default_value = (*c, 1.0)
    bsdf.inputs["Emission Strength"].default_value = 2.0
    bsdf.inputs["Metallic"].default_value = 0.0
    bsdf.inputs["Roughness"].default_value = 0.0   # light, not ink: no outline on it
    return m


def remap(asset_root):
    """UV every part into its swatch (centre column; the middle 60% of the swatch by height over the whole asset,
    higher = lighter) and give it the atlas material, or its emissive one."""
    parts = [o for o in asset_root.children_recursive if o.type == "MESH"]
    zs = [(o.matrix_world @ v.co).z for o in parts for v in o.data.vertices]
    zmin, zmax = min(zs), max(zs)
    for o in parts:
        sw = o["swatch"]
        me = o.data
        if not me.uv_layers:
            me.uv_layers.new(name="UVMap")
        uv = me.uv_layers.active.data
        r, c = SWATCH.get(sw, (0, 2))
        for poly in me.polygons:
            for li in poly.loop_indices:
                z = (o.matrix_world @ me.vertices[me.loops[li].vertex_index].co).z
                t = (z - zmin) / max(zmax - zmin, 1e-4)
                uv[li].uv = ((c + 0.5) / 8.0, 1.0 - (r + 1) / 4.0 + 0.25 * (0.2 + 0.6 * t))
        me.materials.clear()
        me.materials.append(emissive_material(sw) if sw.startswith("emissive_") else atlas_material())


# ── The monuments ─────────────────────────────────────────────────────────────

def prior_pillar(coll):
    a = "d20_prior_pillar"
    r = root(a, coll)
    cyl("plinth_low", "stone_beige", coll, r, 0.34, 0.34, 0.0, 0.10, 8, rot=math.pi / 8)
    cyl("plinth_high", "stone_beige", coll, r, 0.27, 0.26, 0.10, 0.20, 8, rot=math.pi / 8)
    cyl("shaft_low", "stone_beige", coll, r, 0.15, 0.14, 0.20, 0.46, 6)
    cyl("ring_low", "stone_taupe", coll, r, 0.19, 0.19, 0.46, 0.50, 6)
    cyl("glass_low", "emissive_prior_teal", coll, r, 0.16, 0.035, 0.50, 0.66, 6, bevel=False)
    cyl("glass_high", "emissive_prior_teal", coll, r, 0.035, 0.16, 0.66, 0.82, 6, bevel=False)
    for k, ang in enumerate((90.0, 210.0, 330.0)):
        t = math.radians(ang)
        box("cage_%d" % k, "stone_beige", coll, r, 0.04, 0.04, 0.32, x=0.175 * math.cos(t), y=0.175 * math.sin(t),
            z0=0.50, rot=t, bevel=False)
    cyl("ring_high", "stone_taupe", coll, r, 0.19, 0.19, 0.82, 0.86, 6)
    cyl("shaft_high", "stone_beige", coll, r, 0.14, 0.12, 0.86, 1.10, 6)
    cyl("cap", "stone_beige", coll, r, 0.20, 0.16, 1.10, 1.20, 6)
    cyl("tip", "stone_taupe", coll, r, 0.10, 0.0, 1.20, 1.32, 6, bevel=False)
    for k, ang in enumerate((270.0, 30.0, 150.0)):   # runes on three shaft faces, the first facing the front (-Y)
        t = math.radians(ang)
        box("rune_%d" % k, "emissive_prior_teal", coll, r, 0.05, 0.012, 0.16, x=0.135 * math.cos(t),
            y=0.135 * math.sin(t), z0=0.25, rot=t + math.pi / 2, bevel=False)
    for k, (ang, s) in enumerate(((200.0, 0.09), (320.0, 0.07), (60.0, 0.06))):
        t = math.radians(ang)
        cyl("moss_%d" % k, "moss", coll, r, s, s * 0.4, 0.0, s * 0.7, 6, x=0.33 * math.cos(t), y=0.33 * math.sin(t),
            bevel=False)
    return r


def standing_stones(coll):
    a = "d21_standing_stones"
    r = root(a, coll)
    rnd = random.Random(21)
    heights = [0.62, 0.78, 0.55, 0.70, 0.0, 0.82, 0.58]
    swatches = ["stone_taupe", "stone_light", "stone_warm", "stone_taupe", "stone_light", "stone_warm", "stone_taupe"]
    for i in range(7):
        t = math.radians(i * 360.0 / 7.0 + 12.0)
        x, y = 0.62 * math.cos(t), 0.62 * math.sin(t)
        if heights[i] == 0.0:   # one stone has fallen outward
            box("stone_fallen", swatches[i], coll, r, 0.62, 0.17, 0.11, x=0.70 * math.cos(t), y=0.70 * math.sin(t),
                z0=0.0, rot=t, taper=0.85)
            continue
        lean = math.radians(rnd.uniform(3.0, 8.0))
        box("stone_%d" % i, swatches[i], coll, r, 0.17, 0.11, heights[i], x=x, y=y, z0=-0.02, rot=t + math.pi / 2,
            taper=0.72, tilt=(lean * math.cos(t + math.pi / 2), -lean * math.sin(t + math.pi / 2)))
        if i % 2 == 0:
            cyl("moss_%d" % i, "moss", coll, r, 0.07, 0.03, 0.0, 0.05, 6, x=x * 0.88, y=y * 0.88, bevel=False)
    box("altar_leg_a", "stone_dark", coll, r, 0.08, 0.20, 0.10, x=-0.12, y=0.0, z0=0.0)
    box("altar_leg_b", "stone_dark", coll, r, 0.08, 0.20, 0.10, x=0.12, y=0.0, z0=0.0)
    box("altar_top", "stone_warm", coll, r, 0.38, 0.25, 0.09, x=0.0, y=0.0, z0=0.10)
    box("altar_rune", "emissive_prior_teal", coll, r, 0.16, 0.045, 0.008, x=0.0, y=0.0, z0=0.19, bevel=False)
    return r


def hermit_tower(coll):
    a = "d8_hermit_tower"
    r = root(a, coll)
    cyl("rock", "stone_brown", coll, r, 0.50, 0.38, 0.0, 0.16, 7, jitter=0.04, seed=8)
    cyl("body", "stone_light", coll, r, 0.30, 0.26, 0.16, 1.40, 8, rot=math.pi / 8)
    cyl("band_low", "stone_dark", coll, r, 0.315, 0.31, 0.55, 0.60, 8, rot=math.pi / 8)
    cyl("band_high", "stone_dark", coll, r, 0.29, 0.29, 1.02, 1.07, 8, rot=math.pi / 8)
    box("step", "stone_warm", coll, r, 0.24, 0.10, 0.04, x=0.0, y=-0.36, z0=0.16)
    box("door", "wood_dark", coll, r, 0.16, 0.05, 0.30, x=0.0, y=-0.29, z0=0.18)
    box("window_front", "emissive_window", coll, r, 0.07, 0.03, 0.11, x=0.0, y=-0.27, z0=0.74, bevel=False)
    box("window_side", "emissive_window", coll, r, 0.03, 0.07, 0.11, x=0.27, y=0.0, z0=0.92, bevel=False)
    box("window_top", "emissive_window", coll, r, 0.07, 0.03, 0.10, x=0.0, y=-0.255, z0=1.16, bevel=False)
    cyl("gallery", "wood_dark", coll, r, 0.35, 0.35, 1.40, 1.45, 8, rot=math.pi / 8)
    for k in range(4):
        t = math.radians(45.0 + 90.0 * k)
        box("post_%d" % k, "wood_dark", coll, r, 0.04, 0.04, 0.23, x=0.21 * math.cos(t), y=0.21 * math.sin(t),
            z0=1.45, rot=t, bevel=False)
    cyl("lantern", "emissive_prior_teal", coll, r, 0.13, 0.12, 1.47, 1.66, 8, bevel=False)
    cyl("roof", "water_deep", coll, r, 0.34, 0.0, 1.68, 1.95, 8, rot=math.pi / 8, bevel=False)
    cyl("roof_rim", "wood_dark", coll, r, 0.25, 0.25, 1.66, 1.69, 8, rot=math.pi / 8, bevel=False)
    cyl("finial", "iron", coll, r, 0.025, 0.0, 1.95, 2.02, 6, bevel=False)
    return r


# ── The mission landmarks (08 §5, D2-D7) ──────────────────────────────────────

def demon_crypt(coll):
    """D2 (after its picked concept): a squat ruined crypt of black stone, a steep broken roof, buttresses, one jagged
    spire, a pointed doorway whose door hangs open on stairs glowing magenta; banners, candles, gravestones, a fence."""
    r = root("d2_demon_crypt", coll)
    box("plinth", "stone_dark", coll, r, 1.05, 1.0, 0.06, y=0.02)
    box("walls", "stone_dark", coll, r, 0.80, 0.72, 0.62, y=0.10, z0=0.06)
    prism("roof", "charcoal", coll, r, 0.98, 0.86, 0.60, y=0.10, z0=0.68)
    box("roof_break", "demon_red", coll, r, 0.16, 0.30, 0.03, x=-0.20, y=0.18, z0=0.92, tilt=(0.0, 0.7), bevel=False)
    for sx in (-1.0, 1.0):
        for k, yy in enumerate((-0.25, 0.46)):
            box("buttress_%d_%d" % (sx, k), "stone_dark", coll, r, 0.12, 0.14, 0.80, x=sx * 0.44, y=yy, z0=0.06, taper=0.6)
            cyl("spike_%d_%d" % (sx, k), "stone_dark", coll, r, 0.06, 0.0, 0.86, 1.02, 4, x=sx * 0.44, y=yy,
                rot=math.pi / 4, bevel=False)
    box("door_frame", "stone_light", coll, r, 0.40, 0.06, 0.48, y=-0.27, z0=0.06)
    prism("door_arch", "stone_light", coll, r, 0.40, 0.06, 0.16, y=-0.27, z0=0.54)
    box("door_dark", "charcoal", coll, r, 0.27, 0.07, 0.40, y=-0.275, z0=0.06, bevel=False)
    box("door_glow", "emissive_demon", coll, r, 0.21, 0.02, 0.30, y=-0.315, z0=0.07, bevel=False)
    for k in range(3):   # steps up to the door, lit from below
        box("step_%d" % k, "stone_dark", coll, r, 0.36 - 0.03 * k, 0.09, 0.06 * (k + 1), y=-0.50 + 0.07 * k, z0=0.0)
        box("step_glow_%d" % k, "emissive_demon", coll, r, 0.20, 0.06, 0.01, y=-0.50 + 0.07 * k, z0=0.06 * (k + 1),
            bevel=False)
    box("door_leaf", "wood_dark", coll, r, 0.16, 0.03, 0.40, x=0.24, y=-0.40, z0=0.06, rot=math.radians(55))
    box("spire_base", "stone_dark", coll, r, 0.18, 0.18, 0.30, x=-0.28, y=-0.16, z0=0.96)
    cyl("spire", "stone_dark", coll, r, 0.11, 0.0, 1.26, 1.98, 4, x=-0.28, y=-0.16, rot=math.pi / 4, bevel=False)
    for k, yy in enumerate((0.02, 0.32)):
        box("banner_%d" % k, "cloth_red", coll, r, 0.02, 0.13, 0.30, x=-0.415, y=yy, z0=0.30, bevel=False)
    for k, (cx, cy) in enumerate(((0.36, -0.42), (-0.36, -0.44))):
        box("candle_base_%d" % k, "stone_dark", coll, r, 0.14, 0.10, 0.05, x=cx, y=cy)
        for j, (dx, hh) in enumerate(((-0.03, 0.12), (0.03, 0.09))):
            cyl("candle_%d_%d" % (k, j), "bone_white", coll, r, 0.025, 0.025, 0.05, 0.05 + hh, 6, x=cx + dx, y=cy,
                bevel=False)
            cyl("flame_%d_%d" % (k, j), "emissive_embers", coll, r, 0.014, 0.0, 0.05 + hh, 0.09 + hh, 4, x=cx + dx,
                y=cy, bevel=False)
    for k, (gx, gy, rot, tilt) in enumerate(((0.58, 0.40, -0.3, 0.12), (-0.60, -0.10, 0.4, -0.15))):
        box("grave_%d" % k, "stone_light", coll, r, 0.18, 0.06, 0.26, x=gx, y=gy, rot=rot, taper=0.8, tilt=(tilt, 0.0))
    for k in range(6):   # the rusted fence along the back left
        fy = 0.62 - 0.14 * k
        box("fence_post_%d" % k, "iron", coll, r, 0.025, 0.025, 0.26, x=-0.62, y=fy, bevel=False)
        cyl("fence_tip_%d" % k, "iron", coll, r, 0.02, 0.0, 0.26, 0.31, 4, x=-0.62, y=fy, bevel=False)
    for k, z in enumerate((0.08, 0.20)):
        box("fence_rail_%d" % k, "iron", coll, r, 0.02, 0.72, 0.02, x=-0.62, y=0.27, z0=z, bevel=False)
    for k, (tx, ty) in enumerate(((0.62, -0.05), (0.05, -0.62), (-0.35, 0.62))):
        cyl("dead_grass_%d" % k, "stone_taupe", coll, r, 0.05, 0.0, 0.0, 0.09, 4, x=tx, y=ty, bevel=False)
    return r


def dragon_lair(coll):
    """D3: a steep faceted crag round a dark cave mouth, claw scars and scorch, a horned skull half-buried at the lip,
    bones, a glint of gold inside. About a KayKit mountain's size (1.8 x 1.9 m), under 1.8 m."""
    r = root("d3_dragon_lair", coll)
    cyl("crag_base", "stone_brown", coll, r, 0.86, 0.66, 0.0, 0.55, 7, y=0.12, jitter=0.07, seed=31)
    cyl("crag_mid", "stone_warm", coll, r, 0.60, 0.36, 0.55, 1.15, 7, x=0.05, y=0.18, jitter=0.06, seed=32, rot=0.3)
    cyl("crag_top", "stone_warm", coll, r, 0.34, 0.06, 1.15, 1.62, 6, x=0.10, y=0.22, jitter=0.05, seed=33, rot=0.6)
    cyl("boulder", "stone_brown", coll, r, 0.32, 0.18, 0.0, 0.42, 6, x=0.58, y=0.36, jitter=0.04, seed=34)
    box("cave_mouth", "charcoal", coll, r, 0.50, 0.24, 0.44, x=-0.06, y=-0.52, z0=0.0, taper=0.8, bevel=False)
    prism("cave_lip", "stone_brown", coll, r, 0.66, 0.30, 0.16, x=-0.06, y=-0.50, z0=0.44)
    for k in range(3):   # claw scars across the crag's face
        box("scar_%d" % k, "charcoal", coll, r, 0.03, 0.02, 0.34, x=0.30 + 0.07 * k, y=-0.44 + 0.02 * k, z0=0.60,
            tilt=(0.0, 0.35), bevel=False)
    for k, (sx, sz) in enumerate(((-0.40, 0.48), (0.22, 0.50))):
        box("scorch_%d" % k, "charcoal", coll, r, 0.22, 0.02, 0.08, x=sx, y=-0.62, z0=sz, rot=0.2 * (k * 2 - 1),
            bevel=False)
    for k, (gx, gz) in enumerate(((-0.14, 0.04), (-0.02, 0.06), (0.06, 0.03), (-0.08, 0.10))):
        box("gold_%d" % k, "emissive_gold", coll, r, 0.035, 0.035, 0.035, x=gx, y=-0.66, z0=gz, rot=0.6 * k, bevel=False)
    box("skull", "bone_white", coll, r, 0.24, 0.28, 0.14, x=0.34, y=-0.78, z0=0.0, rot=-0.4, taper=0.8)
    box("skull_snout", "bone_white", coll, r, 0.14, 0.14, 0.09, x=0.26, y=-0.92, z0=0.0, rot=-0.4)
    for k, sx in enumerate((-1.0, 1.0)):
        box("eye_%d" % k, "charcoal", coll, r, 0.04, 0.03, 0.03, x=0.34 + 0.07 * sx, y=-0.88 + 0.03 * sx, z0=0.07,
            rot=-0.4, bevel=False)
        cyl("horn_%d" % k, "bone_white", coll, r, 0.04, 0.0, 0.08, 0.34, 5, x=0.36 + 0.09 * sx, y=-0.70, bevel=False)
    for k, (bx, by, rot) in enumerate(((-0.42, -0.74, 0.6), (0.02, -0.86, -0.2), (0.58, -0.40, 1.2))):
        box("bone_%d" % k, "bone_white", coll, r, 0.20, 0.03, 0.03, x=bx, y=by, rot=rot, bevel=False)
    return r


def bandit_hideout(coll):
    """D4: a ring of sharpened logs with a gate gap toward the front, two patched tents, a campfire, a lookout on
    stilts, stolen crates and a barrel, a torn red flag."""
    r = root("d4_bandit_hideout", coll)
    rnd = random.Random(44)
    k = 0
    for deg in range(0, 360, 15):
        if abs(deg - 270) <= 22:   # the gate, facing the front
            continue
        t = math.radians(deg)
        h = rnd.uniform(0.30, 0.40)
        x, y = 0.80 * math.cos(t), 0.80 * math.sin(t)
        cyl("log_%d" % k, "wood_old", coll, r, 0.045, 0.045, 0.0, h, 6, x=x, y=y, bevel=False)
        cyl("log_tip_%d" % k, "wood_old", coll, r, 0.045, 0.0, h, h + 0.08, 6, x=x, y=y, bevel=False)
        k += 1
    prism("tent_a", "sand_plaster", coll, r, 0.40, 0.50, 0.34, x=-0.30, y=0.26, rot=math.radians(20))
    prism("tent_b", "parchment", coll, r, 0.36, 0.46, 0.30, x=0.34, y=0.30, rot=math.radians(-15))
    box("patch", "cloth_red", coll, r, 0.10, 0.02, 0.08, x=-0.36, y=0.03, z0=0.10, rot=math.radians(20), bevel=False)
    for j in range(6):
        t = math.radians(j * 60)
        cyl("fire_stone_%d" % j, "stone_light", coll, r, 0.035, 0.03, 0.0, 0.04, 5, x=0.12 * math.cos(t),
            y=-0.18 + 0.12 * math.sin(t), bevel=False)
    box("fire_log_a", "wood_dark", coll, r, 0.18, 0.04, 0.04, y=-0.18, rot=0.6, bevel=False)
    box("fire_log_b", "wood_dark", coll, r, 0.18, 0.04, 0.04, y=-0.18, rot=-0.6, bevel=False)
    cyl("flames", "emissive_embers", coll, r, 0.07, 0.0, 0.03, 0.20, 5, y=-0.18, bevel=False)
    for j, (px, py) in enumerate(((-0.56, -0.08), (-0.36, -0.08), (-0.56, -0.28), (-0.36, -0.28))):
        box("stilt_%d" % j, "wood_dark", coll, r, 0.035, 0.035, 0.72, x=px, y=py, bevel=False)
    box("platform", "wood_light", coll, r, 0.30, 0.30, 0.04, x=-0.46, y=-0.18, z0=0.72)
    prism("lookout_roof", "wood_old", coll, r, 0.32, 0.32, 0.14, x=-0.46, y=-0.18, z0=0.98)
    for j in range(2):
        box("roof_post_%d" % j, "wood_dark", coll, r, 0.03, 0.03, 0.22, x=-0.58 + 0.24 * j, y=-0.18, z0=0.76,
            bevel=False)
    box("crate_a", "wood_light", coll, r, 0.14, 0.14, 0.14, x=0.52, y=-0.12, rot=0.3)
    box("crate_b", "wood_light", coll, r, 0.11, 0.11, 0.11, x=0.56, y=-0.12, z0=0.14, rot=0.8)
    cyl("barrel", "wood_dark", coll, r, 0.07, 0.07, 0.0, 0.15, 8, x=0.40, y=-0.30)
    box("flag_pole", "wood_dark", coll, r, 0.025, 0.025, 0.72, x=0.10, y=0.55, bevel=False)
    box("flag", "cloth_red", coll, r, 0.22, 0.01, 0.13, x=0.21, y=0.55, z0=0.56, bevel=False)
    return r


def goblin_warren(coll):
    """D5: a grassy mound burrowed full of dark holes, two crude huts of sticks and hide on top, a painted grinning
    totem, junk piles. Mischievous, not horror."""
    r = root("d5_goblin_warren", coll)
    cyl("mound", "stone_brown", coll, r, 0.84, 0.50, 0.0, 0.30, 8, jitter=0.05, seed=51)   # dug earth
    cyl("mound_grass", "grass", coll, r, 0.50, 0.40, 0.30, 0.40, 8, jitter=0.03, seed=53)
    cyl("mound_top", "grass", coll, r, 0.40, 0.26, 0.40, 0.48, 8, jitter=0.03, seed=52)
    for k in range(5):   # holes on the slope, facing out
        t = math.radians(-60 + k * 52)
        box("hole_%d" % k, "charcoal", coll, r, 0.22, 0.07, 0.15, x=0.68 * math.cos(t), y=0.68 * math.sin(t), z0=0.03,
            rot=t + math.pi / 2, tilt=(math.radians(-35) * math.sin(t + math.pi / 2), math.radians(35) * math.cos(t + math.pi / 2)),
            bevel=False)
    for k, (hx, hy, hz, rr) in enumerate(((-0.14, 0.10, 0.47, 0.19), (0.20, -0.06, 0.46, 0.16))):
        cyl("hut_%d" % k, "wood_old", coll, r, rr, 0.0, hz, hz + rr * 1.9, 6, x=hx, y=hy, rot=0.3 * k, bevel=False)
        box("hide_%d" % k, "sand_plaster", coll, r, rr * 0.8, 0.02, rr * 0.7, x=hx + 0.02, y=hy - rr * 0.55, z0=hz + 0.05,
            bevel=False)
        box("hut_door_%d" % k, "charcoal", coll, r, rr * 0.45, 0.02, rr * 0.6, x=hx, y=hy - rr * 0.62, z0=hz,
            bevel=False)
    cyl("totem", "wood_dark", coll, r, 0.055, 0.05, 0.12, 0.78, 6, x=0.46, y=-0.40, bevel=False)
    box("totem_face", "cloth_red", coll, r, 0.10, 0.03, 0.12, x=0.46, y=-0.455, z0=0.56, bevel=False)
    box("totem_grin", "gold_straw", coll, r, 0.08, 0.035, 0.03, x=0.46, y=-0.46, z0=0.58, bevel=False)
    for k, sx in enumerate((-1.0, 1.0)):
        cyl("totem_horn_%d" % k, "bone_white", coll, r, 0.025, 0.0, 0.74, 0.86, 4, x=0.46 + 0.05 * sx, y=-0.40,
            bevel=False)
    for k, (jx, jy) in enumerate(((-0.58, -0.40), (0.62, 0.30), (-0.30, -0.66))):
        box("junk_a_%d" % k, "iron", coll, r, 0.09, 0.07, 0.05, x=jx, y=jy, rot=0.5 * k, bevel=False)
        box("junk_b_%d" % k, "wood_light", coll, r, 0.07, 0.05, 0.06, x=jx + 0.06, y=jy + 0.03, z0=0.03, rot=-0.4,
            bevel=False)
    return r


def slime_bog(coll):
    """D6: murky water pools in mud, clumps of reeds, two dead trees, three glossy slimes (separate objects slime_01..03
    so Godot can bounce them), a few bubbles."""
    r = root("d6_slime_bog", coll)
    pools = ((-0.22, 0.12, 0.40), (0.36, -0.26, 0.28), (0.24, 0.46, 0.22))
    for k, (px, py, pr) in enumerate(pools):
        cyl("mud_%d" % k, "stone_brown", coll, r, pr + 0.07, pr + 0.05, 0.0, 0.015, 8, x=px, y=py, jitter=0.03,
            seed=60 + k, bevel=False)
        cyl("pool_%d" % k, "moss", coll, r, pr, pr, 0.015, 0.03, 8, x=px, y=py, jitter=0.03, seed=70 + k, bevel=False)
    rnd = random.Random(66)
    k = 0
    for (cx, cy) in ((-0.62, 0.0), (0.05, -0.30), (0.60, 0.18), (-0.30, 0.60), (0.0, 0.30)):
        for j in range(4):
            cyl("reed_%d" % k, "grass", coll, r, 0.016, 0.0, 0.0, rnd.uniform(0.16, 0.28), 4,
                x=cx + rnd.uniform(-0.06, 0.06), y=cy + rnd.uniform(-0.06, 0.06), bevel=False)
            k += 1
    for t, (tx, ty) in enumerate(((-0.52, -0.42), (0.58, 0.52))):
        cyl("dead_trunk_%d" % t, "wood_old", coll, r, 0.05, 0.03, 0.0, 0.62, 6, x=tx, y=ty, bevel=False)
        for b, (ang, zz) in enumerate(((0.6, 0.40), (-0.7, 0.50), (2.2, 0.32))):
            box("dead_branch_%d_%d" % (t, b), "wood_old", coll, r, 0.20, 0.025, 0.025, x=tx + 0.08 * math.cos(ang),
                y=ty + 0.08 * math.sin(ang), z0=zz, rot=ang, tilt=(0.0, -0.5), bevel=False)
    for k, (sx, sy, rad) in enumerate(((-0.24, 0.10, 0.12), (0.36, -0.24, 0.09), (0.22, 0.46, 0.07))):
        sphere("slime_%02d" % (k + 1), "emissive_slime", coll, r, rad, x=sx, y=sy, z0=0.025, squash=0.72)
    for k, (bx, by) in enumerate(((-0.06, 0.24), (0.46, -0.16), (-0.36, -0.04))):
        sphere("bubble_%d" % k, "water_light", coll, r, 0.025, x=bx, y=by, z0=0.025, segs=(6, 4))
    return r


def herb_glade(coll):
    """D7: a peaceful meadow: clusters of pale blue and white flowers, one mossy standing stone, a small stream crossing
    a corner. Gentle and safe; cheap (≤ 1,200 tris)."""
    r = root("d7_herb_glade", coll)
    for k, (sx, sy, rot) in enumerate(((0.52, -0.62, 0.55), (0.70, -0.30, 1.05), (0.80, 0.05, 1.45))):
        box("stream_%d" % k, "water_light", coll, r, 0.40, 0.14, 0.02, x=sx, y=sy, rot=rot, bevel=False)
    box("stone", "stone_light", coll, r, 0.18, 0.12, 0.50, x=-0.20, y=0.26, taper=0.75, tilt=(0.06, -0.08))
    box("stone_moss", "moss", coll, r, 0.15, 0.10, 0.04, x=-0.22, y=0.26, z0=0.48, bevel=False)
    rnd = random.Random(77)
    k = 0
    for (cx, cy) in ((-0.50, -0.30), (0.05, -0.40), (0.20, 0.10), (-0.55, 0.30), (0.10, 0.55), (-0.15, -0.05)):
        for j in range(4):
            fx, fy = cx + rnd.uniform(-0.08, 0.08), cy + rnd.uniform(-0.08, 0.08)
            hh = rnd.uniform(0.06, 0.11)
            cyl("leaf_%d" % k, "grass", coll, r, 0.03, 0.0, 0.0, hh, 4, x=fx, y=fy, bevel=False)
            box("flower_%d" % k, "water_light" if j % 2 == 0 else "bone_white", coll, r, 0.035, 0.035, 0.03, x=fx, y=fy,
                z0=hh, rot=0.785, bevel=False)
            k += 1
    return r


# ── New hexes (2026-12-01, after the picked n8n concepts, 08 §5-F) ────────────

def rod(name, swatch, coll, parent, p0, p1, r1, r2=None, sides=6, bevel=False):
    """A cylinder (a cone with r2) from point p0 to point p1, any direction."""
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    r2 = r1 if r2 is None else r2
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=sides, radius1=r1, radius2=max(r2, 0.0001),
                          depth=max(d.length, 1e-4))
    if d.length > 1e-6:
        q = Vector((0.0, 0.0, 1.0)).rotation_difference(d.normalized())
        bmesh.ops.rotate(bm, verts=bm.verts, matrix=q.to_matrix())
    bmesh.ops.translate(bm, verts=bm.verts, vec=(p0 + p1) * 0.5)
    return _object(name, bm, swatch, coll, parent, bevel)


def disc(name, swatch, coll, parent, rad, thick, x, y, z, yaw=0.0, sides=10):
    """A wheel or a gong standing on edge, its axle along yaw."""
    a = Vector((math.cos(yaw), math.sin(yaw), 0.0)) * (thick * 0.5)
    c = Vector((x, y, z))
    return rod(name, swatch, coll, parent, c - a, c + a, rad, sides=sides)


def cover(name, swatch, coll, parent, rad, length, x, y, z, yaw=0.0, sides=10):
    """A half cylinder, round side up, its flat side at z, along yaw: a wagon's canvas."""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=sides, radius1=rad, radius2=rad, depth=length)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0.0, 0.0, 0.0),
                           plane_no=(1.0, 0.0, 0.0), clear_inner=True)
    bmesh.ops.rotate(bm, verts=bm.verts, matrix=Matrix.Rotation(-math.pi / 2, 3, "Y"))   # axis to X, the half up
    bmesh.ops.rotate(bm, verts=bm.verts, matrix=Matrix.Rotation(yaw, 3, "Z"))
    bmesh.ops.translate(bm, verts=bm.verts, vec=Vector((x, y, z)))
    return _object(name, bm, swatch, coll, parent, False)


def strip(name, swatch, coll, parent, p0, p1, width, height=0.006, z0=0.0):
    """A flat strip on the ground from (x, y) p0 to p1: roads, ruts, sigil lines."""
    dx, dy = p1[0] - p0[0], p1[1] - p0[1]
    return box(name, swatch, coll, parent, math.hypot(dx, dy), width, height, x=(p0[0] + p1[0]) / 2,
               y=(p0[1] + p1[1]) / 2, z0=z0, rot=math.atan2(dy, dx), bevel=False)


def pivot(name, coll, parent, x=0.0, y=0.0, z=0.0, yaw=0.0, roll=0.0):
    """An empty to build a group in its own frame: turned by yaw, rolled about its own X by roll."""
    e = bpy.data.objects.new(name, None)
    e.empty_display_type = "PLAIN_AXES"
    coll.objects.link(e)
    e.parent = parent
    e.location = (x, y, z)
    e.rotation_euler = Euler((roll, 0.0, yaw), "XYZ")
    return e


def pine(name, coll, parent, x, y, s=1.0, z0=0.0):
    cyl(name + "_trunk", "wood_dark", coll, parent, 0.03 * s, 0.025 * s, z0, z0 + 0.10 * s, 6, x=x, y=y, bevel=False)
    for k, (rr, za, zb) in enumerate(((0.15, 0.07, 0.30), (0.115, 0.20, 0.41), (0.08, 0.31, 0.52))):
        cyl("%s_%d" % (name, k), "grass", coll, parent, rr * s, 0.0, z0 + za * s, z0 + zb * s, 7, x=x, y=y,
            bevel=False)


def bush(name, swatch, coll, parent, x, y, z0, rad, squash=0.75):
    return sphere(name, swatch, coll, parent, rad, x=x, y=y, z0=z0, squash=squash, segs=(7, 4))


def wagon(prefix, coll, parent, x, y, yaw, z=0.0, roll=0.0, canvas="parchment", torn=False, wheels=4):
    """A covered wagon built along its own +X (a 0.46 m bed, the shafts to +X), under a pivot at (x, y, z) turned by
    yaw and rolled onto its side by roll; wheels < 4 leaves the last ones off. Returns the pivot."""
    p = pivot(prefix, coll, parent, x, y, z, yaw, roll)
    box(prefix + "_bed", "wood_light", coll, p, 0.46, 0.22, 0.07, z0=0.10)
    box(prefix + "_rail", "wood_dark", coll, p, 0.48, 0.24, 0.02, z0=0.165, bevel=False)
    cover(prefix + "_canvas", canvas, coll, p, 0.11, 0.38, -0.02, 0.0, 0.175)
    if torn:
        box(prefix + "_tear", "charcoal", coll, p, 0.10, 0.02, 0.06, x=0.03, y=-0.095, z0=0.20, tilt=(0.5, 0.0),
            bevel=False)
    for k, (wx, wy) in enumerate(((0.15, -0.125), (-0.15, -0.125), (0.15, 0.125), (-0.15, 0.125))):
        if k < wheels:
            disc("%s_wheel_%d" % (prefix, k), "wood_dark", coll, p, 0.08, 0.025, wx, wy, 0.08, yaw=math.pi / 2)
    for k, wx in enumerate((0.15, -0.15)):
        rod("%s_axle_%d" % (prefix, k), "iron", coll, p, (wx, -0.12, 0.08), (wx, 0.12, 0.08), 0.012, sides=4)
    for k, s in enumerate((-1.0, 1.0)):
        rod("%s_shaft_%d" % (prefix, k), "wood_dark", coll, p, (0.22, 0.06 * s, 0.11), (0.44, 0.07 * s, 0.03),
            0.012, sides=4)
    return p


def campfire(prefix, coll, parent, x, y, pot=True):
    for j in range(6):
        t = math.radians(j * 60)
        cyl("%s_stone_%d" % (prefix, j), "stone_light", coll, parent, 0.03, 0.025, 0.0, 0.035, 5,
            x=x + 0.10 * math.cos(t), y=y + 0.10 * math.sin(t), bevel=False)
    box(prefix + "_log_a", "wood_dark", coll, parent, 0.15, 0.035, 0.035, x=x, y=y, rot=0.6, bevel=False)
    box(prefix + "_log_b", "wood_dark", coll, parent, 0.15, 0.035, 0.035, x=x, y=y, rot=-0.6, bevel=False)
    cyl(prefix + "_flames", "emissive_embers", coll, parent, 0.06, 0.0, 0.03, 0.17, 5, x=x, y=y, bevel=False)
    if pot:
        for j in range(3):
            t = math.radians(90 + j * 120)
            rod("%s_tripod_%d" % (prefix, j), "wood_dark", coll, parent, (x + 0.13 * math.cos(t),
                y + 0.13 * math.sin(t), 0.0), (x, y, 0.30), 0.01, sides=4)
        sphere(prefix + "_pot", "iron", coll, parent, 0.05, x=x, y=y, z0=0.14, squash=0.9, segs=(8, 5))


def refugee_camp(coll):
    """D9 (refugee_escort; after its pick v1): families resting beside a road: three patched tents, two covered
    wagons, a campfire with a pot, bundles and crates, a washing line, two stake-and-rope fence runs, pines behind."""
    r = root("d9_refugee_camp", coll)
    strip("road", "sand_plaster", coll, r, (-0.95, -0.22), (0.95, -0.49), 0.30, height=0.01)
    for k, (tx, ty, w, d, h, rot, cloth, patch) in enumerate((
            (-0.45, 0.30, 0.26, 0.32, 0.22, 0.4, "cloth_red", "kaykit_blue"),
            (-0.10, 0.52, 0.24, 0.30, 0.20, -0.3, "kaykit_blue", "parchment"),
            (0.26, 0.48, 0.24, 0.30, 0.21, 0.2, "parchment", "cloth_red"))):
        prism("tent_%d" % k, cloth, coll, r, w, d, h, x=tx, y=ty, rot=rot)
        box("tent_patch_%d" % k, patch, coll, r, 0.07, 0.015, 0.06, x=tx + 0.04 * math.cos(rot),
            y=ty - d * 0.5 * math.cos(rot) - 0.004, z0=0.05, rot=rot, bevel=False)
        box("tent_door_%d" % k, "charcoal", coll, r, 0.06, 0.015, 0.09, x=tx - 0.05 * math.cos(rot),
            y=ty - d * 0.5 * math.cos(rot) - 0.005, z0=0.0, rot=rot, bevel=False)
    wagon("wagon_a", coll, r, 0.52, 0.12, -1.9, canvas="parchment")
    wagon("wagon_b", coll, r, -0.58, 0.0, -0.3, canvas="sand_plaster")
    box("wagon_b_patch", "cloth_red", coll, r, 0.08, 0.02, 0.06, x=-0.60, y=-0.115, z0=0.21, rot=-0.3, bevel=False)
    campfire("fire", coll, r, 0.0, 0.12)
    for k, (sx, sy, rad) in enumerate(((0.16, 0.22, 0.05), (0.23, 0.17, 0.04), (-0.20, 0.30, 0.045))):
        bush("sack_%d" % k, "sand_plaster", coll, r, sx, sy, 0.0, rad, squash=1.1)
    box("crate_a", "wood_light", coll, r, 0.10, 0.10, 0.10, x=-0.26, y=0.08, rot=0.3)
    box("crate_b", "wood_light", coll, r, 0.08, 0.08, 0.08, x=-0.25, y=0.09, z0=0.10, rot=0.8)
    box("chest", "wood_dark", coll, r, 0.12, 0.08, 0.07, x=0.30, y=0.27, rot=-0.4)
    box("chest_band", "gold_straw", coll, r, 0.125, 0.085, 0.015, x=0.30, y=0.27, z0=0.045, rot=-0.4, bevel=False)
    for k, (px, py) in enumerate(((0.40, 0.66), (0.70, 0.44))):   # the washing line
        rod("line_post_%d" % k, "wood_dark", coll, r, (px, py, 0.0), (px, py, 0.26), 0.012, sides=4)
    rod("line", "parchment", coll, r, (0.40, 0.66, 0.25), (0.70, 0.44, 0.25), 0.004, sides=4)
    for k, (t, cloth) in enumerate(((0.25, "cloth_red"), (0.5, "kaykit_blue"), (0.75, "bone_white"))):
        box("washing_%d" % k, cloth, coll, r, 0.06, 0.01, 0.07, x=0.40 + 0.30 * t, y=0.66 - 0.22 * t, z0=0.18,
            rot=-0.63, bevel=False)
    for run, pts in enumerate((((-0.88, -0.10), (-0.84, 0.14), (-0.80, 0.38), (-0.66, 0.52), (-0.52, 0.64)),
                               ((0.62, 0.62), (0.76, 0.46), (0.88, 0.28), (0.90, 0.06), (0.90, -0.12)))):
        for k, (px, py) in enumerate(pts):
            box("fence_%d_%d" % (run, k), "wood_dark", coll, r, 0.03, 0.03, 0.15, x=px, y=py, bevel=False)
            if k:
                qx, qy = pts[k - 1]
                rod("rope_%d_%d" % (run, k), "parchment", coll, r, (qx, qy, 0.11), (px, py, 0.11), 0.006, sides=4)
    for k, (px, py, s) in enumerate(((-0.34, 0.80, 1.0), (-0.08, 0.88, 1.15), (0.17, 0.82, 0.9))):
        pine("pine_%d" % k, coll, r, px, py, s)
    for k, (gx, gy) in enumerate(((-0.70, -0.42), (0.60, -0.70), (-0.20, 0.72))):
        cyl("tuft_%d" % k, "grass", coll, r, 0.05, 0.0, 0.0, 0.08, 4, x=gx, y=gy, bevel=False)
    return r


def broken_caravan(coll):
    """D10 (missing_caravan; after its pick v1): an ambush on a dirt road: one wagon upright with a torn canvas and
    arrows in it, one tipped on its side, loose wheels, spilled crates, barrels and bolts of cloth, a lost hat, arrows
    in the ground, hoof prints running off into a stand of pines. No bodies."""
    r = root("d10_broken_caravan", coll)
    strip("road", "sand_plaster", coll, r, (-0.48, 0.84), (0.48, -0.84), 0.40, height=0.01)
    for k, s in enumerate((-1.0, 1.0)):
        o = 0.085 * s
        strip("rut_%d" % k, "stone_brown", coll, r, (-0.47 + o * 0.87, 0.82 + o * 0.5),
              (0.47 + o * 0.87, -0.82 + o * 0.5), 0.025, height=0.004, z0=0.01)
    wa = wagon("wagon_a", coll, r, -0.34, 0.30, -0.9, canvas="parchment", torn=True)
    for k, (ax, ay, az) in enumerate(((-0.10, -0.06, 0.26), (0.04, -0.09, 0.22), (0.10, 0.07, 0.27))):
        rod("wagon_a_arrow_%d" % k, "wood_old", coll, wa, (ax, ay, az), (ax + 0.05, ay - 0.10, az + 0.05), 0.006,
            sides=4)
        box("wagon_a_fletch_%d" % k, "cloth_red", coll, wa, 0.02, 0.006, 0.025, x=ax + 0.05, y=ay - 0.10,
            z0=az + 0.04, bevel=False)
    wagon("wagon_b", coll, r, 0.24, -0.26, 0.5, z=0.14, roll=math.radians(80), canvas="sand_plaster", torn=True,
          wheels=3)
    cyl("loose_wheel", "wood_dark", coll, r, 0.08, 0.08, 0.0, 0.025, 10, x=0.54, y=-0.52, bevel=False)
    disc("leaning_wheel", "wood_dark", coll, r, 0.08, 0.025, -0.02, -0.52, 0.08, yaw=0.3)
    for k, (cx, cy, s, rot) in enumerate(((-0.10, -0.12, 0.10, 0.4), (0.00, -0.02, 0.08, 1.1), (-0.30, -0.18, 0.09,
                                                                                                   0.2))):
        box("crate_%d" % k, "wood_light", coll, r, s, s, s, x=cx, y=cy, rot=rot)
    cyl("barrel_up", "wood_dark", coll, r, 0.06, 0.06, 0.0, 0.14, 8, x=-0.12, y=0.42)
    rod("barrel_down", "wood_dark", coll, r, (0.10, 0.28, 0.06), (0.24, 0.36, 0.06), 0.06, sides=8)
    for k, (bx, by, cloth, rot) in enumerate(((-0.20, 0.02, "cloth_red", 0.3), (0.08, -0.40, "kaykit_blue", -0.6),
                                             (-0.04, 0.12, "moss", 1.4))):
        rod("cloth_bolt_%d" % k, cloth, coll, r, (bx - 0.07 * math.cos(rot), by - 0.07 * math.sin(rot), 0.025),
            (bx + 0.07 * math.cos(rot), by + 0.07 * math.sin(rot), 0.025), 0.025, sides=6)
    bush("sack", "sand_plaster", coll, r, 0.30, 0.02, 0.0, 0.045, squash=1.0)
    cyl("hat_brim", "stone_brown", coll, r, 0.055, 0.055, 0.0, 0.01, 8, x=-0.52, y=-0.30, bevel=False)
    cyl("hat_crown", "stone_brown", coll, r, 0.032, 0.028, 0.01, 0.05, 8, x=-0.52, y=-0.30, bevel=False)
    for k, (ax, ay, lean) in enumerate(((-0.62, -0.02, 0.5), (-0.44, -0.46, -0.4), (0.44, 0.06, 0.7))):
        rod("ground_arrow_%d" % k, "wood_old", coll, r, (ax, ay, 0.0), (ax + 0.05 * math.cos(lean),
            ay + 0.05 * math.sin(lean), 0.13), 0.006, sides=4)
    for k in range(6):   # hoof prints off the road toward the pines
        t = k / 5.0
        px, py = 0.10 + 0.42 * t, 0.22 + 0.22 * t
        for j, o in enumerate((-0.03, 0.03)):
            box("hoof_%d_%d" % (k, j), "stone_brown", coll, r, 0.025, 0.03, 0.006, x=px - 0.5 * o, y=py + o,
                z0=0.0, rot=0.48, bevel=False)
    for k, (px, py, s) in enumerate(((0.56, 0.58, 1.1), (0.78, 0.36, 1.0), (0.42, 0.74, 0.85), (0.80, 0.08, 0.9),
                                     (0.62, 0.30, 0.8))):
        pine("pine_%d" % k, coll, r, px, py, s)
    for k, (gx, gy) in enumerate(((-0.75, 0.10), (-0.70, -0.40), (0.35, -0.75), (-0.10, 0.75))):
        cyl("tuft_%d" % k, "grass", coll, r, 0.05, 0.0, 0.0, 0.08, 4, x=gx, y=gy, bevel=False)
    return r


def master_dojo(coll):
    """D22 (the master's dojo, 03_STORY_BIBLE "The master's dojo"; after its pick v2): a walled compound on a low hill,
    a stair up to a roofed gate, a long training hall with a layered sweeping dark roof, a raked sand yard with
    practice dummies, a weapon rack, a bronze gong in a frame, two stone lanterns, a leaning pine and a small pond."""
    r = root("d22_master_dojo", coll)
    cyl("hill", "stone_brown", coll, r, 0.84, 0.78, 0.0, 0.11, 8, rot=math.pi / 8, jitter=0.02, seed=22)
    Z = 0.125
    cyl("hill_top", "grass", coll, r, 0.79, 0.79, 0.11, Z, 8, rot=math.pi / 8, bevel=False)
    box("yard", "sand_plaster", coll, r, 0.92, 0.50, 0.008, x=0.08, y=-0.18, z0=Z, bevel=False)
    for k, yy in enumerate((-0.30, -0.18, -0.06)):   # raked lines
        box("rake_%d" % k, "stone_beige", coll, r, 0.60, 0.012, 0.004, x=0.16, y=yy, z0=Z + 0.008, bevel=False)

    def wall(name, p0, p1):
        dx, dy = p1[0] - p0[0], p1[1] - p0[1]
        L, a = math.hypot(dx, dy), math.atan2(dy, dx)
        cx, cy = (p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2
        box(name, "stone_light", coll, r, L, 0.07, 0.14, x=cx, y=cy, z0=Z, rot=a)
        box(name + "_cap", "stone_dark", coll, r, L + 0.03, 0.10, 0.025, x=cx, y=cy, z0=Z + 0.14, rot=a, bevel=False)

    wall("wall_back", (-0.58, 0.58), (0.60, 0.58))
    wall("wall_left", (-0.58, -0.50), (-0.58, 0.58))
    wall("wall_right", (0.60, -0.50), (0.60, 0.58))
    wall("wall_front_l", (-0.58, -0.50), (-0.02, -0.50))
    wall("wall_front_r", (0.24, -0.50), (0.60, -0.50))
    for k, gx in enumerate((-0.01, 0.23)):
        box("gate_post_%d" % k, "wood_dark", coll, r, 0.05, 0.05, 0.26, x=gx, y=-0.50, z0=Z)
    box("gate_door", "wood_old", coll, r, 0.22, 0.03, 0.19, x=0.11, y=-0.50, z0=Z, bevel=False)
    box("gate_beam", "wood_dark", coll, r, 0.32, 0.05, 0.03, x=0.11, y=-0.50, z0=Z + 0.24, bevel=False)
    prism("gate_roof", "stone_dark", coll, r, 0.38, 0.16, 0.08, x=0.11, y=-0.50, z0=Z + 0.27, ridge_x=True)
    for k in range(2):   # the stair down the hill's front edge (its top is the landing before the gate)
        box("step_%d" % k, "stone_light", coll, r, 0.26, 0.08, 0.085 - 0.04 * k, x=0.11, y=-0.77 - 0.07 * k, z0=0.0)
    # the hall
    hx, hy = 0.04, 0.34
    box("hall_plinth", "stone_light", coll, r, 0.82, 0.40, 0.05, x=hx, y=hy, z0=Z)
    box("hall_body", "wood_light", coll, r, 0.74, 0.32, 0.21, x=hx, y=hy, z0=Z + 0.05)
    box("hall_opening", "charcoal", coll, r, 0.20, 0.02, 0.15, x=hx, y=hy - 0.165, z0=Z + 0.06, bevel=False)
    for k, px in enumerate((-0.22, 0.30)):
        box("hall_panel_%d" % k, "parchment", coll, r, 0.16, 0.02, 0.12, x=hx + px, y=hy - 0.165, z0=Z + 0.08,
            bevel=False)
    for k, px in enumerate((-0.36, -0.12, 0.12, 0.36)):
        box("hall_post_%d" % k, "wood_dark", coll, r, 0.03, 0.025, 0.21, x=hx + px, y=hy - 0.165, z0=Z + 0.05,
            bevel=False)
    box("veranda", "wood_old", coll, r, 0.80, 0.09, 0.03, x=hx, y=hy - 0.225, z0=Z + 0.02, bevel=False)
    box("hall_step", "stone_light", coll, r, 0.18, 0.06, 0.03, x=hx, y=hy - 0.30, z0=Z, bevel=False)
    box("eave_trim", "wood_dark", coll, r, 0.98, 0.56, 0.02, x=hx, y=hy, z0=Z + 0.26, bevel=False)
    prism("roof_low", "stone_dark", coll, r, 0.98, 0.56, 0.12, x=hx, y=hy, z0=Z + 0.28, ridge_x=True)
    prism("roof_high", "stone_dark", coll, r, 0.62, 0.34, 0.16, x=hx, y=hy, z0=Z + 0.34, ridge_x=True)
    box("roof_ridge", "stone_dark", coll, r, 0.68, 0.05, 0.03, x=hx, y=hy, z0=Z + 0.49, bevel=False)
    for k, (sx, sy) in enumerate(((-1, -1), (1, -1), (-1, 1), (1, 1))):   # upturned eave corners
        cxp, cyp = hx + sx * 0.49, hy + sy * 0.28
        rod("eave_tip_%d" % k, "wood_dark", coll, r, (cxp, cyp, Z + 0.28), (cxp + sx * 0.05, cyp + sy * 0.03,
            Z + 0.33), 0.018, 0.006, sides=4)
    for k, sx in enumerate((-1, 1)):
        rod("ridge_horn_%d" % k, "stone_dark", coll, r, (hx + sx * 0.33, hy, Z + 0.50), (hx + sx * 0.39, hy,
            Z + 0.57), 0.02, 0.006, sides=4)
    # the yard's things
    for k, (dx, dy) in enumerate(((-0.14, -0.26), (0.06, -0.32), (0.26, -0.22))):
        rod("dummy_%d" % k, "wood_light", coll, r, (dx, dy, Z), (dx, dy, Z + 0.19), 0.022, sides=6)
        rod("dummy_arm_%d" % k, "wood_light", coll, r, (dx - 0.06, dy, Z + 0.13), (dx + 0.06, dy, Z + 0.13), 0.012,
            sides=4)
        box("dummy_head_%d" % k, "wood_old", coll, r, 0.045, 0.045, 0.045, x=dx, y=dy, z0=Z + 0.19, bevel=False)
    for k, gy in enumerate((-0.04, 0.14)):   # the gong
        box("gong_post_%d" % k, "wood_dark", coll, r, 0.03, 0.03, 0.27, x=0.47, y=gy, z0=Z, bevel=False)
    box("gong_beam", "wood_dark", coll, r, 0.035, 0.24, 0.03, x=0.47, y=0.05, z0=Z + 0.26, bevel=False)
    disc("gong", "candle_amber", coll, r, 0.065, 0.015, 0.47, 0.05, Z + 0.16, yaw=0.0, sides=12)
    for k, gx in enumerate((0.34, 0.52)):   # the weapon rack
        box("rack_post_%d" % k, "wood_dark", coll, r, 0.025, 0.025, 0.17, x=gx, y=-0.38, z0=Z, bevel=False)
    box("rack_rail", "wood_dark", coll, r, 0.22, 0.025, 0.02, x=0.43, y=-0.38, z0=Z + 0.15, bevel=False)
    for k in range(4):
        sx = 0.36 + 0.05 * k
        rod("staff_%d" % k, "wood_old", coll, r, (sx, -0.36, Z), (sx + 0.01, -0.39, Z + 0.22), 0.008, sides=4)
    for k, (lx, ly) in enumerate(((-0.20, 0.06), (0.30, 0.06))):   # stone lanterns
        cyl("lantern_post_%d" % k, "stone_light", coll, r, 0.025, 0.025, Z, Z + 0.08, 6, x=lx, y=ly, bevel=False)
        box("lantern_head_%d" % k, "stone_light", coll, r, 0.065, 0.065, 0.05, x=lx, y=ly, z0=Z + 0.08, bevel=False)
        box("lantern_light_%d" % k, "emissive_window", coll, r, 0.045, 0.07, 0.03, x=lx, y=ly, z0=Z + 0.09,
            bevel=False)
        cyl("lantern_cap_%d" % k, "stone_light", coll, r, 0.06, 0.0, Z + 0.13, Z + 0.18, 4, x=lx, y=ly,
            rot=math.pi / 4, bevel=False)
    # the pond and its stepping stones, the leaning pine
    cyl("pond", "water_light", coll, r, 0.11, 0.11, Z, Z + 0.006, 8, x=-0.40, y=0.04, bevel=False)
    for k, (sx, sy) in enumerate(((-0.30, -0.08), (-0.24, -0.16), (-0.48, -0.06))):
        cyl("step_stone_%d" % k, "stone_light", coll, r, 0.03, 0.03, Z, Z + 0.015, 6, x=sx, y=sy, bevel=False)
    rod("pine_trunk", "wood_dark", coll, r, (-0.44, -0.30, Z), (-0.64, -0.46, Z + 0.32), 0.035, 0.02, sides=6)
    rod("pine_branch", "wood_dark", coll, r, (-0.52, -0.37, Z + 0.15), (-0.40, -0.44, Z + 0.24), 0.018, 0.01,
        sides=4)
    for k, (bx, by, bz, rad) in enumerate(((-0.66, -0.48, 0.28, 0.11), (-0.40, -0.45, 0.20, 0.075),
                                          (-0.75, -0.40, 0.24, 0.07))):
        bush("pine_needles_%d" % k, "grass", coll, r, bx, by, Z + bz, rad, squash=0.45)
    return r


def cult_altar(coll):
    """D23 (the demon cult's sacrificial site; after its pick v1): scorched earth, a seven-pointed sigil glowing
    magenta-red, a stepped black altar with chains and a bowl, burned-down candles, seven jagged black stones, two
    braziers, two banners and a dead tree hung with bone charms. Ominous, never gory."""
    r = root("d23_cult_altar", coll)
    cyl("scorch", "stone_dark", coll, r, 0.86, 0.86, 0.0, 0.012, 9, jitter=0.05, seed=23, bevel=False)
    G = 0.012
    pts = [(0.44 * math.cos(math.radians(90 + k * 360 / 7)), 0.44 * math.sin(math.radians(90 + k * 360 / 7)))
           for k in range(7)]
    for k in range(7):   # a {7/3} star
        strip("sigil_line_%d" % k, "emissive_demon", coll, r, pts[k], pts[(k + 3) % 7], 0.018, height=0.004, z0=G)
    ring = [(0.52 * math.cos(math.radians(k * 360 / 21)), 0.52 * math.sin(math.radians(k * 360 / 21)))
            for k in range(21)]
    for k in range(21):
        strip("sigil_ring_%d" % k, "emissive_demon", coll, r, ring[k], ring[(k + 1) % 21], 0.018, height=0.004,
              z0=G)
    box("altar_base", "stone_dark", coll, r, 0.44, 0.34, 0.05, z0=G)
    box("altar_mid", "stone_dark", coll, r, 0.36, 0.26, 0.05, z0=G + 0.05)
    box("altar_slab", "charcoal", coll, r, 0.32, 0.20, 0.07, z0=G + 0.10)
    box("altar_step", "stone_dark", coll, r, 0.20, 0.07, 0.035, y=-0.20, z0=G)
    cyl("bowl", "bone_white", coll, r, 0.035, 0.06, G + 0.17, G + 0.21, 8, bevel=False)
    for k, sx in enumerate((-1.0, 1.0)):
        for j in range(3):
            box("chain_%d_%d" % (k, j), "iron", coll, r, 0.018, 0.018, 0.026, x=sx * 0.168, y=0.02 - 0.05 * j,
                z0=G + 0.13 - 0.012 * j, rot=0.5 * j, bevel=False)
        box("shackle_%d" % k, "iron", coll, r, 0.045, 0.03, 0.02, x=sx * 0.175, y=-0.10, z0=G + 0.10, bevel=False)
    for k, (cx, cy) in enumerate(((-0.19, -0.15), (0.19, -0.15), (-0.20, 0.15), (0.20, 0.15), (-0.09, -0.22),
                                  (0.09, -0.22))):
        h = 0.03 + 0.012 * (k % 3)
        cyl("candle_%d" % k, "demon_red", coll, r, 0.014, 0.014, G, G + h, 6, x=cx, y=cy, bevel=False)
        cyl("candle_flame_%d" % k, "emissive_embers", coll, r, 0.009, 0.0, G + h, G + h + 0.03, 4, x=cx, y=cy,
            bevel=False)
    rnd = random.Random(23)
    for k in range(7):
        t = math.radians(270 + 180 / 7 + k * 360 / 7)
        h = rnd.uniform(0.32, 0.48)
        lean = math.radians(rnd.uniform(3.0, 9.0))
        box("stone_%d" % k, "charcoal" if k % 2 else "stone_dark", coll, r, 0.13, 0.09, h, x=0.66 * math.cos(t),
            y=0.66 * math.sin(t), z0=-0.01, rot=t + math.pi / 2, taper=0.68,
            tilt=(lean * math.cos(t + math.pi / 2), -lean * math.sin(t + math.pi / 2)))
    for k, (bx, by) in enumerate(((0.30, -0.16), (-0.30, -0.16))):   # braziers
        for j in range(3):
            t = math.radians(90 + j * 120)
            rod("brazier_leg_%d_%d" % (k, j), "iron", coll, r, (bx + 0.05 * math.cos(t), by + 0.05 * math.sin(t),
                G), (bx, by, G + 0.10), 0.008, sides=4)
        cyl("brazier_bowl_%d" % k, "iron", coll, r, 0.03, 0.06, G + 0.09, G + 0.13, 8, x=bx, y=by, bevel=False)
        cyl("brazier_fire_%d" % k, "emissive_embers", coll, r, 0.045, 0.0, G + 0.12, G + 0.22, 5, x=bx, y=by,
            bevel=False)
    for k, (bx, by, lx) in enumerate(((-0.70, -0.30, -0.03), (0.34, 0.72, 0.03))):   # banners
        rod("banner_pole_%d" % k, "wood_dark", coll, r, (bx, by, 0.0), (bx + lx, by, 0.66), 0.014, sides=4)
        rod("banner_bar_%d" % k, "wood_dark", coll, r, (bx + lx - 0.08, by, 0.60), (bx + lx + 0.08, by, 0.60), 0.01,
            sides=4)
        box("banner_cloth_%d" % k, "demon_red", coll, r, 0.16, 0.012, 0.28, x=bx + lx, y=by, z0=0.32, bevel=False)
    tx, ty = 0.72, 0.16   # the dead tree with bone charms, between two stones
    rod("tree_trunk", "wood_old", coll, r, (tx, ty, 0.0), (tx - 0.02, ty + 0.02, 0.52), 0.045, 0.028, sides=6)
    for k, (dx, dy, ez, sz) in enumerate(((-0.18, -0.02, 0.64, 0.40), (0.14, -0.08, 0.66, 0.42),
                                          (0.04, 0.16, 0.70, 0.46), (-0.12, 0.12, 0.50, 0.30))):
        ex, ey = tx + dx, ty + dy
        rod("tree_branch_%d" % k, "wood_old", coll, r, (tx - 0.01, ty + 0.01, sz), (ex, ey, ez), 0.02, 0.008,
            sides=4)
        rod("charm_string_%d" % k, "parchment", coll, r, (ex * 0.85 + tx * 0.15, ey * 0.85 + ty * 0.15, ez - 0.02),
            (ex * 0.85 + tx * 0.15, ey * 0.85 + ty * 0.15, ez - 0.10), 0.003, sides=3)
        box("charm_bone_%d" % k, "bone_white", coll, r, 0.018, 0.018, 0.045, x=ex * 0.85 + tx * 0.15,
            y=ey * 0.85 + ty * 0.15, z0=ez - 0.15, bevel=False)
    for k in range(9):
        t = math.radians(15 + k * 40)
        cyl("dead_grass_%d" % k, "stone_taupe", coll, r, 0.045, 0.0, 0.0, 0.09, 4, x=0.80 * math.cos(t),
            y=0.80 * math.sin(t), bevel=False)
    return r


def blob(name, swatch, coll, parent, rx, ry, rz, x=0.0, y=0.0, z=0.0, segs=(10, 6), rot=0.0):
    """An ellipsoid centred at (x, y, z) in its parent's frame: statue parts, mounds. Where z < rz its lower part is cut
    off at the frame's ground (z 0), open underneath, so a model never reaches below the hex (Test 73: min y -0.05)."""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs[0], v_segments=segs[1], radius=1.0)
    for v in bm.verts:
        v.co.x *= rx
        v.co.y *= ry
        v.co.z *= rz
    bmesh.ops.rotate(bm, verts=bm.verts, matrix=Matrix.Rotation(rot, 3, "Z"))
    bmesh.ops.translate(bm, verts=bm.verts, vec=Vector((x, y, z)))
    if z < rz:
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0.0, 0.0, 0.0),
                               plane_no=(0.0, 0.0, 1.0), clear_inner=True)
    return _object(name, bm, swatch, coll, parent, False)


def fallen_colossus(coll):
    """D24 (a monument; after its pick v1): a giant robed, hooded Prior statue fallen on its back in three pieces,
    its calm face to the sky, one hand still raised (two birds on it), a clock-face ring of teal runes on its chest,
    moss, a young tree from the shoulder, stone chips and wildflowers round it. Rounded parts (blob), half sunk."""
    r = root("d24_fallen_colossus", coll)
    p = pivot("statue", coll, r, 0.02, 0.04, 0.0, yaw=-0.25)   # built along its own +X: the head at -X

    def top(cx, cy, cz, rx, ry, rz, px, py):
        q = 1.0 - ((px - cx) / rx) ** 2 - ((py - cy) / ry) ** 2
        return cz + rz * math.sqrt(max(q, 0.0))

    blob("hood", "stone_taupe", coll, p, 0.17, 0.20, 0.12, x=-0.70, z=0.0)
    blob("head", "stone_beige", coll, p, 0.12, 0.11, 0.10, x=-0.60, z=0.06)
    box("nose", "stone_beige", coll, p, 0.05, 0.03, 0.03, x=-0.56, z0=0.14, bevel=False)
    for k, sy in enumerate((-0.045, 0.045)):
        box("eye_%d" % k, "stone_taupe", coll, p, 0.012, 0.035, 0.01, x=-0.63, y=sy, z0=0.148, bevel=False)
    CH = (-0.30, 0.0, 0.06, 0.22, 0.28, 0.13)
    blob("chest", "stone_beige", coll, p, CH[3], CH[4], CH[5], x=CH[0], y=CH[1], z=CH[2])
    WA = (0.10, 0.01, 0.04, 0.17, 0.23, 0.11)
    blob("waist", "stone_beige", coll, p, WA[3], WA[4], WA[5], x=WA[0], y=WA[1], z=WA[2], rot=0.06)
    RO = (0.55, -0.02, 0.03, 0.25, 0.20, 0.10)
    blob("robe", "stone_beige", coll, p, RO[3], RO[4], RO[5], x=RO[0], y=RO[1], z=RO[2], rot=-0.05)
    for k, sy in enumerate((-0.09, 0.05)):
        blob("foot_%d" % k, "stone_taupe", coll, p, 0.045, 0.05, 0.07, x=0.80, y=sy, z=0.06)
    for k in range(16):   # the clock-face ring of runes on the chest
        t = k * math.tau / 16
        px, py = CH[0] + 0.14 * math.cos(t), CH[1] + 0.14 * math.sin(t)
        box("rune_ring_%d" % k, "emissive_prior_teal", coll, p, 0.045, 0.014, 0.018, x=px, y=py,
            z0=top(*CH, px, py) - 0.012, rot=t + math.pi / 2, bevel=False)
    for k, (ang, ln) in enumerate(((0.9, 0.10), (2.6, 0.07))):
        box("rune_hand_%d" % k, "emissive_prior_teal", coll, p, ln, 0.014, 0.018, x=CH[0] + 0.5 * ln * math.cos(ang),
            y=CH[1] + 0.5 * ln * math.sin(ang), z0=CH[2] + CH[5] - 0.012, rot=ang, bevel=False)
    blob("arm_lying", "stone_taupe", coll, p, 0.24, 0.065, 0.06, x=-0.14, y=0.31, z=0.02)
    blob("hand_lying", "stone_beige", coll, p, 0.06, 0.05, 0.04, x=0.12, y=0.31, z=0.02)
    blob("arm_upper", "stone_taupe", coll, p, 0.13, 0.07, 0.06, x=-0.34, y=-0.31, z=0.02)
    rod("forearm", "stone_taupe", coll, p, (-0.24, -0.33, 0.02), (-0.17, -0.42, 0.44), 0.055, 0.045, sides=7)
    blob("hand", "stone_beige", coll, p, 0.045, 0.085, 0.09, x=-0.16, y=-0.43, z=0.50, rot=0.3)
    for k in range(4):
        fy = -0.49 + 0.04 * k
        rod("finger_%d" % k, "stone_beige", coll, p, (-0.16, fy, 0.56),
            (-0.165, fy - 0.005, 0.66 - 0.012 * abs(k - 1.5)), 0.016, 0.012, sides=5)
    rod("thumb", "stone_beige", coll, p, (-0.14, -0.36, 0.50), (-0.12, -0.32, 0.57), 0.016, 0.013, sides=5)
    for k, (bx, by, bz, sw) in enumerate(((-0.165, -0.49, 0.66, "charcoal"), (-0.165, -0.37, 0.645, "kaykit_blue"))):
        blob("bird_%d" % k, sw, coll, p, 0.025, 0.014, 0.016, x=bx, y=by, z=bz + 0.012, segs=(6, 4))
    for k, (part, mx, my, sx, sy) in enumerate(((CH, -0.38, 0.17, 0.07, 0.05), (RO, 0.62, 0.08, 0.08, 0.05),
                                                (WA, 0.04, -0.12, 0.06, 0.05), (RO, 0.42, -0.10, 0.05, 0.04))):
        blob("moss_%d" % k, "grass", coll, p, sx, sy, 0.025, x=mx, y=my, z=top(*part, mx, my) - 0.005, segs=(7, 4))
    sz = top(*CH, -0.40, 0.20)
    rod("tree_trunk", "wood_dark", coll, p, (-0.40, 0.20, sz - 0.01), (-0.43, 0.24, sz + 0.22), 0.022, 0.014, sides=5)
    blob("tree_crown", "grass", coll, p, 0.10, 0.10, 0.08, x=-0.44, y=0.25, z=sz + 0.27, segs=(7, 5))
    blob("tree_crown_b", "grass", coll, p, 0.06, 0.06, 0.05, x=-0.37, y=0.30, z=sz + 0.20, segs=(6, 4))
    rnd = random.Random(24)
    for k in range(14):   # stone chips round the breaks and the body
        cx, cy = rnd.choice(((-0.07, 0.0), (0.30, 0.0), (0.0, 0.40), (0.0, -0.40), (0.60, 0.30)))
        box("chip_%d" % k, "stone_beige", coll, p, rnd.uniform(0.03, 0.06), rnd.uniform(0.03, 0.05),
            rnd.uniform(0.02, 0.04), x=cx + rnd.uniform(-0.18, 0.18), y=cy + rnd.uniform(-0.12, 0.12),
            rot=rnd.uniform(0, 3), bevel=False)
    for k in range(10):   # wildflowers
        t = rnd.uniform(0, math.tau)
        d = rnd.uniform(0.55, 0.85)
        box("flower_%d" % k, ("bone_white", "water_light", "candle_amber")[k % 3], coll, r, 0.03, 0.03, 0.035,
            x=d * math.cos(t), y=d * math.sin(t) * 0.9, rot=0.785, bevel=False)
    return r


def cold_hearth(coll):
    """D25 (a monument, Fable's pitch; after its pick v2): the roofless ruin of an older guild tavern: a broken ring of
    fieldstone walls with charred posts, the chimney still standing over a cold hearth, the stump of a round bar round a
    Prior pillar whose runes and cracked hourglass still glow, a blank sign by the empty door, four sword-marked graves
    outside (one with a blue scarf), an unlit lantern, ivy and a young tree through the floor."""
    r = root("d25_cold_hearth", coll)
    cyl("floor", "stone_taupe", coll, r, 0.56, 0.56, 0.0, 0.02, 8, rot=math.pi / 8, bevel=False)
    for k, (fx, fy, rot) in enumerate(((-0.20, 0.30, 0.2), (0.28, 0.18, -0.4), (-0.30, -0.10, 1.2))):
        box("boards_%d" % k, "wood_old", coll, r, 0.24, 0.12, 0.01, x=fx, y=fy, z0=0.02, rot=rot, bevel=False)
        box("char_%d" % k, "charcoal", coll, r, 0.10, 0.07, 0.008, x=fx + 0.05, y=fy - 0.02, z0=0.03, rot=rot,
            bevel=False)
    corners = [(0.60 * math.cos(math.radians(22.5 + 45 * k)), 0.60 * math.sin(math.radians(22.5 + 45 * k)))
               for k in range(8)]
    heights = (0.24, 0.30, 0.16, 0.0, 0.20, None, 0.12, 0.26)   # None: the doorway (front); 0: fallen
    for k in range(8):
        (ax, ay), (bx, by) = corners[k], corners[(k + 1) % 8]
        L, a = math.hypot(bx - ax, by - ay), math.atan2(by - ay, bx - ax)
        h = heights[k]
        if h is None:   # the door: two stubs
            for j, t in enumerate((0.12, 0.88)):
                box("door_stub_%d" % j, "stone_warm", coll, r, L * 0.22, 0.08, 0.16, x=ax + (bx - ax) * t,
                    y=ay + (by - ay) * t, rot=a)
            continue
        if h == 0.0:   # rubble where a wall fell
            for j in range(4):
                t = 0.15 + 0.23 * j
                box("rubble_%d_%d" % (k, j), "stone_warm", coll, r, 0.08, 0.07, 0.05, x=ax + (bx - ax) * t,
                    y=ay + (by - ay) * t, rot=a + j, bevel=False)
            continue
        box("wall_%d" % k, "stone_warm", coll, r, L, 0.08, h, x=(ax + bx) / 2, y=(ay + by) / 2, rot=a)
        box("wall_top_%d" % k, "stone_warm", coll, r, L * 0.45, 0.08, 0.06, x=ax + (bx - ax) * 0.3,
            y=ay + (by - ay) * 0.3, z0=h, rot=a)
        if k % 2 == 0:
            box("ivy_%d" % k, "moss", coll, r, L * 0.3, 0.085, h * 0.7, x=ax + (bx - ax) * 0.7, y=ay + (by - ay) * 0.7,
                z0=0.0, rot=a, bevel=False)
    for k, (h, tilt) in enumerate(((0.44, 0.0), (0.34, 0.12), (0.50, 0.0), (0.30, -0.15), (0.40, 0.05), (0.46, 0.0))):
        cx, cy = corners[(k * 3 + 1) % 8]
        box("post_%d" % k, "charcoal", coll, r, 0.05, 0.05, h, x=cx * 1.02, y=cy * 1.02, tilt=(tilt, 0.0))
    # the chimney on the back wall, over the cold hearth
    box("chimney", "stone_light", coll, r, 0.20, 0.16, 1.00, x=0.06, y=0.60)
    box("chimney_cap", "stone_dark", coll, r, 0.24, 0.20, 0.05, x=0.06, y=0.60, z0=1.00)
    box("chimney_flue", "charcoal", coll, r, 0.10, 0.07, 0.012, x=0.06, y=0.60, z0=1.05, bevel=False)
    box("hearth_mouth", "charcoal", coll, r, 0.14, 0.03, 0.14, x=0.06, y=0.515, z0=0.02, bevel=False)
    box("hearth_stone", "stone_dark", coll, r, 0.28, 0.10, 0.02, x=0.06, y=0.45, z0=0.02)
    # the bar's stump round the pillar
    for k in range(12):
        if k in (9, 10):   # the bar's flap, open
            continue
        t = k * math.tau / 12
        box("bar_%d" % k, "stone_beige", coll, r, 0.11, 0.07, 0.10 + 0.03 * (k % 3), x=0.23 * math.cos(t),
            y=0.23 * math.sin(t), z0=0.02, rot=t + math.pi / 2)
    cyl("pillar_base", "stone_beige", coll, r, 0.13, 0.12, 0.02, 0.08, 8)
    cyl("pillar", "stone_beige", coll, r, 0.10, 0.09, 0.08, 0.64, 8)
    for k, z in enumerate((0.20, 0.36, 0.52)):
        cyl("pillar_runes_%d" % k, "emissive_prior_teal", coll, r, 0.098 - 0.004 * k, 0.096 - 0.004 * k, z, z + 0.02,
            8, bevel=False)
    cyl("pillar_capital", "stone_beige", coll, r, 0.10, 0.13, 0.64, 0.69, 8)
    cyl("glass_low", "emissive_prior_teal", coll, r, 0.08, 0.018, 0.69, 0.78, 6, bevel=False)
    cyl("glass_high", "emissive_prior_teal", coll, r, 0.018, 0.08, 0.78, 0.87, 6, bevel=False)
    box("glass_crack", "charcoal", coll, r, 0.012, 0.09, 0.05, x=0.05, y=0.0, z0=0.80, tilt=(0.0, 0.4), bevel=False)
    for k in range(3):
        t = math.radians(90 + 120 * k)
        box("cage_%d" % k, "stone_beige", coll, r, 0.025, 0.025, 0.18, x=0.09 * math.cos(t), y=0.09 * math.sin(t),
            z0=0.69, rot=t, bevel=False)
    cyl("pillar_top", "stone_beige", coll, r, 0.10, 0.08, 0.87, 0.91, 8)
    # the sign by the door, the young tree, the graves and the lantern outside
    rod("sign_bracket", "iron", coll, r, (0.28, -0.62, 0.40), (0.28, -0.80, 0.40), 0.01, sides=4)
    box("sign_post", "charcoal", coll, r, 0.05, 0.05, 0.44, x=0.28, y=-0.62)
    box("sign", "wood_old", coll, r, 0.02, 0.14, 0.10, x=0.28, y=-0.75, z0=0.26, tilt=(0.18, 0.0))
    rod("tree_trunk", "wood_dark", coll, r, (-0.30, 0.28, 0.02), (-0.34, 0.32, 0.58), 0.03, 0.018, sides=6)
    bush("tree_crown", "grass", coll, r, -0.35, 0.33, 0.50, 0.14, squash=0.9)
    bush("tree_crown_b", "moss", coll, r, -0.26, 0.26, 0.44, 0.08, squash=0.9)
    for k, (gx, gy) in enumerate(((-0.62, -0.50), (-0.48, -0.68), (-0.78, -0.30), (-0.30, -0.82))):
        box("grave_%d" % k, "stone_brown", coll, r, 0.12, 0.20, 0.03, x=gx, y=gy, rot=-0.5, bevel=False)
        rod("sword_blade_%d" % k, "iron", coll, r, (gx, gy, 0.0), (gx + 0.005, gy, 0.20), 0.012, 0.006, sides=4)
        box("sword_guard_%d" % k, "iron", coll, r, 0.08, 0.015, 0.015, x=gx, y=gy, z0=0.16, rot=-0.5, bevel=False)
        rod("sword_grip_%d" % k, "wood_dark", coll, r, (gx, gy, 0.175), (gx, gy, 0.23), 0.009, sides=4)
        if k == 1:   # the blue scarf
            box("scarf", "kaykit_blue", coll, r, 0.05, 0.03, 0.04, x=gx, y=gy, z0=0.15, rot=-0.5, bevel=False)
            box("scarf_tail", "kaykit_blue", coll, r, 0.02, 0.012, 0.09, x=gx + 0.03, y=gy - 0.01, z0=0.07,
                tilt=(0.0, 0.25), bevel=False)
    rod("lantern_post", "wood_dark", coll, r, (-0.20, -0.72, 0.0), (-0.20, -0.72, 0.16), 0.012, sides=4)
    box("lantern", "iron", coll, r, 0.045, 0.045, 0.06, x=-0.20, y=-0.72, z0=0.16)
    box("lantern_glass", "stone_dark", coll, r, 0.05, 0.03, 0.035, x=-0.20, y=-0.72, z0=0.17, bevel=False)
    for k in range(8):
        t = math.radians(200 + k * 21)
        cyl("tuft_%d" % k, "grass", coll, r, 0.045, 0.0, 0.0, 0.09, 4, x=0.80 * math.cos(t), y=0.78 * math.sin(t),
            bevel=False)
    return r


# ── Export and preview ────────────────────────────────────────────────────────

def export(asset_root):
    bpy.ops.object.select_all(action="DESELECT")
    asset_root.select_set(True)
    for o in asset_root.children_recursive:
        o.select_set(True)
    bpy.context.view_layer.objects.active = asset_root
    path = "%s/%s.gltf" % (OUT, asset_root.name)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLTF_SEPARATE", use_selection=True, export_yup=True,
                              export_apply=True, export_materials="EXPORT", export_cameras=False,
                              export_lights=False, export_animations=False, export_image_format="AUTO")
    return path


def report(asset_root):
    dg = bpy.context.evaluated_depsgraph_get()
    tris = 0
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    for o in asset_root.children_recursive:
        if o.type != "MESH":
            continue
        ev = o.evaluated_get(dg)
        me = ev.to_mesh()
        me.calc_loop_triangles()
        tris += len(me.loop_triangles)
        for v in me.vertices:
            w = o.matrix_world @ v.co
            lo = Vector((min(lo.x, w.x), min(lo.y, w.y), min(lo.z, w.z)))
            hi = Vector((max(hi.x, w.x), max(hi.y, w.y), max(hi.z, w.z)))
        ev.to_mesh_clear()
    size = hi - lo
    print("[map_landmarks] %-22s tris %5d  size %.2f x %.2f x %.2f m  min z %.3f" % (
        asset_root.name, tris, size.x, size.y, size.z, lo.z))
    return tris, size


def preview(asset_roots, ref_coll):
    os.makedirs(SHOTS, exist_ok=True)
    scn = bpy.context.scene
    scn.render.engine = "BLENDER_EEVEE_NEXT"
    scn.render.resolution_x = 720
    scn.render.resolution_y = 720
    scn.render.film_transparent = False
    world = bpy.data.worlds.new("preview") if not scn.world else scn.world
    scn.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.08, 0.07, 0.06, 1.0)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.6
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3.0
    sun.rotation_euler = Euler((math.radians(50), 0.0, math.radians(30)), "XYZ")
    scn.collection.objects.link(sun)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 2.9
    scn.collection.objects.link(cam)
    scn.camera = cam
    # the hall map's view: Godot (20, 50, 23) -> Blender (20, -23, 50), looking at the hex's middle
    d = Vector((20.0, -23.0, 50.0)).normalized()
    for ar in asset_roots:
        for other in asset_roots:
            hide = other is not ar
            other.hide_render = hide
            for o in other.children_recursive:
                o.hide_render = hide
        target = Vector((0.0, 0.0, 0.55))
        cam.location = target + d * 12.0
        cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
        scn.render.filepath = "%s/%s.png" % (SHOTS, ar.name)
        bpy.ops.render.render(write_still=True)
        print("[map_landmarks] preview", scn.render.filepath)


SETS = {
    "monuments": [prior_pillar, standing_stones, hermit_tower],
    "missions": [demon_crypt, dragon_lair, bandit_hideout, goblin_warren, slime_bog, herb_glade],
    "hexes_v2": [refugee_camp, broken_caravan, master_dojo, cult_altar, fallen_colossus, cold_hearth],
}
BLENDS = {"monuments": "map_landmarks", "missions": "mission_landmarks", "hexes_v2": "hex_landmarks_v2"}


def build(set_name):
    reset()
    ref = collection("REF")
    bpy.ops.import_scene.gltf(filepath=HEX_REF)
    for o in list(bpy.context.selected_objects):
        for c in o.users_collection:
            c.objects.unlink(o)
        ref.objects.link(o)
    coll = collection(set_name.upper())
    roots = [fn(coll) for fn in SETS[set_name]]
    bpy.context.view_layer.update()   # the hexes_v2 groups under pivots need their world matrices before remap
    for ar in roots:
        remap(ar)
        report(ar)
    blend = "%s/blender/%s.blend" % (ART, BLENDS[set_name])
    os.makedirs(os.path.dirname(blend), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=blend)
    for ar in roots:
        print("[map_landmarks] wrote", export(ar))
    preview(roots, ref)


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for set_name in (args or list(SETS)):
        if set_name not in SETS:
            print("[map_landmarks] unknown set %r (sets: %s)" % (set_name, ", ".join(SETS)))
            continue
        build(set_name)


main()
