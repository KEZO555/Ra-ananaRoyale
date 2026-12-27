# Our own parachute model -> unreal/chute.glb (metres; origin = the rider's waist, canopy 6 m above). python tools/facade/build_chute.py
import json, math, struct, pathlib, numpy as np
R = pathlib.Path(__file__).resolve().parents[2]; G = {'chute_sand': [], 'chute_olive': [], 'chute_line': []}; K = 16; RAD = 3.4
def pt(a, r): return np.array([RAD * r * math.cos(a), 5.2 + 1.7 * math.sqrt(max(0, 1 - (r * .96) ** 2)) - .25 * r ** 6, RAD * r * math.sin(a)])
for k in range(K):
    a0, a1 = 2 * math.pi * k / K, 2 * math.pi * (k + 1) / K; am = (a0 + a1) / 2; rs = [.1, .35, .6, .8, .93, 1.0]; m = G['chute_sand' if k % 4 < 2 else 'chute_olive']
    for r0, r1 in zip(rs, rs[1:]):
        for b0, b1, p0, p1 in ((a0, am, 0, 1), (am, a1, 1, 0)):   # every gore bulges a little between its seams
            q = [pt(b, r) + np.array([0, .16 * r * f, 0]) for b, r, f in ((b0, r0, p0), (b1, r0, p1), (b1, r1, p1), (b0, r1, p0))]; m += [q[0], q[1], q[2], q[0], q[2], q[3]]
    e = pt(a0, 1.0); s = np.array([.0, .55, .28 * (1 if math.sin(a0) >= 0 else -1)]); d = np.array([-math.sin(a0), 0, math.cos(a0)]) * .012
    G['chute_line'] += [e - d, e + d, s + d, e - d, s + d, s - d]
COL = {'chute_sand': [.42, .33, .19], 'chute_olive': [.12, .14, .06], 'chute_line': [.06, .055, .045]}; bl = b''; bv = []; ac = []; pr = []; mt = []
for n, v in G.items():
    P = np.array(v, '<f4'); t = P.reshape(-1, 3, 3); N = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]); N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9); N *= np.where(N[:, 1:2] < 0, -1, 1); N = np.repeat(N, 3, 0).astype('<f4')
    for A in (P, N): bv.append({'buffer': 0, 'byteOffset': len(bl), 'byteLength': A.nbytes}); bl += A.tobytes(); ac.append({'bufferView': len(bv) - 1, 'componentType': 5126, 'count': len(A), 'type': 'VEC3', 'min': A.min(0).tolist(), 'max': A.max(0).tolist()})
    mt.append({'name': n, 'doubleSided': True, 'pbrMetallicRoughness': {'baseColorFactor': [*COL[n], 1], 'metallicFactor': 0, 'roughnessFactor': .8}}); pr.append({'attributes': {'POSITION': len(ac) - 2, 'NORMAL': len(ac) - 1}, 'material': len(mt) - 1})
js = json.dumps({'asset': {'version': '2.0'}, 'scene': 0, 'scenes': [{'nodes': [0]}], 'nodes': [{'mesh': 0, 'name': 'chute'}], 'meshes': [{'name': 'chute', 'primitives': pr}], 'materials': mt, 'buffers': [{'byteLength': len(bl)}], 'bufferViews': bv, 'accessors': ac}).encode(); js += b' ' * (-len(js) % 4)
(R / 'unreal/chute.glb').write_bytes(struct.pack('<III', 0x46546C67, 2, 28 + len(js) + len(bl)) + struct.pack('<II', len(js), 0x4E4F534A) + js + struct.pack('<II', len(bl), 0x004E4942) + bl); print('chute', sum(len(v) for v in G.values()) // 3, 'triangles')
