"""The town's own nature and yard pieces, toward Raphael's picked redraw "Town 2" (2026-12-24; documentation/design/
11_TOWN_LAYOUT_PLAN.md): layered firs, soft round trees, bushes, reeds, grass, river stones, haystacks, beehives, log piles.

Writes assets/environment/custom/town_kit/<piece>.gltf (+ .bin): one mesh each, vertex colours, one material whose name
exterior_look.gd reads: T_Leaf (sways in the wind) or T_Paint (stands still). Real metres, feet at y 0, front = +Z.
Pure Python, fixed seeds. Usage: python tools/exterior/build_town_pieces.py [name ...]
"""
import math
import os
import random
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gltf_mesh import CUSTOM, Mesh, plain, write_gltf                          # noqa: E402

VC = {"pbrMetallicRoughness": {"metallicFactor": 0.0, "roughnessFactor": 1.0}}
TAU = math.tau


def mix(a, b, t):
    return tuple(p + (q - p) * t for p, q in zip(a, b))


def mul(c, k):
    return tuple(min(max(v * k, 0.0), 1.0) for v in c)


def unit(v):
    L = math.sqrt(sum(c * c for c in v)) or 1.0
    return tuple(c / L for c in v)


def tint(rg, c, a=0.08):
    return mul(c, 1.0 + rg.uniform(-a, a))


# ================================================================ shapes
def ico(sub):
    p = (1 + math.sqrt(5)) / 2
    V = [unit(v) for v in ((-1, p, 0), (1, p, 0), (-1, -p, 0), (1, -p, 0), (0, -1, p), (0, 1, p), (0, -1, -p), (0, 1, -p), (p, 0, -1), (p, 0, 1), (-p, 0, -1), (-p, 0, 1))]
    F = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6),
         (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    for _ in range(sub):
        cache, G = {}, []

        def half(i, j):
            k = (min(i, j), max(i, j))
            if k not in cache:
                cache[k] = len(V)
                V.append(unit(tuple((V[i][q] + V[j][q]) / 2 for q in range(3))))
            return cache[k]
        for a, b, c in F:
            ab, bc, ca = half(a, b), half(b, c), half(c, a)
            G += [(a, ab, ca), (b, bc, ab), (c, ca, bc), (ab, bc, ca)]
        F = G
    return V, F


ICO1, ICO2 = ico(1), ico(2)


def tube(m, path, radii, seg, colour, rg, cap=True, wob=0.0):
    """A tapered tube through points (y roughly up)."""
    rings = []
    for (x, y, z), r in zip(path, radii):
        rings.append([m.vert((x + math.cos(a) * r * (1 + rg.uniform(-wob, wob)), y, z + math.sin(a) * r * (1 + rg.uniform(-wob, wob))), (math.cos(a), 0.15, math.sin(a)),
                             col=tint(rg, colour, 0.1) + (1.0,)) for a in [k * TAU / seg for k in range(seg)]])
    for lo, hi in zip(rings, rings[1:]):
        for k in range(seg):
            k2 = (k + 1) % seg
            m.idx += [lo[k], hi[k], lo[k2], lo[k2], hi[k], hi[k2]]
    if cap:
        x, y, z = path[-1]
        c = m.vert((x, y + radii[-1] * 0.4, z), col=colour + (1.0,))
        for k in range(seg):
            m.idx += [rings[-1][k], c, rings[-1][(k + 1) % seg]]


def box(m, cx, cy, cz, sx, sy, sz, colour, yaw=0.0, top=None, taper=1.0):
    """A box centred at (cx, cz), its bottom at cy; `top` = the top face's colour."""
    c, s = math.cos(yaw), math.sin(yaw)

    def p(a, b, d, k=1.0):
        lx, lz = a * sx / 2 * k, d * sz / 2 * k
        return (cx + c * lx + s * lz, cy + (sy if b else 0.0), cz - s * lx + c * lz)
    lo = [p(-1, 0, -1), p(1, 0, -1), p(1, 0, 1), p(-1, 0, 1)]
    hi = [p(-1, 1, -1, taper), p(1, 1, -1, taper), p(1, 1, 1, taper), p(-1, 1, 1, taper)]
    side = [mul(colour, 0.78) + (1.0,)] * 2 + [colour + (1.0,)] * 2
    for i in range(4):
        j = (i + 1) % 4
        m.face([lo[j], lo[i], hi[i], hi[j]], col=side)
    m.face([hi[3], hi[2], hi[1], hi[0]], col=[(top or mul(colour, 1.12)) + (1.0,)] * 4)


# ================================================================ trees
BARK = (0.26, 0.19, 0.15)


def fir(name, seed, tall, wide, tiers, dark, light, bare=0.10):
    """A layered fir: ragged skirts that droop, each lighter toward its tips and darker under the one above."""
    rg = random.Random(seed)
    m = Mesh(name, "T_Leaf")
    lean = (rg.uniform(-0.02, 0.02) * tall, rg.uniform(-0.02, 0.02) * tall)
    ax = lambda y: (lean[0] * (y / tall) ** 2, lean[1] * (y / tall) ** 2)
    tube(m, [(0, -0.3, 0), (0, tall * bare, 0), (*[ax(tall * 0.7)[0]], tall * 0.7, ax(tall * 0.7)[1])], [0.028 * tall, 0.02 * tall, 0.006 * tall], 6, BARK, rg, cap=False)
    y0 = tall * bare
    for t in range(tiers):
        u = t / (tiers - 1)                                                      # 0 = the lowest skirt
        base = y0 + (tall * 0.90 - y0) * u ** 0.92
        R = wide * (1.0 - u) ** 0.86 + 0.16 * wide * (1 - u * 0.6)
        if t == 0:
            R *= 0.92
        rise = (tall - y0) / tiers * (1.75 if t < tiers - 1 else 1.0) + (0.035 * tall if t == tiers - 1 else 0.0)
        n = 9 if u < 0.7 else 7
        turn = rg.uniform(0, TAU)
        x0, z0 = ax(base)
        top_c = mix(dark, light, 0.12 + 0.25 * u)
        crown = m.vert((x0, base + rise, z0), (0, 1, 0), col=mul(top_c, 0.62) + (1.0,))
        mid, out = [], []
        for k in range(2 * n):
            a = turn + k * TAU / (2 * n) + rg.uniform(-0.10, 0.10)
            tip = k % 2 == 0
            r = R * (rg.uniform(0.90, 1.16) if tip else rg.uniform(0.60, 0.74))
            ca, sa = math.cos(a), math.sin(a)
            nr = unit((ca, 0.75, sa))
            mid.append(m.vert((x0 + ca * R * 0.46, base + rise * 0.40 + rg.uniform(-0.05, 0.05) * rise, z0 + sa * R * 0.46), unit((ca, 1.0, sa)),
                              col=tint(rg, mix(dark, light, 0.30 + 0.2 * u), 0.10) + (1.0,)))
            drop = -0.10 * R * (rg.uniform(0.7, 1.6) if tip else 0.2)
            c = mix(dark, light, (0.95 if tip else 0.45) + 0.1 * u)
            out.append(m.vert((x0 + ca * r, base + drop, z0 + sa * r), nr, col=tint(rg, c, 0.10) + (1.0,)))
        under = m.vert((x0, base + rise * 0.22, z0), (0, -1, 0), col=mul(dark, 0.34) + (1.0,))
        for k in range(2 * n):
            k2 = (k + 1) % (2 * n)
            m.idx += [crown, mid[k2], mid[k], mid[k], mid[k2], out[k], mid[k2], out[k2], out[k], under, out[k], out[k2]]
    return [m]


def blob(m, rg, c, r, base_c, light_c, y_lo, y_hi, geo=ICO1, flat=0.86, bump=0.17, centre=None):
    """A leafy lump: its normals lean away from the whole crown's centre, so lumps read as one crown."""
    V, F = geo
    ids = []
    k0 = rg.uniform(0, 9)
    for v in V:
        b = 1.0 + bump * (math.sin(v[0] * 5.1 + k0) * math.cos(v[2] * 4.3 + k0 * 2) + rg.uniform(-0.6, 0.6))
        p = (c[0] + v[0] * r * b, c[1] + v[1] * r * flat * b, c[2] + v[2] * r * b)
        q = unit(tuple(p[i] - (centre or c)[i] for i in range(3)))
        nn = unit(tuple(0.45 * v[i] + 0.55 * q[i] for i in range(3)))
        u = min(max((p[1] - y_lo) / max(y_hi - y_lo, 0.01), 0.0), 1.0)
        shade = 0.55 + 0.45 * min(max(v[1] * 0.8 + 0.6, 0.0), 1.0)
        ids.append(m.vert(p, nn, col=tint(rg, mul(mix(base_c, light_c, u * u), shade), 0.13) + (1.0,)))
    for a, b2, c2 in F:
        m.idx += [ids[a], ids[b2], ids[c2]]


def round_tree(name, seed, tall, wide, lumps, base_c, light_c, fruit=None):
    rg = random.Random(seed)
    m = Mesh(name, "T_Leaf")
    fork = tall * rg.uniform(0.34, 0.42)
    bend = (rg.uniform(-0.12, 0.12), rg.uniform(-0.12, 0.12))
    tube(m, [(0, -0.3, 0), (bend[0], fork * 0.5, bend[1]), (bend[0] * 0.4, fork, bend[1] * 0.4), (0, tall * 0.66, 0)], [0.045 * tall, 0.032 * tall, 0.028 * tall, 0.012 * tall], 7, BARK, rg, False, 0.12)
    cy = tall * 0.70
    blob(m, rg, (0, cy, 0), wide * 0.74, base_c, light_c, fork, tall, ICO2, 0.80, centre=(0, cy - wide * 0.3, 0))
    turn = rg.uniform(0, TAU)
    for k in range(lumps):
        a = turn + k * TAU / lumps + rg.uniform(-0.25, 0.25)
        rr = wide * rg.uniform(0.42, 0.58)
        blob(m, rg, (math.cos(a) * rr, cy + tall * rg.uniform(-0.15, 0.10), math.sin(a) * rr), wide * rg.uniform(0.40, 0.52), base_c, light_c, fork, tall, ICO1, 0.8, centre=(0, cy - wide * 0.3, 0))
    if fruit:
        for k in range(18):
            a, e = rg.uniform(0, TAU), rg.uniform(-0.35, 0.7)
            r = wide * 0.98
            c = (math.cos(a) * math.cos(e) * r, cy + math.sin(e) * r * 0.75, math.sin(a) * math.cos(e) * r)
            q = [m.vert((c[0] + d[0] * 0.10, c[1] + d[1] * 0.10, c[2] + d[2] * 0.10), d, col=fruit + (1.0,)) for d in ((1, 0, 0), (0, 0, 1), (-1, 0, 0), (0, 0, -1), (0, 1, 0), (0, -1, 0))]
            for i in range(4):
                m.idx += [q[4], q[(i + 1) % 4], q[i], q[5], q[i], q[(i + 1) % 4]]
    return [m]


def bush(name, seed, r, base_c, light_c, flowers=None):
    rg = random.Random(seed)
    m = Mesh(name, "T_Leaf")
    for k in range(4):
        a = k * TAU / 3 + rg.uniform(-0.4, 0.4)
        d = 0.0 if k == 3 else r * 0.62
        s = r * (0.82 if k == 3 else rg.uniform(0.5, 0.68))
        blob(m, rg, (math.cos(a) * d, s * 0.62, math.sin(a) * d), s, base_c, light_c, 0.0, r * 1.2, ICO1, 0.85, centre=(0, 0, 0))
    if flowers:
        for k in range(22):
            a, e = rg.uniform(0, TAU), rg.uniform(0.25, 1.3)
            c = (math.cos(a) * math.cos(e) * r * 1.18, 0.2 + math.sin(e) * r * 1.12, math.sin(a) * math.cos(e) * r * 1.18)
            s = 0.055
            q = [m.vert((c[0] + dx * s, c[1] + 0.02, c[2] + dz * s), (0, 1, 0), col=flowers + (1.0,)) for dx, dz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            m.idx += [q[0], q[2], q[1], q[0], q[3], q[2]]
    return [m]


def blade(m, rg, x, z, a, tall, w, bend, lo, hi):
    """One grass or reed blade: three joints, drawn from both sides by the material."""
    tx, tz = -math.sin(a) * w / 2, math.cos(a) * w / 2
    n = unit((math.cos(a) * 0.4, 1.0, math.sin(a) * 0.4))
    prev = None
    for k, (t, ww) in enumerate(((0.0, 0.9), (0.45, 1.0), (0.8, 0.6), (1.0, 0.0))):
        o = bend * t * t
        p = (x + math.cos(a) * o, tall * t * (1.0 - 0.10 * bend * t), z + math.sin(a) * o)
        c = mix(lo, hi, t) + (1.0,)
        if ww:
            row = [m.vert((p[0] - tx * ww, p[1], p[2] - tz * ww), n, col=c), m.vert((p[0] + tx * ww, p[1], p[2] + tz * ww), n, col=c)]
            if prev:
                m.idx += [prev[0], row[0], prev[1], prev[1], row[0], row[1]]
            prev = row
        else:
            e = m.vert(p, n, col=c)
            m.idx += [prev[0], e, prev[1]]


def reeds(name, seed, n, spread, tails):
    rg = random.Random(seed)
    m = Mesh(name, "T_Leaf")
    for _ in range(n):
        a, r = rg.uniform(0, TAU), spread * math.sqrt(rg.random())
        blade(m, rg, math.cos(a) * r, math.sin(a) * r, rg.uniform(0, TAU), rg.uniform(0.9, 1.7), 0.075, rg.uniform(0.15, 0.6), tint(rg, (0.13, 0.17, 0.10)), tint(rg, (0.42, 0.44, 0.22), 0.14))
    for _ in range(tails):
        a, r = rg.uniform(0, TAU), spread * 0.8 * math.sqrt(rg.random())
        x, z, t = math.cos(a) * r, math.sin(a) * r, rg.uniform(1.45, 1.95)
        lx, lz = rg.uniform(-0.12, 0.12), rg.uniform(-0.12, 0.12)
        tube(m, [(x, 0, z), (x + lx, t, z + lz)], [0.016, 0.012], 3, (0.32, 0.34, 0.18), rg, False)
        tube(m, [(x + lx, t - 0.28, z + lz), (x + lx * 1.1, t, z + lz * 1.1)], [0.05, 0.05], 5, (0.27, 0.15, 0.08), rg)
    return [m]


def tuft(name, seed, n, spread, lo, hi, tall):
    rg = random.Random(seed)
    m = Mesh(name, "T_Leaf")
    for _ in range(n):
        a, r = rg.uniform(0, TAU), spread * math.sqrt(rg.random())
        blade(m, rg, math.cos(a) * r, math.sin(a) * r, a + rg.uniform(-0.7, 0.7), tall * rg.uniform(0.6, 1.15), 0.085, rg.uniform(0.12, 0.34), tint(rg, lo), tint(rg, hi, 0.12))
    return [m]


# ================================================================ stones
def stone(m, rg, c, size, colour, moss, geo=ICO1, squash=0.7):
    """A river stone: chipped flat, pale on top, dark at its foot, moss on the shaded top."""
    V, F = geo
    cuts = [(unit((rg.uniform(-1, 1), rg.uniform(-0.2, 1), rg.uniform(-1, 1))), rg.uniform(0.70, 0.9)) for _ in range(6)]
    yaw = rg.uniform(0, TAU)
    P = []
    for v in V:
        p = list(v)
        for n, d in cuts:
            k = sum(p[i] * n[i] for i in range(3)) - d
            if k > 0:
                p = [p[i] - n[i] * k for i in range(3)]
        x, z = p[0] * size[0], p[2] * size[2]
        P.append((c[0] + x * math.cos(yaw) + z * math.sin(yaw), c[1] + p[1] * size[1] * squash, c[2] - x * math.sin(yaw) + z * math.cos(yaw)))
    for f in F:
        q = [P[i] for i in f]
        e1, e2 = [q[1][k] - q[0][k] for k in range(3)], [q[2][k] - q[0][k] for k in range(3)]
        n = unit((e1[1] * e2[2] - e1[2] * e2[1], e1[2] * e2[0] - e1[0] * e2[2], e1[0] * e2[1] - e1[1] * e2[0]))
        base = tint(rg, mix(mul(colour, 0.72), colour, min(max(n[1] * 0.7 + 0.5, 0), 1)), 0.05)
        g = moss * max(n[1] - 0.35, 0.0) * 1.4 * rg.uniform(0.3, 1.0)
        cols = [mix(mul(base, 0.62 + 0.38 * min(max((p[1] - c[1]) / (size[1] * 0.35) + 0.6, 0), 1)), (0.27, 0.33, 0.17), min(g, 0.8)) + (1.0,) for p in q]
        # softened: half the face's normal, half the round one
        for i, (p, cc) in enumerate(zip(q, cols)):
            r = unit((p[0] - c[0], (p[1] - c[1]) * 1.2, p[2] - c[2]))
            m.idx.append(m.vert(p, unit(tuple(0.45 * n[k] + 0.55 * r[k] for k in range(3))), col=cc))


STONE = (0.47, 0.46, 0.44)


def boulder(name, seed, size, moss=0.7, extra=0):
    rg = random.Random(seed)
    m = Mesh(name, "T_Paint")
    stone(m, rg, (0, size[1] * 0.30, 0), size, STONE, moss, ICO2)
    for k in range(extra):
        a = rg.uniform(0, TAU)
        s = rg.uniform(0.28, 0.45)
        d = size[0] * rg.uniform(1.0, 1.25)
        stone(m, rg, (math.cos(a) * d, size[1] * s * 0.25, math.sin(a) * d), tuple(v * s for v in size), tint(rg, STONE), moss, ICO1)
    return [m]


def pebbles(name, seed, n, spread):
    rg = random.Random(seed)
    m = Mesh(name, "T_Paint")
    for _ in range(n):
        a, r = rg.uniform(0, TAU), spread * math.sqrt(rg.random())
        s = rg.uniform(0.07, 0.22)
        stone(m, rg, (math.cos(a) * r, s * 0.18, math.sin(a) * r), (s, s, s * rg.uniform(0.7, 1.2)), tint(rg, mix(STONE, (0.52, 0.46, 0.40), rg.random()), 0.12), 0.0, ico(0))
    return [m]


# ================================================================ the yards
STRAW, STRAW_HI = (0.50, 0.37, 0.17), (0.78, 0.62, 0.30)
WOOD = (0.36, 0.25, 0.16)


def haystack(name, seed, r, tall):
    rg = random.Random(seed)
    m = Mesh(name, "T_Paint")
    prof = ((0.0, 1.0), (0.10, 1.07), (0.30, 1.0), (0.50, 0.82), (0.70, 0.56), (0.87, 0.28), (0.97, 0.10))
    seg, rings = 16, []
    for h, k in prof:
        row = []
        for q in range(seg):
            a = q * TAU / seg + h * 0.6
            w = 1.0 + rg.uniform(-0.05, 0.05)
            row.append(m.vert((math.cos(a) * r * k * w, tall * h + rg.uniform(-0.03, 0.03), math.sin(a) * r * k * w), unit((math.cos(a), 0.25 + h, math.sin(a))),
                              col=tint(rg, mix(mul(STRAW, 0.8), STRAW_HI, min(h * 1.1 + 0.1, 1.0)), 0.16) + (1.0,)))
        rings.append(row)
    top = m.vert((0, tall, 0), col=STRAW_HI + (1.0,))
    for lo, hi in zip(rings, rings[1:]):
        for q in range(seg):
            q2 = (q + 1) % seg
            m.idx += [lo[q], hi[q], lo[q2], lo[q2], hi[q], hi[q2]]
    for q in range(seg):
        m.idx += [rings[-1][q], top, rings[-1][(q + 1) % seg]]
    for _ in range(130):                                                         # loose straw standing off it
        h = rg.uniform(0.02, 0.9)
        k = 1.06 * (1.0 - max(h - 0.15, 0.0) ** 1.35)
        a = rg.uniform(0, TAU)
        ca, sa = math.cos(a), math.sin(a)
        L, w = rg.uniform(0.16, 0.34), 0.022
        x, y, z = ca * r * k * 0.98, tall * h, sa * r * k * 0.98
        c = tint(rg, mix(STRAW, STRAW_HI, rg.random()), 0.1) + (1.0,)
        i = [m.vert((x - sa * w, y + 0.10, z + ca * w), (ca, 0.5, sa), col=c), m.vert((x + sa * w, y + 0.10, z - ca * w), (ca, 0.5, sa), col=c),
             m.vert((x + ca * L * 0.45, y - L * 0.8 + 0.1, z + sa * L * 0.45), (ca, 0.5, sa), col=c)]
        m.idx += [i[0], i[1], i[2], i[0], i[2], i[1]]
    tube(m, [(0, tall * 0.9, 0), (0.03, tall + 0.34, 0.02)], [0.04, 0.03], 5, WOOD, rg)
    return [m]


def beehive(name, seed):
    rg = random.Random(seed)
    m = Mesh(name, "T_Paint")
    for x in (-0.26, 0.26):
        for z in (-0.2, 0.2):
            box(m, x, 0.0, z, 0.07, 0.42, 0.07, mul(WOOD, 0.8))
    box(m, 0, 0.40, 0, 0.72, 0.06, 0.62, WOOD)
    honey = (0.60, 0.42, 0.20)
    for k in range(3):
        box(m, 0, 0.46 + k * 0.20, 0, 0.62 - 0.02 * (k % 2), 0.19, 0.52, tint(rg, honey, 0.08))
    box(m, 0, 0.49, 0.262, 0.26, 0.05, 0.02, (0.08, 0.05, 0.03))
    y, w, d, up = 1.06, 0.42, 0.36, 0.24                                         # a little gable roof
    roof = (0.46, 0.32, 0.18)
    m.face([(-w, y, d), (w, y, d), (w, y + up, 0), (-w, y + up, 0)], col=[roof + (1.0,)] * 2 + [mul(roof, 1.3) + (1.0,)] * 2)
    m.face([(w, y, -d), (-w, y, -d), (-w, y + up, 0), (w, y + up, 0)], col=[mul(roof, 0.8) + (1.0,)] * 4)
    for s in (-1, 1):
        q = [(s * w * 0.8, y, d * 0.8), (s * w * 0.8, y, -d * 0.8), (s * w * 0.8, y + up * 0.8, 0)]
        m.face(q if s > 0 else [q[1], q[0], q[2]], col=honey + (1.0,))
    m.face([(-w, y, -d), (w, y, -d), (w, y, d), (-w, y, d)], col=mul(roof, 0.5) + (1.0,))
    return [m]


def log_pile(name, seed, rows, long):
    """Split logs stacked on their sides, their pale cut ends to the front (+Z)."""
    rg = random.Random(seed)
    m = Mesh(name, "T_Paint")
    r0 = 0.17
    for row in range(rows):
        n = rows + 2 - row
        for k in range(n):
            r = r0 * rg.uniform(0.86, 1.08)
            x = (k - (n - 1) / 2) * r0 * 2.02 + rg.uniform(-0.02, 0.02)
            y = r0 + row * r0 * 1.74
            z0, z1 = -long / 2 + rg.uniform(-0.06, 0.06), long / 2 + rg.uniform(-0.10, 0.10)
            bark, cut = tint(rg, (0.30, 0.21, 0.15), 0.18), tint(rg, (0.66, 0.50, 0.32), 0.12)
            seg = 7
            t = rg.uniform(0, 1)
            pts = [(math.cos(t + q * TAU / seg) * r, math.sin(t + q * TAU / seg) * r) for q in range(seg)]
            a = [m.vert((x + p[0], y + p[1], z0), (p[0] / r, p[1] / r, 0), col=mul(bark, 0.8) + (1.0,)) for p in pts]
            b = [m.vert((x + p[0], y + p[1], z1), (p[0] / r, p[1] / r, 0), col=bark + (1.0,)) for p in pts]
            for q in range(seg):
                q2 = (q + 1) % seg
                m.idx += [a[q], a[q2], b[q], a[q2], b[q2], b[q]]
            for z, order, nz in ((z1, pts, 1.0), (z0, pts[::-1], -1.0)):
                c = m.vert((x, y, z), (0, 0, nz), col=mul(cut, 0.78) + (1.0,))
                e = [m.vert((x + p[0], y + p[1], z), (0, 0, nz), col=cut + (1.0,)) for p in order]
                for q in range(seg):
                    m.idx += [c, e[q], e[(q + 1) % seg]]
    return [m]


def jetty(name, seed):
    """A small plank landing: runs 4.4 m out over the water toward +Z, its deck at y 0, posts down 1.3 m."""
    rg = random.Random(seed)
    m = Mesh(name, "T_Paint")
    long, wide = 4.4, 2.1
    n = 15
    for k in range(n):
        z = (k + 0.5) / n * long
        box(m, rg.uniform(-0.05, 0.05), -0.07 + rg.uniform(-0.012, 0.012), z, wide * rg.uniform(0.95, 1.04), 0.07, long / n * 0.88, tint(rg, (0.42, 0.29, 0.20), 0.14), rg.uniform(-0.02, 0.02))
    for x in (-wide * 0.36, wide * 0.36):
        box(m, x, -0.20, long / 2, 0.12, 0.13, long, mul(WOOD, 0.7))
    for z in (1.4, long - 0.15):
        for x in (-wide / 2 - 0.02, wide / 2 + 0.02):
            tube(m, [(x, -1.3, z), (x, 0.34 + rg.uniform(-0.06, 0.1), z)], [0.09, 0.08], 7, WOOD, rg)
    col = Mesh("jetty_col-colonly")
    box(col, 0, -0.45, long / 2, wide, 0.45, long, (0.0, 0.0, 0.0))
    col.col = []
    return [m, col]


def rowboat(name, seed):
    """A small rowing boat, 3.2 m, floating: y 0 is the water."""
    rg = random.Random(seed)
    m = Mesh(name, "T_Paint")
    L, n = 3.2, 10
    out, inn = [], []
    for k in range(n + 1):
        t = k / n * 2 - 1
        w = 0.62 * (1 - abs(t) ** 2.4) + 0.02
        rim = 0.30 + 0.20 * t * t
        z = t * L / 2
        out.append([(-w, rim, z), (-w * 0.62, -0.10, z * 0.93), (0, -0.2, z * 0.9), (w * 0.62, -0.10, z * 0.93), (w, rim, z)])
        inn.append([(-w * 0.9, rim, z * 0.97), (-w * 0.52, 0.02, z * 0.88), (0, 0.0, z * 0.86), (w * 0.52, 0.02, z * 0.88), (w * 0.9, rim, z * 0.97)])
    hull, ins, rimc = (0.40, 0.24, 0.14), (0.30, 0.19, 0.12), (0.56, 0.36, 0.20)
    for k in range(n):
        for q in range(4):
            c = tint(rg, hull, 0.08) + (1.0,)
            m.face([out[k][q + 1], out[k + 1][q + 1], out[k + 1][q], out[k][q]], col=c)
            m.face([inn[k][q], inn[k + 1][q], inn[k + 1][q + 1], inn[k][q + 1]], col=tint(rg, ins, 0.08) + (1.0,))
        m.face([out[k][0], inn[k][0], inn[k + 1][0], out[k + 1][0]], col=rimc + (1.0,))
        m.face([inn[k][4], out[k][4], out[k + 1][4], inn[k + 1][4]], col=rimc + (1.0,))
    for z in (-0.55, 0.5):
        box(m, 0, 0.17, z, 1.02, 0.05, 0.24, rimc)
    return [m]


# ================================================================ the cabbage man's barrow (2026-12-25)
CAB_LEAF, CAB_EDGE, CAB_HEAD = (0.20, 0.34, 0.20), (0.46, 0.60, 0.34), (0.62, 0.72, 0.42)
TURNIP, TURNIP_TOP = (0.88, 0.84, 0.76), (0.55, 0.25, 0.45)
TRAY = ((-0.13, 0.13), (-0.24, 0.12), 0.40)      # where a heap's bottom rests in PROPS' wheelbarrow at three times its size: x, z, y


def leaf(m, rg, c, a, r, up, lift=0.0, curl=1.0):
    """A cabbage's outer leaf from `c`, `a` round it: broad, cupped, pale at its edge. Both faces."""
    ca, sa = math.cos(a), math.sin(a)
    rows = []
    for t, w, h in ((0.25, 0.30, -0.25), (0.75, 0.62, 0.10), (1.12, 0.52, 0.55), (1.22, 0.22, 0.80)):
        out, y = r * t, c[1] + lift + r * (h * curl + up)
        col = tint(rg, mix(CAB_LEAF, CAB_EDGE, max(t - 0.45, 0.0) * 1.2), 0.08)
        row = []
        for s in (-1, 0, 1):
            side = s * w * r * 1.1
            dip = 0.0 if s else -0.10 * r
            row.append(((c[0] + ca * (out + dip) - sa * side, y + abs(s) * 0.10 * r, c[2] + sa * (out + dip) + ca * side), mix(col, CAB_HEAD, 0.55) if s == 0 else col))
        rows.append(row)
    for lo, hi in zip(rows, rows[1:]):
        for k in range(2):
            q = [lo[k], lo[k + 1], hi[k + 1], hi[k]]
            m.face([p for p, _ in q], col=[v + (1.0,) for _, v in q])
            m.face([p for p, _ in q[::-1]], col=[mul(v, 0.72) + (1.0,) for _, v in q[::-1]])


def cabbage(m, rg, c, r, leaves=5):
    """One cabbage, its middle at `c`: a tight pale head in dark outer leaves."""
    blob(m, rg, c, r, mix(CAB_LEAF, CAB_HEAD, 0.45), CAB_HEAD, c[1] - r, c[1] + r, ICO1, 0.90, 0.07)
    turn = rg.uniform(0, TAU)
    for k in range(leaves):
        leaf(m, rg, c, turn + k * TAU / leaves + rg.uniform(-0.15, 0.15), r, -0.35)


def heap(rg, r, layers):
    """Where round things of radius `r` lie in the barrow's tray: `layers` = (across, along) counts from the bottom up."""
    (x0, x1), (z0, z1), y = TRAY
    out = []
    for k, (nx, nz) in enumerate(layers):
        for i in range(nx):
            for j in range(nz):
                fx = 0.5 if nx == 1 else i / (nx - 1)
                fz = 0.5 if nz == 1 else j / (nz - 1)
                s = 1.0 - 0.22 * k
                out.append(((x0 + (x1 - x0) * fx) * s + rg.uniform(-0.015, 0.015), y + r * (0.75 + 1.25 * k) + rg.uniform(-0.01, 0.01),
                            (z0 + z1) / 2 + (z1 - z0) * (fz - 0.5) * s * 1.15 + rg.uniform(-0.02, 0.02)))
    return out


def arrow(m, rg, c, yaw, pitch):
    """An arrow stuck in something at `c`, its feathers out: 0.55 m of it showing."""
    d = (math.cos(yaw) * math.cos(pitch), math.sin(pitch), math.sin(yaw) * math.cos(pitch))
    side, up = unit((-d[2], 0.0, d[0])), None
    up = (side[1] * d[2] - side[2] * d[1], side[2] * d[0] - side[0] * d[2], side[0] * d[1] - side[1] * d[0])
    if up[1] < 0:
        up = tuple(-v for v in up)

    def at(t, a=0.0, b=0.0):
        return tuple(c[i] + d[i] * t + side[i] * a + up[i] * b for i in range(3))
    w = 0.013
    ring = ((-w, -w), (w, -w), (w, w), (-w, w))
    for i in range(4):
        j = (i + 1) % 4
        q = [at(0.0, *ring[i]), at(0.0, *ring[j]), at(0.55, *ring[j]), at(0.55, *ring[i])]
        for f in (q, q[::-1]):
            m.face(f, col=(0.52, 0.38, 0.22, 1.0))
    for a, b, col in ((1, 0, (0.78, 0.22, 0.16)), (-1, 0, (0.78, 0.22, 0.16)), (0, 1, (0.86, 0.82, 0.72))):
        q = [at(0.38), at(0.42, a * 0.055, b * 0.055), at(0.55, a * 0.055, b * 0.055), at(0.52)]
        for f in (q, q[::-1]):
            m.face(f, col=col + (1.0,))


def cabbages_heap(name, seed, arrows=False):
    """The barrow full (its own frame: PROPS' wheelbarrow stands at 0); with `arrows`, one in every cabbage that shows."""
    rg = random.Random(seed)
    m = Mesh(name, "T_Paint")
    r = 0.15
    spots = heap(rg, r, ((2, 3), (2, 2), (1, 1)))
    for c in spots:
        cabbage(m, rg, c, r * rg.uniform(0.92, 1.08), 4)
    if arrows:
        for k, c in enumerate(spots):
            a = math.atan2(c[2] + 0.06, c[0]) if k < len(spots) - 1 else 0.9
            arrow(m, rg, tuple(c[i] + (0.0, r * 0.5, 0.0)[i] for i in range(3)), a + rg.uniform(-0.35, 0.35), rg.uniform(0.55, 1.15))
    return [m]


def cabbages_spilt(name, seed):
    """All over the stones in front of the barrow, which lies on its side."""
    rg = random.Random(seed)
    m = Mesh(name, "T_Paint")
    for x, z in ((0.62, 0.10), (0.95, 0.42), (0.58, 0.62), (1.02, -0.18), (0.70, 1.02), (1.30, 0.75), (0.18, 0.98), (0.30, 1.36), (1.15, 1.22), (-0.22, 1.25)):
        r = rg.uniform(0.14, 0.165)
        cabbage(m, rg, (x, r * 0.86, z), r, 4)
    for _ in range(7):                                                           # leaves that came off
        a, d = rg.uniform(-0.6, 1.7), rg.uniform(0.5, 1.6)
        leaf(m, rg, (math.cos(a) * d, 0.03, math.sin(a) * d), rg.uniform(0, TAU), 0.13, 0.0, 0.0, 0.18)
    return [m]


def cabbages_flat(name, seed):
    """Trodden flat, in the way everybody takes past the barrow."""
    rg = random.Random(seed)
    m = Mesh(name, "T_Paint")
    for x, z in ((0.75, -0.35), (1.05, 0.15), (0.70, 0.55), (1.35, 0.55), (0.95, 0.98), (1.50, 1.05), (0.45, 1.15), (1.20, 1.50), (0.80, 1.75)):
        r = rg.uniform(0.17, 0.21)
        blob(m, rg, (x, 0.025, z), r * 0.85, mix(CAB_LEAF, CAB_HEAD, 0.6), CAB_HEAD, -0.05, 0.08, ICO1, 0.16, 0.22)
        turn = rg.uniform(0, TAU)
        for k in range(6):
            leaf(m, rg, (x, 0.03, z), turn + k * TAU / 6 + rg.uniform(-0.2, 0.2), r, 0.0, 0.0, 0.10)
    return [m]


def cabbages_one(name, seed):
    """The last one, in the middle of an empty barrow."""
    rg = random.Random(seed)
    m = Mesh(name, "T_Paint")
    cabbage(m, rg, (0.0, 0.56, -0.05), 0.17, 6)
    return [m]


def turnips(name, seed):
    """Turnips: white below, purple at the shoulder, a tuft of green. The last cabbage sits on top."""
    rg = random.Random(seed)
    m = Mesh(name, "T_Paint")
    r = 0.115
    for c in heap(rg, r, ((3, 4), (2, 3))):
        k = r * rg.uniform(0.9, 1.1)
        blob(m, rg, c, k, TURNIP, TURNIP_TOP, c[1] - k * 0.2, c[1] + k * 0.9, ICO1, 0.92, 0.05)
        turn = rg.uniform(0, TAU)
        for q in range(3):
            a = turn + q * TAU / 3
            p = [(c[0] - math.sin(a) * w + math.cos(a) * d, c[1] + k * 0.8 + h, c[2] + math.cos(a) * w + math.sin(a) * d) for w, d, h in ((-0.012, 0.0, 0.0), (0.012, 0.0, 0.0), (0.035, 0.07, 0.10), (-0.02, 0.09, 0.13))]
            for f in (p, p[::-1]):
                m.face(f, col=tint(rg, CAB_EDGE, 0.1) + (1.0,))
    cabbage(m, rg, (0.0, 0.84, -0.06), 0.15, 5)
    return [m]


# ================================================================ the list
FIR_D, FIR_L = (0.100, 0.140, 0.108), (0.262, 0.312, 0.192)
OAK_D, OAK_L = (0.150, 0.190, 0.100), (0.400, 0.420, 0.215)
PIECES = {
    "fir_a": lambda: fir("fir_a", 11, 9.6, 2.15, 9, FIR_D, FIR_L),
    "fir_b": lambda: fir("fir_b", 12, 7.6, 1.95, 7, mul(FIR_D, 1.06), mix(FIR_L, (0.25, 0.32, 0.18), 0.5)),
    "fir_c": lambda: fir("fir_c", 13, 11.4, 2.2, 10, mul(FIR_D, 0.94), mul(FIR_L, 0.94), 0.13),
    "fir_d": lambda: fir("fir_d", 14, 5.0, 1.55, 6, mul(FIR_D, 1.1), mul(FIR_L, 1.08), 0.06),
    "oak_a": lambda: round_tree("oak_a", 21, 6.6, 2.35, 5, OAK_D, OAK_L),
    "oak_b": lambda: round_tree("oak_b", 22, 5.4, 1.95, 4, mul(OAK_D, 1.05), mix(OAK_L, (0.42, 0.38, 0.17), 0.5)),
    "apple_a": lambda: round_tree("apple_a", 23, 3.7, 1.35, 4, OAK_D, OAK_L, (0.62, 0.13, 0.08)),
    "bush_a": lambda: bush("bush_a", 31, 0.72, OAK_D, mul(OAK_L, 0.95)),
    "bush_b": lambda: bush("bush_b", 32, 0.62, OAK_D, mul(OAK_L, 0.92), (0.80, 0.74, 0.62)),
    "reeds_a": lambda: reeds("reeds_a", 41, 26, 0.62, 5),
    "reeds_b": lambda: reeds("reeds_b", 42, 16, 0.42, 3),
    "tuft_a": lambda: tuft("tuft_a", 43, 16, 0.28, (0.15, 0.19, 0.10), (0.40, 0.43, 0.21), 0.5),
    "tuft_b": lambda: tuft("tuft_b", 44, 12, 0.22, (0.20, 0.19, 0.10), (0.56, 0.50, 0.27), 0.62),
    "boulder_a": lambda: boulder("boulder_a", 51, (1.15, 0.95, 0.95), 0.7, 2),
    "boulder_b": lambda: boulder("boulder_b", 52, (0.85, 0.75, 0.72), 0.45, 1),
    "boulder_c": lambda: boulder("boulder_c", 53, (1.45, 1.15, 1.10), 0.8, 3),
    "pebbles_a": lambda: pebbles("pebbles_a", 54, 16, 0.95),
    "haystack": lambda: haystack("haystack", 61, 1.15, 2.5),
    "beehive": lambda: beehive("beehive", 62),
    "log_pile": lambda: log_pile("log_pile", 63, 4, 1.3),
    "jetty": lambda: jetty("jetty", 64),
    "rowboat": lambda: rowboat("rowboat", 65),
    "cabbages_heap": lambda: cabbages_heap("cabbages_heap", 71),
    "cabbages_arrows": lambda: cabbages_heap("cabbages_arrows", 71, True),
    "cabbages_tipped": lambda: cabbages_spilt("cabbages_tipped", 72),
    "cabbages_flat": lambda: cabbages_flat("cabbages_flat", 73),
    "cabbages_one": lambda: cabbages_one("cabbages_one", 74),
    "cabbages_turnips": lambda: turnips("cabbages_turnips", 75),
}

if __name__ == "__main__":
    os.makedirs(CUSTOM + "town_kit", exist_ok=True)
    for nm in sys.argv[1:] or PIECES:
        meshes = PIECES[nm]()
        mats = {mm.material: dict(VC, doubleSided=True) if mm.material == "T_Leaf" else VC for mm in meshes if mm.material}
        write_gltf("town_kit/" + nm, meshes, mats)
