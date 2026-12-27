"""Shop name boards of the old city model (mesh_928: 183 boards, real names from the map) moved onto the new buildings.
Boards on a wall go to the front of the fascia (3.8 m up); boards on buildings with a recipe (photo signs) and in the
pilot street are dropped; free-standing ones stay. Writes unreal/shop-names.glb; unreal/scripts/import_shop_names.py places it."""
import json, struct, sys, pathlib, numpy as np, cv2
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent)); from heights import H, lift
R = pathlib.Path(__file__).resolve().parents[2]; LIFT = json.loads((R / 'data/lifts.json').read_text()); SRC = 'mesh_928'
f = open(R / 'unreal/raanana-city.glb', 'rb'); f.read(12); n, _ = struct.unpack('<II', f.read(8)); g = json.loads(f.read(n)); f.read(8); blob = f.read()
def acc(i):
    a = g['accessors'][i]; v = g['bufferViews'][a['bufferView']]; T = {5126: '<f4', 5125: '<u4', 5123: '<u2'}[a['componentType']]; k = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3}[a['type']]
    return np.frombuffer(blob, T, a['count'] * k, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, k)
p = g['meshes'][next(x for x in g['nodes'] if x.get('name') == SRC)['mesh']]['primitives'][0]; A = p['attributes']
P0 = acc(A['POSITION']); I = acc(p['indices']).ravel() if 'indices' in p else np.arange(len(P0))
P = P0[I].reshape(-1, 6, 3).astype(float); N = acc(A['NORMAL'])[I].reshape(-1, 6, 3); UV = acc(A['TEXCOORD_0'])[I].reshape(-1, 6, 2)
B = json.loads((R / 'public/map.json').read_text(encoding='utf8'))['b']; rec = json.loads((R / 'data/buildings-city.json').read_text(encoding='utf8'))
fps = [np.array(b['p'], float) for b in B]
mid = [np.array(q, np.float32) for q in json.loads((R / 'data/cut-mid.json').read_text())['polygons']]
inp = lambda q, poly: cv2.pointPolygonTest(np.asarray(poly, np.float32), (float(q[0]), float(q[1])), False) >= 0
keep = []; cnt = dict(wall=0, free=0, recipe=0, pilot=0, inside=0)
for i, b in enumerate(P):
    c = (b.min(0) + b.max(0)) / 2; q = c[[0, 2]]; best = (9e9,)
    if any(inp(q, m) for m in mid): cnt['pilot'] += 1; continue
    nb = N[i].mean(0)[[0, 2]]; nb = nb / np.linalg.norm(nb)
    for j, fp in enumerate(fps):
        d = np.roll(fp, -1, 0) - fp; t = np.clip(((q - fp) * d).sum(1) / np.maximum((d * d).sum(1), 1e-9), 0, 1); r = fp + d * t[:, None]; h = np.hypot(*(q - r).T)
        u = d / np.maximum(np.hypot(*d.T), 1e-9)[:, None]; h = h + 5 * (abs(u @ nb) > .3)      # only a wall parallel to the board
        k = int(h.argmin())
        if h[k] < best[0]: best = (h[k], j, r[k])
    if best[0] > 4: cnt['free'] += 1; P[i][:, 1] += H(P[i][:, 0], P[i][:, 2]); keep.append(i); continue
    if str(best[1]) in rec: cnt['recipe'] += 1; continue
    to = best[2] + nb * .42
    if any(inp(to, fp) for fp in fps): cnt['inside'] += 1; continue          # a neighbour stands right in front
    P[i][:, 0] += to[0] - q[0]; P[i][:, 2] += to[1] - q[1]; P[i][:, 1] += 3.8 - c[1]; k = LIFT.get(str(best[1]), ['slope', None]); P[i] = lift(P[i], k); cnt['wall'] += 1; keep.append(i)
print(cnt)
out = [x[keep].reshape(-1, x.shape[-1]).astype('<f4') for x in (P, N, UV)]; bl = b''.join(x.tobytes() for x in out); off = 0; bv = []; ac = []
for x, t in zip(out, ('VEC3', 'VEC3', 'VEC2')):
    bv.append({'buffer': 0, 'byteOffset': off, 'byteLength': x.nbytes}); off += x.nbytes
    ac.append({'bufferView': len(bv) - 1, 'componentType': 5126, 'count': len(x), 'type': t, 'min': x.min(0).tolist(), 'max': x.max(0).tolist()})
js = json.dumps({'asset': {'version': '2.0'}, 'scene': 0, 'scenes': [{'nodes': [0]}], 'nodes': [{'mesh': 0, 'name': 'shop_names'}], 'buffers': [{'byteLength': len(bl)}], 'bufferViews': bv, 'accessors': ac,
    'meshes': [{'name': 'shop_names', 'primitives': [{'attributes': {'POSITION': 0, 'NORMAL': 1, 'TEXCOORD_0': 2}}]}]}).encode(); js += b' ' * (-len(js) % 4)
(R / 'unreal/shop-names.glb').write_bytes(struct.pack('<III', 0x46546C67, 2, 28 + len(js) + len(bl)) + struct.pack('<II', len(js), 0x4E4F534A) + js + struct.pack('<II', len(bl), 0x004E4942) + bl)
w = keep; print('sample boards', [(P[i].mean(0).round(1).tolist(), N[i][0].round(2).tolist()) for i in w[::15]])
