"""Trees read by eye off the 360 photos of west Ahuza -> data/trees-west.json.
data/trees-west-marks.json: {photo id: [[kind, u, v], ...]}, (u, v) = foot of the trunk in the photo scaled to 2000 x 1000.
The foot's ray meets the ground 2.5 m below the car-roof camera; marks of one tree from several photos are merged."""
import json, math, sys
from pathlib import Path
import numpy as np, cv2
R = Path(__file__).resolve().parents[2]; J = lambda p: json.loads((R / p).read_text(encoding='utf8'))
PH = {str(p['id']): p for p in J('source-assets/pilot-city360/photos.json')}; T = []
S = np.array([[*r['p'][i], *r['p'][i + 1]] for r in J('public/map.json')['r'] if r.get('n') == 'אחוזה' for i in range(len(r['p']) - 1)], float)
def side(p):                                                       # signed metres from the street's centre line, + = south
    a = S[:, :2]; ab = S[:, 2:] - a; t = np.clip(((p - a) * ab).sum(1) / np.maximum((ab * ab).sum(1), 1e-9), 0, 1); d = p - a - t[:, None] * ab; i = np.linalg.norm(d, axis=1).argmin()
    e = ab[i] * (1 if ab[i][0] > 0 else -1); return float(np.linalg.norm(d[i]) * np.sign(e[0] * d[i][1] - e[1] * d[i][0]))
for id_, marks in J('data/trees-west-marks.json').items():
    p = PH[id_]; lo, la = p['computed_geometry']['coordinates']; c = np.array([(lo - 34.8715) * 94235, (32.18275 - la) * 110900]); Rm, _ = cv2.Rodrigues(np.array(p['computed_rotation'], float))
    for k, u, v, *far in marks:                                    # a 4th value: accept it although it is far
        a, b = (u / 2000 - .5) * 2 * math.pi, (v / 1000 - .5) * math.pi
        d = Rm.T @ [math.cos(b) * math.sin(a), math.sin(b), math.cos(b) * math.cos(a)]
        if d[2] > (-.045 if far else -.075): continue                                  # farther than about 33 m: too vague
        s = 2.5 / -d[2]; T.append([k, c + [d[0] * s, -d[1] * s], s, id_])
T.sort(key=lambda t: t[2]); G = []                                 # nearest view first
for k, q, s, id_ in T:
    m = next((g for g in G if g['kind'] == k and id_ not in g['seen'] and np.hypot(*(g['p'] - q)) < max(2.5, .3 * s)), None)
    if m: m['seen'].append(id_)
    else: G.append({'kind': k, 'p': q, 'dist': s, 'seen': [id_]})
G.sort(key=lambda g: g['p'][0]); out = [{'kind': g['kind'], 'p': [round(float(x), 2) for x in g['p']], 'dist': round(g['dist'], 1), 'views': len(g['seen']), 'side': round(side(g['p']), 1)} for g in G]
(R / 'data/trees-west.json').write_text(json.dumps(out, indent=0)); print(len(T), 'marks ->', len(out), 'trees')
if '-v' in sys.argv:
    for g in out: print(g['kind'][:4], g['p'], 'd', g['dist'], 'n', g['views'], 'side', g['side'])
