# build_history_marks.py: what a world's history left on its map (2026-12-30, Raphael: "now put the history's marks on the map").
#   blender -b --python tools/blender/map_landmarks/build_history_marks.py -- assets/environment/custom/map_marks [preview folder] [only]
# then import once (godot --headless --import). scripts/world/map_marks.gd puts them on the hexes a mark is written on:
#   ruins_burned    a town that burned and stayed empty: black beams, chimneys, ash
#   ruins_empty     a town whose people left or went silent: grey walls, bare rafters, weeds
#   burned_house    one burned house, in place of some of the houses of a town that was lived in again
#   isle_rock       what hangs under the seven hexes of a hill that went up into the air: earth, rock, blue crystals; its sheep
#   isle_pit        the bare hole it left
# Colours on the vertices, no textures (map_model.py). Blender -Y is the game's front (+Z). The isle's hexes are the painted
# look's, stretched to 2.67 deep (hex_look.gd's ROW_STRETCH); its middle hex stands at the origin, its ground at 0.
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from map_model import *   # Model and its colours, bpy, Vector, ...

CHAR, CHAR_L, ASH, ASH_L, SOOTY = (.12, .1, .095), (.22, .185, .165), (.3, .28, .265), (.46, .44, .42), (.55, .5, .45)
WALL, WALL_D, GREY, GREY_D, WEED, WEED_L = (.68, .63, .54), (.5, .46, .4), (.5, .46, .41), (.34, .3, .27), (.4, .46, .2), (.56, .56, .27)
SOD, SOIL_D, CLAY, ROCK, ROCK_D = (.42, .31, .2), (.29, .2, .14), (.56, .42, .29), (.52, .47, .42), (.34, .31, .32)
BLUE, BLUE_L, BLUE_D = (.25, .6, .97), (.62, .88, 1.0), (.1, .32, .78)
CRYSTAL = len(MATS)


def crystal():
    m = bpy.data.materials.new("crystal"); m.use_nodes = True; b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Roughness"].default_value = .25; b.inputs["Emission Color"].default_value = (.03, .2, .55, 1); b.inputs["Emission Strength"].default_value = 1.0
    a = m.node_tree.nodes.new("ShaderNodeVertexColor"); a.layer_name = "Col"; m.node_tree.links.new(a.outputs["Color"], b.inputs["Base Color"]); return m


MATS.append(crystal())


# ── Ruins ─────────────────────────────────────────────────────────────────────

def wall(m, M, a, b, tops, thick, colour, paint=None, gap=()):   # a broken wall from a to b, `tops`: how high each piece still stands
    a, b = Vector(a), Vector(b); n = len(tops); L = (b - a).length / n; turn = math.atan2(b.y - a.y, b.x - a.x)
    for i, h in enumerate(tops):
        if h <= 0 or i in gap: continue
        c = a.lerp(b, (i + .5) / n); m.box(colour, None, (L * 1.02, thick * m.rnd.uniform(.92, 1.08), h), place=M @ Matrix.Translation((c.x, c.y, -.01)) @ Matrix.Rotation(turn, 4, "Z"), paint=paint, vary=.13)


def soot(c, n):   # stone, blackest at its broken top
    return mix(SOOTY, CHAR, .9 * soft(noise.noise(c * 5) * .6 + c.z * 1.7, .15, .9))


def aged(c, n):   # weeds and moss where the rain sits
    return mix(mix(WALL, WALL_D, soft(noise.noise(c * 5 + Vector((3, 0, 1))), -.1, .4)), WEED, .9 * soft(noise.noise(c * 6), .0, .3) * soft(n.z, .1, .6))


def burned_shell(m, M, w=.36, d=.38, tall=1.0, chimney=1):
    """A burned house round M: sooty footings, a chimney that still stands, black posts and fallen rafters."""
    rnd = m.rnd; j = lambda *t: [x * rnd.uniform(.75, 1.25) * tall for x in t]; at = lambda x, y, z=0.0: M @ Vector((x, y, z))
    m.loft(ASH, [[M @ p for p in m.blob(k, 14, .12, rnd.uniform(0, 9), z, w * 2.35, d * 2.35)] for k, z in ((.6, -.005), (.52, .016))], cap0=False, vary=.05, paint=lambda c, n: CHAR if noise.noise(c * 6) > .05 else None)
    wall(m, M, (-w, d), (w, d), j(.34, .2, .24, .12), .07, SOOTY, soot); wall(m, M, (-w, -d), (-w, d), j(.12, .16, .3, .36), .07, SOOTY, soot)
    wall(m, M, (w, -d), (w, d), j(.22, .1, .14, .2), .07, SOOTY, soot); wall(m, M, (-w, -d), (w, -d), j(.12, .0, .1, .2), .07, SOOTY, soot)
    if chimney:
        x, y = w * .62, d * .78; m.box(SOOTY, None, (.2, .18, .5 * tall), place=M @ Matrix.Translation((x, y, 0)), taper=.8, paint=soot)
        m.box(SOOTY, None, (.13, .12, .42 * tall), place=M @ Matrix.Translation((x, y, .48 * tall)), paint=soot); m.box(CHAR_L, None, (.17, .16, .04), place=M @ Matrix.Translation((x, y, .88 * tall)))
    for x, y, h, lx, ly in ((-w, -d, .62, .04, .03), (-w, d, .74, .02, -.05), (w, -d, .34, -.05, .02), (-.02, d, .8, .03, -.1)):   # posts
        h *= tall * rnd.uniform(.85, 1.15); m.beam(CHAR, at(x, y, -.01), at(x + lx * 2, y + ly * 2, h), .055, vary=.2)
    m.beam(CHAR, at(-w * 1.0, d * .95, .62 * tall), at(w * .35, d * .8, .66 * tall), .05, vary=.2)   # what is left of the roof
    for x0, y0, z0, x1, y1, z1 in ((-w * .9, d * .9, .6, .05, -d * .8, .03), (-w * .3, d * .9, .62, w * .5, -d * .35, .05), (-w * .95, -d * .2, .06, w * .3, d * .1, .1), (w * .9, d * .2, .2, -w * .1, -d * .9, .03)):
        m.beam(CHAR if rnd.random() < .7 else CHAR_L, at(x0, y0, z0 * tall), at(x1, y1, z1), .046, vary=.2)
    for _ in range(4): m.rock(rnd.choice((SOOTY, CHAR_L, ASH_L)), at(rnd.uniform(-w, w) * 1.25, rnd.uniform(-d, d) * 1.25, .015), (rnd.uniform(.03, .06),) * 2 + (.03,), 7, 0)


def grass(m, x, y, n=3, h=.09):
    for j in range(n):
        a = m.rnd.uniform(0, 360); p = Vector((x, y, 0)) + polar(.02, j * 120); m.tube(m.rnd.choice((WEED, WEED_L)), [p, p + polar(.03, a, m.rnd.uniform(.6, 1.1) * h)], [.014, 0], 3, cap0=False)


def empty_shell(m, M, w=.36, d=.38, tall=1.0, roof=True):
    """A house nobody lives in: walls part way up, one gable, the roof fallen in between bare rafters."""
    rnd = m.rnd; j = lambda *t: [x * rnd.uniform(.85, 1.15) * tall for x in t]; at = lambda x, y, z=0.0: M @ Vector((x, y, z)); H = .46 * tall; R = .88 * tall
    m.loft(WEED, [[M @ p for p in m.blob(k, 14, .12, rnd.uniform(0, 9), z, w * 2.3, d * 2.3)] for k, z in ((.6, -.005), (.53, .014))], cap0=False, vary=.06, paint=lambda c, n: mix(WEED, SOD, soft(noise.noise(c * 6), -.1, .3)))
    wall(m, M, (-w, d), (w, d), [H * .98, H, R * .78, R * .82, H, H * .7], .07, WALL, aged)   # the gable at the back
    wall(m, M, (-w, -d), (-w, d), j(.2, .4, .44, .46), .07, WALL, aged); wall(m, M, (w, -d), (w, d), j(.12, .26, .3, .44), .07, WALL, aged)
    wall(m, M, (-w, -d), (w, -d), j(.3, .0, .16, .1), .07, WALL, aged)
    if roof:
        m.beam(GREY_D, at(0, d, R * .86), at(0, -d * .35, R * .72), .05, vary=.12)   # the ridge, broken off
        for k, (y, side) in enumerate(((d * .72, -1), (d * .72, 1), (d * .3, -1), (d * .3, 1), (-d * .12, -1))):
            m.beam(GREY, at(side * w * 1.12, y, H * .9), at(0, y, R * .84), .036, vary=.12)
        for i in range(4):   # a patch of roof still holds
            t = i / 4; m.box(GREY if i % 2 else GREY_D, None, (.15, d * .95, .022), place=M @ Matrix.Translation((-w * 1.1 + w * 1.1 * (t + .12), d * .52, H * .93 + (R * .86 - H * .93) * (t + .12))) @ Matrix.Rotation(-math.atan2(R * .86 - H * .93, w * 1.1), 4, "Y"), vary=.12)
    m.beam(GREY_D, at(-w * .5, d * .5, .03), at(w * .7, -d * .5, .06), .045); m.beam(GREY, at(w * .3, d * .6, .3 * tall), at(-w * .2, -d * .7, .03), .04)
    for _ in range(4): m.rock(WALL_D, at(rnd.uniform(-w, w) * 1.2, rnd.uniform(-d, d) * 1.2, .015), (rnd.uniform(.03, .06),) * 2 + (.03,), 7, 0, paint=aged)


def spot(x, y, turn, k): return Matrix.Translation((x, y, 0)) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Scale(k, 4)


def well(m, x, y, stone, paint, post):
    m.loft(stone, [[Vector((x, y, z)) + polar(r, i * 45 + 10) for i in range(8)] for r, z in ((.115, -.01), (.115, .1), (.075, .1), (.07, .03))], cap0=False, paint=paint, vary=.1); m.beam(post, (x - .1, y, 0), (x - .08, y, .3), .025); m.beam(post, (x + .1, y, 0), (x + .02, y - .12, .16), .025)


def ruins_burned():
    m = Model("ruins_burned", 61); rnd = m.rnd
    m.loft(ASH, [m.blob(r, 26, .13, 4.2, z, 1.0, 1.06) for r, z in ((.9, -.012), (.8, .008))], cap0=False, vary=.05, paint=lambda c, n: mix(ASH, CHAR, soft(noise.noise(c * 2.6), -.05, .3)) if c.length < .78 else SOIL)
    for x, y, a, k, t, c in ((-.42, .3, 18, .74, 1.0, 1), (.44, .36, -28, .68, .85, 1), (.36, -.42, 62, .66, .95, 0), (-.42, -.46, -14, .6, .8, 1)): burned_shell(m, spot(x, y, a, k), tall=t * 1.12, chimney=c)
    well(m, .02, -.06, SOOTY, soot, CHAR)
    for x, y, h in ((-.86, -.02, .56), (.02, .84, .62), (.82, -.04, .5)): dead_tree(m, x, y, h, CHAR_L)
    for _ in range(9): p = polar(rnd.uniform(.3, .85), rnd.uniform(0, 360)); m.rock(rnd.choice((CHAR_L, ASH_L, SOOTY)), (p.x, p.y, .012), (rnd.uniform(.02, .045),) * 2 + (.02,), 7, 0)
    return m.save()


def ruins_empty():
    m = Model("ruins_empty", 62); rnd = m.rnd
    m.loft(SOD, [m.blob(r, 26, .13, 8.8, z, 1.0, 1.06) for r, z in ((.86, -.012), (.76, .008))], cap0=False, vary=.05, paint=lambda c, n: mix(SOD, WEED, soft(noise.noise(c * 3), -.2, .2)))
    for x, y, a, k, t, r in ((-.42, .32, 14, .76, 1.1, True), (.44, .34, -24, .7, .95, True), (.4, -.44, 58, .62, .8, False), (-.44, -.44, -16, .64, .95, True)): empty_shell(m, spot(x, y, a, k), tall=t, roof=r)
    well(m, .0, -.08, WALL, aged, GREY_D)
    for x, y, r in ((.4, -.42, .17), (-.86, .02, .12), (.86, .0, .13), (.02, .86, .15)):   # trees that came since, one of them inside a house
        m.tube(WOOD_D, [(x, y, 0), (x + .01, y, r * 1.6)], [r * .22, r * .14], 5, cap0=False)
        for dx, dy, z, k in ((0, 0, 2.3, 1.0), (.6, .2, 1.8, .7), (-.5, -.3, 1.9, .72)): m.rock(WEED, (x + dx * r, y + dy * r, z * r), (r * k, r * k, r * k * .9), 12, 0, paint=lambda c, n: mix(WEED, WEED_L, soft(n.z, .1, .9)), vary=.08)
    for _ in range(13): p = polar(rnd.uniform(.1, .86), rnd.uniform(0, 360)); grass(m, p.x, p.y, 3, .1)
    m.beam(GREY_D, (-.1, -.62, .02), (.16, -.72, .03), .04); m.box(GREY, (.06, -.78, 0), (.2, .13, .07), .4, taper=1.15)   # a cart left where it stood
    m.loft(GREY_D, [[Vector((.17 + z, -.72, .07)) + Vector((0, math.cos(i * math.tau / 10), math.sin(i * math.tau / 10))) * .065 for i in range(10)] for z in (0, .02)])
    return m.save()


def burned_house():   # as large as KayKit's houses, so it takes one's place and turn and size
    m = Model("burned_house", 63); burned_shell(m, Matrix.Identity(4), .34, .36); return m.save()


# ── The hill in the air ───────────────────────────────────────────────────────

CELLS = [(0, 0), (2, 0), (-2, 0), (1, 2), (-1, 2), (1, -2), (-1, -2)]
CORNERS = [(0, 4 / 3), (1, 2 / 3), (1, -2 / 3), (0, -4 / 3), (-1, -2 / 3), (-1, 2 / 3)]


def outline(per=3):   # the edge round the seven hexes, `per` points a side
    key = lambda p: (round(p[0], 3), round(p[1], 3)); sides = {}
    for x, y in CELLS:
        for i in range(6): a, b = (key((x + c[0], y + c[1])) for c in (CORNERS[i], CORNERS[(i + 1) % 6])); sides[(a, b)] = 1
    way = {a: b for a, b in sides if (b, a) not in sides}; p = min(way); out = []
    while p in way: q = way.pop(p); out += [Vector((p[0] + (q[0] - p[0]) * k / per, p[1] + (q[1] - p[1]) * k / per, 0)) for k in range(per)]; p = q
    return out


def gem(m, at, way, L, r):
    way = Vector(way).normalized(); at = Vector(at); n = 6; turn = m.rnd.uniform(0, 60); M = frame(at, way); k = [m.rnd.uniform(.8, 1.15) for _ in range(n)]
    tone = m.rnd.uniform(-.2, .25); shine = [m.rnd.uniform(0, 1) for _ in range(n)]
    def paint(c, nn): return mix(mix(BLUE_D, BLUE, .55 + tone), BLUE_L, soft(nn.x * -.5 + nn.y * -.45 + nn.z * .6, .1, .95) * .85)
    m.loft(BLUE, [[M @ (polar(r * s * k[i], turn + i * 60, L * t)) for i in range(n)] for t, s in ((-.25, .7), (.1, 1.0), (.68, .92))] + [[M @ Vector((r * .15, 0, L))]], mat=CRYSTAL, paint=paint, fade=0, vary=.05)


def sheep(m, x, y, z, turn, k=1.0):
    M = Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Scale(k, 4)
    m.rock((.95, .93, .88), None, (.115, .078, .075), 14, place=M @ Matrix.Translation((0, 0, .11)), vary=.03); m.rock((.2, .17, .16), None, (.042, .032, .036), 9, place=M @ Matrix.Translation((.125, 0, .135)))
    for a in (-.06, .06):
        for b in (-.035, .035): m.box((.2, .17, .16), None, (.018, .018, .06), place=M @ Matrix.Translation((a, b, -.005)))


def isle_rock():
    m = Model("isle_rock", 64, ground=False); rnd = m.rnd; edge = outline(3); n = len(edge); seed = Vector((2.7, 9.1, 0))
    drop = [noise.noise(Vector((p.x, p.y, 0)) * .55 + seed) for p in edge]
    def ring(k, z, rough, round_, low=0.0):   # smaller and rounder the deeper it goes
        out = []
        for i, p in enumerate(edge):
            q = p.normalized() * 2.75; v = p.lerp(q, round_) * k; w = 1 + rough * noise.noise(Vector((p.x * 1.1, p.y * 1.1, z * 1.3)) + seed) * 2 + rnd.uniform(-rough, rough) * .35
            out.append(Vector((v.x * w - .1 * z * 0, v.y * w, z + low * drop[i])))
        return out
    def paint(c, nn):
        band = c.z + .22 * noise.noise(Vector((c.x, c.y, 0)) * .9)
        col = SOD if band > -.16 else mix(SOIL_D, CLAY, soft(noise.noise(Vector((c.x * .6, c.y * .6, c.z * 5))), -.2, .3)) if band > -.85 else mix(ROCK, ROCK_D, soft(-band, 1.0, 3.8))
        return mix(col, ROCK_D, .5 * soft(noise.noise(c * 1.6 + seed), .1, .45)) if band <= -.85 else col
    rings = [ring(1.006, -.012, 0, 0), ring(1.03, -.12, .004, 0), ring(1.01, -.5, .03, .1), ring(.99, -.86, .05, .25, .3), ring(.86, -1.3, .09, .5, .7), ring(.72, -1.95, .11, .75, .9), ring(.5, -2.7, .14, .95, 1.0), ring(.29, -3.5, .16, 1, .9), ring(.12, -4.25, .15, 1, .5), [Vector((.1, .05, -4.85))]]
    m.loft(ROCK, rings, cap0=False, paint=paint, fade=.12, vary=.09)
    for x, y, L, r in ((-1.55, -1.35, 1.5, .5), (1.3, -1.5, 1.25, .46), (.1, -1.75, 1.9, .5), (-2.0, .7, 1.2, .42), (1.9, .5, 1.4, .46), (.2, 1.7, 1.3, .44)):   # smaller teeth of rock round the great one
        z = -1.1; m.loft(ROCK, [[Vector((x, y, z - L * t)) + polar(r * s * rnd.uniform(.82, 1.15), i * 60 + 9) for i in range(6)] for t, s in ((0, 1.2), (.35, .9), (.75, .45))] + [[Vector((x * .96, y * .96, z - L))]], paint=paint, fade=.2, vary=.1)
    def cluster(x, y, z, way, L, r, k):   # one great crystal and smaller ones round it
        way = Vector(way).normalized(); gem(m, (x, y, z), way, L, r); side = way.cross(Vector((.3, .2, 1))).normalized(); up = way.cross(side)
        for i in range(k): a = i * math.tau / k + rnd.uniform(-.4, .4); o = side * math.cos(a) + up * math.sin(a); gem(m, Vector((x, y, z)) + o * r * 1.15, way + o * rnd.uniform(.35, .7), L * rnd.uniform(.35, .68), r * rnd.uniform(.45, .7))
    # the front ones burst out of the rock's side: from above, the map shows little of what hangs right under it
    cluster(-1.75, -2.05, -1.0, (-.55, -.75, -.75), 2.0, .3, 5); cluster(.75, -2.45, -1.05, (.15, -.8, -.85), 2.3, .33, 6); cluster(-2.55, -.1, -1.0, (-.9, -.15, -.8), 1.7, .26, 5)
    cluster(2.35, -.9, -1.0, (.8, -.4, -.8), 1.7, .27, 5); cluster(-.5, -1.0, -2.7, (-.15, -.45, -1), 2.2, .32, 5); cluster(.6, .5, -3.3, (.2, .1, -1), 1.9, .3, 4); cluster(1.4, 2.2, -1.1, (.4, .8, -.8), 1.5, .25, 4)
    gem(m, (-2.35, -1.05, -.05), (-.5, -.4, .9), .62, .12); gem(m, (-2.2, -1.2, -.05), (-.2, -.5, .9), .4, .09)   # and one breaks through the grass
    for x, y, z, s in ((-3.35, -1.9, -1.5, .26), (-3.0, -2.6, -2.4, .17), (3.3, -1.9, -1.9, .24), (2.5, -2.9, -1.2, .13), (.2, -3.6, -2.1, .2), (-3.7, .5, -2.3, .16)):   # crumbs that came along
        m.rock(ROCK, (x, y, z), (s, s * .85, s * 1.15), 10, 0, rnd.uniform(0, 3), paint=lambda c, nn, z=z, s=s: SOD if nn.z > .55 else mix(CLAY, ROCK, soft(-(c.z - z) / s, -.2, .6)))
    for i in range(0, n, 4):   # roots
        p = edge[i] * 1.0; L = rnd.uniform(.4, .95); m.tube(WOOD_D, [(p.x * .99, p.y * .99, -.2), (p.x * 1.035, p.y * 1.035, -.2 - L * .5), (p.x * 1.0, p.y * 1.0, -.2 - L)], [.03, .022, 0], 3, cap0=False)
    for x, y, t, k in ((-1.0, -2.5, 200, 1.3), (-.6, -2.75, 150, 1.15), (-1.35, -2.75, 20, 1.2), (2.3, -.5, 100, 1.2)): sheep(m, x, y, 0, t, k)   # "sheep and all"
    return m.save()


def isle_pit():
    m = Model("isle_pit", 65); rnd = m.rnd; edge = outline(3); seed = Vector((6.1, 1.3, 0))
    def ring(k, z, rough, lift=0.0): return [Vector((p.x * k * (1 + rough * noise.noise(p * .9 + seed) * 2), p.y * k * (1 + rough * noise.noise(p * .9 + seed) * 2), z + lift * max(0, noise.noise(p * 1.7 + seed) + .25))) for p in edge]
    m.loft(SOIL_D, [ring(.99, -.02, .012), ring(.955, .09, .02, .22), ring(.9, .15, .03, .3), ring(.82, .06, .04, .08), ring(.7, .022, .06), ring(.4, .018, .1), [Vector((0, 0, .016))]], cap0=False, vary=.09, fade=0,
           paint=lambda c, n: mix(mix(CLAY, SOD, soft(noise.noise(c * 1.4), -.2, .3)), SOIL_D, soft(2.95 - math.hypot(c.x, c.y), .35, 1.5)))
    for _ in range(26):
        p = polar(rnd.uniform(.4, 2.6), rnd.uniform(0, 360)); s = rnd.uniform(.07, .2); m.rock(rnd.choice((ROCK, CLAY, ROCK_D, SOIL_D)), (p.x, p.y, s * .25), (s, s * .85, s * .7), 9, 0, rnd.uniform(0, 3))
    for x, y in ((-.9, -.7), (.7, -1.2), (1.2, .6), (-.3, .9), (-1.7, .5)):   # splinters of the crystals it tore out
        for _ in range(rnd.randint(1, 3)): gem(m, (x + rnd.uniform(-.2, .2), y + rnd.uniform(-.2, .2), -.02), (rnd.uniform(-.7, .7), rnd.uniform(-.7, .3), 1), rnd.uniform(.25, .55), rnd.uniform(.06, .1))
    return m.save()


os.makedirs(OUT, exist_ok=True)
ALL = {"burned": ruins_burned, "empty": ruins_empty, "house": burned_house, "rock": isle_rock, "pit": isle_pit}
objs = [f() for k, f in ALL.items() if ONLY in ("", k)]
if len(ARGS) > 1 and ARGS[1]:   # a look at each from the map table's side and the hall map's
    s = bpy.context.scene; g = bpy.data.materials.new("grass"); g.use_nodes = True; next(n for n in g.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (*linear((.56, .55, .27)), 1)
    s.world.use_nodes = True; next(n for n in s.world.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (.5, .5, .55, 1)
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 3.6; sun.data.color = (1, .93, .8); sun.rotation_euler = (.75, 0, -.85); s.collection.objects.link(sun)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); cam.data.type = "ORTHO"; s.collection.objects.link(cam); s.camera = cam
    s.cycles.samples = 24; s.cycles.use_denoising = False; s.render.resolution_x = s.render.resolution_y = 860; s.view_settings.view_transform = "Standard"
    hexes = []
    for x, y in CELLS:
        me = bpy.data.meshes.new("hex"); me.from_pydata([(x + c[0], y + c[1], z) for z in (0, -.5) for c in CORNERS], [], [(5, 4, 3, 2, 1, 0)] + [(i, (i + 1) % 6, 6 + (i + 1) % 6, 6 + i) for i in range(6)]); h = bpy.data.objects.new("hex", me); me.materials.append(g); s.collection.objects.link(h); hexes.append(h)
    for ob in objs:
        big = ob.name.startswith("isle"); cam.data.ortho_scale = 9.5 if big else 2.75
        for o in objs: o.hide_render = o is not ob
        for i, h in enumerate(hexes): h.hide_render = i > 0 and not big
        for tag, d, up in (("table", Vector((-.42, -1.0, 1.05)), -1.2 if ob.name == "isle_rock" else .3), ("hall", Vector((20, -23, 50)), 0)):
            t = Vector((0, 0, up)); cam.location = t + d.normalized() * 20; cam.rotation_euler = (t - cam.location).to_track_quat("-Z", "Y").to_euler()
            s.render.filepath = os.path.join(ARGS[1], "%s_%s.png" % (ob.name, tag)); bpy.ops.render.render(write_still=True)
