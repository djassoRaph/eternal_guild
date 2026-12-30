# build_strange_places.py: three strange places of the world map (2026-12-27, Raphael: "generate some artwork around the stone
# mushrooms and the purple lakes and their respective dedicated hexagone also remake the collosus hexagone (hand water lake
# pond)", then "Use your picks"), after the picked n8n concepts D27_stone_mushrooms, D28_purple_lake and D24_colossus_hand.
#   blender -b --python tools/blender/map_landmarks/build_strange_places.py -- assets/environment/custom [preview.png] [only]
# then import once (godot --headless --import). One gltf each, placed by scripts/world/world_gen_v2.gd (MONUMENT_TOPPERS):
#   d27_stone_mushrooms   giant mushrooms turned to stone, a quarry of orange caps: a scaffold, sawn slabs on a sled
#   d28_purple_lake       a lake of violet water in a white salt shore: salt pillars, pools, a jetty, heaps of raked salt
#   d24_fallen_colossus   a colossus's open hand, a pond in its palm that runs over (it takes the place, and the file, of
#                         the fallen statue build_map_landmarks.py made on 2026-12-01, so older worlds show it too)
# No textures: "stone" and "water" take their colours from the vertices (each face a little its own, worn edges lighter,
# the shade in the corners baked in), "rune" glows. Every shape comes from a fixed seed: the same shapes each run.
# Blender -Y is the game's front (+Z). One hex is 2 wide and 2.3 deep; everything stays on it, in 3,000 triangles at most (Test 73).
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from map_model import *   # Model and its colours, bpy, Vector, ...


# ── The stone mushrooms ───────────────────────────────────────────────────────

def mushroom(m, x, y, H, r, stem, lean=(0, 0), seed=0.0, cracks=0, n=28, ns=12):
    """H: where the cap sits; r: the cap's radius; lean: how far the cap stands off its foot."""
    rnd = m.rnd; foot = Vector((x, y, 0)); head = foot + Vector((lean[0], lean[1], H)); small = n < 14
    def spine(t): return foot.lerp(head, t) + Vector((lean[0], lean[1], 0)) * -.35 * math.sin(t * math.pi) * .5
    bump = [rnd.uniform(.9, 1.12) for _ in range(ns)]; prof = ((0, 1.55), (.07, 1.28), (.2, 1.08), (.42, .95), (.66, .84), (.86, .86), (1.0, .98))
    if n < 28: prof = prof[::2] if not small else (prof[0], prof[2], prof[-1])
    def at(t, a, k=1.0):
        w = next((p[1] + (q[1] - p[1]) * (t - p[0]) / (q[0] - p[0]) for p, q in zip(prof, prof[1:]) if t <= q[0]), prof[-1][1]); b = bump[int(a / 360 * ns) % ns]
        return spine(t) + polar(stem * w * (1 + (b - 1) * (1.5 - t)) * k, a, -.04 if t == 0 else 0)
    m.loft(STEM, [[at(t, i * 360 / ns) for i in range(ns)] for t, _ in prof], vary=.035, fade=.16, paint=lambda c, nn: mix(STEM, (.66, .6, .53), .8 * soft(noise.noise(Vector((c.x * 9, c.y * 9, c.z * 2.2 + seed))), .1, .5)))
    for c in range(cracks):   # cracks run up the stem and fork
        a = c * 360 / cracks + rnd.uniform(-14, 14); t = rnd.uniform(.03, .3); pts = []
        for _ in range(4): pts.append(at(t, a % 360, 1.0)); t += rnd.uniform(.08, .16); a += rnd.uniform(-15, 15)
        m.tube(CRACK, pts, [.006, .012, .009, 0], 3, cap0=False); q = pts[2]
        m.tube(CRACK, [q, at(min(t, .95) - .12, (a + 26) % 360, 1.0)], [.009, 0], 3, cap0=False)
    ax = Vector((lean[0] * .7, lean[1] * .7, H)).normalized(); M = frame(head - ax * .02, ax, rnd.uniform(0, 6)); h = r * .44
    notch = {}
    for q in rnd.sample(range(n), 3): notch[q] = rnd.uniform(.8, .88)   # where the rim has cracked away
    edge = [notch.get(i, 1.0) * (1 + .13 * noise.noise(Vector((math.cos(i * math.tau / n) * 1.7, math.sin(i * math.tau / n) * 1.7, seed)))) for i in range(n)]
    dip = [.34 * h * noise.noise(Vector((math.cos(i * math.tau / n) * 1.3 + 7, math.sin(i * math.tau / n) * 1.3, seed))) for i in range(n)]
    def ring(k, z, e, d): return [M @ (polar(r * k * (1 + (edge[i] - 1) * e), i * 360 / n) + Vector((0, 0, h * z + dip[i] * d))) for i in range(n)]
    def weather(c, nn):   # darker streaks down from the crown, pale lichen where the rain sits
        q = M.inverted() @ c; a = math.atan2(q.y, q.x); f = q.length / r
        col = mix(CAP, CAP_D, .75 * soft(noise.noise(Vector((math.cos(a) * 3.2, math.sin(a) * 3.2, seed + f * .8))), .0, .42) * soft(f, .15, .7)); col = mix(col, CAP_IN, .8 * soft(noise.noise(c * 4 + Vector((seed, 0, 5))), .05, .4))
        return mix(col, LICHEN, .92 * soft(noise.noise(c * (2.4 / r ** .5) + Vector((seed * 3.1, 3.3, 0))) + .55 * noise.noise(c * 13), .26, .42) * soft(nn.z, .1, .5))
    rings = [ring(.93, -.16, 1, 1), ring(1.0, -.02, 1, 1), ring(.985, .2, 1, .9), ring(.88, .46, .7, .6), ring(.7, .69, .4, .35), ring(.47, .87, .15, .1), ring(.2, .98, 0, 0), [M @ Vector((0, 0, h * 1.01))]]
    if n < 28: rings = rings[:3] + rings[4:6] + rings[-1:] if not small else rings[:2] + rings[4:5] + rings[-1:]
    m.loft(CAP, rings, cap0=False, paint=weather, fade=.1, vary=.03)
    g = n   # the gills: folds from the rim down to the stem
    m.loft(GILL, [[M @ (polar(r * k * (1.0 if i % 2 else .985), i * 360 / g) + Vector((0, 0, h * z - (0 if i % 2 else r * dz)))) for i in range(g)] for k, z, dz in (((.94, -.08, 0), (.62, -.2, .07), (stem / r * .9, -.34, .03)) if not small else ((.94, -.08, 0), (stem / r * .9, -.34, .03)))][::-1],
           False, False, fade=.35)


def slab(m, pts, z, th, place=None):   # a flat broken piece of a cap: orange outside, paler where it is cut
    c = sum((Vector(p) for p in pts), Vector((0, 0))) / len(pts); ring = lambda k, zz: [Vector((c.x + (p[0] - c.x) * k, c.y + (p[1] - c.y) * k, zz)) for p in pts]
    rings = [ring(1, z), ring(1, z + th * .8), ring(.94, z + th), ring(.55, z + th * 1.06), [Vector((c.x, c.y, z + th * 1.08))]]
    if place is not None: rings = [[place @ p for p in r] for r in rings]
    m.loft(CAP, rings, paint=lambda q, n: mix(mix(CAP, CAP_D, .5 * soft(noise.noise(q * 5), .0, .4)), LICHEN, .9 * soft(noise.noise(q * 7 + Vector((5, 0, 0))) + .4 * noise.noise(q * 19), .16, .32)) if n.z > .6 else (.6, .29, .19), fade=.1, vary=.03)


def stone_mushrooms():
    m = Model("d27_stone_mushrooms", 27); rnd = m.rnd
    m.loft((.57, .53, .42), [m.blob(.62, 24, .22, 3.1, -.01, 1.25, .8, (.05, -.38)), m.blob(.5, 24, .22, 3.1, .022, 1.25, .8, (.05, -.38))], cap0=False, vary=.05)   # the worn yard
    mushroom(m, -.04, .32, 1.36, .59, .17, (.02, .06), 1.0, 7)
    mushroom(m, -.58, .2, .74, .28, .092, (-.12, .0), 2.0, 3, 18, 9); mushroom(m, .61, .3, .7, .28, .092, (.1, -.03), 3.0, 3, 18, 9)
    mushroom(m, -.84, -.24, .2, .11, .038, (-.01, .0), 4.0, 0, 11, 6); mushroom(m, .84, -.2, .18, .105, .036, (.02, .0), 5.0, 0, 11, 6); mushroom(m, .36, .82, .26, .13, .045, (.02, .02), 6.0, 0, 11, 6)
    # a cap sawn off and broken in the yard
    cx, cy, R = -.4, -.5, .36
    def wedge(a0, a1, off, k=1.0):
        mid = polar(off, (a0 + a1) / 2); n = max(3, int((a1 - a0) / 22)); pts = [(cx + mid.x, cy + mid.y * .85)]
        for i in range(n + 1): p = polar(R * k * rnd.uniform(.93, 1.04), a0 + (a1 - a0) * i / n); pts.append((cx + mid.x + p.x, cy + mid.y * .85 + p.y * .85))
        return pts
    for a0, a1, off, z in ((20, 128, .015, 0), (132, 232, .025, .01), (238, 300, .05, 0), (308, 372, .06, 0)): slab(m, wedge(a0, a1, off), z - .01, .105)
    for _ in range(8):
        x, y = cx + rnd.uniform(-.2, .95), cy + rnd.uniform(-.34, .3); m.rock(rnd.choice((CAP, STEM, (.6, .57, .53))), (x, y, .012), (rnd.uniform(.018, .042),) * 2 + (.02,), 7, 0)
    # the scaffold at the great stem, its ladder and saw
    sx, sy, w, d, h = .27, .02, .17, .1, .74
    for i in (-1, 1):
        for j in (-1, 1): m.beam(WOOD_D, (sx + i * w * 1.08, sy + j * d * 1.15, -.02), (sx + i * w, sy + j * d, h + (.16 if j > 0 else .06)), .034)
        m.beam(WOOD_D, (sx + i * w * 1.05, sy - d * 1.1, .1), (sx + i * w, sy + d, h * .78), .02); m.beam(WOOD_D, (sx + i * w, sy - d * 1.2, h - .03), (sx + i * w, sy + d * 1.2, h - .03), .026)
    m.beam(WOOD_D, (sx - w, sy - d, .12), (sx + w, sy - d, h * .74), .02)
    for i in range(5): m.box(WOOD, (sx, sy - d * 1.1 + i * d * .56, h - .012), (w * 2.35, .05, .02), rnd.uniform(-.03, .03))
    m.ladder((sx + .02, sy - .36, 0), (sx + .02, sy - d * 1.25, h + .05), .1, (1, 0, 0), 7)
    m.beam((.62, .64, .68), (sx - .1, sy + .02, h + .015), (sx - .27, sy + .14, h + .05), .045, .008); m.beam(WOOD, (sx - .06, sy - .01, h + .015), (sx - .11, sy + .03, h + .03), .03)
    def load(M):   # roof slabs, tied down
        for i in range(4): m.box(CAP_IN, None, (.24 - i * .008, .19, .042), place=M @ Matrix.Translation((rnd.uniform(-.01, .01), rnd.uniform(-.01, .01), i * .046)) @ Matrix.Rotation(rnd.uniform(-.06, .06), 4, "Z"), vary=.07)
        m.box(CRACK, None, (.026, .2, .19), place=M @ Matrix.Translation((.03, 0, 0)))
    m.sled(.46, -.56, -.42, load)
    for x, y, r, h in ((-.36, -.06, .06, .11), (-.8, -.6, .06, .13), (.12, -.86, .07, .1), (.8, -.52, .05, .09), (-.3, .86, .05, .1)): m.stump(x, y, r, h)
    return m.save()


# ── The purple lake ───────────────────────────────────────────────────────────

def purple_lake():
    m = Model("d28_purple_lake", 28); rnd = m.rnd; W = .034
    m.loft(SOIL, [m.blob(.97, 26, .05, 1.0, -.012), m.blob(.92, 26, .05, 1.0, .02)], cap0=False, vary=.07)
    def shore(r, z): return m.blob(r, 30, .1, 7.7, z, 1.0, .95, (0, .02))
    m.loft(SALT, [shore(.86, .012), shore(.82, .055), shore(.71, .062), shore(.67, W - .012)], False, False, vary=.035, fade=.05,
           paint=lambda c, n: SALT_D if noise.noise(c * 5 + Vector((2, 0, 0))) > .3 else None)
    m.pool([VIOLET_L, mix(VIOLET_L, VIOLET, .7), mix(VIOLET, VIOLET_D, .3), VIOLET_D], [shore(r, W) for r in (.69, .63, .55, .33)], W)
    # shelves of salt along the front, on the left
    for i, (r, z) in enumerate(((.17, .075), (.13, .095))): m.loft(SALT, [m.blob(r * 1.02, 13, .035, 2.2 + i, z - .05, 1.5, .85, (-.4, -.61)), m.blob(r, 13, .035, 2.2 + i, z, 1.5, .85, (-.4 + i * .03, -.61))], vary=.03, fade=.12)
    def basin(x, y, r, h, n=20):   # a pool behind its own rim of salt
        at = (x, y); R = lambda k, z: m.blob(r * k, n, .05, x * 5, z, 1.08, .9, at)
        m.loft(SALT, [R(1.2, W - .01), R(1.08, h), R(.9, h), R(.84, h - .03)], False, False, vary=.04, fade=.16)
        m.pool([VIOLET_L, VIOLET], [R(.87, h), R(.58, h)], h - .018)
    basin(-.62, .2, .205, .105, 16); basin(-.6, -.12, .125, .085, 12); basin(.65, .04, .15, .1, 14)
    # the salt pillars: layer on layer, violet where the lake reaches them
    for lift, (x, y, H, r) in enumerate(((.03, .46, .92, .125), (-.27, .3, .55, .092), (.31, .28, .6, .095))):
        n, z, rings, drift = 7, W - .02, [], Vector((0, 0, 0)); turn = rnd.uniform(0, 40)
        while z < H:
            k = 1.16 - .42 * z / H; out = rnd.uniform(1.0, 1.1); step = rnd.uniform(.07, .12) * (.8 + H * .4)
            for zz, kk in ((z, k * .9), (z + step * .5, k * out)): rings.append([Vector((x, y, zz)) + drift + polar(r * kk * (1 + .08 * math.sin(i * 2.6 + z * 9)), turn + i * 360 / n) for i in range(n)])
            z += step; drift += Vector((rnd.uniform(-.012, .012), rnd.uniform(-.008, .008), 0))
        rings.append([Vector((x + (p.x - x) * .7, y + (p.y - y) * .7, H + .015 + (p.x - x) * .35)) for p in rings[-1]])
        m.loft(SALT, rings, vary=.05, fade=.08, paint=lambda c, nn: STAIN if c.z < .1 + .05 * noise.noise(c * 14) else (mix(SALT, STAIN, .45) if c.z < .19 + .05 * noise.noise(c * 12) else (SALT_D if noise.noise(Vector((3, x, c.z * 13))) > .22 else None)))
        m.pool([VIOLET_L], [m.blob(r * 1.62, 11, .06, x, 0, 1, .9, (x, y))], W + .004 + lift * .006); m.pool([mix(VIOLET, VIOLET_D, .4)], [m.blob(r * 1.47, 11, .06, x, 0, 1, .9, (x, y))], W + .007 + lift * .006)
    # the jetty, crusted with salt
    J = Matrix.Translation((.27, -.36, 0)) @ Matrix.Rotation(-.62, 4, "Z")
    for i in range(8): m.box(WOOD, None, (.2 + rnd.uniform(-.012, .012), .05, .02), place=J @ Matrix.Translation((0, -.2 + i * .056, .105)) @ Matrix.Rotation(rnd.uniform(-.04, .04), 4, "Z"), vary=.14)
    for s in (-.085, .085): m.beam(WOOD_D, J @ Vector((s, -.23, .092)), J @ Vector((s, .22, .092)), .024)
    for s in (-.118, .118):
        for e in (-.21, .2):
            p = J @ Vector((s, e, 0)); m.tube(WOOD_D, [p, p + Vector((0, 0, .19))], [.024, .021], 6, cap0=False, cap1=False); m.tube(SALT, [p + Vector((0, 0, .02)), p + Vector((0, 0, .1))], [.044, .023], 6, cap0=False); m.tube(SALT, [p + Vector((0, 0, .18)), p + Vector((0, 0, .212))], [.028, 0], 6)
    for _ in range(5): q = J @ Vector((rnd.uniform(-.09, .09), rnd.uniform(-.2, .2), .125)); m.rock(SALT, q, (rnd.uniform(.02, .042), .025, .01), 7, 0)
    # raked salt in heaps, the rake, the sled with its sacks
    for x, y, r, h in ((-.12, -.8, .15, .17), (.1, -.75, .125, .14), (.0, -.93, .06, .05)):
        n = 11; m.loft(SALT, [m.blob(r * k, n, .09, x * 7 + k, z * h, 1, .92, (x, y)) for k, z in ((1.08, -.02), (.72, .38), (.24, .88))] + [[Vector((x, y, h))]], cap0=False, vary=.045, fade=.12)
    m.beam(WOOD, (-.01, -.99, .05), (-.07, -.8, .3), .016); m.beam(WOOD_D, (-.08, -1.0, .04), (.06, -.98, .04), .02)
    for i in range(3): m.box(WOOD_D, (-.065 + i * .056, -1.0 + i * .008, .0), (.012, .012, .04))
    def sacks(M):
        for x, y, z in ((-.08, -.03, 0), (.04, -.045, 0), (.1, .05, 0), (-.02, .055, 0), (.02, .0, .085)):
            p = M @ Vector((x, y, z)); m.rock((.55, .47, .38), p + Vector((0, 0, .045)), (.06, .056, .052), 12); m.tube((.45, .38, .3), [p + Vector((0, 0, .08)), p + Vector((0, 0, .125))], [.012, .027], 5, cap0=False)
    m.sled(.55, -.68, .3, sacks)
    for a, r, s in ((62, .93, .13), (100, .97, .14), (122, .95, .1), (152, .95, .09), (186, .97, .12), (207, .95, .15), (222, .97, .1), (335, .95, .14), (350, .96, .1), (20, .96, .09), (36, .97, .12)):
        p = polar(r, a); m.rock(SLATE, (p.x * .91, p.y * .97, s * .2), (s * 1.15, s * .85, s * .62), 11, 0, rnd.uniform(0, 3), vary=.12)
    dead_tree(m, -.66, .6, .8, BLEACHED); dead_tree(m, .7, .54, .74, BLEACHED)
    return m.save()


# ── The colossus's hand ───────────────────────────────────────────────────────

def mossy(level, seed=0.0, floor=0.0):   # moss where water would lie, darker stains elsewhere
    def paint(c, n):
        col = mix(STONE, STONE_D, .8 * soft(noise.noise(c * 4 + Vector((0, seed, 4))), .12, .5)); g = mix(MOSS, LEAF, soft(noise.noise(c * 9 + Vector((9, 1, seed))), -.1, .4))
        return mix(col, g, soft(noise.noise(c * 4.2 + Vector((seed, 2, 0))) + .35 * noise.noise(c * 15), level, level + .14) * soft(n.z, .15, .6) * (1 if c.z > floor else 0))
    return paint


def finger(m, base, dirs, lengths, radii, seed, facing=(0, -1, 0)):   # squared stone joints, one on the other
    p = Vector(base); n = 8
    for k, (d, L, r) in enumerate(zip(dirs, lengths, radii)):
        d = Vector(d).normalized(); x = Vector(facing).cross(d).normalized(); y = d.cross(x); last = k == len(lengths) - 1
        prof = ((.0, .82), (.09, .99), (.9, .97), (1.0, .82)) if not last else ((0, .82), (.09, .99), (.6, 1.0), (.85, .78), (.97, .42), (1.0, .0))
        def at(i, t, w):   # a rounded square, wider than it is deep, its pad a little fuller toward the palm
            a = (i + .5) * math.tau / n; c, q = math.cos(a), math.sin(a); u = (abs(c) ** 3 + abs(q) ** 3) ** (-1 / 3); k2 = r * w * u
            return p + x * c * k2 + y * q * k2 * .9 + d * L * t
        def joint(c, nn, p=p.copy(), d=d, L=L, last=last, moss=mossy(.2, seed + k)):   # dark where two joints meet
            t = (c - p).dot(d) / L; return CRACK if t < .04 or (t > .96 and not last) else moss(c, nn)
        m.loft(STONE, [[at(i, t, w * m.rnd.uniform(.975, 1.025)) for i in range(n)] if w else [p + d * L] for t, w in prof], cap0=k == 0, cap1=False, paint=joint, vary=.03, fade=.1)
        if k:   # moss grown out of the gap
            i = m.rnd.randrange(n); q = at(i, .0, .98); m.rock(MOSS, q, (r * .5, r * .36, r * .34), 7, paint=lambda c, nn: LEAF if nn.z < .2 else None, vary=.1)
        p = p + d * L


def colossus_hand():
    m = Model("d24_fallen_colossus", 24); rnd = m.rnd; n = 16
    foot, axis = Vector((-.3, -.34, -.05)), Vector((.34, .34, .88)).normalized(); C = Vector((.1, .12, 0)); RIM, W = .74, .685
    # the stump of the arm and the wrist
    def ring(p, r, ax=axis, sq=1.0): M = frame(p, ax); return [M @ polar(r * (1 + .05 * noise.noise(Vector((i * 1.7, r * 9, p.z * 7)))), i * 360 / n) for i in range(n)]
    m.loft(STONE, [ring(foot + axis * t, r) for t, r in ((0, .3), (.12, .272), (.24, .262), (.44, .27))], cap0=False, paint=mossy(.2, 1.0), vary=.035)
    # the bracelet and its runes
    M = frame(foot + axis * .205, axis)
    band = lambda r0, z: [M @ polar(r0, i * 18, z) for i in range(20)]
    m.loft(STONE_D, [band(.292, .0), band(.292, .15)], False, False, vary=.05, fade=.1)
    for z in (-.018, .138): m.loft(STONE, [band(.29, z), band(.313, z + .006), band(.313, z + .024), band(.29, z + .03)], False, False, vary=.04, fade=.1)
    glyphs = (((-1, 0, -1, 2), (-1, 2, 1, 1), (1, 1, -1, 0)), ((-1, 0, 0, 2), (0, 2, 1, 0)), ((-1, 0, -1, 2), (1, 0, 1, 2), (-1, 1, 1, 1)), ((0, 0, 0, 2), (0, 2, 1, 1), (0, 2, -1, 1)), ((-1, 2, 1, 0), (-1, 0, 1, 2)), ((-1, 0, -1, 2), (-1, 2, 1, 2), (1, 2, 0, 1)), ((0, 0, 0, 2), (0, 1, 1, 2), (0, 0, 1, 1)))
    for g in range(16):
        for x0, y0, x1, y1 in glyphs[g % len(glyphs)]:
            a, b = (M @ polar(.294, g * 22.5 + x * 5.2, .034 + y * .043) for x, y in ((x0, y0), (x1, y1))); w = (b - a).cross(axis.cross(b - a) if abs((b - a).normalized().dot(axis)) < .9 else a - M.translation).normalized() * .0085; o = ((a + b) / 2 - M.translation); o = (o - axis * o.dot(axis)).normalized(); w = (b - a).cross(o).normalized() * .0085; m.loft((1, 1, 1), [[a + o * .004 - w, a + o * .004 + w], [b + o * .004 - w, b + o * .004 + w]], False, False, mat=2)
    # the palm: a bowl that opens from the wrist, hollow for the pond
    def oval(k, z, dx=0.0, dy=0.0): return [Vector((C.x + dx, C.y + dy, z)) + Vector((math.cos(a) * k * 1.04, math.sin(a) * k, 0)) * (1 + .035 * noise.noise(Vector((math.cos(a) * 2, math.sin(a) * 2, z * 3)))) for a in (i * math.tau / 20 for i in range(20))]
    m.loft(STONE, [oval(.25, .34, -.22, -.24), oval(.33, .42, -.13, -.14), oval(.42, .52, -.05, -.05), oval(.455, .6), oval(.45, .69), oval(.4, .715), oval(.37, W - .02)], False, False, paint=mossy(.1, 2.0, .6), vary=.035, fade=.3)
    P = lambda k: oval(k, W); m.pool([mix(TEAL_L, TEAL, .55), TEAL, TEAL_D], [P(.39), P(.335), P(.2)], W)
    for i, (a, r) in enumerate(((60, .26), (85, .3), (200, .25), (225, .3), (-20, .27))):   # lily pads
        q = polar(r, a); m.loft((.5, .62, .24), [[C + q + polar(.032 + .008 * (i % 2), i * 40 + k * 58, W + .008) for k in range(6)]], cap0=False, vary=.1, fade=0)
    # its flesh, big stones with dark gaps: the ball of the thumb, the heel of the hand, its edge, the pads under the fingers
    for x, y, z, sx, sy, sz, rot, s in ((-.37, -.06, .62, .2, .27, .25, .25, 1), (-.19, -.35, .6, .21, .16, .185, -.35, 2), (.09, -.42, .6, .15, .13, .165, .1, 3), (.55, -.16, .61, .15, .2, .17, .5, 4), (.62, .13, .64, .12, .14, .15, .2, 5)):
        m.rock(STONE, (x, y, z), (sx, sy, sz), 26, 0, rot, paint=mossy(.16, s * 1.7, .5), vary=.03, flat=.2)
    for x, y, r, rot in ((-.1, .5, .125, .35), (.13, .55, .125, .05), (.36, .49, .125, -.3), (.55, .35, .115, -.75), (-.3, .3, .12, .9)): m.rock(STONE, (x, y, .7), (r * 1.08, r * .8, .105), 15, 0, rot, paint=mossy(.0, x * 9), vary=.03, flat=.2)
    # thumb and fingers
    finger(m, (-.45, .1, .76), ((-.32, .16, 1), (.12, .1, 1)), (.29, .33), (.142, .134), 1.0, (.7, -.7, 0))
    for i, (b, d, L, r) in enumerate((((-.12, .6, .68), (-.12, .34, 1), (.29, .25, .24), .118), ((.13, .66, .68), (.02, .38, 1), (.33, .29, .26), .122), ((.38, .6, .68), (.16, .34, 1), (.29, .26, .24), .118), ((.6, .44, .68), (.34, .26, 1), (.23, .2, .2), .102))):
        d = Vector(d); finger(m, b, (d, d * .6 + Vector((0, -.02, .45)), d * .2 + Vector((-.03, -.2, 1))), L, (r, r * .95, r * .9), 2.0 + i, (-.1 - .1 * i, -1, 0))
    # a crooked little tree between the thumb and the first finger
    t = [Vector(p) for p in ((-.3, .32, .76), (-.33, .33, .87), (-.27, .31, .96), (-.31, .3, 1.05))]; m.tube(WOOD, t, [.036, .027, .022, .015], 5, cap0=False, cap1=False)
    for x, y, z, r in ((-.32, .3, 1.09, .105), (-.41, .29, 1.05, .07), (-.24, .29, 1.07, .08), (-.17, .29, 1.02, .055), (-.31, .27, 1.17, .065)): m.rock(LEAF, (x, y, z), (r, r * .9, r * .68), 13, paint=lambda c, nn: (.42, .56, .22) if nn.z > .5 else None, vary=.13, fade=.35)
    # the pond runs over the edge of the hand, down to a pool
    spill = polar(.36, -52); a = C + spill + Vector((0, 0, W + .012)); o = spill.normalized(); s = Vector((-o.y, o.x, 0)); path = [a - o * .05, a + o * .05, a + o * .125 + Vector((0, 0, -.035)), a + o * .165 + Vector((0, 0, -.16)), a + o * .18 + Vector((0, 0, -.4)), a + o * .185 + Vector((0, 0, -W + .03))]
    for off, w, c in ((0, .052, mix(TEAL_L, TEAL, .35)), (.014, .024, TEAL_L), (.02, .008, (.95, 1, 1))): m.loft(c, [[p + o * off * (1 if i > 1 else .3) + Vector((0, 0, .006 * off / .014)) + s * w * k * (1 + .1 * i) for k in (-1, 1)] for i, p in enumerate(path)], False, False, mat=1, fade=0, vary=.04)
    q = path[-1] + o * .06; at = (q.x, q.y); B = lambda k, z=.03: m.blob(.25 * k, 14, .12, 4.4, z, 1.12, .82, at)
    m.loft(MOSS, [B(1.22, -.01), B(1.05, .035)], False, False, vary=.12, paint=lambda c, nn: SOIL if noise.noise(c * 9) > .2 else None)
    m.pool([mix(TEAL_L, TEAL, .45), mix(TEAL, TEAL_D, .2)], [B(1.06), B(.84)], .026); F = path[-1]
    for r, c, z in ((.1, TEAL_L, .031), (.074, mix(TEAL_L, TEAL, .6), .034), (.05, (.93, 1, 1), .037)): m.pool([c], [m.blob(r, 9, .1, r, 0, 1.1, .85, (F.x, F.y))], z)
    for k in range(9): p = q + Vector((math.cos(k * .7) * .31, math.sin(k * .7) * .235, .0)); m.rock(STONE, p, (rnd.uniform(.028, .06), rnd.uniform(.028, .05), .035), 7, 0, k, paint=mossy(.2, k))
    # a finger's end that broke off, and stones at the arm's foot
    D = Vector((.5, .42, .3)); finger(m, (.68, -.56, .06), (D, D * .6 + Vector((.3, .1, .06))), (.2, .22), (.12, .108), 8.0, (-.3, -.3, 1))
    for x, y, r in ((-.58, -.62, .085), (-.2, -.72, .075), (-.02, -.56, .07), (.84, .04, .06), (.3, .86, .075), (-.5, .62, .06), (-.72, .3, .05)): m.rock(STONE, (x, y, r * .3), (r * 1.2, r, r * .75), 10, 0, r * 40, paint=mossy(.12, x), vary=.08)
    for k in range(9):   # grass round the foot
        a = k * 40 + rnd.uniform(-8, 8); p = foot + polar(rnd.uniform(.32, .4), a); p.z = 0
        for j in range(3): m.tube(LEAF if k % 2 else MOSS, [p + polar(.012, j * 120), p + polar(.034, j * 120 + a, rnd.uniform(.05, .09))], [.013, 0], 3, cap0=False)
    # someone comes for water: a ladder to the pond's edge, a bucket
    m.ladder((-.83, -.4, 0), (-.56, -.12, .74), .1, (.7, -.7, 0), 7); b = Vector((-.8, -.6, 0)); m.tube(WOOD, [b, b + Vector((0, 0, .075))], [.034, .044], 7, cap0=False, cap1=False); m.loft(TEAL, [[b + polar(.041, k * 60, .068) for k in range(6)]], cap0=False, mat=1)
    for x, y, z, r in ((-.4, -.14, .865, 0), (.56, -.2, .782, 2), (.63, .1, .79, 1)):   # birds
        d = polar(1, r * 70); m.tube((.95, .94, .9), [Vector((x, y, z)) + d * k + Vector((0, 0, h)) for k, h in ((-.045, .0), (-.015, .012), (.015, .018), (.03, .032))], [.004, .015, .013, 0], 4, cap0=False)
    return m.save()


os.makedirs(OUT, exist_ok=True)
objs = [f() for k, f in (("mushrooms", stone_mushrooms), ("lake", purple_lake), ("hand", colossus_hand)) if ONLY in ("", k)]
if len(ARGS) > 1 and ARGS[1]:   # a look at them on hexes, from the map table's side (above) and the hall map's (below)
    s = bpy.context.scene; g = bpy.data.materials.new("grass"); g.use_nodes = True; next(n for n in g.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (*linear((.56, .55, .27)), 1)
    s.world.use_nodes = True; next(n for n in s.world.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (.5, .5, .55, 1)
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 3.6; sun.data.color = (1, .93, .8); sun.rotation_euler = (.75, 0, -.85); s.collection.objects.link(sun)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); cam.data.type = "ORTHO"; cam.data.ortho_scale = 2.75; s.collection.objects.link(cam); s.camera = cam
    s.cycles.samples = 24; s.cycles.use_denoising = False; s.render.resolution_x = s.render.resolution_y = 860; s.view_settings.view_transform = "Standard"; s.render.film_transparent = False
    bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=1.1547, depth=.5, location=(0, 0, -.25)); bpy.context.object.data.materials.append(g)
    for ob in objs:
        for o in objs: o.hide_render = o is not ob
        for tag, d, up in (("table", Vector((-.42, -1.0, 1.05)), .5), ("hall", Vector((20, -23, 50)), .35)):
            t = Vector((0, 0, up)); cam.location = t + d.normalized() * 12; cam.rotation_euler = (t - cam.location).to_track_quat("-Z", "Y").to_euler()
            s.render.filepath = os.path.join(ARGS[1], "%s_%s.png" % (ob.name, tag)); bpy.ops.render.render(write_still=True)
