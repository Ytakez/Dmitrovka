import sys, copy
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from vanlib import *
from vanlib import _norm

HERE = os.path.dirname(os.path.abspath(__file__)); SRC = os.path.join(HERE, 'ducato_van_orig.glb')
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, '..', 'ducato_van.glb')
STAGE = int(sys.argv[2]) if len(sys.argv) > 2 else 9

j, b = G.load(SRC)
soup = read_mesh_soup(j, b, 0)
orig_wheels = [read_mesh_soup(j, b, i) for i in range(1, 5)]

# ---------------------------------------------------------------- материалы


def pbr(name, rgb, rough=0.8, metal=0.0, alpha=1.0, emissive=None, estr=None, tex=None, etex=None):
    m = {'name': name, 'doubleSided': True,
         'pbrMetallicRoughness': {'baseColorFactor': [rgb[0], rgb[1], rgb[2], alpha], 'metallicFactor': metal, 'roughnessFactor': rough}}
    if alpha < 1.0:
        m['alphaMode'] = 'BLEND'
    if emissive is not None:
        m['emissiveFactor'] = list(emissive)
    if estr is not None:
        m['extensions'] = {'KHR_materials_emissive_strength': {'emissiveStrength': estr}}
    if tex is not None:
        m['pbrMetallicRoughness']['baseColorTexture'] = {'index': tex}
        m['pbrMetallicRoughness']['baseColorFactor'] = [1, 1, 1, 1]
    if etex is not None:
        m['emissiveTexture'] = {'index': etex}
        m['emissiveFactor'] = [1, 1, 1]
    return m


mats = [m for m in copy.deepcopy(j['materials']) if not m['name'].startswith('Int_')]
mat_names = [m['name'] for m in mats]

NEW_MATS = [
    pbr('Int_Dash', (0.085, 0.085, 0.09), 0.85),       # облицовка торпедо (серо-бежевый пластик, как на фото)
    pbr('Int_DashTop', (0.04, 0.04, 0.043), 0.9),     # верхняя накладка торпедо, тёмная
    pbr('Int_Trim', (0.06, 0.06, 0.065), 0.9),         # обшивка дверей, стоек
    pbr('Int_Roof', (0.10, 0.10, 0.105), 0.95),        # потолок
    pbr('Int_Seat', (0.075, 0.075, 0.08), 0.97),        # ткань сидений
    pbr('Int_SeatDark', (0.035, 0.035, 0.038), 0.97),   # боковины, подголовники
    pbr('Int_Floor', (0.028, 0.028, 0.03), 0.95),     # резиновый коврик
    pbr('Int_Wheel', (0.06, 0.06, 0.065), 0.5),        # руль (светло-серый)
    pbr('Int_Hub', (0.02, 0.02, 0.022), 0.5),         # ступица, логотип
    pbr('Int_Black', (0.012, 0.012, 0.014), 0.6),       # чёрный пластик, ручки, решётки
    pbr('Int_Metal', (0.62, 0.62, 0.64), 0.35, 0.9),  # хром и металл
    pbr('Int_Needle', (0.95, 0.35, 0.05), 0.5, emissive=(0.9, 0.3, 0.05), estr=1.0),
    pbr('Int_Display', (0.05, 0.05, 0.05), 0.4, emissive=(1.0, 0.55, 0.1), estr=0.6),
    pbr('Cargo_Ply', (0.46, 0.33, 0.19), 0.9),        # фанера грузового отсека
    pbr('Cargo_Metal', (0.35, 0.36, 0.37), 0.7, 0.4),
    pbr('Eng_Block', (0.17, 0.18, 0.19), 0.6, 0.3),
    pbr('Eng_Paint', (0.55, 0.10, 0.05), 0.5),
    pbr('Eng_Plastic', (0.04, 0.04, 0.045), 0.7),
    pbr('Eng_Yellow', (0.8, 0.65, 0.05), 0.6),
]

# ---------------------------------------------------------------- вырезаем открывающиеся части

BOX = {
    'door_fl': ((-1.45, 0.40, -1.255), (-0.80, 1.90, -0.235)),
    'door_fr': ((0.80, 0.40, -1.255), (1.45, 1.90, -0.235)),
    'slide': ((0.80, 0.575, -0.20), (1.45, 1.90, 1.085)),
    'hood': ((-0.92, 0.90, -2.30), (0.92, 1.50, -1.49)),
    'rear_l': ((-0.84, 0.60, 2.50), (0.0, 1.90, 2.70)),
    'rear_r': ((0.0, 0.60, 2.50), (0.84, 1.90, 2.70)),
}
parts = {k: Part() for k in BOX}
body = {m: s for m, s in soup.items() if not m.startswith('Int_')}


def take(name, only=None, skip=None, post=None):
    lo, hi = BOX[name]
    global body
    nb = {}
    for m, s in body.items():
        if (only and m not in only) or (skip and m in skip):
            nb[m] = s
            continue
        ins, out = clip_box(s, lo, hi)
        if post is not None and len(ins):
            ok = post(m, ins)
            out = np.concatenate([out, ins[~ok]])
            ins = ins[ok]
        parts[name].add(m, ins)
        nb[m] = out
    body = nb


def door_glass_filter(m, ins):
    if m == 'Glass_Tinted':
        return np.abs(ins[:, :, 3].mean(axis=1)) > 0.5       # только боковое стекло, не лобовое
    return np.ones(len(ins), dtype=bool)


take('door_fl', post=door_glass_filter)
take('door_fr', post=door_glass_filter)
take('slide', skip=('Underbody',), post=door_glass_filter)
take('hood', skip=('Glass_Tinted',))
for k in ('rear_l', 'rear_r'):
    take(k, skip=('Dark_Grey',))

# ---------------------------------------------------------------- сборка

HINGE = {
    'door_fl': np.array([-1.0, 0.0, -1.255]),
    'door_fr': np.array([1.0, 0.0, -1.255]),
    'slide': np.array([0.0, 0.0, 0.0]),
    'hood': np.array([0.0, 1.25, -1.49]),
    'rear_l': np.array([-0.84, 0.0, 2.6]),
    'rear_r': np.array([0.84, 0.0, 2.6]),
}
PIV = {'door_fl': 'piv_door_fl', 'door_fr': 'piv_door_fr', 'slide': 'piv_door_side',
       'hood': 'piv_hood', 'rear_l': 'piv_rear_l', 'rear_r': 'piv_rear_r'}

w = Writer(mats + NEW_MATS)

body_part = Part()
body_part.merge_soup(body)

if STAGE >= 2:
    exec(open(os.path.join(HERE, 'interior.py')).read())

mesh_body = w.add_mesh('Van_Body', body_part.soup())
w.add_node({'name': 'Van_Body', 'mesh': mesh_body})
for i, wh in enumerate(orig_wheels):
    names = ['Wheel_FL', 'Wheel_FR', 'Wheel_RL', 'Wheel_RR']
    tr = [j['nodes'][1 + i]['translation']]
    mi = w.add_mesh('wheel_%d' % i, wh)
    w.add_node({'name': names[i], 'mesh': mi, 'translation': tr[0]})

steer_mesh = None
if 'steer_part' in globals():
    steer_mesh = w.add_mesh('Steer_rim_mesh', steer_part.soup())
    w.add_node({'name': 'Steer_rim', 'mesh': steer_mesh, 'translation': STEER_POS.tolist()})
else:
    ps = read_mesh_soup(j, b, 5)
    steer_mesh = w.add_mesh('Steer_rim_mesh', ps)
    w.add_node({'name': 'Steer_rim', 'mesh': steer_mesh, 'translation': j['nodes'][5]['translation']})

for k, part in parts.items():
    h = HINGE[k]
    m = w.add_mesh(PIV[k] + '_mesh', part.soup())
    child = len(w.j['nodes'])
    w.j['nodes'].append({'name': PIV[k] + '_geo', 'mesh': m, 'translation': (-h).tolist()})
    piv = w.add_node({'name': PIV[k], 'translation': h.tolist(), 'children': [child]})

for extra in globals().get('extra_nodes', []):
    extra(w)

w.save(OUT)
print('saved', OUT, len(w.bin) // 1024, 'KB')
