"""Builds the clean street and the photo-textured buildings of the pilot as one GLB for Unreal.
  python tools/facade/build_street.py [data/street-layout-mid.json] [out.glb]
Layout: hand-measured kerbs, median, lanes and crossings (see the layout file's note).
Buildings: footprints from public/map.json; the street walls are relief meshes (one depth per 25 cm band, from
tools/facade/project_facade.py) carrying the straightened photo; other walls plaster, flat roofs.
Everything is clipped to the layout's extent, the same box that unreal/scripts/cut_city.py removes from the modelled city.
Output frame = the game's: metres, x east, y up, z south (like unreal/raanana-city.glb)."""
import json, math, struct, sys
from pathlib import Path
import numpy as np, cv2
sys.path.insert(0, str(Path(__file__).resolve().parent)); import heights

R = Path(__file__).resolve().parents[2]
LAY = json.loads((R / (sys.argv[1] if len(sys.argv) > 1 else 'data/street-layout-mid.json')).read_text(encoding='utf8'))
OUT = R / (sys.argv[2] if len(sys.argv) > 2 else 'unreal/street-mid.glb')
FR = json.loads((R / LAY['frame']).read_text())
A_ = math.radians(FR['dir_deg']); UA = np.array([math.cos(A_), math.sin(A_)]); US = np.array([-math.sin(A_), math.cos(A_)]); C0 = np.array(FR['center'])
KERB = LAY['kerb']; EXT = LAY['extent']

def st2game(t, s):
    r = C0 + t * UA + s * US
    return 300 + r[0], 245 - r[1]
def game2st(x, z):
    d = np.array([x - 300, 245 - z]) - C0
    return d @ UA, d @ US

# ---------------------------------------------------------------- geometry buckets per material
G = {}
NOCLIP = [False]   # buildings are built whole; the city model loses every building the street box touches
def tri(mat, P, N, UV):
    b = G.setdefault(mat, ([], [], []))
    P = [np.asarray(p, float) for p in P]
    if np.dot(np.cross(P[1] - P[0], P[2] - P[0]), N) < 0: P = [P[0], P[2], P[1]]; UV = [UV[0], UV[2], UV[1]]
    for poly in ([[(p, uv) for p, uv in zip(P, UV)]] if NOCLIP[0] else clip([(p, uv) for p, uv in zip(P, UV)])):
        for i in range(1, len(poly) - 1):
            for p, uv in (poly[0], poly[i], poly[i + 1]):
                b[0].append(p); b[1].append(N); b[2].append(uv)
def quad(mat, a, b, c, d, N, uva, uvb, uvc, uvd):
    tri(mat, [a, b, c], N, [uva, uvb, uvc]); tri(mat, [a, c, d], N, [uva, uvc, uvd])

def clip(poly):
    # keep the part inside the layout extent (in the street frame); y is height, untouched
    for k, lo, sign in (('along', 0, 1), ('along', 1, -1), ('across', 0, 1), ('across', 1, -1)):
        lim = EXT[k][lo]; ax = 0 if k == 'along' else 1
        def f(p): return sign * (game2st(p[0][0], p[0][2])[ax] - lim)
        out = []
        for i in range(len(poly)):
            a, b = poly[i], poly[(i + 1) % len(poly)]; fa, fb = f(a), f(b)
            if fa >= 0: out.append(a)
            if (fa >= 0) != (fb >= 0):
                w = fa / (fa - fb); out.append((a[0] + w * (b[0] - a[0]), tuple(np.add(a[1], w * np.subtract(b[1], a[1])))))
        poly = out
        if len(poly) < 3: return []
    return [poly]

def earclip(pts):
    # simple polygon (list of 2D points) -> triangles as index triples
    pts = [np.asarray(p, float) for p in pts]; idx = list(range(len(pts)))
    area = sum(pts[i][0] * pts[(i + 1) % len(pts)][1] - pts[(i + 1) % len(pts)][0] * pts[i][1] for i in range(len(pts)))
    if area < 0: idx.reverse()
    def cross(o, a, b): return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    out = []; guard = 0
    while len(idx) > 3 and guard < 10000:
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

UP = np.array([0., 1., 0.])
def flat(mat, poly_st, y, scale):
    g = [st2game(*p) for p in poly_st]
    for i, j, k in earclip(poly_st):
        P = [(g[q][0], y, g[q][1]) for q in (i, j, k)]
        tri(mat, P, UP, [(p[0] / scale, p[2] / scale) for p in P])
def walls(mat_of, poly_st, y0, y1, closed=True, outward=1):
    # vertical faces along a polyline; outward=+1: normal to the right of travel in the street frame
    n = len(poly_st); run = 0.
    for i in range(n if closed else n - 1):
        a, b = poly_st[i], poly_st[(i + 1) % n]; L = math.dist(a, b)
        if L < 1e-6: continue
        ga, gb = st2game(*a), st2game(*b)
        d = np.array([gb[0] - ga[0], 0, gb[1] - ga[1]]) / L; N = np.cross(d, UP) * outward
        quad(mat_of(i, run), (ga[0], y0, ga[1]), (gb[0], y0, gb[1]), (gb[0], y1, gb[1]), (ga[0], y1, ga[1]), N,
             (run, y0), (run + L, y0), (run + L, y1), (run, y1))
        run += L

# ---------------------------------------------------------------- ground
road = LAY['road']
flat('asphalt', road, 0.0, 4.0)
# the sidewalks: the extent minus the road. The road touches the extent at its west/east ends and in the side streets,
# so the four corner blocks are the road boundary chains closed by the extent's corners.
def on_edge(p): return abs(p[0] - EXT['along'][0]) < 1e-6 or abs(p[0] - EXT['along'][1]) < 1e-6 or abs(p[1] - EXT['across'][0]) < 1e-6 or abs(p[1] - EXT['across'][1]) < 1e-6
n = len(road); breaks = [i for i in range(n) if on_edge(road[i]) and on_edge(road[(i + 1) % n])]
for bi, i in enumerate(breaks):
    j = breaks[(bi + 1) % len(breaks)]
    chain = []; k = (i + 1) % n
    while True:
        chain.append(road[k])
        if k == j: break
        k = (k + 1) % n
    # close the chain along the extent boundary, outside the road (clockwise around the extent from chain end to start)
    corners = [(EXT['along'][1], EXT['across'][1]), (EXT['along'][1], EXT['across'][0]), (EXT['along'][0], EXT['across'][0]), (EXT['along'][0], EXT['across'][1])]
    def perim(p):   # position along the extent boundary, clockwise from the north-west corner
        (t0, t1), (s0, s1) = EXT['along'], EXT['across']
        if abs(p[1] - s1) < 1e-6: return p[0] - t0
        if abs(p[0] - t1) < 1e-6: return (t1 - t0) + (s1 - p[1])
        if abs(p[1] - s0) < 1e-6: return (t1 - t0) + (s1 - s0) + (t1 - p[0])
        return 2 * (t1 - t0) + (s1 - s0) + (p[1] - s0)
    P = 2 * ((EXT['along'][1] - EXT['along'][0]) + (EXT['across'][1] - EXT['across'][0]))
    a, b = perim(chain[-1]), perim(chain[0]); edge_pts = [perim(q) for q in road if on_edge(q)]
    def inside(x, lo, hi): return 0 < (x - lo) % P < (hi - lo) % P
    if not any(inside(x, a, b) for x in edge_pts):      # clockwise from the chain's end back to its start
        blk = chain + sorted([c for c in corners if inside(perim(c), a, b)], key=lambda c: (perim(c) - a) % P)
    else:                                                 # counter-clockwise
        blk = chain + sorted([c for c in corners if inside(perim(c), b, a)], key=lambda c: (a - perim(c)) % P)
    flat('paver', blk, KERB, 2.0)
# kerbs: faces along the road boundary that is not on the extent, painted where measured
paint = []
for kp in LAY['kerb_paint']:
    i0 = min(range(n), key=lambda i: math.dist(road[i], kp['from'])); i1 = min(range(n), key=lambda i: math.dist(road[i], kp['to']))
    paint.append((i0, i1, kp['colours']))
def kerb_mat(i, run):
    for i0, i1, cols in paint:
        if (i0 <= i < i1) if i0 <= i1 else (i >= i0 or i < i1): return 'paint_' + cols[int(run // 1.0) % 2]
    return 'kerb'
def kerb_faces(poly, mat_of, outward):
    for i in range(len(poly)):
        a, b = poly[i], poly[(i + 1) % len(poly)]
        if on_edge(a) and on_edge(b): continue
        L = math.dist(a, b); m = max(1, int(L / 1.0)); run = 0
        for q in range(m):   # 1 m pieces so the paint alternates
            p0 = np.add(a, np.subtract(b, a) * q / m); p1 = np.add(a, np.subtract(b, a) * (q + 1) / m)
            walls(lambda *_: mat_of(i, run), [list(p0), list(p1)], 0.0, KERB, closed=False, outward=outward); run += L / m
area = sum(road[i][0] * road[(i + 1) % n][1] - road[(i + 1) % n][0] * road[i][1] for i in range(n))
kerb_faces(road, kerb_mat, -1 if area > 0 else 1)   # faces point into the road
for isl in LAY['islands']:
    p = isl['p']; flat('grass' if isl['kind'] == 'planted' else 'paver', p, KERB, 3.0 if isl['kind'] == 'planted' else 2.0)
    a2 = sum(p[i][0] * p[(i + 1) % len(p)][1] - p[(i + 1) % len(p)][0] * p[i][1] for i in range(len(p)))
    kerb_faces(p, lambda i, run: 'paint_' + ('black' if int(run) % 2 else 'white'), 1 if a2 > 0 else -1)
# markings, a few millimetres above the asphalt
def strip(mat, a, b, w, y=.006):
    a, b = np.asarray(a, float), np.asarray(b, float); d = (b - a) / np.linalg.norm(b - a); nrm = np.array([-d[1], d[0]]) * w / 2
    pts = [a - nrm, b - nrm, b + nrm, a + nrm]; flat(mat, [list(p) for p in pts], y, 1.0)
for ln in LAY['lines']:
    on, off = ln['dash']; p = ln['p']
    for i in range(len(p) - 1):
        a, b = np.array(p[i], float), np.array(p[i + 1], float); L = np.linalg.norm(b - a); d = (b - a) / L
        if on == 0: strip('paint_white', a, b, .12); continue
        x = 0.
        while x < L: strip('paint_white', a + d * x, a + d * min(L, x + on), .12); x += on + off
for cr in LAY['crossings']:
    a, b = np.array(cr['from'], float), np.array(cr['to'], float); L = np.linalg.norm(b - a); d = (b - a) / L; w = cr['width']
    nrm = np.array([-d[1], d[0]])
    x = .4
    while x + .5 < L - .2:
        m = a + d * (x + .25); strip('paint_white', m - nrm * w / 2, m + nrm * w / 2, .5); x += 1.0

# ---------------------------------------------------------------- buildings
def slab(poly, A, u, lo, hi):
    # the part of a 2D polygon (game x, z) between lo and hi along direction u from A (Sutherland-Hodgman, two cuts)
    for lim, sgn in ((lo, 1), (hi, -1)):
        if lim is None: continue
        f = lambda p: sgn * ((np.subtract(p, A) @ u) - lim); out = []
        for i in range(len(poly)):
            p, q = poly[i], poly[(i + 1) % len(poly)]; fp_, fq = f(p), f(q)
            if fp_ >= 0: out.append(p)
            if (fp_ >= 0) != (fq >= 0): w = fp_ / (fp_ - fq); out.append([p[0] + w * (q[0] - p[0]), p[1] + w * (q[1] - p[1])])
        poly = out
        if len(poly) < 3: return []
    return poly

def segments(coltop, step=.5, Hmax=99., min_w=2.5, jump=1.0):
    # building height along the facade from the photo skyline: smoothed over 3 m, new height where it changes by more than `jump`
    h = np.array(coltop, float); k = int(1.5 / step)
    h = np.array([np.median(h[max(0, i - k):i + k + 1]) for i in range(len(h))])
    h = np.minimum(np.round(h * 2) / 2, Hmax); segs = [[0, h[0]]]
    for i in range(1, len(h)):
        if abs(h[i] - segs[-1][1]) > jump: segs.append([i, h[i]])
    segs = [sg for k_, sg in enumerate(segs) if k_ == 0 or (segs[k_ + 1][0] if k_ + 1 < len(segs) else len(h)) - sg[0] >= min_w / step]
    for k_ in range(len(segs)):   # each segment's height: the median of its own columns
        i0 = segs[k_][0]; i1 = segs[k_ + 1][0] if k_ + 1 < len(segs) else len(h); segs[k_][1] = float(np.median(h[i0:i1]))
    return [(sg[0] * step if k_ else None, segs[k_ + 1][0] * step if k_ + 1 < len(segs) else None, sg[1]) for k_, sg in enumerate(segs)]

WALL = {}
def clean_upper(name, f, above, segs):
    # rows above `above` metres: one colour per row (median across the wall, without sky, trees and shadows), so
    # balconies and ledges stay as clean horizontal lines; opaque up to the building height of each strip
    im = cv2.imread(str(FAC / f'{name}.png'), cv2.IMREAD_UNCHANGED).astype(np.float32); Hp, Wp = im.shape[:2]; mpp = f['mpp']
    Ht = f['top'] - f['ground']; rc = int(round((Ht - above) / mpp))
    hsv = cv2.cvtColor(im[:, :, :3].astype(np.uint8), cv2.COLOR_BGR2HSV)
    ok = (im[:, :, 3] > 128) & (hsv[:, :, 2] > 40) & ~((hsv[:, :, 0] > 25) & (hsv[:, :, 0] < 90) & (hsv[:, :, 1] > 60))
    row = np.zeros((Hp, 3), np.float32); last = None
    for r in range(Hp):
        m = ok[r]
        if m.sum() > Wp * .1: last = np.percentile(im[r, m, :3], 75, 0)   # the lit wall, not its blur or shade
        row[r] = last if last is not None else 0
    first = next((r for r in range(Hp) if ok[r].sum() > Wp * .1), 0); row[:first] = row[first]
    k = int(.1 / mpp) | 1; row = cv2.medianBlur(row[:, None, :].astype(np.uint8), k)[:, 0, :].astype(np.float32)
    out = im.copy(); fe = int(.2 / mpp)
    w = np.clip((np.arange(Hp) - (rc - fe)) / (2 * fe), 0, 1)[:, None]      # 0 = clean, 1 = photo, soft seam
    out[:, :, :3] = row[:, None, :] * (1 - w[:, :, None]) + im[:, :, :3] * w[:, :, None]
    for lo, hi, h in segs:                                # alpha: the strip's own height
        c0 = int((lo or 0) / mpp); c1 = Wp if hi is None else int(hi / mpp); r0 = int(round((Ht - h) / mpp))
        a = out[:, c0:c1, 3]; a[:max(0, min(r0, rc)), :] = 0; a[max(0, r0):rc, :] = 255
    new = name + '_clean'; cv2.imwrite(str(FAC / f'{new}.png'), out.astype(np.uint8))
    f['wall_rgb'] = [round(float(v) / 255, 3) for v in np.median(row[:rc], 0)[::-1]]   # RGB 0..1, for the plain walls
    return new


# ---------------------------------------------------------------- modelled buildings (data/buildings-mid.json)
# Instead of the straightened photo, the street wall is modelled from a recipe read off the photo: shop floor,
# horizontal bands (fascias, balcony fronts, parapets), window rows and boxes; only the shop signs are photo crops.
REC = json.loads((R / 'data/buildings-mid.json').read_text(encoding='utf8'))
MATS = {'wall_cream': [.92, .88, .79], 'wall_beige': [.78, .68, .55], 'wall_white': [.93, .92, .89], 'concrete': [.66, .65, .62],
        'fascia': [.16, .16, .17], 'awning_blue': [.10, .22, .45], 'awning_dark': [.20, .20, .21]}
import palette; MATS.update({k: palette.WALLS[k] for k in MATS if k in palette.WALLS})   # linear reflectance
PLAIN = {**__import__('lobby').MATS, 'glass': ([.05, .07, .09], .08, .6), 'frame': ([.10, .10, .10], .5, .8), 'shutter': ([.42, .43, .44], .45, .7),
         'ac': ([.80, .80, .78], .5, .1), 'solar': ([.04, .06, .12], .15, .5), 'tank': ([.72, .72, .70], .4, .6)}   # colour, roughness, metallic

def model_building(bd, rc):
    fac = rc['facade']; f = json.loads((FAC / f'{fac}.json').read_text())
    (ax, az), (bx, bz) = f['line_game']; A = np.array([ax, az]); L = f['length']; u = (np.array([bx, bz]) - A) / L
    n_g = np.array([f['normal_rec'][0], -f['normal_rec'][1]]); U3 = np.array([u[0], 0, u[1]]); N3 = np.array([n_g[0], 0, n_g[1]])
    def P(s, d, y): q = A + u * s + n_g * d; return (q[0], y, q[1])
    def face(mat, s0, s1, d, z0, z1, uvs=2.0):   # a vertical face looking at the street
        quad(mat, P(s0, d, z0), P(s1, d, z0), P(s1, d, z1), P(s0, d, z1), N3, (s0 / uvs, z0 / uvs), (s1 / uvs, z0 / uvs), (s1 / uvs, z1 / uvs), (s0 / uvs, z1 / uvs))
    def box(mat, s0, s1, d0, d1, z0, z1, uvs=2.0):
        face(mat, s0, s1, d1, z0, z1, uvs)
        quad(mat, P(s0, d0, z1), P(s1, d0, z1), P(s1, d1, z1), P(s0, d1, z1), UP, (s0 / uvs, d0 / uvs), (s1 / uvs, d0 / uvs), (s1 / uvs, d1 / uvs), (s0 / uvs, d1 / uvs))
        if z0 > 0.01: quad(mat, P(s0, d0, z0), P(s1, d0, z0), P(s1, d1, z0), P(s0, d1, z0), -UP, (s0 / uvs, d0 / uvs), (s1 / uvs, d0 / uvs), (s1 / uvs, d1 / uvs), (s0 / uvs, d1 / uvs))
        for s_, sg in ((s0, -1), (s1, 1)):
            quad(mat, P(s_, d0, z0), P(s_, d1, z0), P(s_, d1, z1), P(s_, d0, z1), U3 * sg, (d0 / uvs, z0 / uvs), (d1 / uvs, z0 / uvs), (d1 / uvs, z1 / uvs), (d0 / uvs, z1 / uvs))
    def prism(mat, poly, z0, z1, uvs=2.0):        # vertical prism over a polygon given in (s, d)
        g = [P(a, b, 0) for a, b in poly]; c = np.mean([(x, zz) for x, _, zz in g], 0)
        for zz, Nn in ((z1, UP), (z0, -UP)):
            if Nn is not UP and z0 < .01: continue
            for i, j, k in earclip([(x, zq) for x, _, zq in g]):
                tri(mat, [(g[q][0], zz, g[q][2]) for q in (i, j, k)], Nn, [(poly[q][0] / uvs, poly[q][1] / uvs) for q in (i, j, k)])
        run = 0.
        for i in range(len(g)):
            a, b = g[i], g[(i + 1) % len(g)]; e = np.subtract(b, a); Ln = np.linalg.norm(e)
            if Ln < 1e-6: continue
            Nn = np.cross(e / Ln, UP); mid = (np.add(a, b) / 2)
            if np.dot(Nn, [mid[0] - c[0], 0, mid[2] - c[1]]) < 0: Nn = -Nn
            quad(mat, (a[0], z0, a[2]), (b[0], z0, b[2]), (b[0], z1, b[2]), (a[0], z1, a[2]), Nn, (run / uvs, z0 / uvs), ((run + Ln) / uvs, z0 / uvs), ((run + Ln) / uvs, z1 / uvs), (run / uvs, z1 / uvs))
            run += Ln
    def band(mat, s0, s1, d0, d1, z0, z1, r=0.0):  # a band; r rounds its outer corner at the s1 end
        r = min(r, d1 - d0 - .02, s1 - s0)
        if r < .1: return box(mat, s0, s1, d0, d1, z0, z1)
        arc = [(s1 - r + r * math.sin(t), d1 - r + r * math.cos(t)) for t in np.linspace(0, math.pi / 2, 9)]
        prism(mat, [(s0, d0), (s0, d1)] + arc + [(s1, d0)], z0, z1)
    def railing(s0, s1, d, z, h=1.0):
        for k in range(int((s1 - s0) / 1.1) + 1):
            c = s0 + .05 + k * ((s1 - s0 - .1) / max(1, int((s1 - s0) / 1.1))); box('frame', c - .025, c + .025, d - .07, d - .02, z, z + h)
        box('frame', s0, s1, d - .09, d - .01, z + h - .05, z + h); box('frame', s0, s1, d - .06, d - .03, z + h * .45, z + h * .45 + .03)
    rng = np.random.default_rng(bd['b'])
    def window(c, w, back, z0, z1, ac=False):     # glass, frame, divider, a roller shutter partly down, maybe an AC unit
        face('glass', c - w / 2, c + w / 2, back + .02, z0, z1)
        for a, b_, y0, y1 in ((c - w / 2 - .06, c - w / 2, z0, z1), (c + w / 2, c + w / 2 + .06, z0, z1), (c - .025, c + .025, z0, z1), (c - w / 2 - .06, c + w / 2 + .06, z0 - .1, z0)):
            box('frame', a, b_, back, back + .09, y0, y1)
        down = rng.choice([0, 0, .2, .35, .6, 1.0]) * (z1 - z0)
        if down > 0: face('shutter', c - w / 2, c + w / 2, back + .05, z1 - down, z1)
        box('shutter', c - w / 2 - .06, c + w / 2 + .06, back, back + .2, z1, z1 + .18)
        if ac: box('ac', c + w / 2 + .25, c + w / 2 + 1.05, back, back + .3, z0 + .05, z0 + .6)
    def roof_items(s0, s1, back, h, spec):
        south = np.array([0., 1.]); sgn = 1 if n_g @ south > 0 else -1          # panels face south
        dc = back - 3.5
        for k in range(spec.get('solar', 0)):                                    # Israeli solar water heaters
            c = s0 + (s1 - s0) * (k + .5) / spec['solar'] + rng.uniform(-.6, .6)
            lo, hi = dc + sgn * .55, dc - sgn * .55
            pts = [P(c - .9, lo, h + .25), P(c + .9, lo, h + .25), P(c + .9, hi, h + 1.0), P(c - .9, hi, h + 1.0)]
            Nn = np.cross(np.subtract(pts[1], pts[0]), np.subtract(pts[3], pts[0])); Nn /= np.linalg.norm(Nn)
            if Nn[1] < 0: Nn = -Nn
            quad('solar', *pts, Nn, (0, 0), (1, 0), (1, 1), (0, 1))
            box('frame', c - .9, c + .9, min(lo, hi) - .05, max(lo, hi) + .05, h, h + .25)
            t0 = hi - sgn * .05; box('tank', c - .9, c + .9, min(t0, t0 - sgn * .55), max(t0, t0 - sgn * .55), h + .9, h + 1.45)
        for k in range(spec.get('ac', 0)):
            c = s0 + (s1 - s0) * (k + .5) / spec['ac'] + rng.uniform(-.8, .8)
            box('ac', c - .45, c + .45, dc - .5, dc + .1, h, h + .65)
    fp0 = [list(map(float, p)) for p in MAP['b'][bd['b']]['p']]
    for sec in rc['sections']:
        s0, s1 = sec['s']; h = sec['height']
        if h <= 0: continue
        back = sec.get('body_back', 0.0); wall = sec.get('wall', 'wall_cream')
        fp = [p[:] for p in fp0]
        for gx, gz in ((ax, az), (bx, bz)):          # the street edge moved back to the body's face
            k = min(range(len(fp)), key=lambda i: math.dist(fp[i], (gx, gz))); fp[k] = [gx + n_g[0] * back, gz + n_g[1] * back]
        part = slab(fp, A, u, s0 if s0 > 0.01 else None, s1 if s1 < L - 0.01 else None)
        if not part: continue
        st = [list(game2st(*p)) for p in part]
        a2 = sum(st[i][0] * st[(i + 1) % len(st)][1] - st[(i + 1) % len(st)][0] * st[i][1] for i in range(len(st)))
        flat('roof', st, h, 4.0)
        for i in range(len(part)):
            p_, q_ = part[i], part[(i + 1) % len(part)]
            front = all(abs((np.subtract(x, A) @ n_g) - back) < .05 for x in (p_, q_))
            if front: continue                            # the street face is built below, piece by piece
            walls(lambda *_: wall, [st[i], st[(i + 1) % len(st)]], 0.0, h, closed=False, outward=-1 if a2 > 0 else 1)
        # street face of the body: wall, with the shop floor and window rows cut in as glass
        shop = sec.get('shop'); zs = shop['z'][1] if shop else 0.0
        face(wall, s0, s1, back, zs, h)
        if shop:
            ds = shop['d']; face('glass', s0, s1, ds, 0.0, zs)
            if ds - back > .05:                           # arcade: ceiling and the strip above the glass back to the body
                quad(wall, P(s0, back, zs), P(s1, back, zs), P(s1, ds, zs), P(s0, ds, zs), -UP, (0, 0), (1, 0), (1, 1), (0, 1))
            pe = shop.get('pillar_every', 0)
            if pe:
                n_ = max(1, round((s1 - s0) / pe)); 
                for k in range(n_ + 1):
                    sc = s0 + (s1 - s0) * k / n_; w = .22
                    box(wall, max(s0, sc - w), min(s1, sc + w), back, max(ds + .25, 0.0 if back == 0 else -.25), 0.0, zs)
            for k in range(1, max(1, round((s1 - s0) / 1.5))):   # mullions
                sc = s0 + (s1 - s0) * k / max(1, round((s1 - s0) / 1.5)); box('frame', sc - .03, sc + .03, ds, ds + .05, 0.0, zs)
            box('frame', s0, s1, ds, ds + .06, zs - .08, zs)
        for wr in sec.get('windows', []):
            z0, z1 = wr['z']; w = wr['w']; pitch = wr['pitch']; n_ = int((s1 - s0) // pitch)
            off = s0 + ((s1 - s0) - n_ * pitch) / 2
            for k in range(n_):
                window(off + pitch * (k + .5), w, back, z0, z1, ac=wr.get('ac', True) and k % 3 == 1)
        for b in sec.get('bands', []):
            band(b['mat'], s0, s1, b['d'][0], b['d'][1], b['z'][0], b['z'][1], sec.get('round_end', 0.0))
            if b.get('railing'): railing(s0, s1 - sec.get('round_end', 0.0), b['d'][1], b['z'][1], b['railing'])
        if sec.get('roof'): roof_items(s0, s1, back, h, sec['roof'])
        for b in sec.get('boxes', []):
            box(b['mat'], max(s0, b['s'][0]), min(s1, b['s'][1]), b['d'][0], b['d'][1], b['z'][0], b['z'][1])
    # signs: crops of the photo, on the front of whatever is there
    im = cv2.imread(str(FAC / f'{fac}.png'), cv2.IMREAD_UNCHANGED); mpp = f['mpp']; Ht = f['top'] - f['ground']
    for i, sg in enumerate(rc.get('signs', [])):
        (a, b), (z0, z1) = sg['s'], sg['z']; zm = (z0 + z1) / 2; sm = (a + b) / 2
        sec = next(x for x in rc['sections'] if x['s'][0] <= sm <= x['s'][1])
        d = sec.get('body_back', 0.0)
        for bnd in sec.get('bands', []) + sec.get('boxes', []):
            if bnd['z'][0] - .05 <= zm <= bnd['z'][1] + .05: d = max(d, bnd['d'][1])
        crop = im[int((Ht - z1) / mpp):int((Ht - z0) / mpp), int(a / mpp):int(b / mpp), :3]
        name = f'sign_b{bd["b"]}_{i}'; cv2.imwrite(str(FAC / f'{name}.png'), crop)
        quad(name, P(a, d + .03, z0), P(b, d + .03, z0), P(b, d + .03, z1), P(a, d + .03, z1), N3, (0, 1), (1, 1), (1, 0), (0, 0))

MAP = json.loads((R / 'public/map.json').read_text(encoding='utf8'))
FAC = R / 'source-assets/facades'
def inside(pt, poly):
    x, y = pt; c = False
    for i in range(len(poly)):
        (x1, y1), (x2, y2) = poly[i], poly[i - 1]
        if (y1 > y) != (y2 > y) and x < x1 + (y - y1) * (x2 - x1) / (y2 - y1): c = not c
    return c
def touches(fp):   # footprint (game x, z) meets the street box
    st = [game2st(*p) for p in fp]; box = [(EXT['along'][a], EXT['across'][b]) for a, b in ((0, 0), (1, 0), (1, 1), (0, 1))]
    if any(EXT['along'][0] <= t <= EXT['along'][1] and EXT['across'][0] <= s_ <= EXT['across'][1] for t, s_ in st): return True
    if any(inside(c, st) for c in box): return True
    for i in range(len(st)):   # an edge crossing the box: sample it
        for w in np.linspace(0, 1, 12):
            t, s_ = np.add(st[i], w * np.subtract(st[(i + 1) % len(st)], st[i]))
            if EXT['along'][0] <= t <= EXT['along'][1] and EXT['across'][0] <= s_ <= EXT['across'][1]: return True
    return False
def grow(fp, m=.6):   # footprint pushed out by about m metres
    c = np.mean(fp, 0); r = np.mean([math.dist(p, c) for p in fp]); k = 1 + m / max(r, 1)
    return [list(c + (np.array(p) - c) * k) for p in fp]
WALLS = ['wall_cream', 'wall_white', 'wall_beige', 'concrete']
def generic_building(bi, fp):
    # a plain neighbour: footprint walls, floors of 3 m with windows, flat roof with a parapet and solar heaters
    info = MAP['b'][bi]; lv = int(info.get('l') or 0); floors = lv if lv > 0 else 3
    h = floors * 3.0 + .6; rg = np.random.default_rng(bi); wall = WALLS[bi % len(WALLS)]
    st = [list(game2st(*p)) for p in fp]
    a2 = sum(st[i][0] * st[(i + 1) % len(st)][1] - st[(i + 1) % len(st)][0] * st[i][1] for i in range(len(st)))
    out = -1 if a2 > 0 else 1
    k_ = max(range(len(fp)), key=lambda i: math.dist(fp[i], fp[(i + 1) % len(fp)])); a, b = np.array(fp[k_]), np.array(fp[(k_ + 1) % len(fp)]); u = (b - a) / math.dist(a, b); N = np.cross([u[0], 0, u[1]], UP) * out
    if inside((a + b) / 2 + np.array([N[0], N[2]]) * .3, fp): out = -out   # walls that face inwards are invisible from the street
    flat('roof', st, h, 4.0)
    walls(lambda *_: wall, st, -3.0, h, closed=True, outward=out)
    for i in range(len(fp)):
        a, b = np.array(fp[i]), np.array(fp[(i + 1) % len(fp)]); Ln = math.dist(a, b)
        if Ln < 3: continue
        u = (b - a) / Ln; ga, gb = st[i], st[(i + 1) % len(st)]
        d3 = np.array([u[0], 0, u[1]]); N = np.cross(d3, UP) * out
        n2 = np.array([N[0], N[2]])
        # check the normal really points out of this footprint
        mid = (a + b) / 2 + n2 * .3
        if inside(mid, fp): N = -N; n2 = -n2
        def P(s_, d, y): q = a + u * s_ + n2 * d; return (q[0], y, q[1])
        nw = int(Ln // 3.0); off = (Ln - nw * 3.0) / 2
        for f_ in range(floors):
            z0 = f_ * 3.0 + (1.0 if f_ else 0.4); z1 = z0 + (1.4 if f_ else 2.4)
            for k in range(nw):
                c = off + 3.0 * (k + .5); w = 1.3 if f_ else 2.4
                quad('glass', P(c - w / 2, .02, z0), P(c + w / 2, .02, z0), P(c + w / 2, .02, z1), P(c - w / 2, .02, z1), N, (0, 0), (1, 0), (1, 1), (0, 1))
                if f_:
                    dn = rg.choice([0, .3, .6, 1.0]) * (z1 - z0)
                    if dn: quad('shutter', P(c - w / 2, .04, z1 - dn), P(c + w / 2, .04, z1 - dn), P(c + w / 2, .04, z1), P(c - w / 2, .04, z1), N, (0, 0), (1, 0), (1, 1), (0, 1))
                    quad('frame', P(c - w / 2 - .06, .12, z0 - .08), P(c + w / 2 + .06, .12, z0 - .08), P(c + w / 2 + .06, .12, z0), P(c - w / 2 - .06, .12, z0), N, (0, 0), (1, 0), (1, 1), (0, 1))
        # parapet
        quad(wall, P(0, .05, h), P(Ln, .05, h), P(Ln, .05, h + .5), P(0, .05, h + .5), N, (0, 0), (1, 0), (1, 1), (0, 1))

# entrance halls (lobby.py): a finished building is put on the real slope at once, gets its hall, and waits in DONE
import lobby
DONE = {}; HALLS = {}; WAS = {}; RPT = np.array([(a[0] + (b[0] - a[0]) * k / 10, a[1] + (b[1] - a[1]) * k / 10) for r in MAP['r'] for a, b in zip(r['p'], r['p'][1:]) for k in range(11)])
def mark(): WAS.clear(); WAS.update({k: len(v[0]) for k, v in G.items()})
def hall(bi):
    fp = [tuple(map(float, p)) for p in MAP['b'][bi]['p']]; was0 = {k: len(v[0]) for k, v in DONE.items()}; top = 0
    for k, v in list(G.items()):
        a = WAS.get(k, 0)
        if len(v[0]) == a: continue
        if k in ('roof', 'roof_flat'): top = max(top, max(p[1] for p in v[0][a:]))
        P, N, UV = heights.subdivide(v[0][a:], v[1][a:], v[2][a:], 6.0); q = DONE.setdefault(k, ([], [], [])); q[0].extend(heights.lift(P, ('slope', None))); q[1].extend(N); q[2].extend(UV)
        for x in v: del x[a:]
    d = lobby.add(DONE, was0, lambda m: m, fp, lambda x, z: float(heights.H(x, z)), top or 6.0, 'shop', np.random.default_rng(bi + 77), lambda p: float(np.hypot(*(RPT - p).T).min()), lambda x, z: any(inside((x, z), b['p']) for b in MAP['b']), len(HALLS) == 0)
    print('hall', bi, d and {k: d[k] for k in ('door', 'w', 'D', 'y', 'steps', 'bench')})
    if d: HALLS[bi] = d
CUTP = [[list(st2game(EXT['along'][a], EXT['across'][b])) for a, b in ((0, 0), (1, 0), (1, 1), (0, 1))]]   # first: the street box
NOCLIP[0] = True
own = {bd['b'] for bd in LAY['buildings']}
for bi, bb in enumerate(MAP['b']):
    fp = [list(map(float, p)) for p in bb['p']]
    if not touches(fp): continue
    CUTP.append(grow(fp))
    mark()
    if bi not in own: generic_building(bi, fp); hall(bi)
(R / 'data/cut-mid.json').write_text(json.dumps({'note': 'Polygons (game x, z) removed from the city model by unreal/scripts/cut_city.py: [0] the street box (everything), then the buildings it touches (only above 0.3 m). Written by tools/facade/build_street.py.', 'polygons': CUTP}))
print('buildings touching the street box:', len(CUTP) - 1)
for bd in LAY['buildings']:
    mark()
    if str(bd['b']) in REC: model_building(bd, REC[str(bd['b'])]); hall(bd['b']); continue
    fp = [list(map(float, p)) for p in MAP['b'][bd['b']]['p']]
    (e, name), = bd['facades'][:1]                       # one photographed street wall per building for now
    f = json.loads((FAC / f'{name}.json').read_text()); mat = 'facade_' + name; mat_wall = f'plaster_b{bd["b"]}'
    (ax, az), (bx, bz) = f['line_game']; A = np.array([ax, az]); B = np.array([bx, bz]); L = f['length']; u = (B - A) / L
    n_g = np.array([f['normal_rec'][0], -f['normal_rec'][1]]); N3 = np.array([n_g[0], 0, n_g[1]])
    top, gr, cell, D = f['top'], f['ground'], f['cell'], f['depth']; Ht = top - gr; d0 = min(D)
    segs = segments(f['coltop_m'], Hmax=Ht)
    if bd.get('clean_above'):                            # upper floors: a clean wall in the photo's own colours instead of the smeared photo
        name = clean_upper(name, f, bd['clean_above'], segs); mat = 'facade_' + name
        up = [j for j in range(len(D)) if Ht - (j + 1) * cell >= bd['clean_above'] - 1e-6]   # one flat clean wall above, no floating bands
        if up: D = list(D); dm = float(np.median([D[j] for j in up])); D = [dm if j in up else d for j, d in enumerate(D)]; d0 = min(D)
    WALL[mat_wall] = f.get('wall_rgb')
    for gx, gz in ((ax, az), (bx, bz)):                  # move the photographed edge back to the deepest band: the body stays behind the relief
        k = min(range(len(fp)), key=lambda i: math.dist(fp[i], (gx, gz)))
        fp[k] = [gx + n_g[0] * d0, gz + n_g[1] * d0]
    def P(s, d, y): q = A + u * s + n_g * d; return (q[0], y, q[1])
    for lo, hi, h in segs:
        part = slab(fp, A, u, lo, hi)
        if not part: continue
        st = [list(game2st(*p)) for p in part]
        a2 = sum(st[i][0] * st[(i + 1) % len(st)][1] - st[(i + 1) % len(st)][0] * st[i][1] for i in range(len(st)))
        flat('roof', st, h, 4.0)
        for i in range(len(part)):
            p, q = part[i], part[(i + 1) % len(part)]
            on_front = all(abs((np.subtract(x, A) @ n_g) - d0) < .05 for x in (p, q)) and (np.subtract(p, A) @ u) > -1 and (np.subtract(p, A) @ u) < L + 1
            if not on_front: walls(lambda *_: mat_wall, [st[i], st[(i + 1) % len(st)]], 0.0, h, closed=False, outward=-1 if a2 > 0 else 1)
        s0 = max(0., lo if lo is not None else 0.); s1 = min(L, hi if hi is not None else L)
        if s1 <= s0: continue
        u0, u1 = s0 / L, s1 / L
        capped = False
        for j, d in enumerate(D):                        # relief facade, cut at this segment's height
            y1 = min(h, Ht - j * cell); y0 = max(0., Ht - (j + 1) * cell)
            if y1 <= y0: continue
            if not capped and d - d0 > .05:              # flat top from the highest band back to the roof edge
                vt = (Ht - y1) / Ht
                quad(mat, P(s0, d, y1), P(s1, d, y1), P(s1, d0, y1), P(s0, d0, y1), UP, (u0, vt), (u1, vt), (u1, vt), (u0, vt))
            capped = True
            v1, v0 = (Ht - y1) / Ht, (Ht - y0) / Ht
            quad(mat, P(s0, d, y0), P(s1, d, y0), P(s1, d, y1), P(s0, d, y1), N3, (u0, v0), (u1, v0), (u1, v1), (u0, v1))
            for s_, sgn, edge in ((s0, -1, lo is None), (s1, 1, hi is None)):   # caps at the building's ends only
                if edge and abs(d - d0) > .05:
                    quad(mat_wall, P(s_, d0, y0), P(s_, d, y0), P(s_, d, y1), P(s_, d0, y1), np.array([u[0], 0, u[1]]) * sgn, (0, y0), (abs(d - d0), y0), (abs(d - d0), y1), (0, y1))
            if j + 1 < len(D) and abs(D[j + 1] - d) > .05 and 0 < y0 < h:      # ledge or soffit, coloured from the photo row
                dn = D[j + 1]; Ny = UP if dn < d else -UP
                quad(mat, P(s0, d, y0), P(s1, d, y0), P(s1, dn, y0), P(s0, dn, y0), Ny, (u0, v0), (u1, v0), (u1, v0), (u0, v0))

# ---------------------------------------------------------------- materials and GLB
TEX = R / 'source-assets/tex'
PBR = {'asphalt': 'asphalt', 'paver': 'paver', 'grass': 'grass', 'roof': 'roof', 'kerb': 'stone'}
COL = {'paint_white': [.85, .85, .82, 1], 'paint_red': [.62, .07, .06, 1], 'paint_yellow': [.85, .66, .06, 1], 'paint_black': [.05, .05, .05, 1]}
gl = {'asset': {'version': '2.0', 'generator': 'raanana build_street.py'}, 'scene': 0, 'scenes': [{'nodes': []}], 'nodes': [], 'meshes': [],
      'materials': [], 'textures': [], 'images': [], 'samplers': [{'wrapS': 10497, 'wrapT': 10497}], 'accessors': [], 'bufferViews': [], 'buffers': []}
blob = bytearray()
def view(data, target=None):
    while len(blob) % 4: blob.append(0)
    off = len(blob); blob.extend(data); v = {'buffer': 0, 'byteOffset': off, 'byteLength': len(data)}
    if target: v['target'] = target
    gl['bufferViews'].append(v); return len(gl['bufferViews']) - 1
imgcache = {}
def image(path, maxside=2048, png=False):
    if path in imgcache: return imgcache[path]
    im = cv2.imread(str(path), cv2.IMREAD_UNCHANGED); h, w = im.shape[:2]; s = min(1, maxside / max(h, w))
    if s < 1: im = cv2.resize(im, (int(w * s), int(h * s)), interpolation=cv2.INTER_AREA)
    ok, enc = cv2.imencode('.png' if png else '.jpg', im, [] if png else [cv2.IMWRITE_JPEG_QUALITY, 92])
    gl['images'].append({'name': 'tex_' + Path(path).stem, 'bufferView': view(enc.tobytes()), 'mimeType': 'image/png' if png else 'image/jpeg'})
    gl['textures'].append({'source': len(gl['images']) - 1, 'sampler': 0}); imgcache[path] = len(gl['textures']) - 1
    return imgcache[path]
def material(name):
    m = {'name': name, 'pbrMetallicRoughness': {'metallicFactor': 0, 'roughnessFactor': .9}}
    if name.startswith('facade_'):
        m['pbrMetallicRoughness']['baseColorTexture'] = {'index': image(FAC / f'{name[7:]}.png', 8192, png=True)}; m['pbrMetallicRoughness']['roughnessFactor'] = .85
        m['alphaMode'] = 'MASK'; m['alphaCutoff'] = .5; m['doubleSided'] = False
    elif name in MATS:   # clean painted plaster: plain colour (the plaster photo texture read as dirty brown)
        m['pbrMetallicRoughness']['baseColorFactor'] = [*MATS[name], 1]; m['pbrMetallicRoughness']['roughnessFactor'] = .92
    elif name in PLAIN:
        c, r_, mt = PLAIN[name]; m['pbrMetallicRoughness'].update({'baseColorFactor': [*c, 1], 'roughnessFactor': r_, 'metallicFactor': mt})
    elif name.startswith('sign_'):
        m['pbrMetallicRoughness']['baseColorTexture'] = {'index': image(FAC / f'{name}.png', 4096)}
    elif name.startswith('plaster'):
        m['pbrMetallicRoughness']['baseColorTexture'] = {'index': image(TEX / 'plaster_Diffuse.jpg')}
        c = WALL.get(name); m['pbrMetallicRoughness']['baseColorFactor'] = [*(c if c else [.93, .9, .84]), 1]
    elif name in PBR:
        k = PBR[name]
        m['pbrMetallicRoughness'].update({'baseColorTexture': {'index': image(TEX / f'{k}_Diffuse.jpg')}, 'metallicRoughnessTexture': {'index': image(TEX / f'{k}_arm.jpg')}, 'roughnessFactor': 1, 'metallicFactor': 1})
        if name == 'grass': m['pbrMetallicRoughness']['baseColorFactor'] = [1.0, .78, .42, 1]   # dry, summer-burnt grass
        m['normalTexture'] = {'index': image(TEX / f'{k}_nor_gl.jpg')}; m['occlusionTexture'] = {'index': image(TEX / f'{k}_arm.jpg')}
    else:
        m['pbrMetallicRoughness']['baseColorFactor'] = COL[name]; m['pbrMetallicRoughness']['roughnessFactor'] = .7
    gl['materials'].append(m); return len(gl['materials']) - 1
(R / 'data/lobbies-m.json').write_text(json.dumps(HALLS)); ntri = 0
for name in sorted(set(G) | set(DONE)):
    P, N, UV = G.get(name, ([], [], []))
    if len(P): P, N, UV = heights.subdivide(P, N, UV, 6.0); P = heights.lift(P, ('slope', None))   # the real slope of the street
    q = DONE.get(name)
    if q and q[0]: P, N, UV = (np.concatenate([np.asarray(a, float), np.asarray(b, float)]) if len(a) else np.asarray(b, float) for a, b in zip((P, N, UV), q))
    if not len(P): continue
    P = np.array(P, np.float32); N = np.array(N, np.float32); UV = np.array(UV, np.float32); ntri += len(P) // 3
    acc = []
    for arr, typ in ((P, 'VEC3'), (N, 'VEC3'), (UV, 'VEC2')):
        a = {'bufferView': view(arr.tobytes(), 34962), 'componentType': 5126, 'count': len(arr), 'type': typ}
        if arr is P: a['min'] = P.min(0).tolist(); a['max'] = P.max(0).tolist()
        gl['accessors'].append(a); acc.append(len(gl['accessors']) - 1)
    gl['meshes'].append({'name': name, 'primitives': [{'attributes': {'POSITION': acc[0], 'NORMAL': acc[1], 'TEXCOORD_0': acc[2]}, 'material': material(name)}]})
    gl['nodes'].append({'name': name, 'mesh': len(gl['meshes']) - 1}); gl['scenes'][0]['nodes'].append(len(gl['nodes']) - 1)
while len(blob) % 4: blob.append(0)
gl['buffers'].append({'byteLength': len(blob)})
js = json.dumps(gl, separators=(',', ':')).encode()
while len(js) % 4: js += b' '
OUT.write_bytes(struct.pack('<III', 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(blob)) + struct.pack('<II', len(js), 0x4E4F534A) + js + struct.pack('<II', len(blob), 0x004E4942) + bytes(blob))
print(f'wrote {OUT}: {len(gl["meshes"])} meshes, {ntri} triangles, {len(blob) / 1e6:.1f} MB')
