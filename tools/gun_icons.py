# Side views of all weapons as white icons for the screen (source-assets/hud/i_<gun>.png) and their widths in data/hud-words.json. Run after hud_words.ps1.
# rifle.obj and launcher.obj in source-assets/guns are Epic's template meshes, exported from the project.
import cv2, json, os, struct, numpy as np
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'); J = R + '/data/hud-words.json'; W = json.load(open(J, encoding='utf-8-sig'))
def obj(f):
    V, F = [], []
    for l in open(f):
        if l.startswith('v '): V.append([float(x) for x in l.split()[1:4]])
        elif l.startswith('f '): q = [int(x.split('/')[0]) - 1 for x in l.split()[1:]]; F += [[q[0], q[i], q[i + 1]] for i in range(1, len(q) - 1)]
    return np.array(V)[:, [0, 2, 1]], np.array(F)
def glb(f):
    b = open(f, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; g = json.loads(b[20:20 + n]); d = b[28 + n:]; V, F, o = [], [], 0
    def a(i): x = g['accessors'][i]; v = g['bufferViews'][x['bufferView']]; c = 3 if x['type'] == 'VEC3' else 1; return np.frombuffer(d, np.float32 if x['componentType'] == 5126 else np.uint32, x['count'] * c, v.get('byteOffset', 0) + x.get('byteOffset', 0)).reshape(-1, c)
    for p in g['meshes'][0]['primitives']: P = a(p['attributes']['POSITION']) * 100; V.append(np.c_[P[:, 0], P[:, 2], P[:, 1]]); F.append(a(p['indices']).reshape(-1, 3).astype(int) + o); o += len(P)
    return np.concatenate(V), np.concatenate(F)
for n in ('rifle', 'pistol', 'sniper', 'launcher', 'smg', 'shotgun', 'lmg', 'dmr', 'reddot', 'suppressor', 'foregrip', 'bigmag'):
    V, F = obj(f'{R}/source-assets/guns/{n}.obj') if n in ('rifle', 'launcher') else glb(f'{R}/unreal/guns/{n}.glb'); y, z = V[:, 1], V[:, 2]; k = min(4 * 120 / 34, 4 * 480 / np.ptp(y)) if n not in ('reddot', 'suppressor', 'foregrip', 'bigmag') else 4 * 112 / max(np.ptp(z), np.ptp(y) / 1.6)
    w, h = int(np.ptp(y) * k) + 48, 512; im = np.zeros((h, w), np.uint8); al = im.copy(); T = V[F]; N = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9; zc = (z.min() + z.max()) / 2
    for i in np.argsort(T[:, :, 0].mean(1)): q = np.c_[24 + (y.max() - T[i, :, 1]) * k, 256 - (T[i, :, 2] - zc) * k].astype(np.int32); cv2.fillPoly(im, [q], int(120 + 135 * min(1, abs(N[i] @ [.55, .1, .8])))); cv2.fillPoly(al, [q], 255)
    im, al = (cv2.resize(x, (w // 4, 128), interpolation=cv2.INTER_AREA) for x in (im, al)); cv2.imwrite(f'{R}/source-assets/hud/i_{n}.png', cv2.merge([im, im, im, al])); W['i_' + n] = w // 4
json.dump(W, open(J, 'w', encoding='utf8'), indent=0); print({k: v for k, v in W.items() if k.startswith('i_')})
