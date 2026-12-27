# source-assets/models (Poly Haven, CC0) -> unreal/guns/*.glb, one mesh each: barrel along glTF +z (Unreal +Y), up +y, hand at the origin, like Epic's weapon meshes
import os, json, struct, numpy as np
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'); OUT = R + '/unreal/guns'; os.makedirs(OUT, exist_ok=True)
CT = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}; NC = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}
def rot(q): x, y, z, w = q; return np.array([[1-2*(y*y+z*z), 2*(x*y-z*w), 2*(x*z+y*w)], [2*(x*y+z*w), 1-2*(x*x+z*z), 2*(y*z-x*w)], [2*(x*z-y*w), 2*(y*z+x*w), 1-2*(x*x+y*y)]])
def build(name, keep, hand, out, turn=1, move=None):
    d = f'{R}/source-assets/models/{name}'; g = json.load(open(f'{d}/{name}.gltf')); raw = open(f"{d}/{g['buffers'][0]['uri']}", 'rb').read(); by = {}; move = move or {}
    def acc(i):
        a = g['accessors'][i]; v = g['bufferViews'][a['bufferView']]; t = np.dtype(CT[a['componentType']]); n = NC[a['type']]; o = v.get('byteOffset', 0) + a.get('byteOffset', 0); st = v.get('byteStride') or t.itemsize * n
        return np.ndarray((a['count'], n), t, raw, o, (st, t.itemsize)).copy()
    for n in g['nodes']:
        if keep and n['name'] not in keep: continue
        assert 'matrix' not in n and 'children' not in n; M = rot(n.get('rotation', (0, 0, 0, 1))) * np.array(n.get('scale', (1, 1, 1)))[None]; t = np.array(n.get('translation', (0, 0, 0))) + move.get(n['name'], 0)
        for p in g['meshes'][n['mesh']]['primitives']:
            A = p['attributes']; f = lambda v: np.c_[-turn * v[:, 2], v[:, 1], turn * v[:, 0]]
            by.setdefault(p['material'], []).append((f(acc(A['POSITION']) @ M.T + t - [hand[0], hand[1], 0]), f(acc(A['NORMAL']) @ M.T), acc(A['TEXCOORD_0']), acc(p['indices']).ravel().astype(np.uint32)))
    blob = bytearray(); views = []; accs = []; prims = []; used = list(by); mats = []; ims = []; texs = []
    def add(b): blob.extend(b'\0' * (-len(blob) % 4)); views.append({'buffer': 0, 'byteOffset': len(blob), 'byteLength': len(b)}); blob.extend(b); return len(views) - 1
    def put(a, ty): x = {'bufferView': add(a.tobytes()), 'componentType': 5125 if a.dtype == np.uint32 else 5126, 'count': len(a), 'type': ty}; ty == 'VEC3' and x.update(min=a.min(0).tolist(), max=a.max(0).tolist()); accs.append(x); return len(accs) - 1
    lo, hi = [], []
    for k, m in enumerate(used):
        P, N, U, I = [], [], [], []; o = 0
        for p, n, u, i in by[m]: P.append(p); N.append(n); U.append(u); I.append(i + o); o += len(p)
        P, N, U, I = (np.concatenate(v) for v in (P, N, U, I)); N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9); lo.append(P.min(0)); hi.append(P.max(0))
        prims.append({'attributes': {'POSITION': put(P.astype('f4'), 'VEC3'), 'NORMAL': put(N.astype('f4'), 'VEC3'), 'TEXCOORD_0': put(U.astype('f4'), 'VEC2')}, 'indices': put(I, 'SCALAR'), 'material': k})
        s = json.loads(json.dumps(g['materials'][m]))
        def fix(o):
            if isinstance(o, dict):
                if 'index' in o:
                    im = g['images'][g['textures'][o['index']]['source']]; ims.append({'bufferView': add(open(f"{d}/{im['uri']}", 'rb').read()), 'mimeType': 'image/jpeg', 'name': im['uri'].split('/')[-1][:-4]}); texs.append({'source': len(ims) - 1}); o['index'] = len(texs) - 1
                for v in o.values(): fix(v)
        fix(s); mats.append(s)
    blob.extend(b'\0' * (-len(blob) % 4)); j = json.dumps({'asset': {'version': '2.0'}, 'scene': 0, 'scenes': [{'nodes': [0]}], 'nodes': [{'mesh': 0, 'name': out}], 'meshes': [{'name': out, 'primitives': prims}], 'materials': mats, 'textures': texs, 'images': ims, 'accessors': accs, 'bufferViews': views, 'buffers': [{'byteLength': len(blob)}]}).encode(); j += b' ' * (-len(j) % 4)
    open(f'{OUT}/{out}.glb', 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(j) + len(blob)) + struct.pack('<I4s', len(j), b'JSON') + j + struct.pack('<I4s', len(blob), b'BIN\0') + blob)
    print(out, 'cm x y z', np.round(np.min(lo, 0) * 100, 1), np.round(np.max(hi, 0) * 100, 1), 'triangles', sum(len(b[3]) for v in by.values() for b in v) // 3, 'materials', len(mats))
build('ammo_box', None, (0, 0), 'ammo_box'); build('old_military_crate', ['old_military_crate_' + k + 'a' for k in ('', 'lid_', 'loop_', 'latch_', 'cloth_')], (-0.5, 0), 'crate')
P = 'service_pistol_'; build('service_pistol', [P + k for k in ('pistol_a', 'slide_a', 'hammer_a', 'trigger_a')], (0, 0), 'pistol')
B = 'bolt_action_rifle_7_62'; build(B, [B, B + '_scope', B + '_bolt_a', B + '_trigger', B + '_wrap'], (-0.36, -0.02), 'sniper')
