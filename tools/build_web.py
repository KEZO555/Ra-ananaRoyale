"""Everything the browser game needs to know about the whole city, small enough to download:
  python tools/build_web.py  -> public/city.json (buildings, roads, parks, businesses, neighbourhoods), public/heights.bin, public/trees.bin
Sources: public/map.json (centre, numbering kept), data/map-city.json (the rest), data/heights.npz, data/hoods.json, data/trees-*.json."""
import json, sys, collections
from pathlib import Path
import numpy as np
R = Path(__file__).resolve().parents[1]; sys.path.insert(0, str(R / 'tools/facade')); sys.path.insert(0, str(R / 'unreal/scripts'))
from heights import H; from city_frame import CX, CZ, HX, HZ, HALF
L = lambda p: json.loads((R / p).read_text(encoding='utf8')); A = L('public/map.json'); C = L('data/map-city.json'); hood = L('data/hoods.json')
def slim(o, d=1):
    q = {k: v for k, v in o.items() if v not in ('', 0, None) and k != 'r'}; q['p'] = [[round(a, d), round(b, d)] for a, b in o['p']]; return q
b = [slim(o, 2) for o in A['b']] + [slim(o) for o in C['b']]
r = [slim(o, 2) for o in A['r']] + [slim(o) for o in C['r']]
a = [slim(o) for o in A['a']] + [slim(o) for o in C['a']]
poi = A['poi'] + [{**q, 'x': round(q['x'], 1), 'z': round(q['z'], 1)} for q in C['poi']]
# ground: triangles of 20 m, 9 to a block of 180 m
X0, Z0, NX, NZ, S = -3600, -3240, 36 * 9 + 1, 32 * 9 + 1, 20
gx, gz = np.meshgrid(X0 + np.arange(NX) * S, Z0 + np.arange(NZ) * S); h = H(gx, gz); (R / 'public/heights.bin').write_bytes((h * 100).round().astype('<i2').tobytes())
# trees: kind, x and z in 10 cm, turn in degrees, size in percent
K = {'ficus': 0, 'street': 1, 'palm': 2, 'cypress': 3, 'bush': 4, 'palm_dry': 5, 'hedge': 6}; t = []
for f in ('data/trees-placed.json', 'data/trees-outer.json'):
    for k, l in L(f).items():
        if k in K:
            for q in l: t.append([K[k], round(q[0] * 10), round(q[1] * 10), round(q[2]) % 360, round(100 * q[4 if len(q) < 6 else 3])])
t = np.array(t); t = t[(np.abs(t[:, 1:3]) < 32700).all(1)]; (R / 'public/trees.bin').write_bytes(t.astype('<i2').tobytes())
n = hood['n']; g = ''.join('0123456789abcdefghijklmnopqrstuvwxyz'[v] for v in hood['grid'])
o = dict(b=b, r=r, a=a, poi=poi, en=A['en'], hx=A['hx'], hz=A['hz'], first=len(A['b']), firstRoad=len(A['r']), firstPoi=len(A['poi']), frame=[CX, CZ, HX, HZ, HALF], grid=[X0, Z0, NX, NZ, S],
         hoods=[dict(n=q['name'], c=q['c'], hue=q['hue']) for q in hood['hoods']], hoodN=n, hoodGrid=g, lines=[[round(v) for v in q] for q in hood['lines']])
(R / 'public/city.json').write_text(json.dumps(o, ensure_ascii=False, separators=(',', ':')), encoding='utf8')
print(len(b), 'buildings', len(r), 'roads', len(t), 'trees', collections.Counter(t[:, 0].tolist()), 'height %.0f..%.0f' % (h.min(), h.max()), 'numbers', len({q.get('h') for q in b}), 'street names', len({q.get('n') for q in r}), 'named', sum(1 for q in b if q.get('n')), 'lines', len(o['lines']))
import gzip
for f in ('city.json', 'heights.bin', 'trees.bin'): d = (R / 'public' / f).read_bytes(); print(f, len(d) // 1024, 'KB', len(gzip.compress(d)) // 1024, 'KB zipped')
print({k: (min(v), max(v)) for k, v in {k: [q[4] for q in t.tolist() if q[0] == i] for k, i in K.items()}.items() if v})
