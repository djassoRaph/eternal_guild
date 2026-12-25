"""The tavern's terrace (2026-12-24, toward "Town 2"): the dry-stone wall that holds the plateau's edge (town_v2_plan.TERRACE)
and the stair that goes down through it (STAIR). build(T, mesh_h) -> [terrace_wall, terrace_stair, terrain_turf, terrace_col-colonly].

Every stone is its own lump: a front that bulges out of a dark bed, a colour of its own, moss toward the top and wherever
it is damp. Vertex colours, material T_Stone (exterior_look.gd: town_paint.gdshader). terrain_v2.py writes the file.
"""
import math
import random

from gltf_mesh import Mesh

GREYS = ((0.545, 0.530, 0.495), (0.480, 0.470, 0.450), (0.580, 0.550, 0.500), (0.510, 0.480, 0.425), (0.455, 0.455, 0.455))
MOSS, BED = (0.300, 0.345, 0.165), (0.205, 0.185, 0.155)


def mul(c, k):
    return tuple(min(max(v * k, 0.0), 1.0) for v in c)


def mix(a, b, t):
    return tuple(p + (q - p) * t for p, q in zip(a, b))


class Line:
    """A path on the ground with its outer side: at(s) -> point, outward normal."""
    def __init__(self, T, pts, flip=False):
        self.T, self.pts, self.sl, self.flip = T, pts, T.arclen(pts), flip
        self.L = self.sl[-1]

    def at(self, s):
        a, b = self.T.at(self.pts, self.sl, max(s - 0.35, 0.0))[0], self.T.at(self.pts, self.sl, min(s + 0.35, self.L))[0]
        d = math.dist(a, b) or 1.0
        n = ((b[1] - a[1]) / d, -(b[0] - a[0]) / d)                               # for a line running toward +z: toward +x
        if self.flip:
            n = (-n[0], -n[1])
        return self.T.at(self.pts, self.sl, min(max(s, 0.0), self.L))[0], n


def lump(m, rg, line, s0, s1, y0, y1, out, colour, moss, deep=0.13):
    """One wall stone: its back on the bed at out(y), its face bulging `deep` past it."""
    j = lambda a: rg.uniform(-a, a)
    ins = min(0.13, (s1 - s0) * 0.2) * rg.uniform(0.6, 1.2), min(0.12, (y1 - y0) * 0.24) * rg.uniform(0.6, 1.2)
    deep *= rg.uniform(0.7, 1.35)

    def p(s, y, d):
        (x, z), n = line.at(s)
        o = out(y) + d
        return (x + n[0] * o, y, z + n[1] * o)
    back = [p(s0 + j(0.02), y0 + j(0.03), 0), p(s1 + j(0.02), y0 + j(0.03), 0), p(s1 + j(0.02), y1 + j(0.03), 0), p(s0 + j(0.02), y1 + j(0.03), 0)]
    face = [p(s0 + ins[0] + j(0.03), y0 + ins[1] + j(0.02), deep * rg.uniform(0.8, 1.1)), p(s1 - ins[0] + j(0.03), y0 + ins[1] + j(0.02), deep * rg.uniform(0.8, 1.1)),
            p(s1 - ins[0] + j(0.03), y1 - ins[1] + j(0.02), deep * rg.uniform(0.75, 1.0)), p(s0 + ins[0] + j(0.03), y1 - ins[1] + j(0.02), deep * rg.uniform(0.75, 1.0))]
    if line.flip:
        back, face = [back[i] for i in (1, 0, 3, 2)], [face[i] for i in (1, 0, 3, 2)]
    # s runs toward the viewer's right or left: keep the front outward whichever it is
    a, b, c = face[0], face[1], face[2]
    e1, e2 = [b[k] - a[k] for k in range(3)], [c[k] - a[k] for k in range(3)]
    nx, nz = e1[1] * e2[2] - e1[2] * e2[1], e1[0] * e2[1] - e1[1] * e2[0]
    (_, n) = line.at((s0 + s1) / 2)
    if nx * n[0] + nz * n[1] < 0:
        back, face = [back[i] for i in (1, 0, 3, 2)], [face[i] for i in (1, 0, 3, 2)]
    top = mix(colour, MOSS, moss)
    m.face(face, col=[mul(colour, 0.90) + (1.0,)] * 2 + [mix(colour, top, 0.6) + (1.0,)] * 2)
    shade = (0.66, 0.84, 1.10, 0.82)                                              # under, side, top, side
    for k in range(4):
        i = (k + 1) % 4
        c0 = mul(top if k == 2 else colour, shade[k])
        m.face([back[k], back[i], face[i], face[k]], col=[mul(c0, 0.74) + (1.0,)] * 2 + [c0 + (1.0,)] * 2)


def slab(m, rg, line, s0, s1, d0, d1, y, thick, colour, moss):
    """A top stone lying across the wall, from d0 to d1 off the line."""
    def p(s, d, yy):
        (x, z), n = line.at(s)
        return (x + n[0] * d, yy, z + n[1] * d)
    j = lambda a: rg.uniform(-a, a)
    lo = [p(s0 + j(0.03), d0 + j(0.06), y - 0.25), p(s1 + j(0.03), d0 + j(0.06), y - 0.25), p(s1 + j(0.03), d1 + j(0.06), y - 0.05), p(s0 + j(0.03), d1 + j(0.06), y - 0.05)]
    t = thick * rg.uniform(0.75, 1.35)
    ds, dd = (s1 - s0) * 0.12, 0.10
    hi = [p(s0 + ds, d0 + dd, y + t + j(0.03)), p(s1 - ds, d0 + dd, y + t + j(0.03)), p(s1 - ds, d1 - dd, y + t * 0.9 + j(0.03)), p(s0 + ds, d1 - dd, y + t * 0.9 + j(0.03))]
    area = (hi[1][0] - hi[0][0]) * (hi[2][2] - hi[0][2]) - (hi[1][2] - hi[0][2]) * (hi[2][0] - hi[0][0])
    if area > 0:                                                                  # top face must look up
        lo, hi = lo[::-1], hi[::-1]
    top = mix(mul(colour, 1.12), MOSS, moss)
    m.face(hi, col=[mul(top, rg.uniform(0.92, 1.08)) + (1.0,) for _ in range(4)])
    for k in range(4):
        i = (k + 1) % 4
        m.face([lo[k], lo[i], hi[i], hi[k]], col=[mul(colour, 0.55) + (1.0,)] * 2 + [mul(mix(colour, top, 0.5), 0.92) + (1.0,)] * 2)


def quad_up(m, a, b, c, d):
    """Two triangles that look up, whichever way the four corners run."""
    p, q, r = m.pos[a], m.pos[b], m.pos[c]
    up = (q[2] - p[2]) * (r[0] - p[0]) - (q[0] - p[0]) * (r[2] - p[2]) > 0
    return [a, b, c, a, c, d] if up else [a, c, b, a, d, c]


def dry_wall(m, rg, line, s0, s1, foot, head, out, back=-0.20, cap=0.16, damp=1.0, turf=None):
    """A dry-stone wall along a line from s0 to s1: foot(s) and head(s) its bottom and top, out(y) its face past the line."""
    # the dark bed behind the stones
    n = max(2, int((s1 - s0) / 0.5))
    prev = None
    for k in range(n + 1):
        s = s0 + (s1 - s0) * k / n
        (x, z), nn = line.at(s)
        row = [(x + nn[0] * (out(y) - 0.02), y, z + nn[1] * (out(y) - 0.02)) for y in (foot(s) - 0.3, head(s))]
        if prev:
            q = [prev[0], row[0], row[1], prev[1]]
            e1, e2 = [q[1][i] - q[0][i] for i in range(3)], [q[2][i] - q[0][i] for i in range(3)]
            if (e1[1] * e2[2] - e1[2] * e2[1]) * nn[0] + (e1[0] * e2[1] - e1[1] * e2[0]) * nn[1] < 0:
                q = q[::-1]
            m.face(q, col=BED + (1.0,))
        prev = row
    # courses, from the foot up: big stones low, smaller ones high; a course dies where the wall is too low for it
    low = min(foot(s0 + (s1 - s0) * k / 20) for k in range(21)) - 0.12
    high = max(head(s0 + (s1 - s0) * k / 20) for k in range(21))
    y = low
    while y < high - 0.08:
        u = (y - low) / max(high - low, 0.1)
        tall = rg.uniform(0.50, 0.68) * (1.0 - 0.22 * u)
        s = s0 + (rg.uniform(-0.5, 0.0) if y > low else 0.0)
        while s < s1 - 0.05:
            w = rg.choice((rg.uniform(0.45, 0.7), rg.uniform(0.75, 1.35), rg.uniform(0.75, 1.35))) * (1.1 - 0.2 * u)
            if s1 - (s + w) < 0.3:
                w = s1 - s
            a, b = max(s, s0), min(s + w, s1)
            mid = (a + b) / 2
            wave = 0.10 * math.sin(mid * 0.8 + y * 2.0) + 0.05 * math.sin(mid * 2.1 + y)
            y0, y1 = y + wave, min(y + tall + wave, head(mid) - 0.01)
            if b - a > 0.8 and y1 - y0 > 0.4 and rg.random() < 0.22:          # now and then two flat stones in one stone's place
                half = y0 + (y1 - y0) * rg.uniform(0.4, 0.6)
                lump(m, rg, line, a + 0.012, b - 0.012, y0 + 0.01, half - 0.008, out, mul(rg.choice(GREYS), rg.uniform(0.9, 1.08)), min(max(damp * rg.uniform(-0.3, 0.4), 0), 0.8))
                y0 = half
            if b - a > 0.16 and y1 > foot(mid) - 0.05 and y1 - y0 > 0.12:
                g = mul(rg.choice(GREYS), rg.uniform(0.86, 1.10))
                moss = damp * max(0.0, 0.75 * u * u + 0.40 * math.sin(mid * 0.55 + 1.3) + rg.uniform(-0.35, 0.30))
                lump(m, rg, line, a + 0.012, b - 0.012, y0 + 0.01, y1 - 0.01, out, g, min(moss, 0.85))
            s += w
        y += tall
    if turf:                                                                      # the lawn runs on over the wall's back, up to its top stones
        prev = None
        for k in range(n + 1):
            s = s0 + (s1 - s0) * k / n
            (x, z), nn = line.at(s)
            y = head(s)
            row = [turf.vert((x + nn[0] * d, yy, z + nn[1] * d), (0.0, 1.0, 0.0)) for d, yy in ((-0.45, -0.02), (0.05, y * 0.7), (back + 0.55, y + 0.05))]
            if prev:
                for i in (0, 1):
                    turf.idx += quad_up(turf, prev[i], row[i], row[i + 1], prev[i + 1])
            prev = row
    # the top
    s = s0
    while s < s1 - 0.05:
        w = rg.choice((rg.uniform(0.55, 0.8), rg.uniform(0.8, 1.45), rg.uniform(0.8, 1.45)))
        if s1 - (s + w) < 0.35:
            w = s1 - s
        mid = s + w / 2
        slab(m, rg, line, s + 0.01, s + w - 0.01, back + (rg.uniform(0.0, 0.25) if turf else 0.0), out(head(mid)) + 0.10 + rg.uniform(-0.05, 0.05), head(mid), cap * rg.choice((0.7, 0.9, 1.1, 1.3, 1.6)), mul(rg.choice(GREYS), rg.uniform(0.78, 0.96)),
             min(max(rg.uniform(-0.1, 1.0), 0.0), 0.85) * damp)
        s += w


def build(T, mesh_h):
    rg = random.Random(T.SEED + 24)
    wall, stair, col = Mesh("terrace_wall", "T_Stone"), Mesh("terrace_stair", "T_Stone"), Mesh("terrace_col-colonly")
    lawn = Mesh("terrain_turf", "turf")                                           # painted as the ground is (exterior_look.ground_material)
    (ax, az), (bx, bz), half, steps = T.STAIR
    Ls = math.dist((ax, az), (bx, bz))
    ux, uz = (bx - ax) / Ls, (bz - az) / Ls
    line = Line(T, T.TERRACE_S)
    top_out, foot_out = T.WALL
    out = lambda y: top_out + (foot_out - top_out) * min(max(-y / 3.0, 0.0), 1.0)
    side = half + 0.42                                                            # the stair's cheek walls stand here

    def ground(s, d):
        (x, z), n = line.at(s)
        return mesh_h(x + n[0] * d, z + n[1] * d)
    foot = lambda s: ground(s, 1.75)
    # where the wall gives way to the stair
    gap = [k * 0.05 for k in range(int(line.L / 0.05)) if abs(T.stair_at(*line.at(k * 0.05)[0])[1]) < side - 0.1 and T.stair_at(*line.at(k * 0.05)[0])[0] > -3.0]
    # its two ends run into the slope: it stops where less than a hand of it would show
    show = [k * 0.1 for k in range(int(line.L / 0.1)) if foot(k * 0.1) < -0.45]
    runs = [(max(show[0] - 1.2, 0.0), gap[0]), (gap[-1], min(show[-1] + 1.2, line.L))]
    for s0, s1 in runs:
        dry_wall(wall, rg, line, s0, s1, foot, lambda s: 0.12 + 0.05 * math.sin(s * 0.8), out, back=0.30, turf=lawn)
        n = max(1, int((s1 - s0) / 1.2))
        for k in range(n):                                                        # what stops the player, up there and down here
            pa, pb = line.at(s0 + (s1 - s0) * k / n), line.at(s0 + (s1 - s0) * (k + 1) / n)
            q = [(p[0][0] + p[1][0] * d, p[0][1] + p[1][1] * d) for p, d in ((pa, -0.05), (pb, -0.05), (pb, 1.35), (pa, 1.35))]
            solid(col, q, -3.6, 1.15)
    # the stair: steps on the ground's own slope, each a row of worn slabs
    rise, run = -(T.stair_y(Ls) - T.stair_y(0.0)) / steps, Ls / steps
    nx, nz = -uz, ux
    for k in range(steps):
        t0, y = k * run, T.stair_y(k * run) + 0.02
        cuts = [-half - 0.05] + sorted(rg.uniform(-half * 0.75, half * 0.75) for _ in range(rg.choice((1, 2, 2)))) + [half + 0.05]
        for a, b in zip(cuts, cuts[1:]):
            if b - a < 0.25:
                continue
            g = mul(rg.choice(GREYS), rg.uniform(0.96, 1.12))
            yy, dt = y + rg.uniform(-0.02, 0.02), rg.uniform(-0.02, 0.05)
            P = lambda t, o, h: (ax + ux * t + nx * o, h, az + uz * t + nz * o)
            t1 = t0 + run + 0.05 + dt
            hi = [P(t0 - 0.05, a + 0.02, yy), P(t0 - 0.05, b - 0.02, yy), P(t1, b - 0.02, yy - 0.015), P(t1, a + 0.02, yy - 0.015)]
            lo = [P(t1, a + 0.02, yy - rise - 0.10), P(t1, b - 0.02, yy - rise - 0.10)]
            up = (hi[1][2] - hi[0][2]) * (hi[2][0] - hi[0][0]) - (hi[1][0] - hi[0][0]) * (hi[2][2] - hi[0][2]) > 0
            edge = mul(g, 1.10) + (1.0,)
            moss = mix(g, MOSS, max(rg.uniform(-0.4, 0.35), 0.0))
            face = [(hi, [mul(moss, 0.72) + (1.0,)] * 2 + [edge] * 2), ([hi[3], hi[2], lo[1], lo[0]], [mul(g, 0.80) + (1.0,)] * 2 + [mul(g, 0.40) + (1.0,)] * 2)]
            for pts, cols in face:
                stair.face(pts if up else pts[::-1], col=cols if up else cols[::-1])
    # its cheeks: low walls that go down with it
    for sgn in (-1, 1):
        pts = [(ax + ux * t + nx * side * sgn, az + uz * t + nz * side * sgn) for t in [(-0.9 + (Ls + 1.5) * k / 40) for k in range(41)]]
        cheek = Line(T, pts)
        # `out` side: away from the stair
        (_, n) = cheek.at(1.0)
        if n[0] * nx * sgn + n[1] * nz * sgn < 0:
            cheek.flip = True
        head = lambda s: T.stair_y(min(max(s - 0.9, 0.0), Ls)) + 0.50 - 0.18 * T.smooth((s - Ls - 0.4) / 0.9)
        low = lambda s, sg=sgn: min(mesh_h(ax + ux * (s - 0.9) + nx * (side + 0.7) * sg, az + uz * (s - 0.9) + nz * (side + 0.7) * sg), T.stair_y(s - 0.9))
        dry_wall(stair, rg, cheek, 0.0, cheek.L, low, head, lambda y: 0.22, back=-0.26, cap=0.10, damp=0.8)
        inner = Line(T, pts, not cheek.flip)
        dry_wall(stair, rg, inner, 0.0, inner.L, lambda s: T.stair_y(s - 0.9) - 0.05, lambda s: head(s) - 0.03, lambda y: 0.20, back=0.10, cap=0.02, damp=0.6)
        for k in range(6):
            sa, sb = cheek.L * k / 6, cheek.L * (k + 1) / 6
            (p, n1), (q, _) = cheek.at(sa), cheek.at(sb)
            solid(col, [(p[0] - n1[0] * 0.28, p[1] - n1[1] * 0.28), (q[0] - n1[0] * 0.28, q[1] - n1[1] * 0.28), (q[0] + n1[0] * 0.30, q[1] + n1[1] * 0.30), (p[0] + n1[0] * 0.30, p[1] + n1[1] * 0.30)],
                  -3.6, head(sa) + 0.75)
    # the bridge's two bare sills get flat stones (its own slab lies just under them)
    sill = T.BRIDGE["width"] / 2 + 0.27
    for x0, x1 in ((T.BRIDGE["x0"] - 1.78, T.BRIDGE["x0"] - 0.17), (T.BRIDGE["x1"] + 0.17, T.BRIDGE["x1"] + 1.78)):
        paving(stair, rg, x0, x1, T.BRIDGE["z"] - sill, T.BRIDGE["z"] + sill, T.VALLEY + 0.02)
    # feet walk the middle of the steps, not the slope under them
    q = [(ax + ux * t + nx * o, T.stair_y(t) + rise * (0.5 if 0 < t < Ls else 0.02), az + uz * t + nz * o) for t, o in ((-0.35, -half), (-0.35, half), (0.15, half), (0.15, -half))]
    r = [(ax + ux * t + nx * o, T.stair_y(t) + rise * (0.5 if 0 < t < Ls else 0.02), az + uz * t + nz * o) for t, o in ((Ls - 0.05, -half), (Ls - 0.05, half), (Ls + 0.45, half), (Ls + 0.45, -half))]
    for a in ([q[0], q[1], q[2], q[3]], [q[3], q[2], r[1], r[0]], [r[0], r[1], r[2], r[3]]):
        flat = (a[1][2] - a[0][2]) * (a[2][0] - a[0][0]) - (a[1][0] - a[0][0]) * (a[2][2] - a[0][2]) > 0
        col.face(a if flat else a[::-1])
    return [wall, stair, lawn, col]


def paving(m, rg, x0, x1, z0, z1, y):
    """Flat worn stones in rows along x, y = the ground they lie on (0.02-0.05 above it)."""
    z = z0
    while z < z1 - 0.05:
        d = rg.uniform(0.55, 0.9)
        if z1 - (z + d) < 0.35:
            d = z1 - z
        cut = x0 + (x1 - x0) * rg.uniform(0.3, 0.7)
        for a, b in ((x0, cut), (cut, x1)):
            h, g = y + rg.uniform(0.02, 0.05), mul(rg.choice(GREYS), rg.uniform(0.92, 1.06))
            j = lambda: rg.uniform(-0.05, 0.05)
            hi = [(a + 0.05 + j(), h, z + 0.05 + j()), (a + 0.05 + j(), h, z + d - 0.05 + j()), (b - 0.05 + j(), h, z + d - 0.05 + j()), (b - 0.05 + j(), h, z + 0.05 + j())]
            m.face(hi, col=[mul(g, rg.uniform(0.94, 1.06)) + (1.0,) for _ in range(4)])
            for k in range(4):
                p, q = hi[k], hi[(k + 1) % 4]
                m.face([q, p, (p[0], y - 0.03, p[2]), (q[0], y - 0.03, q[2])], col=mul(g, 0.5) + (1.0,))
        z += d


def solid(m, q, lo, hi):
    """An upright block over a flat outline, faces outward."""
    area = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(q, q[1:] + q[:1]))
    if area > 0:
        q = q[::-1]
    m.face([(x, hi, z) for x, z in q])
    for a, b in zip(q, q[1:] + q[:1]):
        m.face([(a[0], lo, a[1]), (b[0], lo, b[1]), (b[0], hi, b[1]), (a[0], hi, a[1])])
