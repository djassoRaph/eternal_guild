"""A small glTF writer for the town's generated pieces: Mesh (flat or smooth faces, vertex colours), write_gltf(), plain().

Used by terrain_v2.py (the ground, the roads, the farms, the terrace) and build_town_pieces.py (the trees, reeds, stones
and yard pieces). Pure Python. Each glTF carries its .bin's md5 in asset.extras: Godot re-imports a .gltf only when its
text changes. Colours are given in sRGB and written linear.
"""
import hashlib
import json
import math
import os
import struct

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")).replace("\\", "/") + "/"
CUSTOM = ROOT + "assets/environment/custom/"


class Mesh:
    def __init__(self, name, material=None):
        self.name, self.material = name, material
        self.pos, self.nrm, self.uv, self.col, self.idx = [], [], [], [], []
        self.masks = False                                     # True: col holds plain numbers (masks), written as they are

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
            at["COLOR_0"] = acc([tuple(max(c, 0.0) ** (1.0 if m.masks else 2.2) for c in q[:3]) + (1.0,) for q in m.col], 4, "VEC4")
        iv = view(struct.pack("<%dI" % len(m.idx), *m.idx), 34963)
        g["accessors"].append({"bufferView": iv, "componentType": 5125, "count": len(m.idx), "type": "SCALAR"})
        prim = {"attributes": at, "indices": len(g["accessors"]) - 1}
        if m.material:
            prim["material"] = mat_i[m.material]
        g["nodes"].append({"name": m.name, "mesh": len(g["meshes"])})
        g["meshes"].append({"name": m.name, "primitives": [prim]})
    g["buffers"] = [{"uri": os.path.basename(name) + ".bin", "byteLength": len(blob)}]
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
