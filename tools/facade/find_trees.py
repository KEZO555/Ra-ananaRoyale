"""Finds the real trees along a street from Mapillary's 3D points (source-assets/pilot-*/sfm, cached by sfm_hints.py).
  python tools/facade/find_trees.py <points.npy> [preview.png x0 x1 z0 z1]   -> data/trees-ahuza.json
points: [x, z, height above street, r, g, b] near the street. Green points are split by height: a tall crown with little
under it is a palm, a crown that starts low is a broad tree (ficus), a narrow low+middle column on the median is a cypress,
low green on the median is a hedge. Every density is divided by the density of all points there (some places have many more photos)."""
import sys, json, math
from pathlib import Path
import numpy as np, cv2
R = Path(__file__).resolve().parents[2]
M = json.loads((R / 'public/map.json').read_text(encoding='utf8'))
A = np.load(sys.argv[1]); S = 2                                   # cells per metre
W_ = [r for r in M['r'] if r.get('n') == 'אחוזה']
SEG = np.array([[*r['p'][i], *r['p'][i + 1], r['w']] for r in W_ for i in range(len(r['p']) - 1)], float)
OTHER = np.array([[*r['p'][i], *r['p'][i + 1], r['w']] for r in M['r'] if r.get('n') != 'אחוזה' and r.get('big') is not False for i in range(len(r['p']) - 1)], float)
x0, z0 = np.floor(A[:, :2].min(0)); x1, z1 = np.ceil(A[:, :2].max(0)); W, H = int((x1 - x0) * S), int((z1 - z0) * S)
r, g, b = A[:, 3], A[:, 4], A[:, 5]; leaf = (g > r + 3) & (g > b + 8)
def dens(m, s):
    h = np.histogram2d(A[m, 1], A[m, 0], bins=(H, W), range=((z0, z1), (x0, x1)))[0].astype(np.float32); return cv2.GaussianBlur(h, (0, 0), s * S)
N = dens(A[:, 2] > .5, 9) + .02
z = A[:, 2]; hi = dens(leaf & (z > 6.5) & (z < 18), 1.1) / N; mid = dens(leaf & (z > 2.8) & (z < 6), 1.1) / N
col = dens(leaf & (z > 1.6) & (z < 5.5), .55) / N; low = dens(leaf & (z > .4) & (z < 1.8), .8) / N
inb = np.zeros((H, W), np.uint8)
for q in M['b']: cv2.fillPoly(inb, [np.int32([[(x - x0) * S, (y - z0) * S] for x, y in q['p']])], 1)
BD = cv2.distanceTransform(1 - inb, cv2.DIST_L2, 5) / S
def near(p, seg=SEG):
    a = seg[:, :2]; ab = seg[:, 2:4] - a; t = np.clip(((p - a) * ab).sum(1) / np.maximum((ab * ab).sum(1), 1e-9), 0, 1)
    c = a + t[:, None] * ab; d = np.linalg.norm(p - c, axis=1); i = int(np.argmin(d - seg[:, 4] / 2)); return d[i], c[i], seg[i, 4], i
def median(p):                                                     # between the two carriageways?
    d, c, w, _ = near(p)
    if d < .3: return False
    u = (p - c) / d; return any(near(p + u * k)[0] < .8 for k in range(1, 16))
def settle(p, kind):                                               # trunk off the asphalt, on the side where the crown is
    for _ in range(4):
        d, c, w, _i = near(p); need = w / 2 + (.9 if kind != 'cypress' else .7)
        if d >= need: break
        u = (p - c) / max(d, .05); p = c + u * need
    d2, c2, w2, _i = near(p, OTHER)
    if d2 < w2 / 2 + .4: return None
    if near(p)[0] < near(p)[2] / 2 + .3: return None
    j, i = int((p[1] - z0) * S), int((p[0] - x0) * S)
    return None if not (0 <= i < W and 0 <= j < H) or inb[j, i] else p
def peaks(D, rad, thr):
    k = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (int(rad * S) * 2 + 1,) * 2); m = (D >= cv2.dilate(D, k)) & (D > thr)
    j, i = np.nonzero(m); o = np.argsort(-D[j, i]); return [(np.array([x0 + (i[q] + .5) / S, z0 + (j[q] + .5) / S]), float(D[j[q], i[q]])) for q in o]
def at(D, p): return float(D[min(H - 1, max(0, int((p[1] - z0) * S))), min(W - 1, max(0, int((p[0] - x0) * S)))])
LF = A[leaf & (z > 1.5) & (z < 20), :3]; LF = LF[np.argsort(LF[:, 0])]           # leaves sorted by x: fast lookups
def top(p, rad):
    Q = LF[np.searchsorted(LF[:, 0], p[0] - rad):np.searchsorted(LF[:, 0], p[0] + rad)]; Q = Q[np.abs(Q[:, 1] - p[1]) < rad]
    return float(np.percentile(Q[:, 2], 95)) if len(Q) > 20 else None
def width(p, v, rad=6):                                            # narrow side of the crown (m, std): palms are small, also in a row
    j, i = int((p[1] - z0) * S), int((p[0] - x0) * S); k = rad * S; D = hi[max(0, j - k):j + k + 1, max(0, i - k):i + k + 1]
    w = np.clip(D - .35 * v, 0, None); y, x = np.mgrid[:D.shape[0], :D.shape[1]] / S; w = w * (np.hypot(x - min(i, k) / S, y - min(j, k) / S) < rad)
    c = np.cov(np.c_[x.ravel(), y.ravel()].T, aweights=w.ravel() + 1e-9); return float(np.sqrt(np.linalg.eigvalsh(c)[0]))
def off_wall(q, n=1.4):                                            # a crown over the wall: the trunk stands on the pavement in front
    for _ in range(12):
        if at(BD, q) >= n: return q
        d, c, w, _i = near(q)
        if d < w / 2 + 1: return None
        q = q + (c - q) / d * .3
    return None
WD = 1.75
FX = json.loads((R / 'data/trees-fix.json').read_text())            # read by eye from the street photos: boxes [x0, x1, z0, z1]
def boxed(k, p): return any(a <= p[0] <= b and c <= p[1] <= d for a, b, c, d in FX[k])
T = [dict(p=q, kind='palm', h=11, r=5, v=1, hand=1) for q in FX['palms']]
def free(p, rad): return all(math.dist(p, t['p']) > (rad + t['r']) * .5 for t in T)
for p, v in peaks(col, 1.2, .035):                                 # cypresses: median only, narrow, no wide crown above
    if not median(p) or at(hi, p) > at(mid, p) * .8: continue
    q = settle(p, 'cypress')
    if q is None or not free(q, 1.6): continue
    h = top(p, 1.0)
    if h and h > 3.2: T.append(dict(p=[round(float(c), 2) for c in q], kind='cypress', h=round(min(h, 7), 1), r=1.6, v=round(v, 3)))
for p, v in peaks(hi, 3.0, .03):
    ratio = at(mid, p) / v; wd = width(p, v); kind = 'palm' if ratio < .09 and wd < WD and not boxed('ficus', p) else 'ficus'; rad = 5 if kind == 'palm' else 7
    q = p if near(p)[0] > 3 and at(BD, p) < 1.4 and kind == 'palm' else settle(p, kind)
    if q is not None and kind == 'palm': q = off_wall(q)
    if q is None or not free(q, rad): continue
    if at(BD, q) < (2.5 if kind == 'ficus' else 1.2): continue        # green signs and awnings on a wall
    d_ = near(q)[0]
    if d_ > 22 or (d_ > 14 and v < .06): continue                    # far from the cameras: ghosts
    if boxed('none', q): continue
    h = top(p, 2.5)
    if boxed('street', q): kind = 'street'
    if h: T.append(dict(p=[round(float(c), 2) for c in q], kind=kind, h=round(min(h, 14), 1), r=rad, v=round(v, 3), ratio=round(ratio, 2), wd=round(wd, 2)))
HG = []                                                            # hedge: 1 m steps along the median centre line
for s in SEG:
    L = math.hypot(s[2] - s[0], s[3] - s[1]); u = (s[2:4] - s[:2]) / max(L, .01)
    for sg in (1, -1):
        n = np.array([-u[1], u[0]]) * sg
        for k in range(int(L)):
            c = s[:2] + u * (k + .5); e = next((e for e in np.arange(s[4] / 2 + 1, 16, .5) if near(c + n * e)[0] - near(c + n * e)[2] / 2 < .4), None)
            if e is None or e < s[4] / 2 + 1.5 or not median(c + n * (s[4] / 2 + .8)): continue
            a0 = s[4] / 2; O_ = np.arange(a0 + .9, max(e - .8, a0 + 1), .25); m_ = c + n * O_[int(np.argmax([at(low, c + n * o) for o in O_]))]
            if at(low, m_) > .05 and all(math.dist(m_, q[:2]) > .9 for q in HG): HG.append([round(float(m_[0]), 2), round(float(m_[1]), 2), round(math.atan2(u[1], u[0]), 3), round(max(.8, min(2.6, e - a0 - 1.2)), 2)])
from collections import Counter
print(Counter(t['kind'] for t in T), 'hedge m', len(HG))
(R / 'data/trees-ahuza.json').write_text(json.dumps({'trees': T, 'hedge': HG}))
if len(sys.argv) > 2:
    a0, a1, b0, b1 = map(float, sys.argv[3:7]); s = 8; im = np.zeros((H, W, 3), np.float32)
    for c, D in enumerate((low, mid, hi)): im[..., c] = np.clip(D / .12, 0, 1) ** .6 * 170
    im = im[int((b0 - z0) * S):int((b1 - z0) * S), int((a0 - x0) * S):int((a1 - x0) * S)].astype(np.uint8); im = cv2.resize(im, None, fx=s / S, fy=s / S)
    P = lambda q: (int((q[0] - a0) * s), int((q[1] - b0) * s))
    for q in M['b']: cv2.polylines(im, [np.int32([P(c) for c in q['p']])], True, (130, 130, 130), 1)
    for r_ in W_: cv2.polylines(im, [np.int32([P(c) for c in r_['p']])], False, (90, 90, 90), int(r_['w'] * s) if 0 else 1)
    for q in HG: cv2.circle(im, P(q), 2, (255, 200, 0), -1)
    for t in T: cv2.circle(im, P(t['p']), int(t['r'] * s / 2), {'palm': (80, 80, 255), 'ficus': (0, 255, 255), 'cypress': (0, 255, 0), 'street': (255, 0, 255)}[t['kind']], 2); cv2.putText(im, '%.0f' % t['h'], P(t['p']), 0, .45, (255, 255, 255), 1)
    cv2.imwrite(sys.argv[2], im)

if '-v' in sys.argv:
    for t in T:
        if t['kind'] != 'cypress' and 430 < t['p'][0] < 690: print(t)
