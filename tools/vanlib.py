import json, struct, sys
import numpy as np
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import glb as G

# ------------------------------------------------------------------ vertex soup
# вершина = 8 float: pos(3) normal(3) uv(2); треугольник = 3 вершины -> массив (N,3,8)


def read_mesh_soup(j, b, mesh_idx):
    """-> {material_name: (N,3,8) array}"""
    out = {}
    for p in j['meshes'][mesh_idx]['primitives']:
        name = j['materials'][p['material']]['name']
        pos = G.accessor(j, b, p['attributes']['POSITION']).astype(np.float64)
        nor = G.accessor(j, b, p['attributes']['NORMAL']).astype(np.float64)
        if 'TEXCOORD_0' in p['attributes']:
            uv = G.accessor(j, b, p['attributes']['TEXCOORD_0']).astype(np.float64)
        else:
            uv = np.zeros((len(pos), 2))
        ind = G.accessor(j, b, p['indices']).astype(np.int64).ravel().reshape(-1, 3)
        vert = np.concatenate([pos, nor, uv], axis=1)
        out[name] = vert[ind]
    return out


def _clip_poly(poly, axis, val, keep_greater):
    """обрезка выпуклого полигона (K,8) плоскостью axis=val. Возвращает (внутри, снаружи) списки вершин."""
    ins, outs = [], []
    n = len(poly)
    for i in range(n):
        a = poly[i]
        b = poly[(i + 1) % n]
        da = (a[axis] - val) * (1 if keep_greater else -1)
        db = (b[axis] - val) * (1 if keep_greater else -1)
        a_in = da >= 0
        b_in = db >= 0
        if a_in:
            ins.append(a)
        else:
            outs.append(a)
        if (da > 0 and db < 0) or (da < 0 and db > 0):
            t = da / (da - db)
            m = a + (b - a) * t
            nn = np.linalg.norm(m[3:6])
            if nn > 1e-9:
                m[3:6] = m[3:6] / nn
            ins.append(m)
            outs.append(m.copy())
    return ins, outs


def _fan(poly):
    tris = []
    for i in range(1, len(poly) - 1):
        tris.append([poly[0], poly[i], poly[i + 1]])
    return tris


def clip_box(soup, lo, hi):
    """делит треугольники по коробке lo..hi. -> (inside, outside), оба (N,3,8) массивы"""
    inside, outside = [], []
    lo = np.asarray(lo, dtype=float)
    hi = np.asarray(hi, dtype=float)
    if len(soup) == 0:
        return np.zeros((0, 3, 8)), np.zeros((0, 3, 8))
    mn = soup[:, :, :3].min(axis=1)
    mx = soup[:, :, :3].max(axis=1)
    all_out = np.any(mx <= lo, axis=1) | np.any(mn >= hi, axis=1)
    all_in = np.all(mn >= lo, axis=1) & np.all(mx <= hi, axis=1) & ~all_out
    work = ~(all_out | all_in)
    pre_in = soup[all_in]
    pre_out = soup[all_out]
    for tri in soup[work]:
        cur = [list(tri)]
        outs_acc = []
        for axis in range(3):
            for (val, greater) in ((lo[axis], True), (hi[axis], False)):
                nxt = []
                for poly in cur:
                    pa = np.array(poly)
                    mn, mx = pa[:, axis].min(), pa[:, axis].max()
                    if greater:
                        if mn >= val:
                            nxt.append(poly); continue
                        if mx <= val:
                            outs_acc.append(poly); continue
                    else:
                        if mx <= val:
                            nxt.append(poly); continue
                        if mn >= val:
                            outs_acc.append(poly); continue
                    ins, outs = _clip_poly(pa, axis, val, greater)
                    if len(ins) >= 3:
                        nxt.append(ins)
                    if len(outs) >= 3:
                        outs_acc.append(outs)
                cur = nxt
                if not cur:
                    break
            if not cur:
                break
        for poly in cur:
            inside.extend(_fan(poly))
        for poly in outs_acc:
            outside.extend(_fan(poly))
    f = lambda L: np.array(L, dtype=np.float64).reshape(-1, 3, 8) if L else np.zeros((0, 3, 8))
    return np.concatenate([pre_in, f(inside)]), np.concatenate([pre_out, f(outside)])


def tri_centroids(soup):
    return soup[:, :, :3].mean(axis=1)


# ------------------------------------------------------------------ builder новой геометрии


class Part:
    """набор треугольников по материалам"""

    def __init__(self):
        self.d = {}

    def add(self, mat, tris):
        tris = np.asarray(tris, dtype=np.float64).reshape(-1, 3, 8)
        if len(tris) == 0:
            return
        self.d.setdefault(mat, []).append(tris)

    def merge_soup(self, soupdict):
        for k, v in soupdict.items():
            self.add(k, v)

    def soup(self):
        return {k: np.concatenate(v) for k, v in self.d.items()}

    def empty(self):
        return not self.d


def _norm(v):
    n = np.linalg.norm(v)
    return v / n if n > 1e-12 else v


def rot_matrix(rx=0.0, ry=0.0, rz=0.0):
    """углы в градусах; порядок: Z, X, Y (как поворот в Godot YXZ)"""
    rx, ry, rz = np.radians([rx, ry, rz])
    cx, sx, cy, sy, cz, sz = np.cos(rx), np.sin(rx), np.cos(ry), np.sin(ry), np.cos(rz), np.sin(rz)
    Rx = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])
    Ry = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
    Rz = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
    return Ry @ Rx @ Rz


def basis_from(e1, e2, e3):
    return np.stack([e1, e2, e3], axis=1)


def box_tris(center, size, R=None, uvscale=1.0):
    """коробка -> (12,3,8). size = полные размеры. R — матрица вращения 3x3 (локальная -> модель)"""
    if R is None:
        R = np.eye(3)
    hx, hy, hz = np.array(size, dtype=float) * 0.5
    faces = [
        ((1, 0, 0), [(hx, -hy, hz), (hx, -hy, -hz), (hx, hy, -hz), (hx, hy, hz)]),
        ((-1, 0, 0), [(-hx, -hy, -hz), (-hx, -hy, hz), (-hx, hy, hz), (-hx, hy, -hz)]),
        ((0, 1, 0), [(-hx, hy, hz), (hx, hy, hz), (hx, hy, -hz), (-hx, hy, -hz)]),
        ((0, -1, 0), [(-hx, -hy, -hz), (hx, -hy, -hz), (hx, -hy, hz), (-hx, -hy, hz)]),
        ((0, 0, 1), [(-hx, -hy, hz), (hx, -hy, hz), (hx, hy, hz), (-hx, hy, hz)]),
        ((0, 0, -1), [(hx, -hy, -hz), (-hx, -hy, -hz), (-hx, hy, -hz), (hx, hy, -hz)]),
    ]
    uvs = [(0, 1), (1, 1), (1, 0), (0, 0)]
    tris = []
    c = np.array(center, dtype=float)
    for nrm, quad in faces:
        nw = R @ np.array(nrm, dtype=float)
        vs = []
        for q, uv in zip(quad, uvs):
            p = c + R @ np.array(q)
            vs.append(np.concatenate([p, nw, uv]))
        tris.append([vs[0], vs[1], vs[2]])
        tris.append([vs[0], vs[2], vs[3]])
    return np.array(tris)


def prism_tris(poly2d, thick, origin, e1, e2, e3, uv=True):
    """выпуклый 2D полигон (в плоскости e1,e2), выдавленный по e3 на толщину thick (центр по e3 = origin)"""
    poly2d = np.asarray(poly2d, dtype=float)
    n = len(poly2d)
    o = np.asarray(origin, dtype=float)
    tris = []

    def P(pt, z):
        return o + e1 * pt[0] + e2 * pt[1] + e3 * z

    def V(p, nrm, u=0.0, v=0.0):
        return np.concatenate([p, nrm, [u, v]])

    # крышки
    for sgn, z in ((1, thick * 0.5), (-1, -thick * 0.5)):
        nrm = e3 * sgn
        vs = [V(P(pt, z), nrm) for pt in poly2d]
        for i in range(1, n - 1):
            if sgn > 0:
                tris.append([vs[0], vs[i], vs[i + 1]])
            else:
                tris.append([vs[0], vs[i + 1], vs[i]])
    # бока
    for i in range(n):
        a, b = poly2d[i], poly2d[(i + 1) % n]
        d = b - a
        nrm = _norm(e1 * d[1] - e2 * d[0])
        pa0, pb0 = P(a, -thick * 0.5), P(b, -thick * 0.5)
        pa1, pb1 = P(a, thick * 0.5), P(b, thick * 0.5)
        tris.append([V(pa0, nrm), V(pb0, nrm), V(pb1, nrm)])
        tris.append([V(pa0, nrm), V(pb1, nrm), V(pa1, nrm)])
    t = np.array(tris)
    # ориентация: нормали наружу — проверим по центру
    cen = o
    for k in range(len(t)):
        fc = t[k][:, :3].mean(axis=0)
        gn = np.cross(t[k][1, :3] - t[k][0, :3], t[k][2, :3] - t[k][0, :3])
        if np.dot(gn, t[k][0, 3:6]) < 0:
            t[k][[1, 2]] = t[k][[2, 1]]
    return t


def cyl_tris(p0, p1, r0, r1, seg=16, caps=True, smooth=True):
    p0 = np.asarray(p0, dtype=float)
    p1 = np.asarray(p1, dtype=float)
    ax = _norm(p1 - p0)
    helper = np.array([0, 1, 0]) if abs(ax[1]) < 0.9 else np.array([1, 0, 0])
    u = _norm(np.cross(ax, helper))
    v = np.cross(ax, u)
    tris = []
    for i in range(seg):
        a0 = 2 * np.pi * i / seg
        a1 = 2 * np.pi * (i + 1) / seg
        d0 = u * np.cos(a0) + v * np.sin(a0)
        d1 = u * np.cos(a1) + v * np.sin(a1)
        am = (a0 + a1) * 0.5
        dm = u * np.cos(am) + v * np.sin(am)
        n0, n1 = (d0, d1) if smooth else (dm, dm)
        A = np.concatenate([p0 + d0 * r0, n0, [i / seg, 1]])
        B = np.concatenate([p0 + d1 * r0, n1, [(i + 1) / seg, 1]])
        C = np.concatenate([p1 + d1 * r1, n1, [(i + 1) / seg, 0]])
        D = np.concatenate([p1 + d0 * r1, n0, [i / seg, 0]])
        tris.append([A, B, C])
        tris.append([A, C, D])
        if caps:
            for (pc, rr, nn, rev) in ((p0, r0, -ax, True), (p1, r1, ax, False)):
                c = np.concatenate([pc, nn, [0.5, 0.5]])
                a = np.concatenate([pc + d0 * rr, nn, [0.5, 0.5]])
                b2 = np.concatenate([pc + d1 * rr, nn, [0.5, 0.5]])
                tris.append([c, b2, a] if rev else [c, a, b2])
    t = np.array(tris)
    return t


def torus_tris(center, e1, e2, R, r, seg_major=40, seg_minor=8):
    """тор в плоскости e1,e2"""
    c = np.asarray(center, dtype=float)
    e3 = np.cross(e1, e2)
    tris = []

    def pt(i, j):
        a = 2 * np.pi * i / seg_major
        b = 2 * np.pi * j / seg_minor
        dr = e1 * np.cos(a) + e2 * np.sin(a)
        nrm = dr * np.cos(b) + e3 * np.sin(b)
        p = c + dr * (R + r * np.cos(b)) + e3 * (r * np.sin(b))
        return np.concatenate([p, nrm, [i / seg_major, j / seg_minor]])

    for i in range(seg_major):
        for j in range(seg_minor):
            A, B, C, D = pt(i, j), pt(i + 1, j), pt(i + 1, j + 1), pt(i, j + 1)
            tris.append([A, B, C])
            tris.append([A, C, D])
    t = np.array(tris)
    for k in range(len(t)):
        gn = np.cross(t[k][1, :3] - t[k][0, :3], t[k][2, :3] - t[k][0, :3])
        if np.dot(gn, t[k][0, 3:6]) < 0:
            t[k][[1, 2]] = t[k][[2, 1]]
    return t


def quad_tris(p00, p10, p11, p01, nrm, uv=((0, 1), (1, 1), (1, 0), (0, 0))):
    """четырёхугольник: порядок вершин против часовой стрелки при взгляде со стороны нормали"""
    nrm = np.asarray(nrm, dtype=float)
    vs = [np.concatenate([np.asarray(p, dtype=float), nrm, uv[i]]) for i, p in enumerate((p00, p10, p11, p01))]
    return np.array([[vs[0], vs[1], vs[2]], [vs[0], vs[2], vs[3]]])


def transform_soup(soup, M, t):
    """применить аффинное преобразование (M 3x3, t 3) к (N,3,8)"""
    out = soup.copy()
    out[:, :, :3] = soup[:, :, :3] @ M.T + t
    nn = soup[:, :, 3:6] @ M.T
    ln = np.linalg.norm(nn, axis=2, keepdims=True)
    out[:, :, 3:6] = nn / np.maximum(ln, 1e-12)
    return out


def mirror_x(soup):
    """зеркалирование по X (с перестановкой обхода вершин)"""
    out = soup.copy()
    out[:, :, 0] *= -1
    out[:, :, 3] *= -1
    out = out[:, [0, 2, 1], :]
    return out


# ------------------------------------------------------------------ запись GLB


class Writer:
    def __init__(self, materials):
        self.j = {'asset': {'generator': 'dmitrovka ducato builder', 'version': '2.0'},
                  'scene': 0, 'scenes': [{'name': 'Scene', 'nodes': []}], 'nodes': [], 'meshes': [],
                  'materials': materials, 'accessors': [], 'bufferViews': [], 'buffers': []}
        self.bin = bytearray()
        self.matidx = {m['name']: i for i, m in enumerate(materials)}
        self.j['extensionsUsed'] = ['KHR_materials_clearcoat', 'KHR_materials_emissive_strength']

    def _align(self):
        while len(self.bin) % 4:
            self.bin.append(0)

    def _view(self, data: bytes, target=None):
        self._align()
        off = len(self.bin)
        self.bin += data
        bv = {'buffer': 0, 'byteOffset': off, 'byteLength': len(data)}
        if target:
            bv['target'] = target
        self.j['bufferViews'].append(bv)
        return len(self.j['bufferViews']) - 1

    def _acc(self, arr, ctype, typ, target, minmax=False):
        bv = self._view(arr.tobytes(), target)
        acc = {'bufferView': bv, 'componentType': ctype, 'count': int(arr.shape[0]), 'type': typ}
        if minmax:
            acc['min'] = [float(x) for x in arr.min(axis=0)]
            acc['max'] = [float(x) for x in arr.max(axis=0)]
        self.j['accessors'].append(acc)
        return len(self.j['accessors']) - 1

    def add_image(self, png_bytes, name):
        bv = self._view(png_bytes)
        self.j.setdefault('images', []).append({'bufferView': bv, 'mimeType': 'image/png', 'name': name})
        self.j.setdefault('samplers', [{'magFilter': 9729, 'minFilter': 9987, 'wrapS': 33071, 'wrapT': 33071}])
        self.j.setdefault('textures', []).append({'source': len(self.j['images']) - 1, 'sampler': 0})
        return len(self.j['textures']) - 1

    def add_mesh(self, name, soupdict):
        prims = []
        for mat, soup in soupdict.items():
            if len(soup) == 0:
                continue
            flat = soup.reshape(-1, 8).astype(np.float32)
            # сварим одинаковые вершины
            key = np.round(flat, 5)
            uniq, inv = np.unique(key, axis=0, return_inverse=True)
            inv = inv.reshape(-1)
            uniq = uniq.astype(np.float32)
            pos = np.ascontiguousarray(uniq[:, 0:3])
            nor = np.ascontiguousarray(uniq[:, 3:6])
            uv = np.ascontiguousarray(uniq[:, 6:8])
            idx = inv.astype(np.uint32)
            # отбросим вырожденные треугольники
            tri = idx.reshape(-1, 3)
            keep = (tri[:, 0] != tri[:, 1]) & (tri[:, 1] != tri[:, 2]) & (tri[:, 0] != tri[:, 2])
            tri = tri[keep]
            if len(tri) == 0:
                continue
            a_pos = self._acc(pos, 5126, 'VEC3', 34962, True)
            a_nor = self._acc(nor, 5126, 'VEC3', 34962)
            a_uv = self._acc(uv, 5126, 'VEC2', 34962)
            a_idx = self._acc(np.ascontiguousarray(tri.reshape(-1)).astype(np.uint32).reshape(-1, 1), 5125, 'SCALAR', 34963)
            prims.append({'attributes': {'POSITION': a_pos, 'NORMAL': a_nor, 'TEXCOORD_0': a_uv},
                          'indices': a_idx, 'material': self.matidx[mat]})
        self.j['meshes'].append({'name': name, 'primitives': prims})
        return len(self.j['meshes']) - 1

    def add_node(self, node, root=True):
        self.j['nodes'].append(node)
        i = len(self.j['nodes']) - 1
        if root:
            self.j['scenes'][0]['nodes'].append(i)
        return i

    def save(self, path):
        self.j['buffers'] = [{'byteLength': len(self.bin)}]
        js = json.dumps(self.j, separators=(',', ':')).encode()
        while len(js) % 4:
            js += b' '
        binb = bytes(self.bin)
        while len(binb) % 4:
            binb += b'\0'
        total = 12 + 8 + len(js) + 8 + len(binb)
        with open(path, 'wb') as f:
            f.write(struct.pack('<4sII', b'glTF', 2, total))
            f.write(struct.pack('<II', len(js), 0x4E4F534A))
            f.write(js)
            f.write(struct.pack('<II', len(binb), 0x004E4942))
            f.write(binb)
