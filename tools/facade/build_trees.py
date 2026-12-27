"""Tree models for Unreal from the Sketchfab archives in source-assets/trees (CC BY: PlantCatalog, ElectroNick).
  python tools/facade/build_trees.py   -> unreal/trees/<name>.glb (metres, base at the origin, one primitive per material)
palm, palm_dry (brown fronds), cypress, and ficus: no free Ficus microcarpa was found, so its crown is several fig crowns
packed into a dome on a thick trunk, leaves darkened. Leaves become alpha-masked (cut-out), which Unreal draws fast."""
import json, struct, zipfile, io, math
from pathlib import Path
import numpy as np, cv2
R = Path(__file__).resolve().parents[2]; SRC = R / 'source-assets/trees'; OUT = R / 'unreal/trees'; OUT.mkdir(exist_ok=True)
CT = {5126: 'f4', 5125: 'u4', 5123: 'u2', 5121: 'u1'}; NC = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}
def mat(n):
    if 'matrix' in n: return np.array(n['matrix'], float).reshape(4, 4).T
    m = np.eye(4); x, y, z, w = n.get('rotation', [0, 0, 0, 1])
    m[:3, :3] = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]) * n.get('scale', [1, 1, 1])
    m[:3, 3] = n.get('translation', [0, 0, 0]); return m
def load(f):
    """-> {material name: [P, N, UV, I]}, images {(material, 'c'|'n'): bgr(a)}"""
    Z = zipfile.ZipFile(SRC / f); g = json.loads(Z.read('scene.gltf')); B = Z.read(g['buffers'][0]['uri']); out = {}; im = {}
    def acc(i):
        a = g['accessors'][i]; v = g['bufferViews'][a['bufferView']]; d = np.dtype(CT[a['componentType']]); k = NC[a['type']]
        return np.ndarray((a['count'], k), d, B, v.get('byteOffset', 0) + a.get('byteOffset', 0), (v.get('byteStride') or d.itemsize * k, d.itemsize)).copy()
    def go(i, T):
        n = g['nodes'][i]; T = T @ mat(n)
        for q in g['meshes'][n['mesh']]['primitives'] if 'mesh' in n else []:
            P = acc(q['attributes']['POSITION']) @ T[:3, :3].T + T[:3, 3]; N = acc(q['attributes']['NORMAL']) @ np.linalg.inv(T[:3, :3]); N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
            out.setdefault(g['materials'][q['material']]['name'], []).append([P, N, acc(q['attributes']['TEXCOORD_0']).astype(float), acc(q['indices']).ravel().astype(np.int64)])
        for k in n.get('children', []): go(k, T)
    for r in g['scenes'][g.get('scene', 0)]['nodes']: go(r, np.eye(4))
    for m in g['materials']:
        for k, t in (('c', m.get('pbrMetallicRoughness', {}).get('baseColorTexture')), ('n', m.get('normalTexture'))):
            if t: im[m['name'], k] = cv2.imdecode(np.frombuffer(Z.read(g['images'][g['textures'][t['index']]['source']]['uri']), np.uint8), cv2.IMREAD_UNCHANGED)
    return {k: join(v) for k, v in out.items()}, im
def join(L):
    o = 0; I = []
    for p in L: I.append(p[3] + o); o += len(p[0])
    return [np.vstack([p[0] for p in L]), np.vstack([p[1] for p in L]), np.vstack([p[2] for p in L]), np.concatenate(I)]
def move(p, s=1, yaw=0, t=(0, 0, 0), sy=None):
    c, d = math.cos(yaw), math.sin(yaw); Q = np.array([[c, 0, d], [0, 1, 0], [-d, 0, c]]); S = np.array([s, sy or s, s])
    N = p[1] / S @ Q.T; return [p[0] * S @ Q.T + t, N / np.linalg.norm(N, axis=1, keepdims=True), p[2], p[3]]
def thin(p, keep, rng):
    """keep a random share of the connected pieces (leaves), not of the triangles"""
    I = p[3].reshape(-1, 3); _, w = np.unique(np.round(p[0], 4), axis=0, return_inverse=True); J = w.ravel()[I]; L = np.arange(J.max() + 1)
    while True:                                                    # connected pieces: smallest label spreads, then jump to the root
        m = L[J].min(1); O = L.copy()
        for c in range(3): np.minimum.at(L, J[:, c], m)
        L = L[L]
        if (L == O).all(): break
    k = rng.random(L.max() + 1) < keep; I = I[k[L[J[:, 0]]]]; u, inv = np.unique(I, return_inverse=True); return [p[0][u], p[1][u], p[2][u], inv.ravel()]
def tint(im, gain=(1, 1, 1), sat=1.0):                             # gain in b, g, r
    c = im[..., :3].astype(np.float32); g = c.mean(2, keepdims=True); c = (g + (c - g) * sat) * gain; o = im.copy(); o[..., :3] = c.clip(0, 255); return o
def write(name, parts, im, mask, size=1024):
    g = dict(asset=dict(version='2.0', generator='build_trees.py'), scene=0, scenes=[dict(nodes=[0])], nodes=[dict(mesh=0, name=name)], meshes=[dict(name=name, primitives=[])], materials=[], textures=[], images=[], samplers=[{}], accessors=[], bufferViews=[]); B = io.BytesIO(); nt = 0
    def view(b):
        while B.tell() % 4: B.write(b'\0')
        g['bufferViews'].append(dict(buffer=0, byteOffset=B.tell(), byteLength=len(b))); B.write(b); return len(g['bufferViews']) - 1
    def acc(a, t, **k): a = np.ascontiguousarray(a); g['accessors'].append(dict(bufferView=view(a.tobytes()), componentType=5125 if a.dtype == np.uint32 else 5126, count=len(a), type=t, **k)); return len(g['accessors']) - 1
    def tex(i):
        h = math.sqrt(i.shape[0] * i.shape[1]); i = i if h <= size else cv2.resize(i, None, fx=size / h, fy=size / h, interpolation=cv2.INTER_AREA)
        g['images'].append(dict(bufferView=view(cv2.imencode('.png', i)[1].tobytes()), mimeType='image/png')); g['textures'].append(dict(source=len(g['images']) - 1, sampler=0)); return dict(index=len(g['textures']) - 1)
    TX = OUT / 'tex'; TX.mkdir(exist_ok=True)
    for m in parts:                                                # the same pictures as files: Unreal imports them itself (glTF textures come in unnamed)
        for k in 'cn':
            if (m, k) in im and not (k == 'n' and m in mask):
                i = im[m, k] if m in mask else im[m, k][..., :3]; h = math.sqrt(i.shape[0] * i.shape[1]); i = i if h <= size else cv2.resize(i, None, fx=size / h, fy=size / h, interpolation=cv2.INTER_AREA)
                (TX / f"{name}_{m.replace('.', '_')}_{'leaf' if m in mask else 'bark'}_{k}.png").write_bytes(cv2.imencode('.png', i)[1].tobytes())
    for m, p in parts.items():
        leaf = m in mask; k = dict(name=name + '_' + m.replace('.', '_'), doubleSided=True, pbrMetallicRoughness=dict(metallicFactor=0, roughnessFactor=.85))
        if (m, 'c') in im: k['pbrMetallicRoughness']['baseColorTexture'] = tex(im[m, 'c'] if leaf else im[m, 'c'][..., :3])
        if (m, 'n') in im: k['normalTexture'] = tex(im[m, 'n'][..., :3])
        if leaf: k.update(alphaMode='MASK', alphaCutoff=.35)
        g['materials'].append(k); P = p[0].astype(np.float32); nt += len(p[3]) // 3
        g['meshes'][0]['primitives'].append(dict(attributes=dict(POSITION=acc(P, 'VEC3', min=P.min(0).tolist(), max=P.max(0).tolist()), NORMAL=acc(p[1].astype(np.float32), 'VEC3'), TEXCOORD_0=acc(p[2].astype(np.float32), 'VEC2')), indices=acc(p[3].astype(np.uint32), 'SCALAR'), material=len(g['materials']) - 1))
    while B.tell() % 4: B.write(b'\0')
    g['buffers'] = [dict(byteLength=B.tell())]; j = json.dumps(g).encode(); j += b' ' * (-len(j) % 4); b = B.getvalue()
    (OUT / f'{name}.glb').write_bytes(struct.pack('<4sII', b'glTF', 2, 28 + len(j) + len(b)) + struct.pack('<I4s', len(j), b'JSON') + j + struct.pack('<I4s', len(b), b'BIN\0') + b)
    A = np.vstack([p[0] for p in parts.values()]); print(name, nt, 'triangles', len(parts), 'materials, size', (A.max(0) - A.min(0)).round(1), '%.1f MB' % ((28 + len(j) + len(b)) / 1e6))
if __name__ == '__main__':
    rng = np.random.default_rng(3)
    P, im = load('realistic_hd_date_palm_1278.zip')
    fr = [m for m in P if 'lft' in m]; has = {m for m in fr if im[m, 'c'].shape[2] == 4}; print('fronds with alpha', has)
    write('palm', P, im, set(fr))
    d = dict(im)
    for m in P:
        if 'trunk' not in m: d[m, 'c'] = tint(im[m, 'c'], (.72, .92, 1.12), .4)
    write('palm_dry', P, d, set(fr))
    C, im = load('cypress_tree.zip'); L = 'Cypress_2_sided'
    im[L, 'c'] = tint(im[L, 'c'], (.9, .95, .95), .85); write('cypress', C, im, {L})
    F, im = load('realistic_hd_common_fig_tree_430.zip')
    LF = join([F[m] for m in F if '_leaf_' in m]); K = 'Ficus_carica_bark'; BR = 'Ficus_carica_branch_03'; lm = 'Ficus_carica_leaf_01'
    c0 = np.array([0, 2.5, 0]); leaves, br = [], []; n = 11
    for i in range(n):                                             # crowns on a flattened dome, radius 4.2 m, centre 5.6 m up
        a = i * 2.39996; y = i / (n - 1); r = 3.5 * math.sqrt(max(0, 1 - y * y * .92)); t = np.array([math.cos(a) * r, 4.6 + 3.0 * y, math.sin(a) * r]); s = rng.uniform(1.0, 1.25)
        leaves.append(move(thin([LF[0] - c0, *LF[1:]], .55, rng), s, a, t, s * .85)); br.append(move(thin([F[BR][0] - c0, *F[BR][1:]], .25, rng), s, a, t, s * .85))
    im[lm, 'c'] = tint(im[lm, 'c'], (.62, .68, .6), .85); im[K, 'c'] = tint(im[K, 'c'], (.95, .95, .95), .6)
    write('ficus', {lm: join(leaves), BR: join(br), K: move(F[K], 2.15, 0, (0, 0, 0), 1.75)}, im, {lm})
    # street: a tall thin-crowned street tree = one light fig crown on a long trunk (7 m)
    up = lambda q, sc, t: move([q[0] - c0, *q[1:]], sc, 0, t)
    trunk = move(F[K], 1.15, 0, (0, 0, 0), 1.55)
    write('street', {lm: up(thin(LF, .8, rng), 1.05, (0, 5.0, 0)), BR: up(thin(F[BR], .5, rng), 1.05, (0, 5.0, 0)), K: trunk}, im, {lm})
    # leaf cards for the clipped hedge and the round bush: single flat quads with the leaf picture on them
    def shell(n, fn, size):
        L = []
        for i in range(n):
            c, nn = fn(); nn = nn + rng.normal(0, .55, 3); nn /= np.linalg.norm(nn); a = np.cross(nn, rng.normal(size=3)); a /= np.linalg.norm(a); b = np.cross(nn, a); h = size * rng.uniform(.7, 1.3)
            L.append([np.array([c - a * h - b * h, c + a * h - b * h, c + a * h + b * h, c - a * h + b * h]), np.tile(nn, (4, 1)), np.array([[0, 1], [1, 1], [1, 0], [0, 0]], float), np.array([0, 1, 2, 0, 2, 3])])
        return join(L)
    def box(sx, sy, sz):
        L = []
        for ax in range(3):
            for sg in (-1, 1):
                n = np.zeros(3); n[ax] = sg; a = np.roll(n, 1) * sg; b = np.cross(n, a); H = np.array([sx / 2, sy / 2, sz / 2]); C = np.array([0, sy / 2, 0])
                L.append([np.array([C + (n - a - b) * H, C + (n + a - b) * H, C + (n + a + b) * H, C + (n - a + b) * H]), np.tile(n, (4, 1)), np.zeros((4, 2)), np.array([0, 1, 2, 0, 2, 3])])
        return join(L)
    def side():                                                    # a point on the hedge's long sides and top (1 m long in x, 1.1 high, 1 wide)
        k = rng.choice(5, p=[.29, .29, .22, .1, .1]); x = rng.uniform(-.5, .5)
        if k > 2: e = 1 if k == 3 else -1; return np.array([e * .48, rng.uniform(.05, 1.08), rng.uniform(-.48, .48)]), np.array([e * 1., 0, 0])
        if k == 2: return np.array([x, 1.08, rng.uniform(-.5, .5)]), np.array([0, 1., 0])
        sg = 1 if k else -1; return np.array([x, rng.uniform(.05, 1.08), sg * .48]), np.array([0, 0, sg * 1.])
    def ball():
        v = rng.normal(size=3); v[1] = abs(v[1]) * .9; v /= np.linalg.norm(v); return v * [.62, .85, .62] + [0, .08, 0], v
    leafy = np.zeros((128, 128, 4), np.uint8)                      # small pointed leaves, drawn here
    for i in range(9):
        a = rng.uniform(0, 6.28); c = rng.uniform(34, 94, 2); g = rng.uniform(.75, 1.25); ax = (int(rng.uniform(22, 30)), int(rng.uniform(8, 11)))
        cv2.ellipse(leafy, (int(c[0]), int(c[1])), ax, math.degrees(a), 0, 360, (int(30 * g), int(72 * g), int(54 * g), 255), -1, cv2.LINE_AA)
        cv2.line(leafy, tuple(int(v) for v in c - np.array([math.cos(a), math.sin(a)]) * ax[0]), tuple(int(v) for v in c + np.array([math.cos(a), math.sin(a)]) * ax[0]), (int(40 * g), int(92 * g), int(72 * g), 255), 1, cv2.LINE_AA)
    leafy[..., :3][leafy[..., 3] == 0] = (30, 72, 54)
    him = {('leaves', 'c'): leafy, ('core', 'c'): np.full((8, 8, 3), (20, 46, 35), np.uint8)}
    write('hedge', {'core': box(.8, .96, .8), 'leaves': shell(1500, side, .075)}, him, {'leaves'})
    core = box(.55, .55, .55); write('bush', {'core': core, 'leaves': shell(900, ball, .085)}, him, {'leaves'})
