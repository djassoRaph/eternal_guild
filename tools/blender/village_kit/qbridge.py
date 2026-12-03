"""A stone bridge on round arches (Raphael 2026-12-03: "instead of a foot wood bridge maybe a double thing").

  stone_bridge(name, length, width, arches, ...) -> a mesh object: x along the span, y across, z up, the road's ends at z=0.
    flat  half the length of a level middle (0: one even hump); rise  one number, or one per arch
    gap   (x0, x1): no parapet there on the +y side (the mill stands against the road)
  deck_height(x, length, hump, flat) -> the road's height at x.
Materials, by slot: 0 the walls and parapets, 1 the arch stones, caps and cutwaters, 2 the road. The caller passes kit
materials (MI_UnevenBrick, MI_RockTrim, MI_Brick). UVs are a box projection in metres.
"""
import math
import bmesh
import bpy


def deck_height(x, length, hump, flat=0.0):
    if flat <= 0.0:
        return hump * (1.0 - (2.0 * x / length) ** 2)
    t = min(1.0, max(0.0, (length / 2 - abs(x)) / (length / 2 - flat)))
    return hump * t * t * (3 - 2 * t)


def stone_bridge(name, length, width, arches, mats, depth=3.0, hump=0.5, spring=-1.5, rise=1.1, pier=1.0, abut=1.2,
                 parapet=0.75, wall=0.3, uv=0.45, flat=0.0, gap=None):
    bm = bmesh.new()
    top = lambda x: deck_height(x, length, hump, flat)
    rises = list(rise) if isinstance(rise, (list, tuple)) else [rise] * arches
    span = (length - 2 * abut - pier * (arches - 1)) / arches
    centres = [-length / 2 + abut + span / 2 + i * (span + pier) for i in range(arches)]
    a = span / 2

    def low(x):
        for c, up in zip(centres, rises):
            if abs(x - c) < a - 1e-6:
                return spring + up * math.sqrt(max(0.0, 1 - ((x - c) / a) ** 2))
        return -depth

    xs = {-length / 2, length / 2}
    for c in centres:
        for i in range(25):
            xs.add(round(c - a * math.cos(math.pi * i / 24), 5))
    for i in range(1, 24):
        xs.add(round(-length / 2 + length * i / 24, 5))
    xs |= set(gap or ())
    xs = sorted(xs)
    xs = [x for i, x in enumerate(xs) if i == 0 or x - xs[i - 1] > 1e-3]
    hw = width / 2

    def quad(pts, m):
        f = bm.faces.new([bm.verts.new(p) for p in pts])
        f.material_index = m
        return f

    for x0, x1 in zip(xs, xs[1:]):
        mid = (x0 + x1) / 2
        inside = low(mid) > -depth + 1e-6
        l0, l1 = (low(x0), low(x1)) if inside else (-depth, -depth)
        if inside:   # the arch's ends stand on the springing line
            l0, l1 = max(l0, spring), max(l1, spring)
        t0, t1 = top(x0), top(x1)
        quad([(x0, -hw, l0), (x1, -hw, l1), (x1, -hw, t1), (x0, -hw, t0)], 0)
        quad([(x1, hw, l1), (x0, hw, l0), (x0, hw, t0), (x1, hw, t1)], 0)
        quad([(x0, -hw, t0), (x1, -hw, t1), (x1, hw, t1), (x0, hw, t0)], 2)
        quad([(x0, hw, l0), (x1, hw, l1), (x1, -hw, l1), (x0, -hw, l0)], 0)
        if parapet > 0:
            for s in (-1, 1):
                if s > 0 and gap and gap[0] < mid < gap[1]:
                    continue
                yo, yi = s * (hw + 0.06), s * (hw - wall)
                for (ya, yb, za, zb, m) in ((yo, yi, -0.12, parapet, 0), (yo + s * 0.07, yi - s * 0.07, parapet, parapet + 0.14, 1)):
                    p = [(x0, ya, t0 + za), (x1, ya, t1 + za), (x1, ya, t1 + zb), (x0, ya, t0 + zb)]
                    q = [(x0, yb, t0 + za), (x1, yb, t1 + za), (x1, yb, t1 + zb), (x0, yb, t0 + zb)]
                    quad(p if s < 0 else p[::-1], m)
                    quad(q[::-1] if s < 0 else q, m)
                    cap = [p[3], p[2], q[2], q[3]]
                    quad(cap if s < 0 else cap[::-1], m)
    for x, d in ((gap[0], 1), (gap[1], -1)) if gap and parapet > 0 else ():      # the parapet's two ends at the gap
        t, y0, y1 = top(x), hw - wall, hw + 0.06
        e = [(x, y0, t - 0.12), (x, y1, t - 0.12), (x, y1, t + parapet + 0.14), (x, y0, t + parapet + 0.14)]
        quad(e if d > 0 else e[::-1], 1)
    # the walls under the arches (piers and abutments), seen through the openings
    for c in centres:
        for x, d in ((c - a, 1), (c + a, -1)):
            p = [(x, -hw, -depth), (x, hw, -depth), (x, hw, spring), (x, -hw, spring)]
            quad(p if d > 0 else p[::-1], 0)
    for x, d in ((-length / 2, -1), (length / 2, 1)):
        p = [(x, -hw, -depth), (x, hw, -depth), (x, hw, top(x)), (x, -hw, top(x))]
        quad(p if d > 0 else p[::-1], 0)
        if parapet > 0:
            for s in (-1, 1):
                y0, y1 = sorted((s * (hw + 0.06), s * (hw - wall)))
                e = [(x, y0, -0.12), (x, y1, -0.12), (x, y1, parapet + 0.14), (x, y0, parapet + 0.14)]
                quad(e if d > 0 else e[::-1], 1)

    def block(corners, m):   # 8 corners: 4 at one end, 4 at the other
        for idx in ((0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)):
            quad([corners[i] for i in idx], m)

    # arch stones, a ring of wedges standing a little proud of the wall
    n = 11
    for c, up in zip(centres, rises):
        for s in (-1, 1):
            for i in range(n):
                t0, t1 = math.pi * (i + 0.06) / n, math.pi * (i + 0.94) / n
                deep = 0.42 if i != n // 2 else 0.55
                ring = lambda t, r: (c - (a + r) * math.cos(t), spring + (up + r) * math.sin(t))
                (ax, az), (bx, bz), (dx, dz), (ex, ez) = ring(t0, -0.02), ring(t1, -0.02), ring(t1, deep), ring(t0, deep)
                lim = min(top(ax), top(bx)) - 0.14
                dz, ez = min(dz, lim), min(ez, lim)
                y0, y1 = s * (hw - 0.05), s * (hw + 0.10)
                near = [(ax, y1, az), (bx, y1, bz), (dx, y1, dz), (ex, y1, ez)]
                far = [(ax, y0, az), (bx, y0, bz), (dx, y0, dz), (ex, y0, ez)]
                if s > 0:
                    near, far = near[::-1], far[::-1]
                block(near + far, 1)
    # cutwaters on the piers, pointed up and down the stream
    for c0, c1 in zip(centres, centres[1:]):
        x0, x1 = c0 + a, c1 - a
        xm = (x0 + x1) / 2
        for s in (-1, 1):
            y0, y1 = s * hw, s * (hw + 0.75)
            zt = spring + 0.35
            tri = [(x0, y0), (xm, y1), (x1, y0)]
            for (p, q) in ((tri[0], tri[1]), (tri[1], tri[2])):
                f = [(p[0], p[1], -depth), (q[0], q[1], -depth), (q[0], q[1], zt), (p[0], p[1], zt)]
                quad(f if s < 0 else f[::-1], 0)
            peak = (xm, y0, zt + 0.5)
            for (p, q) in ((tri[0], tri[1]), (tri[1], tri[2])):
                f = [(p[0], p[1], zt), (q[0], q[1], zt), peak]
                quad(f if s < 0 else f[::-1], 1)
    layer = bm.loops.layers.uv.new("UVMap")
    bm.normal_update()
    for f in bm.faces:
        nx, ny, nz = (abs(v) for v in f.normal)
        for lp in f.loops:
            x, y, z = lp.vert.co
            u, v = (x, y) if nz >= nx and nz >= ny else ((x, z) if ny >= nx else (y, z))
            lp[layer].uv = (u * uv, v * uv)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for m in mats:
        me.materials.append(m)
    ob = bpy.data.objects.new(name, me)
    return ob
