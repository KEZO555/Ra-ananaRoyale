"""Quick top-down check render of a GLB written by build_street.py: python tools/facade/glb_topview.py <glb> <out.png> [px per m]"""
import json, struct, sys, numpy as np, cv2
b = open(sys.argv[1], 'rb').read(); jl = struct.unpack('<I', b[12:16])[0]; gl = json.loads(b[20:20 + jl]); bin_ = b[20 + jl + 8:]
k = float(sys.argv[3]) if len(sys.argv) > 3 else 6
COL = {'asphalt': (70, 70, 72), 'paver': (150, 160, 170), 'grass': (40, 120, 50), 'roof': (90, 90, 120), 'kerb': (200, 200, 200), 'paint_white': (255, 255, 255), 'paint_red': (30, 30, 220), 'paint_yellow': (0, 200, 240), 'paint_black': (0, 0, 0)}
meshes = []
for m in gl['meshes']:
    a = gl['accessors'][m['primitives'][0]['attributes']['POSITION']]; v = gl['bufferViews'][a['bufferView']]
    P = np.frombuffer(bin_, np.float32, a['count'] * 3, v['byteOffset']).reshape(-1, 3); meshes.append((m['name'], P))
allp = np.concatenate([p for _, p in meshes]); x0, z0 = allp[:, 0].min(), allp[:, 2].min(); W, H = int((allp[:, 0].max() - x0) * k) + 1, int((allp[:, 2].max() - z0) * k) + 1
img = np.zeros((H, W, 3), np.uint8)
order = ['asphalt', 'paver', 'grass', 'kerb', 'paint_white', 'paint_red', 'paint_yellow', 'paint_black', 'roof']
for name, P in sorted(meshes, key=lambda m: order.index(m[0]) if m[0] in order else 50):
    col = COL.get(name, (60, 140, 200) if name.startswith('facade') else (120, 180, 220))
    for t in P.reshape(-1, 3, 3):
        cv2.fillConvexPoly(img, np.int32(np.c_[(t[:, 0] - x0) * k, (t[:, 2] - z0) * k]), col)
cv2.imwrite(sys.argv[2], img); print(W, H, [n for n, _ in meshes])
