"""Town v2's ground (documentation/design/11_TOWN_LAYOUT_PLAN.md): writes, from town_v2_plan.h(x, z),

  assets/environment/custom/a6_exterior_terrain.gltf  terrain, terrain_col-colonly, terrain_water, terrain_falls
  assets/environment/custom/a6_town_streets.gltf      terrain_paths (cobble), terrain_dirt, terrain_track
  assets/environment/custom/a6_bridge_main.gltf       a6_bridge.gltf stretched over the wider river
  assets/environment/custom/a6_farm_fields.gltf       furrows, wheat, cabbages, stone walls, fences
  test/fixtures/exterior_heightfield.json             the heights the tests (and gen_town_v2's seating) read

Pure Python. Each glTF carries its .bin's md5 in asset.extras: Godot re-imports a .gltf only when its text changes.
Usage: python tools/exterior/terrain_v2.py
"""
import bisect
import hashlib
import json
import math
import os
import random
import struct
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import town_v2_plan as T                                                       # noqa: E402

CUSTOM = T.ROOT + "assets/environment/custom/"
FIXTURE = T.ROOT + "test/fixtures/exterior_heightfield.json"
TEX = "../kit_textures/"


# ================================================================ a glTF writer
class Mesh:
    def __init__(self, name, material=None):
        self.name, self.material = name, material
        self.pos, self.nrm, self.uv, self.col, self.idx = [], [], [], [], []

    def vert(self, p, n=(0.0, 1.0, 0.0), uv=(0.0, 0.0), col=None):
        self.pos.append(p)
        self.nrm.append(n)
        self.uv.append(uv)
        if col is not None:
            self.col.append(col)
        return len(self.pos) - 1

    def face(self, pts, uvs=None, col=None):
        """A flat polygon (a fan), counter-clockwise seen from its front."""
        ax, ay, az = [pts[1][k] - pts[0][k] for k in range(3)]
        bx, by, bz = [pts[2][k] - pts[0][k] for k in range(3)]
        n = (ay * bz - az * by, az * bx - ax * bz, ax * by - ay * bx)
        L = math.sqrt(sum(c * c for c in n)) or 1.0
        n = tuple(c / L for c in n)
        base = [self.vert(p, n, uvs[i] if uvs else (0.0, 0.0), col if col is None or isinstance(col[0], float) else col[i])
                for i, p in enumerate(pts)]
        for i in range(1, len(base) - 1):
            self.idx += [base[0], base[i], base[i + 1]]

    def tris(self):
        return len(self.idx) // 3


def write_gltf(name, meshes, materials, images=()):
    """materials: name -> dict (glTF material); a texture is given as {"tex": "file.png"} under baseColorTexture."""
    blob = b""
    g = {"asset": {"version": "2.0", "generator": "tools/exterior/terrain_v2.py (Town v2)"}, "scene": 0,
         "scenes": [{"nodes": list(range(len(meshes)))}], "nodes": [], "meshes": [], "materials": [], "bufferViews": [],
         "accessors": []}
    mat_i = {}
    tex_i = {}
    for mn, md in materials.items():
        md = json.loads(json.dumps(md))
        pbr = md.setdefault("pbrMetallicRoughness", {})
        for slot, holder in (("baseColorTexture", pbr), ("normalTexture", md)):
            if slot in holder:
                f = holder[slot]["tex"]
                if f not in tex_i:
                    tex_i[f] = len(tex_i)
                    g.setdefault("images", []).append({"uri": f})
                    g.setdefault("textures", []).append({"source": tex_i[f], "sampler": 0})
                    g["samplers"] = [{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}]
                holder[slot] = {"index": tex_i[f]}
        md["name"] = mn
        mat_i[mn] = len(g["materials"])
        g["materials"].append(md)

    def view(data, target):
        nonlocal blob
        while len(blob) % 4:
            blob += b"\0"
        g["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(data), "target": target})
        blob += data
        return len(g["bufferViews"]) - 1

    def acc(values, n, kind):
        v = view(struct.pack("<%df" % (len(values) * n), *[c for p in values for c in p]), 34962)
        a = {"bufferView": v, "componentType": 5126, "count": len(values), "type": kind}
        if n == 3:
            # min/max as the stored float32 values
            f32 = struct.unpack("<%df" % (len(values) * n), struct.pack("<%df" % (len(values) * n), *[c for p in values for c in p]))
            a["min"] = [min(f32[k::n]) for k in range(n)]
            a["max"] = [max(f32[k::n]) for k in range(n)]
        g["accessors"].append(a)
        return len(g["accessors"]) - 1

    for m in meshes:
        assert m.pos and m.idx, m.name
        at = {"POSITION": acc(m.pos, 3, "VEC3"), "NORMAL": acc(m.nrm, 3, "VEC3"), "TEXCOORD_0": acc(m.uv, 2, "VEC2")}
        if m.col:
            assert len(m.col) == len(m.pos), m.name
            # the plan's colours are sRGB; glTF vertex colours are linear
            at["COLOR_0"] = acc([tuple(max(c, 0.0) ** 2.2 for c in q[:3]) + (1.0,) for q in m.col], 4, "VEC4")
        iv = view(struct.pack("<%dI" % len(m.idx), *m.idx), 34963)
        g["accessors"].append({"bufferView": iv, "componentType": 5125, "count": len(m.idx), "type": "SCALAR"})
        prim = {"attributes": at, "indices": len(g["accessors"]) - 1}
        if m.material:
            prim["material"] = mat_i[m.material]
        g["nodes"].append({"name": m.name, "mesh": len(g["meshes"])})
        g["meshes"].append({"name": m.name, "primitives": [prim]})
    g["buffers"] = [{"uri": name + ".bin", "byteLength": len(blob)}]
    g["asset"]["extras"] = {"bin_md5": hashlib.md5(blob).hexdigest()}
    if not g["materials"]:
        del g["materials"]
    with open(CUSTOM + name + ".bin", "wb") as f:
        f.write(blob)
    with open(CUSTOM + name + ".gltf", "w", encoding="utf-8", newline="\n") as f:
        json.dump(g, f, indent=1)
        f.write("\n")
    print("  %-22s %s" % (name, ", ".join("%s %d tris" % (m.name, m.tris()) for m in meshes)))


def plain(color, rough=1.0, double=False):
    m = {"pbrMetallicRoughness": {"baseColorFactor": list(color) + [1.0], "metallicFactor": 0.0, "roughnessFactor": rough}}
    if double:
        m["doubleSided"] = True
    return m


# ================================================================ the terrain's grid
T.place_town()
px0, px1, pz0, pz1 = T.PLAY
ex0, ex1, ez0, ez1 = T.EXTENT


def axis(lo, hi, parts):
    """Grid lines from lo to hi; parts = [(start, end, step)]; outside every part the step is 4."""
    out, v = [lo], lo
    while v < hi - 1e-6:
        step = 4.0
        for a, b, s in parts:
            if a - 1e-6 <= v < b - 1e-6:
                step = s
                break
        v = min(v + step, hi)
        out.append(round(v, 4))
    return out


XS = axis(ex0, ex1, [(-18.0, 23.0, 0.5), (px0 - 6, px1 + 6, 1.0)])
ZS = axis(ez0, ez1, [(-70.0, -62.0, 0.5), (pz0 - 10, pz1 + 6, 1.0)])
HT = [[T.h(x, z) for x in XS] for z in ZS]
NX, NZ = len(XS), len(ZS)


def mesh_h(x, z):
    """The drawn ground's height (the mesh's own triangles)."""
    i = min(max(bisect.bisect_right(XS, x) - 1, 0), NX - 2)
    j = min(max(bisect.bisect_right(ZS, z) - 1, 0), NZ - 2)
    u = (x - XS[i]) / (XS[i + 1] - XS[i])
    v = (z - ZS[j]) / (ZS[j + 1] - ZS[j])
    a, b, c, d = HT[j][i], HT[j][i + 1], HT[j + 1][i], HT[j + 1][i + 1]
    # split along b-c (see build_terrain)
    if u + v <= 1.0:
        return a + (b - a) * u + (c - a) * v
    return d + (c - d) * (1 - u) + (b - d) * (1 - v)


def build_terrain(name, material):
    m = Mesh(name, material)
    for j, z in enumerate(ZS):
        for i, x in enumerate(XS):
            il, ir, jl, jr = max(i - 1, 0), min(i + 1, NX - 1), max(j - 1, 0), min(j + 1, NZ - 1)
            dx = (HT[j][ir] - HT[j][il]) / (XS[ir] - XS[il])
            dz = (HT[jr][i] - HT[jl][i]) / (ZS[jr] - ZS[jl])
            L = math.sqrt(dx * dx + dz * dz + 1.0)
            m.vert((x, HT[j][i], z), (-dx / L, 1.0 / L, -dz / L), (x / 4.0, z / 4.0))
    for j in range(NZ - 1):
        for i in range(NX - 1):
            a, b = j * NX + i, j * NX + i + 1
            c, d = a + NX, b + NX
            m.idx += [a, c, b, b, c, d]
    return m


def build_water():
    m = Mesh("terrain_water", "water")
    pts = [p for p in T.RIVER_S if ez0 <= p[1] <= ez1]

    def ribbon(z0, z1, y):
        prev = None
        for k, (x, z) in enumerate(pts):
            if not (z0 <= z <= z1):
                continue
            a, b = pts[max(k - 1, 0)], pts[min(k + 1, len(pts) - 1)]
            L = math.dist(a, b) or 1.0
            nx, nz = -(b[1] - a[1]) / L, (b[0] - a[0]) / L
            w = T.river_half(z) + (2.0 if z > -66.0 else 0.8 + 1.2 * T.smooth((-70.0 - z) / 4.0))     # narrow at the lip
            row = [m.vert((x + nx * w * s, y, z + nz * w * s), uv=((s + 1) / 2, z / 4.0)) for s in (-1.0, 0.0, 1.0)]
            if prev:
                for q in range(2):
                    p0, p1, r0, r1 = prev[q], prev[q + 1], row[q], row[q + 1]
                    m.idx += [p0, r0, p1, p1, r0, r1]
            prev = row
    ribbon(ez0, -67.9, T.UPPER_WATER_Y)
    ribbon(-66.2, ez1, T.WATER_Y)
    cx, cz, r = T.POOL
    c = m.vert((cx, T.WATER_Y, cz))
    ring = [m.vert((cx + math.cos(a) * (r + 2.0), T.WATER_Y, cz + math.sin(a) * (r + 2.0))) for a in [k * math.tau / 40 for k in range(40)]]
    for k in range(40):
        m.idx += [c, ring[(k + 1) % 40], ring[k]]
    # every face up
    for t in range(0, len(m.idx), 3):
        a, b, d = (m.pos[i] for i in m.idx[t:t + 3])
        if (b[2] - a[2]) * (d[0] - a[0]) - (b[0] - a[0]) * (d[2] - a[2]) < 0:
            m.idx[t + 1], m.idx[t + 2] = m.idx[t + 2], m.idx[t + 1]
    return m


def build_falls():
    m = Mesh("terrain_falls", "water")
    top_z, n = -68.6, 14
    for i in range(n + 1):
        t = i / n
        z = top_z + 3.4 * t ** 0.75
        y = T.UPPER_WATER_Y + 0.03 - (T.UPPER_WATER_Y - T.WATER_Y + 0.15) * t ** 1.8
        cx = T.stream_x(z)
        for s in (-1.0, -0.5, 0.0, 0.5, 1.0):
            w = T.river_half(z) + 0.8
            m.vert((cx + s * w, y, z + 0.5 * (1 - s * s) * t), (0.0, 0.35, 0.94), ((s + 1) / 2, t))
    for i in range(n):
        for q in range(4):
            a, b = i * 5 + q, i * 5 + q + 1
            c, d = a + 5, b + 5
            m.idx += [a, c, b, b, c, d]
    return m


# ================================================================ roads
LIFT = {"track": 0.04, "dirt": 0.05, "cobble": 0.065}


def on_bridge(x, z):
    for b, m in ((T.BRIDGE, 1.2), (T.MILLBRIDGE, 0.1)):
        if b["x0"] - m < x < b["x1"] + m and abs(z - b["z"]) < 2.5:
            return True
    return False


def build_roads():
    out = {"cobble": Mesh("terrain_paths", "cobble"), "dirt": Mesh("terrain_dirt", "dirt"), "track": Mesh("terrain_track", "dirt")}
    for name, (kind, half, _) in T.ROADS.items():
        m = out[kind]
        lift = LIFT[kind]
        poly, sl = T.ROAD_S[name], T.ROAD_L[name]
        edge = half * (1.0 if kind == "cobble" else 1.25)     # the dirt shader eats its ragged edge back
        cols = max(3, int(math.ceil(2 * edge / 0.45)) + 1)
        n = int(sl[-1] / 0.5)
        prev = None
        for k in range(n + 1):
            s = sl[-1] * k / n
            (x, z), _ = T.at(poly, sl, s)
            a, b = T.at(poly, sl, max(s - 0.6, 0.0))[0], T.at(poly, sl, min(s + 0.6, sl[-1]))[0]
            L = math.dist(a, b) or 1.0
            nx, nz = -(b[1] - a[1]) / L, (b[0] - a[0]) / L
            if on_bridge(x, z) or not (ex0 < x < ex1 and ez0 < z < ez1):
                prev = None
                continue
            row = []
            for c in range(cols):
                t = c / (cols - 1) * 2 - 1
                qx, qz = x + nx * edge * t, z + nz * edge * t
                row.append(m.vert((qx, mesh_h(qx, qz) + lift, qz), uv=((t + 1) / 2, s)))
            if prev:
                for c in range(cols - 1):
                    p0, p1, r0, r1 = prev[c], prev[c + 1], row[c], row[c + 1]
                    m.idx += [p0, p1, r0, p1, r1, r0]
            prev = row
        # the worst step along the road
        for k in range(1, n + 1):
            pa, pb = T.at(poly, sl, sl[-1] * (k - 1) / n)[0], T.at(poly, sl, sl[-1] * k / n)[0]
            if on_bridge(*pa) or on_bridge(*pb):
                continue
            g = math.degrees(math.atan(abs(mesh_h(*pb) - mesh_h(*pa)) / max(1e-6, math.dist(pa, pb))))
            assert g < 40.0, "%s is %.1f deg steep at (%.1f, %.1f)" % (name, g, *pb)
    # the square: a disc in rings
    m = out["cobble"]
    cx, cz, r = T.SQUARE
    prev = [m.vert((cx, mesh_h(cx, cz) + 0.07, cz))]
    for ring in range(1, 13):
        rr = r * ring / 12
        row = [m.vert((cx + math.cos(a) * rr, mesh_h(cx + math.cos(a) * rr, cz + math.sin(a) * rr) + 0.07, cz + math.sin(a) * rr))
               for a in [k * math.tau / 48 for k in range(48)]]
        for k in range(48):
            k2 = (k + 1) % 48
            if ring == 1:
                m.idx += [prev[0], row[k2], row[k]]
            else:
                m.idx += [prev[k], prev[k2], row[k], prev[k2], row[k2], row[k]]
        prev = row
    for mm in out.values():
        for t in range(0, len(mm.idx), 3):
            a, b, d = (mm.pos[i] for i in mm.idx[t:t + 3])
            if (b[2] - a[2]) * (d[0] - a[0]) - (b[0] - a[0]) * (d[2] - a[2]) < 0:
                mm.idx[t + 1], mm.idx[t + 2] = mm.idx[t + 2], mm.idx[t + 1]
    return list(out.values())


# ================================================================ bridges (a6_bridge.gltf stretched along x and z)
def stretch_bridge(name, sx, sz):
    g = json.load(open(CUSTOM + "a6_bridge.gltf", encoding="utf-8"))
    blob = bytearray(open(CUSTOM + "a6_bridge.bin", "rb").read())
    done = set()
    for me in g["meshes"]:
        for pr in me["primitives"]:
            for key, n3 in (("POSITION", True), ("NORMAL", False)):
                ai = pr["attributes"][key]
                if ai in done:
                    continue
                done.add(ai)
                a = g["accessors"][ai]
                off = g["bufferViews"][a["bufferView"]]["byteOffset"]
                vals = []
                for k in range(a["count"]):
                    x, y, z = struct.unpack_from("<3f", blob, off + k * 12)
                    if key == "POSITION":
                        x, z = x * sx, z * sz
                    else:
                        x, z = x / sx, z / sz
                        L = math.sqrt(x * x + y * y + z * z) or 1.0
                        x, y, z = x / L, y / L, z / L
                    struct.pack_into("<3f", blob, off + k * 12, x, y, z)
                    vals.append(struct.unpack_from("<3f", blob, off + k * 12))
                if key == "POSITION":
                    a["min"] = [min(v[c] for v in vals) for c in range(3)]
                    a["max"] = [max(v[c] for v in vals) for c in range(3)]
    g["nodes"][g["scenes"][0]["nodes"][0]]["name"] = name
    g["materials"][0]["pbrMetallicRoughness"]["baseColorFactor"] = [0.33, 0.36, 0.36, 1.0]     # weathered, beside the kit's wood
    g["asset"]["generator"] = "tools/exterior/terrain_v2.py (a6_bridge stretched)"
    g["asset"]["extras"] = {"bin_md5": hashlib.md5(bytes(blob)).hexdigest()}
    g["buffers"] = [{"uri": name + ".bin", "byteLength": len(blob)}]
    open(CUSTOM + name + ".bin", "wb").write(bytes(blob))
    with open(CUSTOM + name + ".gltf", "w", encoding="utf-8", newline="\n") as f:
        json.dump(g, f, indent=1)
        f.write("\n")
    print("  %-22s x%.2f z%.2f" % (name, sx, sz))


# ================================================================ the farms
rng = random.Random(T.SEED + 7)
SOIL = (0.25, 0.165, 0.105)
WHEAT_LO, WHEAT_HI = (0.46, 0.34, 0.12), (0.86, 0.66, 0.26)


def jit(c, a):
    k = 1.0 + rng.uniform(-a, a)
    return (min(c[0] * k, 1.0), min(c[1] * k, 1.0), min(c[2] * k, 1.0), 1.0)


def rows_of(poly, angle, gap, inset):
    """Row segments [(ax, az, bx, bz)] across a polygon, at an angle, inset from its edge."""
    a = math.radians(angle)
    dx, dz = math.cos(a), math.sin(a)
    nx, nz = -dz, dx
    vs = [x * nx + z * nz for x, z in poly]
    out = []
    v = min(vs) + inset
    while v < max(vs) - inset:
        hits = []
        for (x1, z1), (x2, z2) in zip(poly, poly[1:] + poly[:1]):
            v1, v2 = x1 * nx + z1 * nz, x2 * nx + z2 * nz
            if (v1 > v) != (v2 > v):
                t = (v - v1) / (v2 - v1)
                hits.append((x1 + (x2 - x1) * t) * dx + (z1 + (z2 - z1) * t) * dz)
        hits.sort()
        for u0, u1 in zip(hits[::2], hits[1::2]):
            if u1 - u0 > 2 * inset + 1.0:
                u0, u1 = u0 + inset, u1 - inset
                out.append((dx * u0 + nx * v, dz * u0 + nz * v, dx * u1 + nx * v, dz * u1 + nz * v))
        v += gap
    return out


def build_fields():
    soil, crop = Mesh("farm_soil", "farm_soil"), Mesh("farm_crops", "farm_crops")
    for name, (poly, kind, angle, edge, gi, gt) in T.FIELDS.items():
        gap = {"wheat": 0.75, "cabbage": 1.15, "plough": 0.9}[kind]
        hump = {"wheat": 0.10, "cabbage": 0.20, "plough": 0.24}[kind]
        for ax, az, bx, bz in rows_of(poly, angle, gap, 1.0):
            L = math.hypot(bx - ax, bz - az)
            tx, tz = (bx - ax) / L, (bz - az) / L
            nx, nz = -tz, tx
            n = max(2, int(L / 0.6))
            prev = None
            for k in range(n + 1):
                s = L * k / n
                x, z = ax + tx * s, az + tz * s
                fade = min(1.0, s / 0.6, (L - s) / 0.6)
                row = []
                for off, up, shade in ((-0.5, 0.03, 0.72), (-0.22, 0.8, 1.0), (0.22, 0.8, 1.06), (0.5, 0.03, 0.72)):
                    qx, qz = x + nx * gap * off, z + nz * gap * off
                    y = mesh_h(qx, qz) + 0.035 + hump * up * fade * rng.uniform(0.8, 1.15)
                    c = jit(SOIL, 0.12)
                    sn = -0.35 if off < -0.3 or (off < 0) else 0.35
                    row.append(soil.vert((qx, y, qz), (nx * sn, 0.93, nz * sn), (off + 0.5, s), (c[0] * shade, c[1] * shade, c[2] * shade, 1.0)))
                if prev:
                    for c in range(3):
                        p0, p1, r0, r1 = prev[c], prev[c + 1], row[c], row[c + 1]
                        soil.idx += [p0, p1, r0, p1, r1, r0]
                prev = row
            if kind == "wheat":
                s = 0.3
                while s < L - 0.2:
                    x, z = ax + tx * s + rng.uniform(-0.08, 0.08), az + tz * s + rng.uniform(-0.08, 0.08)
                    y = mesh_h(x, z) + 0.06
                    tall = rng.uniform(0.62, 0.92)
                    for _ in range(6):
                        a = rng.uniform(0, math.tau)
                        r0 = rng.uniform(0.02, 0.16)
                        bxx, bzz = x + math.cos(a) * r0, z + math.sin(a) * r0
                        lean = rng.uniform(0.06, 0.22)
                        wx, wz = -math.sin(a) * 0.055, math.cos(a) * 0.055
                        tip = (bxx + math.cos(a) * lean, y + tall * rng.uniform(0.85, 1.1), bzz + math.sin(a) * lean)
                        ear = tuple(0.62 * tip[q] + 0.38 * (bxx, y, bzz)[q] for q in range(3))
                        lo, hi = jit(WHEAT_LO, 0.15), jit(WHEAT_HI, 0.12)
                        i0 = crop.vert((bxx, y, bzz), (0, 1, 0), (0, 0), lo)
                        i1 = crop.vert((ear[0] - wx, ear[1], ear[2] - wz), (0, 1, 0), (0, 0), hi)
                        i2 = crop.vert((ear[0] + wx, ear[1], ear[2] + wz), (0, 1, 0), (0, 0), hi)
                        i3 = crop.vert(tip, (0, 1, 0), (0, 0), hi)
                        crop.idx += [i0, i2, i1, i1, i2, i3]
                    s += 0.42
            elif kind == "cabbage":
                s = 0.5
                while s < L - 0.4:
                    x, z = ax + tx * s, az + tz * s
                    y = mesh_h(x, z) + 0.035 + hump * 0.8
                    r = rng.uniform(0.24, 0.36)
                    base_c = rng.choice(((0.30, 0.46, 0.20), (0.38, 0.52, 0.26), (0.36, 0.30, 0.42)))
                    seg = 7
                    top = crop.vert((x, y + r * 0.95, z), (0, 1, 0), (0, 0), jit(tuple(c * 1.15 for c in base_c), 0.08))
                    rings = []
                    for ring_y, ring_r, up, sh in ((0.62, 0.72, 0.6, 1.0), (0.18, 1.0, 0.2, 0.85), (0.10, 1.45, 0.8, 0.7)):
                        rr = []
                        for q in range(seg):
                            a = q * math.tau / seg + ring_y * 2.0
                            wob = rng.uniform(0.85, 1.15)
                            rr.append(crop.vert((x + math.cos(a) * r * ring_r * wob, y + r * ring_y, z + math.sin(a) * r * ring_r * wob),
                                                (math.cos(a) * 0.7, up, math.sin(a) * 0.7), (0, 0), jit(tuple(c * sh for c in base_c), 0.12)))
                        rings.append(rr)
                    for q in range(seg):
                        q2 = (q + 1) % seg
                        crop.idx += [top, rings[0][q2], rings[0][q]]
                        for u, w in ((0, 1), (1, 2)):
                            crop.idx += [rings[u][q], rings[u][q2], rings[w][q], rings[u][q2], rings[w][q2], rings[w][q]]
                    s += 0.95
    for t in range(0, len(soil.idx), 3):
        a, b, d = (soil.pos[i] for i in soil.idx[t:t + 3])
        if (b[2] - a[2]) * (d[0] - a[0]) - (b[0] - a[0]) * (d[2] - a[2]) < 0:
            soil.idx[t + 1], soil.idx[t + 2] = soil.idx[t + 2], soil.idx[t + 1]
    return soil, crop


def edge_runs(poly, gi, gt, gate=2.8):
    """The fenced runs [(ax, az, bx, bz)] round a polygon, the gate left open."""
    out = []
    n = len(poly)
    for i in range(n):
        (ax, az), (bx, bz) = poly[i], poly[(i + 1) % n]
        if i != gi:
            out.append((ax, az, bx, bz))
            continue
        L = math.hypot(bx - ax, bz - az)
        c = min(max(gt * L, gate / 2 + 0.6), L - gate / 2 - 0.6)
        for s0, s1 in ((0.0, c - gate / 2), (c + gate / 2, L)):
            if s1 - s0 > 0.4:
                out.append((ax + (bx - ax) * s0 / L, az + (bz - az) * s0 / L, ax + (bx - ax) * s1 / L, az + (bz - az) * s1 / L))
    return out


def prism(m, a, b, w0, w1, yb, yt, uvk, v0=0.0, v1=None, cap=True):
    """A wall piece from a to b ((x, z) each): widths at the bottom and the top, bottoms and tops per end."""
    L = math.hypot(b[0] - a[0], b[1] - a[1])
    tx, tz = (b[0] - a[0]) / L, (b[1] - a[1]) / L
    nx, nz = -tz, tx
    P = {}
    for e, (x, z) in (("a", a), ("b", b)):
        i = 0 if e == "a" else 1
        for side in (-1, 1):
            P[e, side, 0] = (x + nx * w0 / 2 * side, yb[i], z + nz * w0 / 2 * side)
            P[e, side, 1] = (x + nx * w1 / 2 * side, yt[i], z + nz * w1 / 2 * side)
    u0, u1 = 0.0, L * uvk
    hgt = (yt[0] - yb[0]) * uvk if v1 is None else v1
    m.face([P["a", 1, 0], P["b", 1, 0], P["b", 1, 1], P["a", 1, 1]], [(u0, hgt), (u1, hgt), (u1, v0), (u0, v0)])
    m.face([P["b", -1, 0], P["a", -1, 0], P["a", -1, 1], P["b", -1, 1]], [(u0, hgt), (u1, hgt), (u1, v0), (u0, v0)])
    m.face([P["a", 1, 1], P["b", 1, 1], P["b", -1, 1], P["a", -1, 1]], [(u0, v0 + w1 * uvk), (u1, v0 + w1 * uvk), (u1, v0), (u0, v0)])
    if cap:
        m.face([P["b", 1, 0], P["b", -1, 0], P["b", -1, 1], P["b", 1, 1]], [(0, hgt), (w0 * uvk, hgt), (w0 * uvk, v0), (0, v0)])
        m.face([P["a", -1, 0], P["a", 1, 0], P["a", 1, 1], P["a", -1, 1]], [(0, hgt), (w0 * uvk, hgt), (w0 * uvk, v0), (0, v0)])


HEDGE = ((0.20, 0.31, 0.13), (0.24, 0.36, 0.15), (0.17, 0.27, 0.13))


def build_hedge(m, rg, ax, az, bx, bz):
    """A clipped hedge: leafy lumps shoulder to shoulder."""
    L = math.hypot(bx - ax, bz - az)
    n = max(1, int(round(L / 0.62)))
    for k in range(n):
        t = (k + 0.5) / n
        x, z = ax + (bx - ax) * t + rg.uniform(-0.1, 0.1), az + (bz - az) * t + rg.uniform(-0.1, 0.1)
        y = mesh_h(x, z) - 0.1
        tall, wide = rg.uniform(0.95, 1.2), rg.uniform(0.46, 0.56)
        base_c = rg.choice(HEDGE)
        seg, rings = 7, []
        turn = rg.uniform(0, math.tau)
        for hy, hr, up, sh in ((0.0, 0.85, -0.1, 0.55), (0.45, 1.06, 0.1, 0.85), (0.82, 0.86, 0.6, 1.1)):
            rr = []
            for q in range(seg):
                a = turn + q * math.tau / seg
                w = rg.uniform(0.84, 1.14)
                rr.append(m.vert((x + math.cos(a) * wide * hr * w, y + tall * (hy + (rg.uniform(-0.05, 0.05) if hy else 0.0)), z + math.sin(a) * wide * hr * w),
                                 (math.cos(a) * 0.8, 0.25 + up, math.sin(a) * 0.8), (0.0, 0.0), jit(tuple(c * sh for c in base_c), 0.14)))
            rings.append(rr)
        top = m.vert((x, y + tall, z), (0.0, 1.0, 0.0), (0.0, 0.0), jit(tuple(c * 1.2 for c in base_c), 0.1))
        for q in range(seg):
            q2 = (q + 1) % seg
            m.idx += [top, rings[2][q2], rings[2][q]]
            for u, w in ((2, 1), (1, 0)):
                m.idx += [rings[u][q], rings[u][q2], rings[w][q], rings[u][q2], rings[w][q2], rings[w][q]]


def build_edges():
    walls, fences = Mesh("farm_walls", "MI_UnevenBrick"), Mesh("farm_fences", "MI_WoodTrim")
    hedges = Mesh("farm_hedges", "farm_crops")
    col = Mesh("farm_edges_col-colonly")
    rng2 = random.Random(T.SEED + 8)
    everything = [(f[0], f[3], f[4], f[5]) for f in T.FIELDS.values()] + [(p[0], p[1], p[2], p[3]) for p in T.PASTURES.values()]
    for poly, edge, gi, gt in everything:
        if edge == "hedge":
            for ax, az, bx, bz in edge_runs(poly, gi, gt, 3.2):
                build_hedge(hedges, rng2, ax, az, bx, bz)
                n = max(1, int(round(math.hypot(bx - ax, bz - az) / 2.0)))
                pts = [(ax + (bx - ax) * k / n, az + (bz - az) * k / n) for k in range(n + 1)]
                ys = [mesh_h(x, z) for x, z in pts]
                for k in range(n):
                    prism(col, pts[k], pts[k + 1], 0.9, 0.9, (ys[k] - 0.3, ys[k + 1] - 0.3), (ys[k] + 1.1, ys[k + 1] + 1.1), 1.0)
            continue
        for ax, az, bx, bz in edge_runs(poly, gi, gt):
            L = math.hypot(bx - ax, bz - az)
            n = max(1, int(round(L / (1.4 if edge == "wall" else 2.1))))
            pts = [(ax + (bx - ax) * k / n, az + (bz - az) * k / n) for k in range(n + 1)]
            ys = [min(mesh_h(x + dx, z + dz) for dx in (-0.25, 0.25) for dz in (-0.25, 0.25)) for x, z in pts]
            tops = [y + (0.85 + rng2.uniform(-0.10, 0.12) if edge == "wall" else 1.0) for y in ys]
            for k in range(n):
                prism(col, pts[k], pts[k + 1], 0.5, 0.5, (ys[k] - 0.3, ys[k + 1] - 0.3), (ys[k] + 1.1, ys[k + 1] + 1.1), 1.0)
                if edge == "wall":
                    prism(walls, pts[k], pts[k + 1], 0.62, 0.46, (ys[k] - 0.15, ys[k + 1] - 0.15), (tops[k], tops[k + 1]), 0.5,
                          cap=k in (0, n - 1))
                else:
                    for rail in (0.42, 0.82):
                        prism(fences, pts[k], pts[k + 1], 0.07, 0.07,
                              (ys[k] + rail - 0.06 + rng2.uniform(-0.03, 0.03), ys[k + 1] + rail - 0.06 + rng2.uniform(-0.03, 0.03)),
                              (ys[k] + rail + 0.07, ys[k + 1] + rail + 0.07), 0.5, 0.02, 0.10, cap=False)
            if edge == "fence":
                for (x, z), y in zip(pts, ys):
                    r = 0.085
                    prism(fences, (x - r, z), (x + r, z), 2 * r, 2 * r * 0.85, (y - 0.15, y - 0.15),
                          (y + 1.08 + rng2.uniform(-0.06, 0.08),) * 2, 0.5, 0.02, 0.30)
    return walls, fences, hedges, col


# ================================================================ the fixture (1 m grid, bilinear: the tests' ground)
def write_fixture():
    nx, nz = int(round(ex1 - ex0)) + 1, int(round(ez1 - ez0)) + 1
    heights = [[round(mesh_h(ex0 + i, ez0 + j), 3) + 0.0 for i in range(nx)] for j in range(nz)]
    road = T.ROAD_S["tavern_road"]
    path = [[round(x, 3), round(z, 3)] for x, z in road[::4]] + [[round(v, 3) for v in road[-1]]]
    stream = [[float(z), round(T.stream_x(z), 4), round(T.river_half(z), 3)] for z in range(int(ez0), int(ez1) + 1)]
    d = {"_comment": "Town v2: exterior terrain heights (row = z, col = x), the tavern road, the river's centre line and "
                     "the bridge, written by tools/exterior/terrain_v2.py with a6_exterior_terrain.gltf. Regenerate together.",
         "x0": ex0, "z0": ez0, "step": 1.0, "nx": nx, "nz": nz, "heights": heights, "play": list(T.PLAY), "path": path,
         "path_half": 1.6, "stream": stream, "stream_half": 4.4, "bridge": T.BRIDGE, "mill_bridge": T.MILLBRIDGE, "square": list(T.SQUARE),
         "fields": [[list(p) for p in f[0]] for f in T.FIELDS.values()]}
    with open(FIXTURE, "w", encoding="utf-8", newline="\n") as f:
        json.dump(d, f, separators=(",", ":"))
        f.write("\n")
    print("  fixture %d x %d" % (nx, nz))


if __name__ == "__main__":
    print("terrain grid %d x %d" % (NX, NZ))
    grass = plain((0.28, 0.37, 0.19))
    ter, colm = build_terrain("terrain", "grass"), build_terrain("terrain_col-colonly", None)
    write_gltf("a6_exterior_terrain", [ter, colm, build_water(), build_falls()],
               {"grass": grass, "water": plain((0.14, 0.28, 0.34), 0.15, True)})
    write_gltf("a6_town_streets", build_roads(), {"cobble": plain((0.42, 0.38, 0.34)), "dirt": plain((0.34, 0.26, 0.18))})
    stretch_bridge("a6_bridge_main", (T.BRIDGE["x1"] - T.BRIDGE["x0"]) / 6.0, T.BRIDGE["width"] / 2.6)
    soil, crop = build_fields()
    walls, fences, hedges, col = build_edges()
    vc = {"pbrMetallicRoughness": {"metallicFactor": 0.0, "roughnessFactor": 1.0}}
    brick = {"pbrMetallicRoughness": {"baseColorTexture": {"tex": TEX + "T_UnevenBrick_BaseColor.png"}, "metallicFactor": 0.0, "roughnessFactor": 1.0},
             "normalTexture": {"tex": TEX + "T_UnevenBrick_Normal.png"}}
    wood = {"pbrMetallicRoughness": {"baseColorTexture": {"tex": TEX + "T_WoodTrim_BaseColor.png"}, "metallicFactor": 0.0, "roughnessFactor": 1.0},
            "doubleSided": True}
    write_gltf("a6_farm_fields", [soil, crop, walls, fences, hedges, col],
               {"farm_soil": vc, "farm_crops": dict(vc, doubleSided=True), "MI_UnevenBrick": brick, "MI_WoodTrim": wood})
    write_fixture()
