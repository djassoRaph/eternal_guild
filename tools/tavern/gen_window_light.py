"""The hall's window light: its textures and the nodes of MainTavern's Environment/WindowLights.

  python tools/tavern/gen_window_light.py            (from the repo root; rewrites the block in scenes/MainTavern.tscn)

Each window gets a leaded pane (dark glass plus a glow card), soft shafts and a window-shaped patch on the floor. One sun
(SUN, below) lights every window, so all the shafts are parallel. The cards are sheared 1x1 quads: a card's X axis runs along
the pane, its Y axis back up the sun's ray. TavernLighting drives them (groups tavern_window, tavern_window_card).
"""
import os
import re
import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "assets", "environment", "window_light")
SCENE = os.path.join(ROOT, "scenes", "MainTavern.tscn")
ENV = "SubViewportContainer/SubViewport/TavernNavigation/Environment"
NAME = "WindowLights"

SUN = np.array([1.15, -1.0, 0.80])      # the light's way per metre of drop (from the north-west, over the stairs)
PANE_W, PANE_LO, PANE_HI = 0.9, 1.8, 2.9
FLOOR = 0.7                             # the dais, under every window of the hall
SHAFTS = [(2.80, 0.095), (2.35, 0.095), (1.90, 0.095)]      # height on the pane, base_alpha
GLOW, PATCH = 0.72, 0.16
SPOT = dict(energy=4.2, angle=42.0, back=1.2)
WINDOWS = [("NorthWest", (-2.0, -19.32), (0, 0, 1), (1, 0, 0)), ("NorthEast", (8.0, -19.32), (0, 0, 1), (1, 0, 0)),
           ("WestFar", (-5.0, -16.21), (1, 0, 0), (0, 0, -1))]
# West_8's window is not here: the stage's curtain hangs in front of it


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def lattice(w, h, cols=2, rows=3, lead=0.05):
    """1 on the glass, 0 on the leads and the frame's edge (lead in pane widths)."""
    u = (np.arange(w) + 0.5) / w
    v = (np.arange(h) + 0.5) / h
    du = np.abs(((u * cols + 0.5) % 1.0) - 0.5) / cols
    dv = np.abs(((v * rows + 0.5) % 1.0) - 0.5) / rows * (h / w)
    return (np.minimum(du[None, :], dv[:, None]) > lead / 2).astype(float)


WARM = np.array([1.0, 0.91, 0.74])       # on top of the phase's window colour


def save(name, alpha, rgb=None):
    a = np.clip(alpha, 0, 1)
    im = np.dstack([np.broadcast_to(WARM if rgb is None else rgb, a.shape + (3,)), a])
    Image.fromarray((im * 255 + 0.5).astype("uint8"), "RGBA").save(os.path.join(OUT, name + ".png"))


def textures():
    os.makedirs(OUT, exist_ok=True)
    rng = np.random.default_rng(11)
    w, h = 128, 160
    g = lattice(w, h)
    glass = np.where(g[..., None] > 0, np.array([0.055, 0.065, 0.095]), np.array([0.012, 0.011, 0.012]))
    save("window_glass", np.ones((h, w)), glass)
    tint = np.kron(rng.uniform(0.82, 1.0, (3, 2)), np.ones((h // 3 + 1, w // 2)))[:h, :w]
    v = ((np.arange(h) + 0.5) / h)[:, None]
    glow = np.asarray(Image.fromarray((g * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(0.8)), float) / 255
    save("window_glow", glow * tint * (1.0 - 0.45 * v))
    # the shaft: soft sides, a faint lead down the middle, fades in at the pane and out at the floor
    w, h = 64, 256
    u = ((np.arange(w) + 0.5) / w)[None, :]
    v = ((np.arange(h) + 0.5) / h)[:, None]
    side = np.sin(np.pi * u) ** 2
    lead = 1.0 - 0.22 * np.exp(-((u - 0.5) / 0.05) ** 2)
    along = smooth(0.0, 0.10, v) * (1.0 - smooth(0.12, 1.0, v)) ** 0.8
    save("window_shaft", side * lead * along)
    # the patch on the floor: the panes' shape, blurred, with a wide faint halo (the quad is 1.5 x the pane's shadow)
    n = 192
    inner = int(n / 1.5)
    p = np.zeros((n, n))
    o = (n - inner) // 2
    p[o:o + inner, o:o + inner] = lattice(inner, inner, lead=0.075)
    img = Image.fromarray((p * 255).astype("uint8"))
    core = np.asarray(img.filter(ImageFilter.GaussianBlur(5)), float) / 255
    halo = np.asarray(img.filter(ImageFilter.GaussianBlur(20)), float) / 255
    edge = np.sin(np.pi * (np.arange(n) + 0.5) / n)
    edge = np.clip(edge * 4, 0, 1)
    save("window_patch", (0.78 * core + 0.22 * halo) * edge[None, :] * edge[:, None])


def num(x):
    s = "%.5f" % x
    s = s.rstrip("0").rstrip(".") if "." in s else s
    return "0" if s in ("-0", "") else s


def xform(x, y, z, o):
    return "Transform3D(%s)" % ", ".join(num(v) for v in [x[0], y[0], z[0], x[1], y[1], z[1], x[2], y[2], z[2], o[0], o[1], o[2]])


def unit(v):
    return v / np.linalg.norm(v)


def node(name, kind, tr, groups="", **props):
    out = ['[node name="%s" type="%s" parent="%s/%s"%s]' % (name, kind, ENV, NAME, ' groups=["%s"]' % groups if groups else ""),
           "transform = " + tr]
    out += ["%s = %s" % (k.replace("__", "/"), v) for k, v in props.items()]
    return "\n".join(out) + "\n"


def card(name, tr, mat, alpha):
    return node(name, "MeshInstance3D", tr, "tavern_window_card", visible="false", cast_shadow="0",
                mesh='SubResource("QuadMesh_winlight")', surface_material_override__0='SubResource("StandardMaterial3D_winlight_%s")' % mat,
                metadata__base_alpha=num(alpha))


def block():
    up = np.array([0.0, 1.0, 0.0])
    ray = unit(SUN)
    nodes = ['[node name="%s" type="Node3D" parent="%s"]\n' % (NAME, ENV)]
    for name, (x, z), n, a in WINDOWS:
        n, a = np.array(n, float), np.array(a, float)
        mid = (PANE_LO + PANE_HI) / 2
        c = np.array([x, mid, z])
        h = PANE_HI - PANE_LO
        nodes.append(node("Glass" + name, "MeshInstance3D", xform(a * PANE_W, up * h, n, c + n * 0.045), cast_shadow="0",
                          mesh='SubResource("QuadMesh_winlight")',
                          surface_material_override__0='SubResource("StandardMaterial3D_winlight_glass")'))
        nodes.append(card("Glow" + name, xform(a * PANE_W, up * h, n, c + n * 0.06), "glow", GLOW))
        for i, (sy, al) in enumerate(SHAFTS):
            start = np.array([x, sy, z]) + n * 0.2
            end = start + SUN * (sy - FLOOR - 0.03)
            y = start - end
            nodes.append(card("Shaft%s%d" % (name, i + 1), xform(a * PANE_W * 1.35, y, unit(np.cross(a, y)), (start + end) / 2), "shaft", al))
        # the pane's shadow on the floor, 1.5 x for the texture's soft border
        src = c + n * 0.2
        hit = src + SUN * (mid - FLOOR - 0.02)
        y = (np.array([0, h, 0]) + SUN * h) * 1.5        # up the pane = further along the floor
        nodes.append(card("Patch" + name, xform(a * PANE_W * 1.5, y, up, hit), "patch", PATCH))
        zax = -ray                                        # a SpotLight3D shines down its -Z
        xax = unit(np.cross(up, zax))
        nodes.append(node("Window" + name, "SpotLight3D", xform(xax, np.cross(zax, xax), zax, src - ray * SPOT["back"]), "tavern_window",
                          visible="false", light_color="Color(1, 0.95, 0.85, 1)", light_energy=num(SPOT["energy"]), spot_range="8.0",
                          spot_attenuation="0.6", spot_angle=num(SPOT["angle"]), spot_angle_attenuation="3.0",
                          metadata__base_energy=num(SPOT["energy"])))
    return "\n".join(nodes)


def subs():
    out = ['[sub_resource type="QuadMesh" id="QuadMesh_winlight"]\n']
    for m in ("glow", "shaft", "patch"):
        out.append("\n".join(['[sub_resource type="StandardMaterial3D" id="StandardMaterial3D_winlight_%s"]' % m, "render_priority = 1",
                              "transparency = 1", "blend_mode = 1", "cull_mode = 2", "shading_mode = 0", "albedo_color = Color(1, 0.95, 0.85, 0.35)",
                              'albedo_texture = ExtResource("winlight_%s")' % m, "texture_repeat = false"]) + "\n")
    out.append("\n".join(['[sub_resource type="StandardMaterial3D" id="StandardMaterial3D_winlight_glass"]', "cull_mode = 2", "shading_mode = 0",
                          'albedo_texture = ExtResource("winlight_glass")', "texture_repeat = false"]) + "\n")
    return "\n".join(out)


def scene():
    s = open(SCENE, encoding="utf-8", newline="").read()
    assert "\r" not in s
    parts = re.split(r"(?m)^(?=\[)", s)
    keep = []
    for p in parts:
        if "s2523_shaft" in p.split("\n")[0] or "_winlight" in p.split("\n")[0] or 'id="winlight_' in p.split("\n")[0]:
            continue
        if re.match(r'\[node name="[^"]*"[^\]]*parent="%s/%s"' % (re.escape(ENV), NAME), p):
            continue
        keep.append(p)
    out, done_ext, done_sub = [], False, False
    for p in keep:
        if p.startswith('[node name="%s"' % NAME):
            out.append(block() + "\n")
            continue
        if not done_ext and p.startswith("[sub_resource"):
            for m in ("glass", "glow", "shaft", "patch"):
                out.append('[ext_resource type="Texture2D" path="res://assets/environment/window_light/window_%s.png" id="winlight_%s"]\n' % (m, m))
            out.append("\n")
            out.append(subs() + "\n")
            done_ext = True
        out.append(p)
    new = "".join(out)
    new = re.sub(r"(\[ext_resource[^\n]*\n)\n+(?=\[ext_resource)", r"\1", new)
    n = new.count("[ext_resource") + new.count("[sub_resource") + 1
    new = re.sub(r"load_steps=\d+", "load_steps=%d" % n, new, count=1)
    open(SCENE, "w", encoding="utf-8", newline="").write(new)
    print("scene written:", block().count("[node "), "nodes")


if __name__ == "__main__":
    textures()
    scene()
