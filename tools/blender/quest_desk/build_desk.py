# build_desk.py - the quest desk (B3 v2), design A "corner stones" (2026-12-26): four old Prior stones at the corners, an oak
# front with two iron bands and the hourglass shield, pigeonholes full of rolled contracts at both ends, and the Quest
# Dealer's things on top: coin chest, scroll bowl, ledger, ink, bell, letters, three candles. Her stool is a separate node.
#   blender -b --factory-startup -P tools/blender/quest_desk/build_desk.py -- <sheets folder> <out folder> [render folder]
# Metres, Z up, the front at -Y (glTF +Z). The footprint is the old desk's (2.06 x 0.95 x 0.85): she walks round it.
# The middle of the top stays clear and the tall things stand at the ends, so nothing hides her from the hall's camera.
import bpy, bmesh, json, math, os, sys
from mathutils import Matrix, Vector
A = sys.argv[sys.argv.index("--") + 1:]; SRC, OUT = A[0].rstrip("/") + "/", A[1].rstrip("/") + "/"; SHOT = A[2].rstrip("/") + "/" if len(A) > 2 else ""
bpy.ops.wm.read_factory_settings(use_empty=True)
CAM = math.radians(45)
# the mesh, sheet and lathe helpers are the round bar's
exec("def P(" + open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "round_bar", "build_bar.py"), encoding="utf-8").read().split("\ndef P(")[1].split("\n# =====")[0])
GLOW = json.load(open(SRC + "desk_glyphs.json"))
W, D, H, T = 1.03, .475, .85, .07; BELOW = H - T - .03                       # half width, half depth, height, top; the stones end at BELOW
V = lambda *p: Vector(p)


def side(M, k, b, tile, part=(0, 0, 1, 1), mat=0):
    """one side of the box b = (x0, x1, y0, y1, z0, z1), its tile the right way up as seen from outside"""
    x0, x1, y0, y1, z0, z1 = b
    p = {"f": ((x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1)), "r": ((x1, y0, z0), (x1, y1, z0), (x1, y1, z1), (x1, y0, z1)), "b": ((x1, y1, z0), (x0, y1, z0), (x0, y1, z1), (x1, y1, z1)), "l": ((x0, y1, z0), (x0, y0, z0), (x0, y0, z1), (x0, y1, z1)),
         "t": ((x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)), "u": ((x0, y1, z0), (x1, y1, z0), (x1, y0, z0), (x0, y0, z0))}[k]
    M.quad([V(*q) for q in p], tile, mat, part)
def box(M, bb, tile, **other):
    """a box; other: f r b l t u = (tile, part) or None to leave that side out"""
    for k in "frbltu":
        q = other.get(k, (tile,))
        if q: side(M, k, bb, *q)


def corner_stone(M, G, b, faces):
    """an upright stone with worn edges; faces: side -> (tile, mirrored)"""
    x0, x1, y0, y1, z0, z1 = b; c = .022; e = .008
    for k, (tile, mir) in faces.items():
        o, u, n, w = {"f": (V(x0, y0, 0), V(1, 0, 0), V(0, -1, 0), x1 - x0), "r": (V(x1, y0, 0), V(0, 1, 0), V(1, 0, 0), y1 - y0), "b": (V(x1, y1, 0), V(-1, 0, 0), V(0, 1, 0), x1 - x0), "l": (V(x0, y1, 0), V(0, -1, 0), V(-1, 0, 0), y1 - y0)}[k]
        x, y, tw, th = M.sheet.r[tile]; S, Z = [0, c, w - c, w], [z0, z0 + c, z1 - c, z1]; hole = tile == "s_cand"
        uv = lambda s, z: (x + min(tw - .06, max(.06, (1 - s / w if mir else s / w) * tw)), y + min(th - .06, max(.06, (z1 - z) / (z1 - z0) * th)))
        def at(s, z): d = max(e if s < 1e-6 or s > w - 1e-6 else 0, e if z < z0 + 1e-6 or z > z1 - 1e-6 else 0); return o + u * min(w - e, max(e, s)) + V(0, 0, min(z1, z)) - n * d
        q = lambda *p: M.face([at(*i) for i in p], [uv(*i) for i in p])
        if hole:                                                               # the candle's niche, drawn at px 13..34 of 48 and 38..74 of 129
            px = lambda i: i / tw * w; pz = lambda j: z1 - j / th * (z1 - z0); ca, sill, spr, rad = px(23.5), pz(73.5), pz(48.5), px(10); S = [0, c] + [ca - rad * math.cos(math.pi * i / 6) for i in range(7)] + [w - c, w]; Z = [z0, z0 + c, sill, spr, z1 - c, z1]
            arch = lambda s: spr + math.sqrt(max(0, rad ** 2 - (s - ca) ** 2))
        for s0, s1 in zip(S, S[1:]):
            if hole and s0 > ca - rad - 1e-6 and s1 < ca + rad + 1e-6:
                q((s0, z0), (s1, z0), (s1, z0 + c), (s0, z0 + c)); q((s0, z0 + c), (s1, z0 + c), (s1, sill), (s0, sill)); q((s0, arch(s0)), (s1, arch(s1)), (s1, z1 - c), (s0, z1 - c)); q((s0, z1 - c), (s1, z1 - c), (s1, z1), (s0, z1))
            else:
                for za, zb in zip(Z, Z[1:]): q((s0, za), (s1, za), (s1, zb), (s0, zb))
        if hole:
            deep = .085; nx, ny, nw, nh = M.sheet.r["niche"]; A_ = S[2:9]; nu = lambda s, z: (nx + nw / 2 + (s - ca) / rad * (nw / 2 - .1), min(ny + nh - .1, max(ny + .1, ny + nh * (1 - (z - sill) / (spr + rad - sill))))); at2 = lambda s, z, d: o + u * s + V(0, 0, z) - n * d
            ring = [(ca - rad, sill)] + [(s, arch(s)) for s in A_] + [(ca + rad, sill)]
            for s0, s1 in zip(A_, A_[1:]): G.face([at2(s0, sill, deep), at2(s1, sill, deep), at2(s1, arch(s1), deep), at2(s0, arch(s0), deep)], [nu(s0, sill), nu(s1, sill), nu(s1, arch(s1)), nu(s0, arch(s0))], 1)
            for (s0, a), (s1, b_) in zip(ring, ring[1:]): M.face([at2(s0, a, 0), at2(s0, a, deep), at2(s1, b_, deep), at2(s1, b_, 0)], [(nx + 4, ny + 8)] * 4)
            M.face([at2(ca - rad, sill, 0), at2(ca + rad, sill, 0), at2(ca + rad, sill, deep), at2(ca - rad, sill, deep)], [(nx + 4, ny + 34)] * 4)
            f = at2(ca, sill, .042); lathe(M, f, [(.017, 0), (.017, .062), (.012, .066), (0, .066)], "wax", 6, turn=CAM, squeeze=.55); flame(G, f + V(0, 0, .064), .014, .055)
        if tile in GLOW:                                                       # its shining pixels, as light lying on the stone
            gw, gh, g = GLOW[tile]; g = [r[::-1] for r in g] if mir else g; done = [[0] * gw for _ in g]
            for j in range(gh):
                for i in range(gw):
                    if g[j][i] and not done[j][i]:
                        r_ = i
                        while r_ < gw and g[j][r_] and not done[j][r_]: r_ += 1
                        b2 = j
                        while b2 < gh and all(g[b2][i:r_]) and not any(done[b2][i:r_]): b2 += 1
                        for m in range(j, b2): done[m][i:r_] = [1] * (r_ - i)
                        a0, a1 = max(e, i / gw * w), min(w - e, r_ / gw * w); za, zb = z1 - b2 / gh * (z1 - z0), min(z1 - e, z1 - j / gh * (z1 - z0)); G.flat([o + u * a0 + V(0, 0, za) + n * .002, o + u * a1 + V(0, 0, za) + n * .002, o + u * a1 + V(0, 0, zb) + n * .002, o + u * a0 + V(0, 0, zb) + n * .002], "teal", 1)
    M.flat([V(x0 + e, y0 + e, z1), V(x1 - e, y0 + e, z1), V(x1 - e, y1 - e, z1), V(x0 + e, y1 - e, z1)], "mortar")


def scroll(M, foot, along, length, r, tile="roll", n=7):
    """a rolled paper: a cylinder with the drawn roll at both ends"""
    a = along.normalized(); lathe(M, foot, [(r, 0), (r, length)], tile, n, axis=V(0, 0, 1).rotation_difference(a).to_matrix(), cap="end")


sh = Sheet("desk_atlas", "desk_glow")
M, G = Mesh("desk", sh), Mesh("desk_shine", sh)
# ------------------------------------------------------------------ the desk itself
sx0, sx1, sy0, sy1 = W - .33, W - .05, D - .26, D - .04
for s in (-1, 1):
    x0, x1 = sorted((s * sx0, s * sx1)); out, inn = ("r", "l") if s > 0 else ("l", "r")
    corner_stone(M, G, (x0, x1, -sy1, -sy0, 0, BELOW), {"f": ("s_cand" if s > 0 else "s_dot", False), out: ("side_f", s < 0), inn: ("side_b", s > 0)})
    corner_stone(M, G, (x0, x1, sy0, sy1, 0, BELOW), {"b": ("s_plain", s < 0), out: ("side_b", s < 0), inn: ("side_f", s > 0)})
    # the pigeonholes: a case between the two stones, open to the end
    X = s * (sx1 - .02); back = s * (sx1 - .17); bx = lambda a, b, *q: (*sorted((a, b)), *q); inside = s * (W - .36)
    box(M, bx(inside, back, -sy0 - .012, sy0 + .012, .0, BELOW), "wall", f=("inside",), b=("inside",), t=None, u=None, **{inn: ("wall", (.05, .1, .34, .95)), out: ("dark",)})
    cols = [(-sy0 + .014, -.010), (.010, sy0 - .014)]; rows = [.045, .285, .515, BELOW - .035]
    for z0, z1 in ((0, .045), (.265, .285), (.495, .515), (BELOW - .035, BELOW)):
        b = bx(back, X, -sy0 - .010, sy0 + .010, z0, z1); box(M, b, "inside", b=None, f=None, u=("dark",) if z0 else None, **{inn: None, out: ("board",)})
    for y0, y1 in ((-sy0 - .010, -sy0 + .014), (-.010, .010), (sy0 - .014, sy0 + .010)):
        b = bx(back, X - s * .004, y0, y1, .045, BELOW - .035); box(M, b, "inside", t=None, u=None, **{inn: None, out: ("post", (0, 0, 1, 1))})
    r = .034; q = lambda c, y, row, up=0: (sum(cols[c]) / 2 + y, rows[row] + r + up * r * 1.74)
    piles = [(q(0, -.036, 2), 0), (q(0, .036, 2), 0), (q(1, .02, 2), 1), (q(0, -.03, 1), 1), (q(1, -.036, 1), 0), (q(1, .036, 1), 0), (q(1, 0, 1, 1), 0), (q(0, -.036, 0), 0), (q(0, .036, 0), 0), (q(0, 0, 0, 1), 0), (q(1, -.036, 0), 1), (q(1, .036, 0), 1)]
    for i, ((y, z), red) in enumerate(piles): scroll(M, V(back, y * (1 if s > 0 else -1), z), V(s, 0, 0), .148 - .012 * (i * 5 % 3), r, "roll_r" if red else "roll", 7)
wy = -D + .11                                                                  # the oak front and, behind it, her side of it
side(M, "f", (-sx0 - .01, sx0 + .01, wy, wy + .02, 0, BELOW), "wall"); side(M, "b", (-W + .36, W - .36, wy, wy + .02, 0, BELOW), "wall", (.05, .1, .95, .95))
for zc in (.601, .101):
    b = (-sx0, sx0, wy - .014, wy, zc, zc + .062); box(M, b, "iron", f=("hband",), b=None, l=None, r=None, t=("iron_hi",))
cz, R0 = .381, .225; x, y, w, h = sh.r["shield"]; N = 28                       # the shield
pt = lambda r_, d, k: V(r_ * math.sin(2 * math.pi * k / N), wy - d, cz + r_ * math.cos(2 * math.pi * k / N)); su = lambda r_, k: (x + w / 2 + r_ / R0 * math.sin(2 * math.pi * k / N) * (w / 2 - .3), y + h / 2 - r_ / R0 * math.cos(2 * math.pi * k / N) * (h / 2 - .3))
for k in range(N):
    for (r0, d0), (r1, d1) in zip([(R0, 0), (R0, .030), (R0 - .010, .038), (.186, .038), (.178, .026)], [(R0, .030), (R0 - .010, .038), (.186, .038), (.178, .026), (0, .026)]):
        if r1: M.face([pt(r0, d0, k + 1), pt(r0, d0, k), pt(r1, d1, k), pt(r1, d1, k + 1)], [su(r0, k + 1), su(r0, k), su(r1, k), su(r1, k + 1)])
M.face([pt(.178, .026, k) for k in range(N, 0, -1)], [su(.178, k) for k in range(N, 0, -1)])
gw, gh, g = GLOW["shield"]; done = set()                                       # and its hourglass
for j in range(gh):
    i = 0
    while i < gw:
        if g[j][i] and (j, i) not in done:
            e = i
            while e < gw and g[j][e] and (j, e) not in done: e += 1
            b = j
            while b < gh and all(g[b][i:e]) and (e == gw or not g[b][e]) and (i == 0 or not g[b][i - 1]) and not any((b, m) in done for m in range(i, e)): done |= {(b, m) for m in range(i, e)}; b += 1
            f = lambda i_, j_: V((i_ / gw - .5) * 2 * R0, wy - .028, cz - (j_ / gh - .5) * 2 * R0); G.flat([f(i, b), f(e, b), f(e, j), f(i, j)], "teal", 1); i = e
        else: i += 1
box(M, (-W + .05, W - .05, -D + .05, D - .05, BELOW, H - T), "band", t=None, u=("dark",), r=("band", (.2, 0, .63, 1)), l=("band", (.2, 0, .63, 1)))
bev = .010                                                                     # the top: five planks, worn edges
for k in range(5):
    y1 = D - 2 * D * k / 5; y0 = D - 2 * D * (k + 1) / 5; M.quad([V(-W + bev, max(y0, -D + bev), H), V(W - bev, max(y0, -D + bev), H), V(W - bev, min(y1, D - bev), H), V(-W + bev, min(y1, D - bev), H)], "plank_%d" % k)
b = (-W, W, -D, D, H - T, H - bev); box(M, b, "edge", t=None, u=("dark",), r=("edge", (.24, 0, .70, 1)), l=("edge", (.24, 0, .70, 1)))
lo = [V(-W, -D, H - bev), V(W, -D, H - bev), V(W, D, H - bev), V(-W, D, H - bev)]; hi = [V(p.x - math.copysign(bev, p.x), p.y - math.copysign(bev, p.y), H) for p in lo]
for k in range(4): M.flat([lo[k], lo[(k + 1) % 4], hi[(k + 1) % 4], hi[k]], "hi")
for s in (-1, 1):
    x0, x1 = s * .62 - .04, s * .62 + .04; z = H + .008; dy = D + .012; side(M, "t", (x0, x1, -dy, dy, 0, z), "strap"); box(M, (x0, x1, -dy, dy, H - .004, z), "iron", t=None, u=None, f=None, b=None)
    for k, y0, y1 in (("f", -dy, -D + .02), ("b", D - .02, dy)): box(M, (x0, x1, y0, y1, H - T - .025, z), "iron", t=None, f=("drop",) if k == "f" else None, b=("drop",) if k == "b" else None)

# ------------------------------------------------------------------ what lies on it
B = Mesh("desk_dressing", sh); F = Mesh("desk_flames", sh)
cx, cy, cw, cd, ch = -.80, .215, .32, .21, .155                                # the coin chest, open
b = (cx - cw / 2, cx + cw / 2, cy - cd / 2, cy + cd / 2, H, H + ch); box(B, b, "chest", t=None, u=None, r=("chest_end",), l=("chest_end",))
x0, x1, y0, y1 = b[:4]; rim = .012
for q in ((x0, x1, y0, y0 + rim), (x0, x1, y1 - rim, y1), (x0, x0 + rim, y0, y1), (x1 - rim, x1, y0, y1)): side(B, "t", (*q, 0, H + ch), "iron")
gx, gy = [x0 + rim + (cw - 2 * rim) * i / 4 for i in range(5)], [y0 + rim + (cd - 2 * rim) * j / 3 for j in range(4)]; up = [[0, .012, .008, 0], [.006, .034, .030, .004], [.004, .046, .036, .008], [.008, .032, .040, .002], [0, .010, .014, 0]]
for i in range(4):
    for j in range(3): B.quad([V(gx[a], gy[c], H + ch - .001 + up[a][c]) for a, c in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))], "gold", 0, (i / 4, (2 - j) / 3, (i + 1) / 4, (3 - j) / 3))
lid = [(0, 0), (.010, .050), (.045, .088), (.105, .100), (.165, .088), (.200, .050), (.21, 0)]; op = math.radians(108); hz = V(0, y1, H + ch)
at = lambda x, d, z: hz + V(x, -d * math.cos(op) + z * math.sin(op), d * math.sin(op) + z * math.cos(op))      # d from the hinge to the front, z up, while it is shut
for (d0, a0), (d1, a1), i in zip(lid, lid[1:], range(6)): B.quad([at(x1, d0, a0), at(x0, d0, a0), at(x0, d1, a1), at(x1, d1, a1)], "lid_out", 0, (0, .98 - i * .16, 1, .82 - i * .16))
for xx, s in ((x0, -1), (x1, 1)):
    tx, ty, tw, th = sh.r["lid_end"]; p = [at(xx, d, a) for d, a in lid]; uv = [(tx + .3 + a / .1 * (tw - .6), ty + th - .3 - d / .21 * (th - .6)) for d, a in lid]; B.face(p if s < 0 else p[::-1], uv if s < 0 else uv[::-1])
q = [at(x0, 0, 0), at(x1, 0, 0), at(x1, .21, 0), at(x0, .21, 0)]; i4 = [at(x0 + .02, .018, .035), at(x1 - .02, .018, .035), at(x1 - .02, .192, .035), at(x0 + .02, .192, .035)]
for k in range(4): B.flat([q[k], q[(k + 1) % 4], i4[(k + 1) % 4], i4[k]], "iron_hi" if k == 2 else "inside")
B.quad(i4, "lid_in")
c = V(-.80, -.24, H); lathe(B, c, [(.062, 0), (.100, .026), (.122, .062), (.128, .074), (.112, .070)], "bowl", 12, turn=CAM, squeeze=.78); lathe(B, c, [(.112, .070), (0, .040)][:1] + [(.0, .034)], "clay", 12)   # the scroll bowl
for dx, dy, ax, ay, ln, red in ((-.045, .01, -.16, -.06, .25, 0), (.0, .035, .05, .16, .26, 1), (.035, -.02, .42, -.18, .24, 0), (.0, -.035, .06, -.20, .22, 0), (-.02, .03, -.34, .24, .22, 1)): scroll(B, c + V(dx, dy, .035), V(ax, ay, 1), ln, .021, "roll_r" if red else "roll", 7)
bx, by, bw, bd = -.22, 0, .48, .32; tx, ty, tw, th = sh.r["book"]                # the ledger: drawn from above and laid over two swollen halves
bu = lambda p: (tx + .1 + (p.x - bx + bw / 2) / bw * (tw - .2), ty + .1 + (by + bd / 2 - p.y) / bd * (th - .2)); prof = [(-.222, .012), (-.214, .032), (-.14, .038), (-.05, .041), (-.012, .034), (0, .022), (.012, .034), (.05, .041), (.14, .038), (.214, .032), (.222, .012)]
b = (bx - bw / 2, bx + bw / 2, by - bd / 2, by + bd / 2, H, H + .012); q = [V(b[0], b[2], b[5]), V(b[1], b[2], b[5]), V(b[1], b[3], b[5]), V(b[0], b[3], b[5])]; B.face(q, [bu(p) for p in q]); box(B, b, "red", t=None, u=None, f=("cover",), b=("cover",))
for (a, z), (a2, z2) in zip(prof, prof[1:]):
    q = [V(bx + a, by - .146, H + z), V(bx + a2, by - .146, H + z2), V(bx + a2, by + .146, H + z2), V(bx + a, by + .146, H + z)]; B.face(q, [bu(p) for p in q])
    for yy, s in ((by - .146, 1), (by + .146, -1)): p = [V(bx + a, yy, H + .012), V(bx + a2, yy, H + .012), V(bx + a2, yy, H + z2), V(bx + a, yy, H + z)]; u0, u1 = (a + .222) / .444, (a2 + .222) / .444; B.quad(p if s > 0 else [p[1], p[0], p[3], p[2]], "leaves", 0, (u0, 0, u1, 1))
c = V(.20, .12, H); lathe(B, c, [(.040, 0), (.046, .010), (.046, .036), (.026, .048), (.032, .056), (.032, .062), (.022, .062)], "ink", 9, turn=CAM); lathe(B, c, [(.022, .062), (0, .050)], "dark", 9)
c = V(.56, -.28, H); lathe(B, c, [(.052, 0), (.050, .010), (.036, .030), (.028, .056), (.012, .070)], "bell", 10, turn=CAM); lathe(B, c, [(.009, .068), (.011, .10), (.010, .128), (0, .130)], "grip", 6, turn=CAM)
for k, (dx, dy, a) in enumerate(((.022, .016, -.55), (-.012, .008, .75), (0, 0, .28))):                        # three letters
    z = H + .004 + k * .005; R = Matrix.Rotation(a, 3, "Z"); q = [V(.745 + dx, -.05 + dy, z) + R @ V(i * .078, j * .051, 0) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; B.quad(q, "letter")
    for i in range(4): B.flat([q[i] - V(0, 0, .004), q[(i + 1) % 4] - V(0, 0, .004), q[(i + 1) % 4], q[i]], "leaves")
c = V(.80, .18, H); lathe(B, c, [(.070, 0), (.066, .010), (.022, .020), (.010, .030), (.009, .13), (.015, .14), (.009, .15), (.009, .19)], "iron", 8)          # the candles
box(B, (c.x - .112, c.x + .112, c.y - .008, c.y + .008, H + .122, H + .138), "iron", t=("iron_hi",), f=("iron_hi",))
for dx, z0, hh in ((-.108, .130, .092), (0, .188, .098), (.108, .130, .080)):
    p = c + V(dx, 0, z0); lathe(B, p, [(.010, 0), (.029, .012), (.031, .020), (0, .018)], "iron_hi", 8); p = p + V(0, 0, .016); lathe(B, p, [(.0175, 0), (.0175, hh), (.013, hh + .004), (0, hh + .003)], "wax", 7, turn=CAM, squeeze=.55); flame(F, p + V(0, 0, hh + .002), .013, .050)

Q = Mesh("desk_quill", sh); rows = GLOW["quill_rows"]; tx, ty, tw, th = sh.r["quill"]; n = V(math.sin(CAM), -math.cos(CAM), 0); u = V(math.cos(CAM), math.sin(CAM), 0); foot = V(.20, .12, H + .046); ppm = 160    # the quill waits in the ink
js = [j for j in range(0, th, 3) if rows[j][1]]; tip = max(j for j in range(th) if rows[j][1]); js = js + ([tip] if js[-1] != tip else []); fx = (rows[tip][0] + rows[tip][1]) / 2
qp = lambda i, j, d: foot + u * ((i - fx) / ppm) + V(0, 0, (tip - j) / ppm) + n * (d * .003 * math.sin(math.pi * (tip - j) / tip))
for a, b_ in zip(js, js[1:]):
    p = [(rows[b_][0], b_), (rows[b_][1], b_), (rows[a][1], a), (rows[a][0], a)]; uv = [(tx + min(tw - .1, max(.1, i + (.35 if k in (0, 3) else -.35))), ty + min(th - .1, j + .5)) for k, (i, j) in enumerate(p)]; Q.face([qp(*i, 1) for i in p], uv); Q.face([qp(*i, -1) for i in p][::-1], uv[::-1])

K = Mesh("desk_stool", sh); c = V(0, .803, 0); lathe(K, c, [(.182, .375), (.192, .385), (.192, .412), (.182, .418)], "seat", 14, turn=CAM); lathe(K, c, [(.194, .400), (.206, .412), (.203, .432), (.180, .443)], "fur", 14, turn=CAM)     # her stool, a fleece on it
tx, ty, tw, th = sh.r["fur"]; K.face([c + V(.180 * math.sin(2 * math.pi * k / 14 + CAM), -.180 * math.cos(2 * math.pi * k / 14 + CAM), .443) for k in range(14)], [(tx + tw / 2 + 19 * math.sin(2 * math.pi * k / 14), ty + th / 2 - 5.5 * math.cos(2 * math.pi * k / 14)) for k in range(14)])
K.flat([c + V(.182 * math.sin(2 * math.pi * k / 10), .182 * math.cos(2 * math.pi * k / 10), .376) for k in range(10)], "dark")
for k in range(4):
    a = math.radians(45 + 90 * k); d = V(math.cos(a), math.sin(a), 0); t_ = V(-d.y, d.x, 0); lo, hi, r = c + d * .165, c + d * .125 + V(0, 0, .378), .019; o = [d * r + t_ * r, d * -r + t_ * r, d * -r - t_ * r, d * r - t_ * r]
    for i in range(4): K.quad([lo + o[i] * .85, lo + o[(i + 1) % 4] * .85, hi + o[(i + 1) % 4], hi + o[i]], "leg")
    K.flat([lo + q_ * .85 for q_ in o][::-1], "dark")
for k in range(4):
    a, b_ = math.radians(45 + 90 * k), math.radians(135 + 90 * k); p, q = c + V(math.cos(a), math.sin(a), 0) * .150 + V(0, 0, .15), c + V(math.cos(b_), math.sin(b_), 0) * .150 + V(0, 0, .15); s = (q - p).normalized(); o_ = V(s.y, -s.x, 0) * .009; z = V(0, 0, .011)
    for sg in (1, -1): f = [p + o_ * sg - z, q + o_ * sg - z, q + o_ * sg + z, p + o_ * sg + z]; K.flat(f if sg > 0 else [f[1], f[0], f[3], f[2]], "cut")
    K.flat([p + o_ + z, q + o_ + z, q - o_ + z, p - o_ + z], "cut")

for m in (M, B, K): m.make()
Q.make(smooth=80); G.make(smooth=80); F.make(smooth=80)
empty("work_point", (0, .78, .44)); empty("chronicle_point", (.24, -.22, .85)); empty("candle_point", (.80, .18, 1.15)); empty("interact_point", (0, -1.2, 0))
X, Y, Z = (-W, W), (-.476, .476), (0, H); vs = [(x, y, z) for x in X for y in Y for z in Z]; me = bpy.data.meshes.new("desk_col-colonly"); me.from_pydata(vs, [], [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]); o = bpy.data.objects.new("desk_col-colonly", me); o.hide_render = True; bpy.context.scene.collection.objects.link(o)
for f, az, el, s, z in (("game.png", 45, 30, 3.0, .45), ("front.png", 0, 0, 2.5, .56), ("side.png", 90, 0, 2.5, .56), ("back.png", 200, 30, 3.0, .45), ("top.png", 0, 89.9, 2.5, .5), ("left.png", -45, 30, 3.0, .45)): picture(f, az, el, s, z)
for o in [o for o in bpy.context.scene.collection.objects if o.type in ("CAMERA", "LIGHT")]: bpy.data.objects.remove(o)
export("b3_guild_desk_v2", "b3_guild_desk_v2.glb")
