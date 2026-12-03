# Перерисовывает dmitrovka_map.png по dmitrovka_winter.glb (запуск: python3 tools/render_map.py, нужны numpy и Pillow).
# Границы X0..Z1 и PXM должны совпадать с MAP_X0, MAP_Z0, PX_PER_M в map_view.gd.
import glb, numpy as np, re, json, os
HERE = os.path.dirname(os.path.abspath(__file__))
from PIL import Image, ImageDraw, ImageFilter

SRC = os.path.join(HERE, "..", "dmitrovka_winter.glb")
X0, X1, Z0, Z1 = -290.0, 300.0, -490.0, 380.0      # границы карты, м (мир Godot: x вправо, z вниз = на юг)
PXM = 2                                               # итоговых пикселей на метр
SS = 2                                                # суперсэмплинг
S = PXM * SS
W, H = int((X1 - X0) * S), int((Z1 - Z0) * S)

j, b = glb.load(SRC)
Wm, parent = glb.world_matrices(j)
nodes = j["nodes"]
def base(n): return re.sub(r"[\._]?\d+$", "", n)

def px(v):   # (N,3) мировых -> (N,2) пиксели
    return np.c_[(v[:, 0] - X0) * S, (v[:, 2] - Z0) * S]

img = Image.new("RGBA", (W, H), (226, 234, 243, 255))
d = ImageDraw.Draw(img, "RGBA")

def fill_mesh(i, col, outline=None):
    v, tri = glb.mesh_world_verts(j, b, i, Wm)
    p = px(v)
    for t in tri:
        pts = [tuple(p[k]) for k in t]
        d.polygon(pts, fill=col)

def mesh_idx(prefix):
    return [i for i, n in enumerate(nodes) if "mesh" in n and base(n.get("name", "")) == prefix]

# тропинки и огороды — едва заметный тон
for i in mesh_idx("path"): fill_mesh(i, (205, 215, 228, 255))
# пруд
for nm, col in (("PondMud", (150, 160, 170, 255)), ("PondWater", (150, 190, 226, 255))):
    for i in mesh_idx(nm): fill_mesh(i, col)

# деревья — точки (зима: лиственные приглушённые, ели тёмные)
TREE = {"pine": ((52, 98, 78, 200), 3.2), "pine_lo": ((52, 98, 78, 200), 3.2),
        "oak": ((126, 138, 120, 170), 3.6), "oak_lo": ((126, 138, 120, 170), 3.6),
        "walnut": ((126, 138, 120, 170), 3.4), "willow": ((140, 150, 126, 170), 3.4),
        "acacia": ((130, 140, 122, 160), 2.6), "acacia_lo": ((130, 140, 122, 160), 2.6),
        "poplar": ((112, 128, 116, 170), 2.2), "poplar_lo": ((112, 128, 116, 170), 2.2),
        "birch": ((172, 176, 168, 190), 2.0), "apple": ((150, 158, 140, 150), 2.0)}
trees = 0
for i, n in enumerate(nodes):
    k = base(n.get("name", ""))
    if k in TREE and "mesh" in n:
        v, _ = glb.mesh_world_verts(j, b, i, Wm)
        c = (v.min(0) + v.max(0)) / 2
        if not (X0 - 10 < c[0] < X1 + 10 and Z0 - 10 < c[2] < Z1 + 10): continue
        col, r = TREE[k]
        cx, cy = (c[0] - X0) * S, (c[2] - Z0) * S
        rr = r * S
        d.ellipse((cx - rr, cy - rr, cx + rr, cy + rr), fill=col)
        trees += 1
print("trees drawn", trees)

# дороги
for i in mesh_idx("ShoulderE") + mesh_idx("ShoulderW"): fill_mesh(i, (170, 180, 192, 255))
for i in mesh_idx("Asphalt"): fill_mesh(i, (84, 94, 106, 255))
for k in "ABCDEFG":
    for i in mesh_idx("Street_" + k): fill_mesh(i, (160, 168, 178, 255))
for i in mesh_idx("RoadLines"): fill_mesh(i, (238, 214, 120, 255))

# постройки
def draw_group(prefix, fill, edge):
    for i in mesh_idx(prefix):
        v, tri = glb.mesh_world_verts(j, b, i, Wm)
        p = px(v)
        for t in tri:
            d.polygon([tuple(p[k]) for k in t], fill=fill)
for pre, fill, edge in (("shed", (186, 170, 150, 255), None), ("barn", (176, 158, 136, 255), None),
                        ("toilet", (160, 146, 130, 255), None), ("well", (110, 130, 150, 255), None),
                        ("woodpile", (150, 120, 90, 255), None), ("hay", (206, 186, 110, 255), None),
                        ("busstop", (52, 120, 190, 255), None)):
    draw_group(pre, fill, edge)
draw_group("house", (170, 128, 104, 255), None)

# контур у домов: чуть тёмная кайма (рисуем размытой маской)
mask = Image.new("L", (W, H), 0)
md = ImageDraw.Draw(mask)
for i in mesh_idx("house") + mesh_idx("shed") + mesh_idx("barn"):
    v, tri = glb.mesh_world_verts(j, b, i, Wm)
    p = px(v)
    for t in tri: md.polygon([tuple(p[k]) for k in t], fill=255)
edge = mask.filter(ImageFilter.MaxFilter(5))
rim = Image.new("RGBA", (W, H), (88, 62, 48, 255))
rim.putalpha(Image.eval(edge, lambda a: a).point(lambda a: a))
base_img = Image.new("RGBA", (W, H))
# кайма = расширенная маска минус сама маска
from PIL import ImageChops
ring = ImageChops.subtract(edge, mask)
rimcol = Image.new("RGBA", (W, H), (96, 70, 54, 255)); rimcol.putalpha(ring)
img = Image.alpha_composite(img, rimcol)

out = img.resize((W // SS, H // SS), Image.LANCZOS).convert("RGB")
out.save(os.path.join(HERE, "..", "dmitrovka_map.png"), optimize=True)
print("saved", out.size)
