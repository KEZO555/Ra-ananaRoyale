"""Where every tree goes -> data/trees-placed.json {model: [[x, z, yaw degrees, scale xz, scale y], ...]} (game metres).
Ahuza: data/trees-ahuza.json (find_trees.py, from the photos). Rest of the city: the old game's positions
(unreal/raanana-objects.json), whose kinds are partly random; those near Ahuza, on roads or in buildings are dropped."""
import json, math
from pathlib import Path
import numpy as np, cv2
R = Path(__file__).resolve().parents[2]; J = lambda p: json.loads((R / p).read_text(encoding='utf8')); M = J('public/map.json'); rng = np.random.default_rng(7)
S = 4; X0, Z0, W, H = -760, -710, 3000 // 2 * S, 1480 * S
def P(q): return np.int32([[((x - X0) * S), ((z - Z0) * S)] for x, z in q])
solid = np.zeros((H, W), np.uint8); road = solid.copy(); ah = solid.copy()
for b in M['b']: cv2.fillPoly(solid, [P(b['p'])], 1)
for r in M['r']:
    cv2.polylines(road, [P(r['p'])], False, 1, max(1, int((r['w'] + .8) * S)))
    if r.get('n') == 'אחוזה': cv2.polylines(ah, [P(r['p'])], False, 1, 40 * S)
D = cv2.distanceTransform(1 - solid, cv2.DIST_L2, 5) / S
def at(I, x, z):
    i, j = int((x - X0) * S), int((z - Z0) * S); return I[j, i] if 0 <= i < W and 0 <= j < H else None
SIZE = {'palm': 8.6, 'palm_dry': 8.6, 'cypress': 5.3, 'ficus': 9.4, 'street': 7.0}; out = {k: [] for k in (*SIZE, 'hedge', 'bush')}; drop = {}
def put(k, x, z, h=None, s=None, yaw=None):
    s = s or h / SIZE[k]; w = s if k not in ('ficus', 'cypress') else (min(s, 1.1) if k == 'ficus' else min(1.15, max(.8, s)))
    out[k].append([round(x, 2), round(z, 2), round(float(rng.uniform(0, 360)) if yaw is None else yaw, 1), round(w * float(rng.uniform(.94, 1.06)), 3), round(s, 3)])
A = J('data/trees-ahuza.json')
# Where the photo cars drove is asphalt: a crown found there hangs over the road, so its trunk moves to the nearest free spot.
CAR = []
for f in R.glob('source-assets/pilot-*/photos.json'):
    for p in json.loads(f.read_text(encoding='utf8')):
        if 'computed_geometry' in p: lo, la = p['computed_geometry']['coordinates']; CAR.append([(lo - 34.8715) * 94235, (32.18275 - la) * 110900])
CAR = np.array(CAR); LAY = J('data/street-layout-mid.json'); FR = J(LAY['frame']); t_ = math.radians(FR['dir_deg']); u_ = np.array([math.cos(t_), math.sin(t_)]); v_ = np.array([-u_[1], u_[0]])
def pilot(x, z):                                                   # asphalt in the hand-measured street? None outside it
    q = np.array([x - 300, 245 - z]) - FR['center']; a, c = float(q @ u_), float(q @ v_)
    if not (LAY['extent']['along'][0] < a < LAY['extent']['along'][1] and LAY['extent']['across'][0] < c < LAY['extent']['across'][1]): return None
    I = lambda P_: cv2.pointPolygonTest(np.float32(P_).reshape(-1, 1, 2), (a, c), True)
    return I(LAY['road']) > -.4 and not any(I(i['p']) > .4 for i in LAY['islands'])
def bad(x, z, car=2.4):
    k = pilot(x, z); return bool(k) or (at(D, x, z) or 0) < .9 or (k is None and (at(road, x, z) != 0 or np.hypot(*(CAR - [x, z]).T).min() < car))
MV = {tuple(m[:2]): m[2:] for m in J('data/trees-fix.json')['move']}; moved = lost = 0
def spot(p):
    global moved, lost
    if tuple(p) in MV: return MV[tuple(p)]
    if not bad(*p): return p
    for r in np.arange(.4, 5.6, .4):
        for k in range(20):
            q = [p[0] + r * math.cos(k * .3142), p[1] + r * math.sin(k * .3142)]
            if not bad(*q): moved += 1; return q
    lost += 1; return None
# West Ahuza (x < 298): palms and cypresses were read by eye (data/trees-west.json, tree_marks.py) and replace the automatic ones there.
AS = np.array([[*r['p'][i], *r['p'][i + 1], r['w']] for r in M['r'] if r.get('n') == 'אחוזה' for i in range(len(r['p']) - 1)], float)
def median(p):                                                     # between the two carriageways? then the middle of the gap, else None
    p = np.array(p, float); a = AS[:, :2]; ab = AS[:, 2:4] - a; t = np.clip(((p - a) * ab).sum(1) / np.maximum((ab * ab).sum(1), 1e-9), 0, 1); q = a + t[:, None] * ab; v = q - p; d = np.linalg.norm(v, axis=1)
    i = int(d.argmin()); L = np.linalg.norm(ab, axis=1); n = np.array([-ab[i][1], ab[i][0]]) / L[i]; par = np.abs((ab @ ab[i]) / (L * L[i] + 1e-9)) > .9
    s = v @ n; opp = np.nonzero(par & (s * (s[i] or 1e-9) < 0) & (np.abs(s) > .8 * d) & (d < 11))[0]
    if d[i] > 9 or not len(opp): return None
    j = opp[d[opp].argmin()]; e = lambda k, o: q[k] + (q[o] - q[k]) / max(1e-6, np.linalg.norm(q[o] - q[k])) * AS[k][4] / 2
    m = (e(i, j) + e(j, i)) / 2; return [float(m[0]), float(m[1])]
WF = J('data/trees-fix.json'); WJ = J('data/trees-west.json')
for x, z, nx, nz in WF.get('west_swap', []): min(WJ, key=lambda t: math.dist(t['p'], (x, z)))['p'] = [nx, nz]
WJ = [t for t in WJ if all(math.dist(t['p'], q) > 1.5 for q in WF.get('west_drop', []))] + [{'kind': 'palm', 'p': q} for q in WF.get('west_palms', [])]
west = []; wl = 0
for t in WJ:
    m = median(t['p']); q = m or spot(t['p'])
    if q is None: wl += 1; continue
    if m and any(math.dist(q, w['p']) < (4.5 if t['kind'] == 'palm' == w['kind'] else 1.5) for w in west): continue
    big = t['kind'] == 'cypress' and not m and -225 < q[0] < -175
    west.append({'p': [float(c) for c in q], 'kind': t['kind'], 'hand': 1, 'm': bool(m), 'h': {'palm': 10.5, 'ficus': 9, 'street': 8, 'cypress': 11 if big else 3.6 if m else 6}[t['kind']]})
KEEP = J('data/trees-fix.json').get('west_keep', [])
def auto_ok(t):
    x, z = t['p']
    if x >= 298 or t.get('hand'): return True
    if any(math.dist((x, z), k) < 3 for k in KEEP): return True
    return t['kind'] == 'ficus' and median((x, z)) is None and all(math.dist((x, z), w['p']) > (6 if w['kind'] in ('ficus', 'street') else 3.5) for w in west)
n0 = len(A['trees']); A['trees'] = [t for t in A['trees'] if auto_ok(t)]; print('west: automatic trees dropped', n0 - len(A['trees']), 'read by eye', len(west), 'of them on the median', sum(w['m'] for w in west), 'no room', wl); A['trees'] += west
for t in A['trees']:
    k = t['kind']; h = t['h']
    if k == 'palm' and rng.random() < .12: k = 'palm_dry'
    q = t['p'] if t.get('hand') else spot(t['p'])   # hand-placed ones stay
    if q is None: continue
    put(k, *q, h=max({'palm': 8, 'palm_dry': 8, 'ficus': 7, 'cypress': 3.5, 'street': 8}[k], h))
for x, z, a, w in A['hedge']:
    if pilot(x, z) is not None:                                    # measured street: slide onto the median's own centre line
        q = np.array([x - 300, 245 - z]) - FR['center']; al = float(q @ u_); y = np.arange(-6, 6, .1)
        on = [c for c in y if any(cv2.pointPolygonTest(np.float32(i['p']).reshape(-1, 1, 2), (al, float(c)), False) > 0 and cv2.pointPolygonTest(np.float32(i['p']).reshape(-1, 1, 2), (al + s_, float(c)), False) > 0 for i in LAY['islands'] for s_ in (-.7, .7))]
        if len(on) < 12: continue
        g_ = np.array(FR['center']) + al * u_ + float(np.mean(on)) * v_; x, z, w = round(300 + g_[0], 2), round(245 - g_[1], 2), min(1.8, len(on) * .1 - .8)
        out['hedge'].append([x, z, round(math.degrees(a), 1), 1.05, 1.0, round(w, 2)]); continue
    if not bad(x, z, 1.6): out['hedge'].append([x, z, round(math.degrees(a), 1), 1.05, 1.0, w])
O = J('unreal/raanana-objects.json')['objects']; seen = {}
def ok(x, z, m, gap):
    d = at(D, x, z)
    why = 'outside' if d is None else 'ahuza' if at(ah, x, z) else 'road' if at(road, x, z) else 'building' if d < m else None
    if why is None:
        c = (int(x // gap), int(z // gap))
        if any(math.dist((x, z), q) < gap for i in (-1, 0, 1) for j in (-1, 0, 1) for q in seen.get((gap, c[0] + i, c[1] + j), [])): why = 'crowded'
        else: seen.setdefault((gap, *c), []).append((x, z))
    if why: drop[why] = drop.get(why, 0) + 1
    return why is None
for o, kinds in (('t2', 'palm'), ('t3', 'cypress'), ('t0', 'mix'), ('t1', 'mix')):
    for x, _, z, *_r in O[o]:
        d = at(D, x, z) or 0
        if not ok(x, z, 1.0 if o == 't3' else 2.2, 4): continue
        if kinds == 'mix': k = 'ficus' if d > 6.5 and rng.random() < .3 else 'street'
        else: k = 'palm_dry' if kinds == 'palm' and rng.random() < .15 else kinds
        put(k, x, z, h={'palm': 8.5, 'palm_dry': 8, 'cypress': 6, 'ficus': 8, 'street': 6.5}[k] * float(rng.uniform(.82, 1.2)))
for x, _, z, _a, s, *_ in O['t4'] + O['shrub']:
    if ok(x, z, .5, 1.0): put('bush', x, z, s=float(s) * .85)
(R / 'data/trees-placed.json').write_text(json.dumps(out)); print({k: len(v) for k, v in out.items()}, 'dropped', drop, 'Ahuza moved', moved, 'lost', lost)
if '-v' in __import__('sys').argv:
    for t in A['trees']:
        x, z = t['p']
        if (t.get('hand') or t['kind'] == 'palm') and bad(x, z): print(t['kind'], t['p'], 'hand', t.get('hand'), 'wall %.1f' % at(D, x, z), 'road', at(road, x, z), 'car %.1f' % np.hypot(*(CAR - [x, z]).T).min(), 'pilot', pilot(x, z), '->', spot(t['p']))
    H = [h for h in A['hedge'] if pilot(h[0], h[1]) is not None]; print('pilot hedge', len(H), 'kept', sum(not bad(h[0], h[1], 1.6) for h in H))
    for h in H[::6]:
        q = np.array([h[0] - 300, 245 - h[1]]) - FR['center']; print(h[:2], (q @ u_).round(1), (q @ v_).round(1), pilot(*h[:2]), end=' | ')
