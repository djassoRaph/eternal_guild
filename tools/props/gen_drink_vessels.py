"""Story 28.1 (AC 6, PT-11): the hired's own vessels, written straight to glTF (no Blender needed).

    python tools/props/gen_drink_vessels.py

Writes into assets/environment/custom/, each a .gltf and a .bin, full and empty:
    h1_mead_horn_*    a small horn cup, no handle (mead)
    h1_cider_mug_*    a stoneware mug with a handle (cider)

Built as H1's beer tankard is: one mesh, one surface, the KayKit colour atlas (hexagons_medieval.png beside them, a
vertex's UV is the middle of its colour's swatch), double-sided, under 400 triangles, the tankard's height, and the
tankard's frame: +Y up, the hand at the origin. The mug's body stands 0.10 m to -X of the hand, on its handle, as the
tankard's does; the horn has no handle, so it stands in the hand. DRAFT shapes and colours.
After a change: let Godot import them (open the editor once, or run it with --headless --import).
"""
import json
import math
import os
import struct

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "environment", "custom")
SEGMENTS = 12

# Atlas swatches (u, v), sampled from hexagons_medieval.png.
IVORY = (0.6875, 0.56)
HORN_TIP = (0.6875, 0.72)
HORN_BAND = (0.9375, 0.45)
STONE = (0.8125, 0.31)
STONE_GLAZE = (0.9375, 0.34)
MEAD = (0.4375, 0.35)
CIDER = (0.3125, 0.79)
INSIDE = (0.0625, 0.12)


class Mesh:
    def __init__(self):
        self.pos, self.nrm, self.uv, self.idx = [], [], [], []

    def vert(self, p, n, uv):
        length = math.sqrt(sum(c * c for c in n)) or 1.0
        self.pos.append(tuple(p))
        self.nrm.append(tuple(c / length for c in n))
        self.uv.append(tuple(uv))
        return len(self.pos) - 1

    def band(self, cx, r0, y0, r1, y1, uv, inward=False):
        """A ring of the lathe between two heights, its own vertices (one colour), smooth round the axis."""
        slope = (r0 - r1) / max(abs(y1 - y0), 1e-6)
        first = len(self.pos)
        for i in range(SEGMENTS):
            a = 2.0 * math.pi * i / SEGMENTS
            s, c = math.sin(a), math.cos(a)
            sign = -1.0 if inward else 1.0
            n = (sign * s, sign * slope, sign * c)
            self.vert((cx + s * r0, y0, c * r0), n, uv)
            self.vert((cx + s * r1, y1, c * r1), n, uv)
        for i in range(SEGMENTS):
            a, b = first + 2 * i, first + 2 * ((i + 1) % SEGMENTS)
            self.idx += [a, b, a + 1, b, b + 1, a + 1]

    def ring(self, cx, y, r_in, r_out, uv):
        """A flat ring facing up (the rim)."""
        first = len(self.pos)
        for i in range(SEGMENTS):
            a = 2.0 * math.pi * i / SEGMENTS
            s, c = math.sin(a), math.cos(a)
            self.vert((cx + s * r_in, y, c * r_in), (0, 1, 0), uv)
            self.vert((cx + s * r_out, y, c * r_out), (0, 1, 0), uv)
        for i in range(SEGMENTS):
            a, b = first + 2 * i, first + 2 * ((i + 1) % SEGMENTS)
            self.idx += [a, a + 1, b, b, a + 1, b + 1]

    def disc(self, cx, y, r, uv, up=True):
        """A flat disc (the base, the drink's surface, the bottom seen from inside)."""
        n = (0, 1, 0) if up else (0, -1, 0)
        centre = self.vert((cx, y, 0), n, uv)
        first = len(self.pos)
        for i in range(SEGMENTS):
            a = 2.0 * math.pi * i / SEGMENTS
            self.vert((cx + math.sin(a) * r, y, math.cos(a) * r), n, uv)
        for i in range(SEGMENTS):
            a, b = first + i, first + (i + 1) % SEGMENTS
            self.idx += [centre, a, b] if up else [centre, b, a]

    def strip(self, points, half_width, uv):
        """A flat strap along `points` (x, y), `half_width` to either side in Z: the handle. Seen from both sides."""
        first = len(self.pos)
        for i, (x, y) in enumerate(points):
            px, py = points[max(i - 1, 0)]
            nx, ny = points[min(i + 1, len(points) - 1)]
            tx, ty = nx - px, ny - py
            n = (ty, -tx, 0.0)
            self.vert((x, y, -half_width), n, uv)
            self.vert((x, y, half_width), n, uv)
        for i in range(len(points) - 1):
            a = first + 2 * i
            self.idx += [a, a + 1, a + 2, a + 1, a + 3, a + 2]

    def triangles(self):
        return len(self.idx) // 3

    def write(self, name):
        pos = b"".join(struct.pack("<3f", *p) for p in self.pos)
        nrm = b"".join(struct.pack("<3f", *n) for n in self.nrm)
        uv = b"".join(struct.pack("<2f", *t) for t in self.uv)
        idx = b"".join(struct.pack("<H", i) for i in self.idx)
        idx += b"\x00" * (-len(idx) % 4)
        blob = pos + nrm + uv + idx
        views, offset = [], 0
        for part, target in [(pos, 34962), (nrm, 34962), (uv, 34962), (idx, 34963)]:
            views.append({"buffer": 0, "byteLength": len(part), "byteOffset": offset, "target": target})
            offset += len(part)
        views[3]["byteLength"] = len(self.idx) * 2
        count = len(self.pos)
        doc = {
            "asset": {"generator": "tools/props/gen_drink_vessels.py (Story 28.1)", "version": "2.0"},
            "scene": 0,
            "scenes": [{"name": "Scene", "nodes": [1]}],
            "nodes": [{"mesh": 0, "name": name + "_mesh"}, {"children": [0], "name": name}],
            "materials": [{"doubleSided": True, "name": "kaykit_atlas_mat",
                           "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0}}],
            "meshes": [{"name": name + "_mesh", "primitives": [
                {"attributes": {"POSITION": 0, "NORMAL": 1, "TEXCOORD_0": 2}, "indices": 3, "material": 0}]}],
            "textures": [{"sampler": 0, "source": 0}],
            "images": [{"mimeType": "image/png", "name": "hexagons_medieval", "uri": "hexagons_medieval.png"}],
            "accessors": [
                {"bufferView": 0, "componentType": 5126, "count": count, "type": "VEC3",
                 "min": [min(p[k] for p in self.pos) for k in range(3)],
                 "max": [max(p[k] for p in self.pos) for k in range(3)]},
                {"bufferView": 1, "componentType": 5126, "count": count, "type": "VEC3"},
                {"bufferView": 2, "componentType": 5126, "count": count, "type": "VEC2"},
                {"bufferView": 3, "componentType": 5123, "count": len(self.idx), "type": "SCALAR"},
            ],
            "bufferViews": views,
            "samplers": [{"magFilter": 9728, "minFilter": 9984}],
            "buffers": [{"byteLength": len(blob), "uri": name + ".bin"}],
        }
        with open(os.path.join(OUT, name + ".bin"), "wb") as f:
            f.write(blob)
        with open(os.path.join(OUT, name + ".gltf"), "w", encoding="utf-8", newline="\n") as f:
            json.dump(doc, f, indent="\t")
            f.write("\n")
        print("%-22s %3d triangles, %3d vertices, y %.3f to %.3f" % (
            name, self.triangles(), count, min(p[1] for p in self.pos), max(p[1] for p in self.pos)))
        assert self.triangles() <= 400, name


def inside(m, cx, rim_y, rim_r, floor_y, floor_r, full, drink):
    """The rim, then either the drink near the top (full) or the wall down to a dark bottom (empty)."""
    if full:
        m.disc(cx, rim_y - 0.012, rim_r, drink)
    else:
        m.band(cx, floor_r, floor_y, rim_r, rim_y, INSIDE, inward=True)
        m.disc(cx, floor_y, floor_r, INSIDE)


def mead_horn(full):
    """A cup cut from a horn: narrow and darker at the foot, ivory above, a dark band under the rim. No handle."""
    m = Mesh()
    cx = -0.03
    m.disc(cx, -0.085, 0.026, HORN_TIP, up=False)
    m.band(cx, 0.026, -0.085, 0.034, -0.03, HORN_TIP)
    m.band(cx, 0.034, -0.03, 0.043, 0.055, IVORY)
    m.band(cx, 0.044, 0.055, 0.047, 0.08, HORN_BAND)
    m.ring(cx, 0.08, 0.041, 0.047, HORN_BAND)
    inside(m, cx, 0.08, 0.041, -0.07, 0.024, full, MEAD)
    return m


def cider_mug(full):
    """A stoneware mug: a slight belly, a darker glaze over the top third, a strap handle the hand holds."""
    m = Mesh()
    cx = -0.10
    m.disc(cx, -0.085, 0.046, STONE, up=False)
    m.band(cx, 0.046, -0.085, 0.054, -0.02, STONE)
    m.band(cx, 0.054, -0.02, 0.052, 0.025, STONE)
    m.band(cx, 0.052, 0.025, 0.048, 0.075, STONE_GLAZE)
    m.ring(cx, 0.075, 0.041, 0.048, STONE_GLAZE)
    inside(m, cx, 0.075, 0.041, -0.07, 0.042, full, CIDER)
    m.strip([(-0.05, 0.05), (-0.02, 0.055), (0.0, 0.035), (0.004, 0.0), (0.0, -0.03), (-0.02, -0.048), (-0.048, -0.045)],
            0.011, STONE)
    return m


if __name__ == "__main__":
    for name, make in [("h1_mead_horn", mead_horn), ("h1_cider_mug", cider_mug)]:
        for full in (True, False):
            make(full).write("%s_%s" % (name, "full" if full else "empty"))
