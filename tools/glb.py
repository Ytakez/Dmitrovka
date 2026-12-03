import json, struct, numpy as np

def load(path):
    f = open(path, "rb")
    f.read(12)
    j = None; binchunk = None
    while True:
        h = f.read(8)
        if len(h) < 8: break
        l, t = struct.unpack("<II", h)
        d = f.read(l)
        if t == 0x4E4F534A: j = json.loads(d)
        elif t == 0x004E4942: binchunk = d
    return j, binchunk

COMP = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
NCOMP = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}

def accessor(j, b, idx):
    a = j["accessors"][idx]
    bv = j["bufferViews"][a["bufferView"]]
    dt = np.dtype(COMP[a["componentType"]])
    n = NCOMP[a["type"]]
    off = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    stride = bv.get("byteStride", 0)
    cnt = a["count"]
    if stride and stride != dt.itemsize * n:
        raw = np.frombuffer(b, dtype=np.uint8, count=cnt * stride, offset=off).reshape(cnt, stride)
        arr = np.frombuffer(raw[:, :dt.itemsize * n].tobytes(), dtype=dt).reshape(cnt, n)
    else:
        arr = np.frombuffer(b, dtype=dt, count=cnt * n, offset=off).reshape(cnt, n)
    return arr

def node_matrix(n):
    if "matrix" in n:
        return np.array(n["matrix"], dtype=np.float64).reshape(4, 4).T
    t = np.array(n.get("translation", [0, 0, 0]), dtype=np.float64)
    q = n.get("rotation", [0, 0, 0, 1])
    s = np.array(n.get("scale", [1, 1, 1]), dtype=np.float64)
    x, y, z, w = q
    R = np.array([
        [1 - 2*(y*y + z*z), 2*(x*y - z*w), 2*(x*z + y*w)],
        [2*(x*y + z*w), 1 - 2*(x*x + z*z), 2*(y*z - x*w)],
        [2*(x*z - y*w), 2*(y*z + x*w), 1 - 2*(x*x + y*y)]])
    M = np.eye(4)
    M[:3, :3] = R * s
    M[:3, 3] = t
    return M

def world_matrices(j):
    nodes = j["nodes"]
    W = [None] * len(nodes)
    parent = {}
    for i, n in enumerate(nodes):
        for c in n.get("children", []): parent[c] = i
    def get(i):
        if W[i] is not None: return W[i]
        m = node_matrix(nodes[i])
        if i in parent: m = get(parent[i]) @ m
        W[i] = m
        return m
    for i in range(len(nodes)): get(i)
    return W, parent

def mesh_world_verts(j, b, node_idx, W):
    n = j["nodes"][node_idx]
    if "mesh" not in n: return None, None
    m = j["meshes"][n["mesh"]]
    allv = []; alli = []; off = 0
    for p in m["primitives"]:
        v = accessor(j, b, p["attributes"]["POSITION"]).astype(np.float64)
        if "indices" in p:
            ind = accessor(j, b, p["indices"]).astype(np.int64).ravel()
        else:
            ind = np.arange(len(v))
        allv.append(v); alli.append(ind + off); off += len(v)
    v = np.concatenate(allv); ind = np.concatenate(alli)
    vw = (W[node_idx] @ np.c_[v, np.ones(len(v))].T).T[:, :3]
    return vw, ind.reshape(-1, 3)
