"""Builds every building of Raanana (public/map.json) as a clean model in the same style as the modelled pilot buildings,
so the whole city looks one way: plaster walls, windows with frames and roller shutters, balconies on the street side,
shop fronts where the map says retail, tiled roofs on small houses, solar water heaters and AC units on flat roofs.
  python tools/facade/build_city.py [out.glb]
Buildings that unreal/street-mid.glb already models (the pilot and its neighbours, data/cut-mid.json) are skipped.
Writes unreal/city-model.glb (game frame: metres, x east, y up, z south; one mesh per material per 200 m tile) and
data/cut-city.json: the footprints, grown by 0.6 m, that unreal/scripts/cut_city.py removes from the old city model.
Buildings with a recipe in data/buildings-<name>.json are not handled here (see build_street.py)."""
import json, math, struct, sys
from pathlib import Path
import numpy as np

R = Path(__file__).resolve().parents[2]
OUT = R / (sys.argv[1] if len(sys.argv) > 1 else 'unreal/city-model.glb')
import os
PART = os.environ.get('RR_OUTER')   # "k/n": instead of the centre, part k of n of the rest of the city (data/map-city.json, tools/build_map_city.py)
M = json.loads((R / ('data/map-city.json' if PART else 'public/map.json')).read_text(encoding='utf8'))
UP = np.array([0., 1., 0.])
TILE = 200.0

# ---------------------------------------------------------------- geometry buckets per (tile, material)
G = {}
CUR = ['t0_0']
def tri(mat, P, N, UV):
    b = G.setdefault((CUR[0], mat), ([], [], []))
    P = [np.asarray(p, float) for p in P]
    if np.dot(np.cross(P[1] - P[0], P[2] - P[0]), N) < 0: P = [P[0], P[2], P[1]]; UV = [UV[0], UV[2], UV[1]]
    for p, uv in zip(P, UV):
        b[0].append(p); b[1].append(N); b[2].append(uv)
def quad(mat, a, b, c, d, N, uv=((0, 0), (1, 0), (1, 1), (0, 1))):
    tri(mat, [a, b, c], N, [uv[0], uv[1], uv[2]]); tri(mat, [a, c, d], N, [uv[0], uv[2], uv[3]])

def earclip(pts):
    pts = [np.asarray(p, float) for p in pts]; idx = list(range(len(pts)))
    area = sum(pts[i][0] * pts[(i + 1) % len(pts)][1] - pts[(i + 1) % len(pts)][0] * pts[i][1] for i in range(len(pts)))
    if area < 0: idx.reverse()
    def cross(o, a, b): return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    out = []; guard = 0
    while len(idx) > 3 and guard < 20000:
        guard += 1
        for k in range(len(idx)):
            i0, i1, i2 = idx[k - 1], idx[k], idx[(k + 1) % len(idx)]
            a, b, c = pts[i0], pts[i1], pts[i2]
            if cross(a, b, c) <= 1e-9: continue
            if any(cross(a, b, pts[j]) >= 0 and cross(b, c, pts[j]) >= 0 and cross(c, a, pts[j]) >= 0 for j in idx if j not in (i0, i1, i2)): continue
            out.append((i0, i1, i2)); idx.pop(k); break
        else: break
    if len(idx) == 3: out.append(tuple(idx))
    return out

def cap(mat, fp, y, Nn=UP):
    for i, j, k in earclip(fp):
        tri(mat, [(fp[q][0], y, fp[q][1]) for q in (i, j, k)], Nn, [(fp[q][0] / 4, fp[q][1] / 4) for q in (i, j, k)])

def inside(pt, poly):
    x, y = pt; c = False
    for i in range(len(poly)):
        (x1, y1), (x2, y2) = poly[i], poly[i - 1]
        if (y1 > y) != (y2 > y) and x < x1 + (y - y1) * (x2 - x1) / (y2 - y1): c = not c
    return c
def grow(fp, m=.6):
    c = np.mean(fp, 0); r = np.mean([math.dist(p, c) for p in fp]); k = 1 + m / max(r, 1)
    return [list(c + (np.array(p) - c) * k) for p in fp]

# ---------------------------------------------------------------- roads: which walls face a street
ROADPTS = []
for r in M['r']:
    for a, b in zip(r['p'], r['p'][1:]):
        n = max(1, int(math.dist(a, b) / 4))
        for k in range(n + 1): ROADPTS.append((a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n, r.get('w', 7) / 2))
ROADPTS = np.array(ROADPTS)
def street_dist(p):
    d = np.hypot(ROADPTS[:, 0] - p[0], ROADPTS[:, 1] - p[1]) - ROADPTS[:, 2]
    return float(d.min())

# ---------------------------------------------------------------- building pieces
class Wall:   # one footprint edge; P(s, d, y): s along the wall, d out of it, y up
    def __init__(s_, a, b, out):
        s_.a = np.array(a, float); s_.L = math.dist(a, b); s_.u = (np.array(b, float) - s_.a) / s_.L
        s_.n = np.array([-s_.u[1], s_.u[0]]) * out
        s_.N = np.array([s_.n[0], 0, s_.n[1]]); s_.U = np.array([s_.u[0], 0, s_.u[1]])
    def P(s_, s, d, y): q = s_.a + s_.u * s + s_.n * d; return (q[0], y, q[1])
    def face(s_, mat, s0, s1, d, y0, y1):
        quad(mat, s_.P(s0, d, y0), s_.P(s1, d, y0), s_.P(s1, d, y1), s_.P(s0, d, y1), s_.N, ((s0 / 2, y0 / 2), (s1 / 2, y0 / 2), (s1 / 2, y1 / 2), (s0 / 2, y1 / 2)))
    def box(s_, mat, s0, s1, d0, d1, y0, y1, bottom=True):
        s_.face(mat, s0, s1, d1, y0, y1)
        quad(mat, s_.P(s0, d0, y1), s_.P(s1, d0, y1), s_.P(s1, d1, y1), s_.P(s0, d1, y1), UP)
        if bottom and y0 > .01: quad(mat, s_.P(s0, d0, y0), s_.P(s1, d0, y0), s_.P(s1, d1, y0), s_.P(s0, d1, y0), -UP)
        for s, sg in ((s0, -1), (s1, 1)):
            quad(mat, s_.P(s, d0, y0), s_.P(s, d1, y0), s_.P(s, d1, y1), s_.P(s, d0, y1), s_.U * sg)

def window(w, c, ww, y0, y1, rng, ac):
    w.face('glass', c - ww / 2, c + ww / 2, .01, y0, y1)
    w.box('frame', c - ww / 2 - .06, c + ww / 2 + .06, 0, .1, y0 - .1, y0)          # sill
    dn = rng.choice([0, .25, .5, .8, 1.0]) * (y1 - y0)
    if dn > 0: w.face('shutter', c - ww / 2, c + ww / 2, .03, y1 - dn, y1)
    w.box('shutter', c - ww / 2 - .05, c + ww / 2 + .05, 0, .16, y1, y1 + .16, False)  # shutter box
    if ac: w.box('ac', c + ww / 2 + .2, c + ww / 2 + .95, 0, .28, y0 + .05, y0 + .6)

POI = [(q['x'], q['z']) for q in M.get('poi', []) if q.get('k') not in ('park', 'school', 'place_of_worship', 'synagogue', 'bus_station', 'parking')]
def has_shop(fp):   # a shop, bank, cafe... from the map stands in or right next to this building
    return any(inside((x, z), fp) or min(math.dist((x, z), p) for p in fp) < 6 for x, z in POI)
HP = R / 'data/photo-hints.json'
HINTS = json.loads(HP.read_text()) if HP.exists() else {}   # wall darkness level
HINT_OF = (lambda bi: {}) if PART else (lambda bi: HINTS.get(str(bi)) or {})   # the hints are numbered by the centre's buildings
import sys; sys.path.insert(0, str(R / 'tools/facade')); import palette
DARK = palette.dark_level(HINTS) if HINTS else 0
WALLS = ['wall_p1l', 'wall_p2l', 'wall_p0l', 'wall_p3l', 'wall_p2d', 'wall_p1d', 'wall_p5l', 'wall_p4l']
def building(bi, b):
    fp = [list(map(float, p)) for p in b['p']]
    if len(fp) > 2 and math.dist(fp[0], fp[-1]) < .01: fp = fp[:-1]
    if len(fp) < 3: return False
    area = abs(sum(fp[i][0] * fp[(i + 1) % len(fp)][1] - fp[(i + 1) % len(fp)][0] * fp[i][1] for i in range(len(fp)))) / 2
    if area < 6: return False
    rng = np.random.default_rng(bi); t = b.get('t', 'yes'); lv = int(b.get('l') or 0)
    retail = t in ('retail', 'commercial', 'shop', 'supermarket') or (b.get('st') == 'אחוזה' and t != 'house') or has_shop(fp)
    house = t in ('house', 'detached', 'semidetached_house', 'terrace') or (lv in (0, 1, 2) and area < 260 and not retail and t not in ('public', 'school', 'civic', 'office'))
    small = area < 25 or t in ('shed', 'garage', 'garages', 'roof', 'hut', 'kiosk', 'service', 'transformer_tower')
    gf = 4.2 if retail else 3.0                       # ground floor height
    hint = HINT_OF(bi)
    if lv <= 0 and hint.get('h') and not small:       # measured from Mapillary's 3D points (tools/facade/sfm_hints.py)
        lv = max(1, int(round((hint['h'] - gf - .6) / 3.0)) + 1)
        house = house and lv <= 2
    if lv <= 0: lv = 1 if small else 2 if house else 3 if area < 500 else 4
    lv = min(lv, 30)
    H = gf + (lv - 1) * 3.0
    wall = 'wall_p0l' if house and rng.random() < .6 else WALLS[bi % len(WALLS)]
    if t in ('public', 'school', 'civic', 'office') and rng.random() < .5: wall = 'concrete'
    if hint.get('rgb'): wall = palette.wall_of(hint['rgb'], DARK)           # colour of its own wall in the photos
    c = np.mean(fp, 0); CUR[0] = f't{int(c[0] // TILE)}_{int(c[1] // TILE)}'
    sa = sum(fp[i][0] * fp[(i + 1) % len(fp)][1] - fp[(i + 1) % len(fp)][0] * fp[i][1] for i in range(len(fp)))
    out = 1 if sa < 0 else -1
    # body
    tiled = house and not small and lv <= 2 and area < 400 and rng.random() < .75
    roof_mat = 'roof_flat'
    cap(roof_mat, [tuple(p) for p in fp], H)
    walls = []
    for i in range(len(fp)):
        a, bb = fp[i], fp[(i + 1) % len(fp)]
        if math.dist(a, bb) < .05: continue
        w = Wall(a, bb, out)
        if inside(tuple(np.add((np.add(a, bb) / 2), w.n * .2)), fp): w = Wall(a, bb, -out)   # normal must point out
        walls.append(w); w.face(wall, 0, w.L, 0, 0, H)
    if small: return True
    # the walls that face a street carry balconies and shop fronts
    sd = [street_dist(w.P(w.L / 2, 2, 0)[::2]) for w in walls]
    near = min(sd)
    for w, d in zip(walls, sd):
        front = d < near + 6 and d < 25 and w.L > 4
        nwin = int(w.L // 3.2)
        if nwin < 1: continue
        off = (w.L - nwin * 3.2) / 2
        # ground floor
        if retail and front:
            w.box('fascia', 0, w.L, 0, .35, gf - .8, gf)
            for k in range(nwin):
                s0 = off + 3.2 * k; w.face('glass', s0 + .15, s0 + 3.05, .02, .05, gf - .85)
                w.box('frame', s0 - .1, s0 + .15, 0, .12, 0, gf - .8)
            w.box('frame', w.L - off - .1, w.L - off + .15, 0, .12, 0, gf - .8)
        else:
            for k in range(nwin):
                if house and k == nwin // 2 and front: w.face('frame', off + 3.2 * k + .9, off + 3.2 * k + 2.0, .02, 0, 2.2); continue   # door
                window(w, off + 3.2 * (k + .5), 1.3, 1.0, 2.3, rng, False)
        # upper floors
        balc = front and not house and lv >= 2 and w.L > 6
        for f in range(1, lv):
            y = gf + (f - 1) * 3.0
            for k in range(nwin):
                cc = off + 3.2 * (k + .5)
                if balc and k % 2 == 0: w.face('glass', cc - 1.1, cc + 1.1, .01, y + .05, y + 2.4)   # balcony door
                else: window(w, cc, 1.3, y + 1.0, y + 2.3, rng, k % 3 == 1)
            if balc:   # Israeli balcony: slab and a solid plaster front (sometimes glass rail)
                w.box('concrete', .3, w.L - .3, 0, 1.5, y - .02, y + .18)
                if rng.random() < .3:
                    w.box('frame', .3, w.L - .3, 1.42, 1.5, y + .18, y + 1.1, False); w.box('glass', .3, w.L - .3, 1.44, 1.48, y + .2, y + 1.05, False)
                else:
                    w.box(wall, .3, w.L - .3, 1.36, 1.5, y + .18, y + 1.1)
        if not tiled: w.box(wall, 0, w.L, -.25, .05, H, H + .5, False)   # parapet
        if lv >= 2: w.box(wall, 0, w.L, 0, .12, gf - .1, gf + .08)       # floor line
    # roof
    if tiled:
        cy = np.mean(fp, 0); ridge = H + min(3.0, math.sqrt(area) * .28)
        for i in range(len(fp)):   # pyramid / hipped roof over the footprint, eaves out 0.4 m
            a = cy + (np.array(fp[i]) - cy) * (1 + .4 / max(1, math.dist(fp[i], cy))); bq = cy + (np.array(fp[(i + 1) % len(fp)]) - cy) * (1 + .4 / max(1, math.dist(fp[(i + 1) % len(fp)], cy)))
            P = [(a[0], H, a[1]), (bq[0], H, bq[1]), (cy[0], ridge, cy[1])]
            Nn = np.cross(np.subtract(P[1], P[0]), np.subtract(P[2], P[0])); Nn = Nn / (np.linalg.norm(Nn) + 1e-9)
            if Nn[1] < 0: Nn = -Nn
            tri('roof_tile', P, Nn, [(0, 0), (math.dist(a, bq) / 2, 0), (math.dist(a, bq) / 4, 2)])
    else:
        lw = max(walls, key=lambda w: w.L)
        n_sol = int(min(10, max(1, area / 60))) if lv >= 2 else int(rng.random() < .5)
        for k in range(n_sol):
            for _ in range(8):   # a spot inside the roof
                s = rng.uniform(1.2, lw.L - 1.2) if lw.L > 2.6 else lw.L / 2; dd = -rng.uniform(1.5, 6)
                q = lw.P(s, dd, 0)
                if inside((q[0], q[2]), fp) and inside(tuple(lw.P(s, dd - 1.2, 0)[::2]), fp): break
            else: continue
            # panel tilted to the south (game +z), tank behind it
            x, z = q[0], q[2]
            P = [(x - .9, H + .25, z + .55), (x + .9, H + .25, z + .55), (x + .9, H + 1.0, z - .55), (x - .9, H + 1.0, z - .55)]
            quad('solar', *P, np.array([0, .83, .55]))
            tank = Wall((x - .9, z - .6), (x + .9, z - .6), 1); tank.n = np.array([0., -1.]); tank.N = np.array([0, 0, -1.])
            tank.box('tank', 0, 1.8, 0, .55, H + .9, H + 1.45)
            tank.box('frame', 0, 1.8, -1.15, .1, H, H + .25)
        for k in range(int(min(6, area / 120))):
            s = rng.uniform(1, max(1.1, lw.L - 1)); dd = -rng.uniform(2, 8); q = lw.P(s, dd, 0)
            if inside((q[0], q[2]), fp):
                ac = Wall((q[0] - .45, q[2]), (q[0] + .45, q[2]), 1); ac.box('ac', 0, .9, 0, .6, H, H + .65)
    return True


# ---------------------------------------------------------------- buildings read off the photos (data/buildings-city.json)
# Same recipe format as data/buildings-mid.json (see build_street.py model_building), keyed by map.json building index;
# 'facade' names a straightened wall from tools/facade/wall_photo.py (w<b>_e<j>) or project_facade.py. Signs are crops of it.
import cv2, sys
sys.path.insert(0, str(R / 'tools/facade')); import sign_view
FAC = R / 'source-assets/facades'
RECP = R / 'data/buildings-city.json'
REC = json.loads(RECP.read_text(encoding='utf8')) if RECP.exists() else {}
def clip_half(poly, A, u, s, keep_ge):
    out = []
    for i in range(len(poly)):
        a, b = poly[i], poly[(i + 1) % len(poly)]
        fa = (np.subtract(a, A) @ u) - s; fb = (np.subtract(b, A) @ u) - s
        if not keep_ge: fa, fb = -fa, -fb
        if fa >= 0: out.append(list(a))
        if (fa >= 0) != (fb >= 0):
            w = fa / (fa - fb); out.append(list(np.add(a, w * np.subtract(b, a))))
    return out
def model_recipe(bi, rc):
    fac = rc['facade']; f = json.loads((FAC / f'{fac}.json').read_text())
    (ax, az), (bx, bz) = f['line_game']; A = np.array([ax, az]); L = f['length']; u = (np.array([bx, bz]) - A) / L
    n_g = np.array([f['normal_rec'][0], -f['normal_rec'][1]]); U3 = np.array([u[0], 0, u[1]]); N3 = np.array([n_g[0], 0, n_g[1]])
    c0 = np.mean(M['b'][bi]['p'], 0); CUR[0] = f't{int(c0[0] // TILE)}_{int(c0[1] // TILE)}'
    def P(s, d, y): q = A + u * s + n_g * d; return (q[0], y, q[1])
    def face(mat, s0, s1, d, z0, z1):
        quad(mat, P(s0, d, z0), P(s1, d, z0), P(s1, d, z1), P(s0, d, z1), N3, ((s0 / 2, z0 / 2), (s1 / 2, z0 / 2), (s1 / 2, z1 / 2), (s0 / 2, z1 / 2)))
    def box(mat, s0, s1, d0, d1, z0, z1):
        face(mat, s0, s1, d1, z0, z1)
        quad(mat, P(s0, d0, z1), P(s1, d0, z1), P(s1, d1, z1), P(s0, d1, z1), UP)
        if z0 > .01: quad(mat, P(s0, d0, z0), P(s1, d0, z0), P(s1, d1, z0), P(s0, d1, z0), -UP)
        for s_, sg in ((s0, -1), (s1, 1)):
            quad(mat, P(s_, d0, z0), P(s_, d1, z0), P(s_, d1, z1), P(s_, d0, z1), U3 * sg)
    rng = np.random.default_rng(bi)
    def window(c, w, back, z0, z1, ac=False):
        face('glass', c - w / 2, c + w / 2, back + .02, z0, z1)
        for a, b_, y0, y1 in ((c - w / 2 - .06, c - w / 2, z0, z1), (c + w / 2, c + w / 2 + .06, z0, z1), (c - .025, c + .025, z0, z1), (c - w / 2 - .06, c + w / 2 + .06, z0 - .1, z0)):
            box('frame', a, b_, back, back + .09, y0, y1)
        down = rng.choice([0, 0, .2, .35, .6, 1.0]) * (z1 - z0)
        if down > 0: face('shutter', c - w / 2, c + w / 2, back + .05, z1 - down, z1)
        box('shutter', c - w / 2 - .06, c + w / 2 + .06, back, back + .2, z1, z1 + .18)
        if ac: box('ac', c + w / 2 + .25, c + w / 2 + 1.05, back, back + .3, z0 + .05, z0 + .6)
    def railing(s0, s1, d, z, h=1.0):
        n_ = max(1, int((s1 - s0) / 1.1))
        for k in range(n_ + 1):
            c = s0 + .05 + k * ((s1 - s0 - .1) / n_); box('frame', c - .025, c + .025, d - .07, d - .02, z, z + h)
        box('frame', s0, s1, d - .09, d - .01, z + h - .05, z + h)
    fp0 = [list(map(float, q)) for q in M['b'][bi]['p']]
    if math.dist(fp0[0], fp0[-1]) < .01: fp0 = fp0[:-1]
    for sec in rc['sections']:
        s0, s1 = sec['s']; h = sec['height']
        if h <= 0: continue
        back = sec.get('body_back', 0.0); wall = sec.get('wall', 'wall_cream')
        fp = [q[:] for q in fp0]
        for gx, gz in ((ax, az), (bx, bz)):
            k = min(range(len(fp)), key=lambda i: math.dist(fp[i], (gx, gz))); fp[k] = [gx + n_g[0] * back, gz + n_g[1] * back]
        part = fp
        if s0 > .01: part = clip_half(part, A, u, s0, True)
        if s1 < L - .01 and part: part = clip_half(part, A, u, s1, False)
        if len(part) < 3: continue
        cap('roof_flat', [tuple(q) for q in part], h)
        for i in range(len(part)):
            p_, q_ = part[i], part[(i + 1) % len(part)]
            if math.dist(p_, q_) < .05: continue
            if all(abs((np.subtract(x, A) @ n_g) - back) < .05 for x in (p_, q_)): continue
            w = Wall(p_, q_, 1)
            if inside(tuple(np.add(np.add(p_, q_) / 2, w.n * .2)), part): w = Wall(p_, q_, -1)
            w.face(wall, 0, w.L, 0, 0, h)
        shop = sec.get('shop'); zs = shop['z'][1] if shop else 0.0
        face(wall, s0, s1, back, zs, h)
        if shop:
            ds = shop['d']; face('glass', s0, s1, ds, 0.0, zs)
            if ds - back > .05: quad(wall, P(s0, back, zs), P(s1, back, zs), P(s1, ds, zs), P(s0, ds, zs), -UP)
            pe = shop.get('pillar_every', 0)
            if pe:
                n_ = max(1, round((s1 - s0) / pe))
                for k in range(n_ + 1):
                    sc = s0 + (s1 - s0) * k / n_
                    box(wall, max(s0, sc - .22), min(s1, sc + .22), back, max(ds + .25, 0.0 if back == 0 else -.25), 0.0, zs)
            nm = max(1, round((s1 - s0) / 1.5))
            for k in range(1, nm): sc = s0 + (s1 - s0) * k / nm; box('frame', sc - .03, sc + .03, ds, ds + .05, 0.0, zs)
            box('frame', s0, s1, ds, ds + .06, zs - .08, zs)
        for wr in sec.get('windows', []):
            z0, z1 = wr['z']; ww = wr['w']; pitch = wr['pitch']; n_ = int((s1 - s0) // pitch)
            off = s0 + ((s1 - s0) - n_ * pitch) / 2
            for k in range(n_): window(off + pitch * (k + .5), ww, back, z0, z1, ac=wr.get('ac', True) and k % 3 == 1)
        for b in sec.get('bands', []):
            box(b['mat'], s0, s1, b['d'][0], b['d'][1], b['z'][0], b['z'][1])
            if b.get('railing'): railing(s0, s1, b['d'][1], b['z'][1], b['railing'])
        for b in sec.get('boxes', []):
            box(b['mat'], max(s0, b['s'][0]), min(s1, b['s'][1]), b['d'][0], b['d'][1], b['z'][0], b['z'][1])
        ro = sec.get('roof', {})
        for k in range(ro.get('solar', 0)):
            c = s0 + (s1 - s0) * (k + .5) / ro['solar']; q = P(c, back - 3.5, 0); x, z = q[0], q[2]
            if not inside((x, z), part): continue
            quad('solar', (x - .9, h + .25, z + .55), (x + .9, h + .25, z + .55), (x + .9, h + 1.0, z - .55), (x - .9, h + 1.0, z - .55), np.array([0, .83, .55]))
            t = Wall((x - .9, z - .6), (x + .9, z - .6), 1); t.n = np.array([0., -1.]); t.N = np.array([0, 0, -1.]); t.box('tank', 0, 1.8, 0, .55, h + .9, h + 1.45)
        for k in range(ro.get('ac', 0)):
            c = s0 + (s1 - s0) * (k + .5) / ro['ac']; box('ac', c - .45, c + .45, back - 4, back - 3.4, h, h + .65)
    for i, sg in enumerate(rc.get('signs', [])):
        (a, b), (z0, z1) = sg['s'], sg['z']; zm = (z0 + z1) / 2; sm = (a + b) / 2
        sec = next((x for x in rc['sections'] if x['s'][0] <= sm <= x['s'][1]), rc['sections'][0])
        d = sec.get('body_back', 0.0)
        for bnd in sec.get('bands', []) + sec.get('boxes', []):
            if bnd['z'][0] - .05 <= zm <= bnd['z'][1] + .05: d = max(d, bnd['d'][1])
        d = sg.get('d', d); crop = sign_view.sign(fac, sg)   # one sharp photo (tools/facade/sign_view.py)
        name = f'sign_c{bi}_{i}'; cv2.imwrite(str(FAC / f'{name}.png'), crop); SIGNS.add(name)
        quad(name, P(a, d + .03, z0), P(b, d + .03, z0), P(b, d + .03, z1), P(a, d + .03, z1), N3, ((0, 1), (1, 1), (1, 0), (0, 0)))
    return True
SIGNS = set()

# ---------------------------------------------------------------- which buildings
skip = set()
if PART: REC = {}
cm = R / 'data/cut-mid.json'
street_polys = json.loads(cm.read_text())['polygons'][1:] if cm.exists() else []
for bi, b in enumerate(M['b']):
    c = np.mean([list(map(float, p)) for p in b['p']], 0)
    if any(inside(tuple(c), p) for p in street_polys): skip.add(bi)
import heights, lobby
LIFTS = {}; HALLS = {}; NOHALL = []
# other footprints, for doors that must open onto free ground
CELLS = {}
for f_ in ('public/map.json', 'data/map-city.json'):
    if (R / f_).exists():
        for b_ in json.loads((R / f_).read_text(encoding='utf8'))['b']:
            p_ = [tuple(map(float, q)) for q in b_['p']]; xs, zs = zip(*p_)
            for i_ in range(int(min(xs) // 20), int(max(xs) // 20) + 1):
                for j_ in range(int(min(zs) // 20), int(max(zs) // 20) + 1): CELLS.setdefault((i_, j_), []).append(p_)
def blocked(x, z): return any(inside((x, z), p) for p in CELLS.get((int(x // 20), int(z // 20)), ()))
def hall_kind(b, fp, area):
    t = b.get('t', 'yes'); lv = int(b.get('l') or 0)
    if area < 25 or t in ('shed', 'garage', 'garages', 'roof', 'hut', 'kiosk', 'service', 'transformer_tower'): return None
    if t in ('retail', 'commercial', 'shop', 'supermarket') or (b.get('st') == 'אחוזה' and t != 'house') or has_shop(fp): return 'shop'
    if t in ('public', 'school', 'civic', 'office', 'townhall', 'religious', 'synagogue', 'kindergarten', 'hospital', 'university', 'industrial', 'warehouse', 'sports_hall'): return 'public'
    if t in ('house', 'detached', 'semidetached_house', 'terrace') or (lv in (0, 1, 2) and area < 260): return 'house'
    return 'flats'
BENCHES = []
def hall(bi, b, was):
    fp = [tuple(map(float, p)) for p in b['p']]; fp = fp[:-1] if len(fp) > 3 and math.dist(fp[0], fp[-1]) < .01 else fp
    area = abs(sum(fp[i][0] * fp[(i + 1) % len(fp)][1] - fp[(i + 1) % len(fp)][0] * fp[i][1] for i in range(len(fp)))) / 2; kind = hall_kind(b, fp, area)
    if not kind: return
    k = LIFTS[bi]; base = (lambda x, z: float(heights.H(x, z))) if k[0] == 'slope' else (lambda x, z: k[1]); c = np.mean(fp, 0)
    top = max(float(np.max(np.array(v[0][was.get(q, 0):])[:, 1])) for q, v in G.items() if len(v[0]) > was.get(q, 0) and q[1] in ('roof_flat',)) - base(*c)
    bench = all(math.dist(c, q) > 110 for q in BENCHES); d = lobby.add(G, was, lambda m: (CUR[0], m), fp, base, top, kind, np.random.default_rng(bi + 77), lambda p: street_dist(p), blocked, bench)
    if not d: NOHALL.append((bi, kind, round(area))); return
    if d['bench']: BENCHES.append(tuple(c))
    HALLS[bi] = d
def settle(bi, b, was):   # put a finished building on the real ground (heights.py), with a foundation 3 m down so no gap shows on the low side
    fp = [tuple(map(float, p)) for p in b['p']]; fp = fp[:-1] if len(fp) > 3 and math.dist(fp[0], fp[-1]) < .01 else fp
    sa = sum(fp[i][0] * fp[(i + 1) % len(fp)][1] - fp[(i + 1) % len(fp)][0] * fp[i][1] for i in range(len(fp)))
    for i in range(len(fp)):
        (x0, z0), (x1, z1) = fp[i], fp[(i + 1) % len(fp)]; L = math.dist((x0, z0), (x1, z1))
        if L < .05: continue
        nn = np.array([(z1 - z0) / L, 0, -(x1 - x0) / L]) * (1 if sa > 0 else -1); quad('concrete', (x0, -3, z0), (x1, -3, z1), (x1, 0, z1), (x0, 0, z0), nn)
    k = heights.lift_kind(fp, str(bi) in REC or b.get('t') in ('retail', 'commercial', 'supermarket') or b.get('st') == 'אחוזה' or has_shop(fp)); LIFTS[bi] = k
    for key, v in G.items():
        a = was.get(key, 0)
        if len(v[0]) == a: continue
        P, N, UV = v[0][a:], v[1][a:], v[2][a:]
        if k[0] == 'slope': P, N, UV = heights.subdivide(P, N, UV, 10.0)
        v[0][a:] = list(heights.lift(P, k)); v[1][a:] = list(N); v[2][a:] = list(UV)
CUTP = []; n = 0
if PART:
    k_, n_ = map(int, PART.split('/')); order = sorted(range(len(M['b'])), key=lambda i: M['b'][i]['p'][0][0]); mine = set(order[len(order) * k_ // n_:len(order) * (k_ + 1) // n_]); skip = set(range(len(M['b']))) - mine
for bi, b in enumerate(M['b']):
    if bi in skip: continue
    was = {k: len(v[0]) for k, v in G.items()}
    if (model_recipe(bi, REC[str(bi)]) if str(bi) in REC else building(bi, b)):
        n += 1; settle(bi, b, was); hall(bi, b, was); CUTP.append(grow([list(map(float, p)) for p in b['p']], 2.0))
if not PART: (R / 'data/cut-city.json').write_text(json.dumps({'note': 'Footprints (game x, z), grown 2 m (old balconies stick out), of the buildings in unreal/city-model.glb; unreal/scripts/cut_city.py removes the old city model inside them above 0.3 m. Written by tools/facade/build_city.py.', 'polygons': CUTP}))
(R / (f'data/lifts-outer{PART[0]}.json' if PART else 'data/lifts.json')).write_text(json.dumps(LIFTS)); print('stand level:', sum(k[0] == 'level' for k in LIFTS.values()), 'follow the slope:', sum(k[0] == 'slope' for k in LIFTS.values()))
(R / f'data/lobbies-{PART[0] if PART else "c"}.json').write_text(json.dumps(HALLS))
import collections; print('halls', len(HALLS), dict(collections.Counter(h['kind'] for h in HALLS.values())), 'benches', len(BENCHES), 'none for', len(NOHALL), NOHALL[:12])
print('buildings:', n, 'skipped (in street-mid):', len(skip))

# ---------------------------------------------------------------- materials and GLB
MATS = {'wall_cream': [.92, .88, .79], 'wall_beige': [.78, .68, .55], 'wall_white': [.93, .92, .89], 'concrete': [.66, .65, .62],
        'wall_pink': [.86, .72, .66], 'wall_grey': [.74, .74, .72], 'stone_clad': [.80, .74, .62], 'awning_blue': [.10, .22, .45], 'awning_dark': [.20, .20, .21], 'awning_red': [.55, .12, .10], 'awning_green': [.15, .35, .2],
        'fascia': [.16, .16, .17], 'roof_flat': [.62, .6, .56], 'roof_tile': [.55, .22, .14]}
MATS.update(palette.WALLS)   # linear reflectance
PLAIN = {'glass': ([.05, .07, .09], .08, .6), 'frame': ([.10, .10, .10], .5, .8), 'shutter': ([.42, .43, .44], .45, .7),
         **{k: v for k, v in lobby.MATS.items()}, 'ac': ([.80, .80, .78], .5, .1), 'solar': ([.04, .06, .12], .15, .5), 'tank': ([.72, .72, .70], .4, .6)}
gl = {'asset': {'version': '2.0', 'generator': 'raanana build_city.py'}, 'scene': 0, 'scenes': [{'nodes': []}], 'nodes': [], 'meshes': [],
      'materials': [], 'accessors': [], 'bufferViews': [], 'buffers': [], 'textures': [], 'images': [], 'samplers': [{'wrapS': 33071, 'wrapT': 33071}]}
blob = bytearray(); mats = {}
def view(data, target=None):
    while len(blob) % 4: blob.append(0)
    off = len(blob); blob.extend(data); v = {'buffer': 0, 'byteOffset': off, 'byteLength': len(data)}
    if target: v['target'] = target
    gl['bufferViews'].append(v); return len(gl['bufferViews']) - 1
def material(name):
    if name in mats: return mats[name]
    m = {'name': name, 'pbrMetallicRoughness': {'metallicFactor': 0, 'roughnessFactor': .92}}
    if name.startswith('sign_'):
        ok, enc = cv2.imencode('.jpg', cv2.imread(str(FAC / f'{name}.png')), [cv2.IMWRITE_JPEG_QUALITY, 92])
        gl['images'].append({'name': 'tex_' + name, 'bufferView': view(enc.tobytes()), 'mimeType': 'image/jpeg'})
        gl['textures'].append({'source': len(gl['images']) - 1, 'sampler': 0}); m['pbrMetallicRoughness']['baseColorTexture'] = {'index': len(gl['textures']) - 1}
    elif name in MATS: m['pbrMetallicRoughness']['baseColorFactor'] = [*MATS[name], 1]
    else:
        c, r_, mt = PLAIN[name]; m['pbrMetallicRoughness'].update({'baseColorFactor': [*c, 1], 'roughnessFactor': r_, 'metallicFactor': mt})
    gl['materials'].append(m); mats[name] = len(gl['materials']) - 1; return mats[name]
ntri = 0
for (tile, name), (P, N, UV) in sorted(G.items()):
    if not P: continue
    P = np.array(P, np.float32); N = np.array(N, np.float32); UV = np.array(UV, np.float32); ntri += len(P) // 3
    acc = []
    for arr, typ in ((P, 'VEC3'), (N, 'VEC3'), (UV, 'VEC2')):
        a = {'bufferView': view(arr.tobytes(), 34962), 'componentType': 5126, 'count': len(arr), 'type': typ}
        if arr is P: a['min'] = P.min(0).tolist(); a['max'] = P.max(0).tolist()
        gl['accessors'].append(a); acc.append(len(gl['accessors']) - 1)
    nm = f'{"co" + PART[0] if PART else "cm"}_{name}_{tile}'.replace('-', 'm')
    gl['meshes'].append({'name': nm, 'primitives': [{'attributes': {'POSITION': acc[0], 'NORMAL': acc[1], 'TEXCOORD_0': acc[2]}, 'material': material(name)}]})
    gl['nodes'].append({'name': nm, 'mesh': len(gl['meshes']) - 1}); gl['scenes'][0]['nodes'].append(len(gl['nodes']) - 1)
while len(blob) % 4: blob.append(0)
gl['buffers'].append({'byteLength': len(blob)})
js = json.dumps(gl, separators=(',', ':')).encode()
while len(js) % 4: js += b' '
OUT.write_bytes(struct.pack('<III', 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(blob)) + struct.pack('<II', len(js), 0x4E4F534A) + js + struct.pack('<II', len(blob), 0x004E4942) + bytes(blob))
print(f'wrote {OUT}: {len(gl["meshes"])} meshes, {ntri} triangles, {len(blob) / 1e6:.1f} MB')
