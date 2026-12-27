"""Straightens Mapillary 360 photos onto one flat building wall, with Mapillary's own poses (checked against the joint
solve of the pilot: within 0.2 degrees and 15 cm). Simpler than project_facade.py: no depth from a splat, the wall is
the footprint edge; good for reading a building by eye and for cropping its signs.
  python tools/facade/wall_photo.py <photo set> <building index> [edge] [metres per pixel]
<photo set>: source-assets/pilot-<set>/ (photos/ and photos.json from tools/fetch_pilot.py).
--flat: also use ordinary (perspective) photos, such as dashcams.
edge: footprint edge index; default = every edge longer than 4 m that faces a street and has photos.
Writes source-assets/facades/w<b>_e<j>.png (+ .json with the wall line, like project_facade.py) and prints them."""
import json, math, sys
from pathlib import Path
import numpy as np, cv2

R = Path(__file__).resolve().parents[2]
FLAT = '--flat' in sys.argv; sys.argv = [a for a in sys.argv if a != '--flat']
SET = sys.argv[1]; BI = int(sys.argv[2]); EDGE = int(sys.argv[3]) if len(sys.argv) > 3 and sys.argv[3] != '-' else None
MPP = float(sys.argv[4]) if len(sys.argv) > 4 else .03
PH = R / f'source-assets/pilot-{SET}'; OUT = R / 'source-assets/facades'; OUT.mkdir(exist_ok=True)
M = json.loads((R / 'public/map.json').read_text(encoding='utf8'))
CAMH = 2.5        # roof-mounted 360 cameras: about 2.5 m above the street
K = 5             # views per texel for the median

def gxz(p):
    lon, lat = p['computed_geometry']['coordinates']; return np.array([(lon - 34.8715) * 94235, (32.18275 - lat) * 110900])
FLAT = FLAT     # --flat: also use ordinary (perspective) photos, e.g. dashcams: camera about 1.4 m up
PANO = []
for p in json.loads((PH / 'photos.json').read_text(encoding='utf8')):
    f = PH / 'photos' / f"{int(p['id'])}.jpg"
    if not f.exists() or not p.get('computed_rotation') or 'computed_geometry' not in p: continue
    pano = p.get('is_pano', p.get('camera_type') == 'spherical')
    cam = None if pano else (p.get('camera_parameters') or [.8, 0, 0])
    if not pano and (not FLAT or p.get('camera_type') not in ('perspective', None)): continue
    Rm, _ = cv2.Rodrigues(np.array(p['computed_rotation'], float))
    PANO.append((f, Rm, gxz(p), cam))

def to_rec(g, y):   # game (x, z) + height -> reconstruction frame used by Mapillary rotations: x east, y north, z up
    return np.stack([g[..., 0], -g[..., 1], y], -1)

def wall(e):
    fp = [list(map(float, q)) for q in M['b'][BI]['p']]
    if math.dist(fp[0], fp[-1]) < .01: fp = fp[:-1]
    a, b = np.array(fp[e]), np.array(fp[(e + 1) % len(fp)]); L = math.dist(a, b); u = (b - a) / L
    n = np.array([-u[1], u[0]]); mid = (a + b) / 2
    c = np.mean(fp, 0)
    if np.dot(mid + n * .3 - c, n) < 0: n = -n                  # out of the building (good enough for convex-ish footprints)
    right = np.array([n[1], -n[0]])                               # a viewer on the street, facing the wall: their right (game x east, z south)
    if np.dot(u, right) < 0: a, b, u = b, a, -u                  # s runs left to right as that viewer sees it
    return a, b, L, u, n

def straighten(e, H=None):
    a, b, L, u, n = wall(e)
    lv = int(M['b'][BI].get('l') or 0); H = H or max(8.0, min(40.0, (lv or 4) * 3.2 + 4))
    W, Hh = int(L / MPP), int(H / MPP)
    s = (np.arange(W) + .5) * MPP; y = H - (np.arange(Hh) + .5) * MPP
    S, Y = np.meshgrid(s, y); G = a + S[..., None] * u                 # game x, z of each texel
    X = to_rec(G, Y).reshape(-1, 3); N3 = np.array([n[0], -n[1], 0.])
    views = []
    for f, Rm, c, cam in PANO:
        if np.dot(c - a, n) < 1: continue                            # behind the wall
        mid = a + u * L / 2
        if math.dist(c, mid) > L / 2 + 40: continue
        views.append((f, Rm, np.array([c[0], -c[1], CAMH if cam is None else 1.4]), cam))
    if not views: return None
    best_w = np.zeros((K, len(X)), np.float32); best_c = np.zeros((K, len(X), 3), np.uint8)
    for f, Rm, ctr, cam in views:
        ray = X - ctr; dist = np.linalg.norm(ray, axis=1); cosang = -(ray @ N3) / dist
        dp = ray @ Rm.T
        img = cv2.imread(str(f)); Hp, Wp = img.shape[:2]
        if cam is None:
            lon = np.arctan2(dp[:, 0], dp[:, 2]); lat = np.arcsin(np.clip(-dp[:, 1] / dist, -1, 1))
            px = ((lon / (2 * np.pi) + .5) * Wp - .5).astype(np.float32); py = ((.5 - lat / np.pi) * Hp - .5).astype(np.float32)
            inview = lat > np.radians(-28)                               # below that: the camera car's roof
        else:                                                            # OpenSfM perspective: focal and k1, k2 relative to the larger side
            fz, k1, k2 = cam; zc = np.maximum(dp[:, 2], 1e-3); xn = dp[:, 0] / zc; yn = dp[:, 1] / zc
            r2 = xn * xn + yn * yn; d = 1 + k1 * r2 + k2 * r2 * r2; Sx = max(Wp, Hp)
            px = (fz * d * xn * Sx + Wp / 2 - .5).astype(np.float32); py = (fz * d * yn * Sx + Hp / 2 - .5).astype(np.float32)
            inview = (dp[:, 2] > .5) & (px > 2) & (px < Wp - 3) & (py > 2) & (py < Hp * .82) & (r2 < 1.2)   # bottom: dashboard / bonnet
        col = cv2.remap(img, px.reshape(Hh, W), py.reshape(Hh, W), cv2.INTER_LINEAR, borderMode=cv2.BORDER_CONSTANT).reshape(-1, 3)
        ok = (cosang > .3) & (dist < 40) & inview
        w = (cosang ** 2 / (dist / 10) ** 2).astype(np.float32); w[~ok] = 0
        lo = np.argmin(best_w, 0); idx = np.nonzero(w > best_w[lo, np.arange(len(w))])[0]
        best_w[lo[idx], idx] = w[idx]; best_c[lo[idx], idx] = col[idx]
    order = np.argsort(best_c.astype(np.int32).sum(2), 0)
    wc = np.take_along_axis(best_w, order, 0); cc = np.take_along_axis(best_c, order[..., None], 0)
    cum = np.cumsum(wc, 0); pick = np.argmax(cum >= cum[-1][None] / 2, 0)
    med = cc[pick, np.arange(cc.shape[1])]
    alpha = (cum[-1] > 0).astype(np.uint8) * 255
    out = np.dstack([med.reshape(Hh, W, 3), alpha.reshape(Hh, W)])
    name = f'w{BI}_e{e}'
    cv2.imwrite(str(OUT / f'{name}.png'), out)
    (OUT / f'{name}.json').write_text(json.dumps({'building': BI, 'edge': e, 'line_game': [a.tolist(), b.tolist()], 'length': L, 'height': H, 'mpp': MPP,
                                                   'normal_rec': [n[0], -n[1]], 'views': len(views), 'note': 'flat wall, Mapillary poses (tools/facade/wall_photo.py)'}))
    return name, len(views)

fp = M['b'][BI]['p']; ne = len(fp) - (1 if math.dist(fp[0], fp[-1]) < .01 else 0)
edges = [EDGE] if EDGE is not None else [e for e in range(ne) if wall(e)[2] > 4]
for e in edges:
    r = straighten(e)
    if r: print(*r)
