# For the street name under the Unreal radar. Writes, from public/map.json and data/map-city.json:
#   data/street-names.json            the names; number i+1 in the map below is names[i]
#   source-assets/hud/street_ids.png  2048 px over the square of unreal/scripts/city_frame.py: number of the nearest named street within 60 m, 0 = none; red + 256 * green
# Then run tools/street_names.ps1, which draws the names. Used by unreal/scripts/game_rules.py.
import json, os, struct, sys, zlib, numpy as np
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'); m = json.load(open(R + '/public/map.json', encoding='utf8')); m['r'] += json.load(open(R + '/data/map-city.json', encoding='utf8'))['r']; sys.path.insert(0, R + '/unreal/scripts'); from city_frame import CX, CZ, HALF as H
N = 2048; names = sorted({r['n'] for r in m['r'] if r['n']}); assert len(names) < 65535
c = (np.arange(N) + .5) / N * 2 * H - H; index = {n: i + 1 for i, n in enumerate(names)}; best = np.full((N, N), 60.0, np.float32); ids = np.zeros((N, N), np.uint16)
for r in m['r']:
    if not r['n']: continue
    q = [(x - CX, z - CZ) for x, z in r['p']]
    for a, b in zip(q, q[1:]):
        i0, i1 = np.searchsorted(c, [min(a[0], b[0]) - 60, max(a[0], b[0]) + 60]); j0, j1 = np.searchsorted(c, [min(a[1], b[1]) - 60, max(a[1], b[1]) + 60])
        if i0 >= i1 or j0 >= j1: continue
        x, z = np.meshgrid(c[i0:i1], c[j0:j1]); dx, dz = b[0] - a[0], b[1] - a[1]; k = np.clip(((x - a[0]) * dx + (z - a[1]) * dz) / max(dx * dx + dz * dz, 1e-6), 0, 1)
        d = np.hypot(x - a[0] - k * dx, z - a[1] - k * dz); w = d < best[j0:j1, i0:i1]; best[j0:j1, i0:i1][w] = d[w]; ids[j0:j1, i0:i1][w] = index[r['n']]
rgb = np.stack([ids & 255, ids >> 8, ids * 0], 2).astype(np.uint8); raw = b''.join(b'\0' + row.tobytes() for row in rgb); ch = lambda t, d: struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
open(R + '/source-assets/hud/street_ids.png', 'wb').write(b'\x89PNG\r\n\x1a\n' + ch(b'IHDR', struct.pack('>IIBBBBB', N, N, 8, 2, 0, 0, 0)) + ch(b'IDAT', zlib.compress(raw, 9)) + ch(b'IEND', b''))
json.dump(names, open(R + '/data/street-names.json', 'w', encoding='utf8'), ensure_ascii=False, indent=0)
print(len(names), 'names; covered', round((ids > 0).mean() * 100), '%')
for x, z in ((263.6, 251.4), (386.7, 338.9), (162.6, 334.5)): i = ids[int((z - CZ + H) / 2 / H * N), int((x - CX + H) / 2 / H * N)]; print(x, z, names[i - 1] if i else '-')
