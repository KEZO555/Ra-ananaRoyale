"""Streets and ground of Raanana outside the hand-made centre (data/map-city.json), on the real heights, in the centre's style:
pavement, kerb, asphalt, lane dashes, blue-white kerbs, zebra crossings, paths, pitches, low garden walls, and one ground sheet for the whole area (it runs under the centre too).
  python tools/facade/build_outer.py  -> unreal/city-outer.glb and data/trees-outer.json (same format as trees-placed.json)"""
import json, math, struct, zlib
from pathlib import Path
import numpy as np, cv2
import heights
R = Path(__file__).resolve().parents[2]; M = json.loads((R / 'data/map-city.json').read_text(encoding='utf8')); C = json.loads((R / 'public/map.json').read_text(encoding='utf8')); HX, HZ = C['hx'], C['hz']; rng = np.random.default_rng(5)
border = np.array(json.loads((R / 'data/city-border.json').read_text())['border']); TILE = 400.0; G = {}
Yo = {'ground': -.05, 'green': -.02, 'dirt': -.01, 'path': 0.0, 'walk': .01, 'curb': .02, 'road': .03, 'mark': .045, 'blue': .045, 'court': .01, 'stone': 0.0}
def add(mat, T, up=True):   # T: k x 3 x 3 (x, y above ground, z)
    T = np.asarray(T, float).reshape(-1, 3, 3)
    if not len(T): return
    if up: n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0])[:, 1]; T = np.where((n < 0)[:, None, None], T[:, [0, 2, 1]], T)
    c = T.mean(1); keys = np.floor(c[:, [0, 2]] / TILE).astype(int)
    for k in np.unique(keys, axis=0): G.setdefault((mat, *map(int, k)), []).append(T[(keys == k).all(1)])
def quads(mat, a, b, c, d, y=0.0): q = lambda p: np.c_[p[:, 0], np.full(len(p), y), p[:, 1]]; a, b, c, d = map(q, (a, b, c, d)); add(mat, np.concatenate([np.stack([a, b, c], 1), np.stack([a, c, d], 1)]))
def ribbon(mat, p, w):
    p = np.array(p, float); d = np.diff(p, axis=0); L = np.hypot(*d.T); keep = np.r_[True, L > .05]; p = p[keep]; d = np.diff(p, axis=0); L = np.hypot(*d.T)
    if len(p) < 2: return
    u = d / L[:, None]; n = np.c_[-u[:, 1], u[:, 0]]; m = np.r_[n[:1], (n[1:] + n[:-1]) / 2, n[-1:]]; q = (m ** 2).sum(1); m = m / np.maximum(q, .3)[:, None]; l, r_ = p + m * w / 2, p - m * w / 2; quads(mat, l[:-1], l[1:], r_[1:], r_[:-1])
def disc(mat, c, rad, k=16): a = np.linspace(0, 2 * np.pi, k + 1); e = np.c_[np.cos(a), np.sin(a)] * rad + c; o = np.repeat([c], k, 0); f = lambda p: np.c_[p[:, 0], np.zeros(k), p[:, 1]]; add(mat, np.stack([f(o), f(e[:-1]), f(e[1:])], 1))
def poly(mat, p):
    from build_city_ear import earclip
    p = [tuple(q) for q in p]; T = [[(p[i][0], 0, p[i][1]) for i in t] for t in earclip(p)]
    if T: add(mat, T)
BIG = ('motorway', 'trunk', 'primary', 'secondary', 'tertiary', 'residential', 'living_street', 'unclassified'); MAIN = ('motorway', 'trunk', 'primary', 'secondary', 'tertiary')
# rasters at 0.5 m: buildings (grown), asphalt
S = 2.0; X0, Z0 = -3500.0, -3250.0; W, H_ = int((2100 - X0) * S), int((1700 - Z0) * S); pix = lambda p: np.round((np.array(p, float) - [X0, Z0]) * S).astype(np.int32)
bld = np.zeros((H_, W), np.uint8); road = np.zeros((H_, W), np.uint8)
for b in M['b'] + C['b']: cv2.fillPoly(bld, [pix(b['p'])], 1)
near = cv2.dilate(bld, np.ones((5, 5), np.uint8))
for r in M['r'] + C['r']: cv2.polylines(road, [pix(r['p'])], False, 1, max(1, int(round(r['w'] * S))))
at = lambda m, q: m[np.clip(((q[:, 1] - Z0) * S).astype(int), 0, H_ - 1), np.clip(((q[:, 0] - X0) * S).astype(int), 0, W - 1)]
old = lambda q: (np.abs(q[:, 0]) < HX) & (np.abs(q[:, 1]) < HZ)
deg = {}
for r in M['r']:
    if r['k'] in BIG:
        for q in r['p']: deg[tuple(q)] = deg.get(tuple(q), 0) + 1
        for q in r['p'][1:-1]: deg[tuple(q)] += 1
J = np.array([q for q, n in deg.items() if n > 2]); jd = lambda q: np.min(np.hypot(J[:, None, 0] - q[None, :, 0], J[:, None, 1] - q[None, :, 1]), 0)
trees = {k: [] for k in ('palm', 'palm_dry', 'cypress', 'ficus', 'street', 'hedge', 'bush')}
def tree(k, q, s): trees[k].append([round(float(q[0]), 2), round(float(q[1]), 2), round(float(rng.uniform(0, 360)), 1), round(float(s), 2), round(float(s), 2)])
for r in M['r']:
    p = np.array(r['p'], float); k = r['k']; w = r['w']
    if k not in BIG: ribbon({'service': 'road', 'track': 'dirt', 'path': 'dirt'}.get(k, 'path'), p, w); continue
    hw = k in ('motorway', 'trunk'); sw = 0.0 if hw else 3.0 if k in MAIN else 2.4
    if not hw: ribbon('walk', p, w + 2 * sw); ribbon('curb', p, w + .36)
    ribbon('road', p, w)
    for e in (p[0], p[-1]):
        if not hw: disc('walk', e, w / 2 + sw); disc('curb', e, w / 2 + .18)
        disc('road', e, w / 2)
    d = np.diff(p, axis=0); L = np.hypot(*d.T); kind = rng.random(); blue = k == 'residential' and rng.random() < .5; tk = 'palm' if k in MAIN and kind < .45 else 'ficus' if kind < .65 else 'street'; lit = rng.random(2) < .72; walled = rng.random(2) < .7
    for a, u, l in zip(p[:-1], d / np.maximum(L, 1e-6)[:, None], L):
        if l < 4: continue
        n = np.array([-u[1], u[0]])
        def marks(mat, s, off, ln, wd): c = a + s[:, None] * u + n * off; quads(mat, c - u * ln / 2 - n * wd / 2, c + u * ln / 2 - n * wd / 2, c + u * ln / 2 + n * wd / 2, c - u * ln / 2 + n * wd / 2)
        s = np.arange(3, l - 2, 6.0); q = a + s[:, None] * u; far = jd(q)
        if k in MAIN and len(s): marks('mark', s[far > 14], 0.0, 2.2, .13)
        if blue:
            s2 = np.arange(1, l - 1, 4.0); f2 = jd(a + s2[:, None] * u) > 9
            for sd in (-1, 1): marks('blue', s2[f2], sd * (w / 2 + .09), 2.0, .17)
        if not hw and l > 26 and w >= 6.5:
            for c0, s0 in ((a, w / 2 + 5), (a + u * l, l - w / 2 - 5)):
                if jd(c0[None])[0] < .3 and rng.random() < (.9 if k in MAIN else .55):
                    for o in np.arange(-w / 2 + .6, w / 2 - .3, 1.0): marks('mark', np.array([s0]), o, 3.0, .5)
        if hw: continue
        for i, sd in enumerate((-1, 1)):
            if lit[i]:
                st = np.arange(4 + rng.uniform(0, 4), l - 4, 9.0 if tk != 'ficus' else 12.0); qt = a + st[:, None] * u + n * sd * (w / 2 + sw * .45)
                for q_ in qt[(at(road, qt) == 0) & (at(near, qt) == 0) & ~old(qt) & (jd(qt) > 9)]: tree(tk if rng.random() < .85 else 'street', q_, rng.uniform(.8, 1.15))
            if k == 'residential' and walled[i]:
                sg = np.arange(3.5, l - 3.5, 6.0); c = a + sg[:, None] * u + n * sd * (w / 2 + sw + .35); ok = np.ones(len(sg), bool)
                for t in (-2.9, 0, 2.9): e = c + u * t; ok &= (at(road, e) == 0) & (at(near, e) == 0) & ~old(e)
                hgt = rng.uniform(.6, 1.2); ok &= rng.random(len(sg)) < .8; x = c[ok]
                if len(x):
                    A = [x - u * 3 - n * .12, x + u * 3 - n * .12, x + u * 3 + n * .12, x - u * 3 + n * .12]; f = lambda v, y: np.c_[v[:, 0], np.full(len(v), y), v[:, 1]]; T = []
                    for i0, i1 in ((0, 1), (1, 2), (2, 3), (3, 0)): e, g = A[i0], A[i1]; T += [np.stack([f(e, -.6), f(g, -.6), f(g, hgt)], 1), np.stack([f(e, -.6), f(g, hgt), f(e, hgt)], 1)]
                    T += [np.stack([f(A[0], hgt), f(A[1], hgt), f(A[2], hgt)], 1), np.stack([f(A[0], hgt), f(A[2], hgt), f(A[3], hgt)], 1)]; T = np.concatenate(T); m = np.repeat([np.r_[0, 0, 0]], len(T), 0).astype(float); ctr = np.concatenate([f(x, hgt / 2)] * 10)
                    nn = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); bad = (nn * (T.mean(1) - ctr)).sum(1) < 0; T[bad] = T[bad][:, [0, 2, 1]]; add('stone', T, up=False)
for a in M['a']:
    poly('court' if a['k'] == 'pitch' else 'dirt' if a['k'] in ('field', 'orchard') else 'green', a['p']); q = np.array(a['p']); lo, hi = q.min(0), q.max(0); A = abs(cv2.contourArea(q.astype(np.float32)))
    if a['k'] in ('pitch', 'track', 'field'): continue
    for _ in range(int(min(400, A / (45 if a['k'] in ('orchard', 'forest') else 140)))):
        x = rng.uniform(lo, hi)
        if cv2.pointPolygonTest(q.astype(np.float32), (float(x[0]), float(x[1])), False) < 0 or at(road, x[None])[0] or at(near, x[None])[0] or old(x[None])[0]: continue
        tree('cypress' if a['k'] == 'forest' and rng.random() < .5 else 'street' if rng.random() < .6 else 'ficus' if rng.random() < .5 else 'palm', x, rng.uniform(.7, 1.1))
for q in M['t']:
    if not at(near, np.array([q]))[0]: tree('street', q, rng.uniform(.8, 1.1))
for b in M['b']:   # shrubs in the yards
    q = np.array(b['p']); c = q.mean(0); rad = np.hypot(*(q - c).T).max()
    for _ in range(3):
        an = rng.uniform(0, 2 * np.pi); x = c + np.array([math.cos(an), math.sin(an)]) * (rad + rng.uniform(1.5, 4))
        if not at(near, x[None])[0] and not at(road, x[None])[0] and not old(x[None])[0]: tree('bush' if rng.random() < .8 else 'street', x, rng.uniform(.8, 1.3))
# ground sheet: 10 m cells inside the border and 150 m around it, along the height grid
gx, gz = np.meshgrid(np.arange(-3550, 2150, 10.0), np.arange(-3300, 1750, 10.0)); c = np.stack([gx.ravel() + 5, gz.ravel() + 5], 1).astype(np.float32); B = border.astype(np.float32); k = np.zeros((int(5050 / 10), int(5700 / 10)), np.uint8); cv2.fillPoly(k, [np.round((B + [3550, 3300]) / 10).astype(np.int32)], 1); k = cv2.dilate(k, np.ones((31, 31), np.uint8)); on = k.ravel()[:len(c)].astype(bool); p0 = c[on] - 5
quads('ground', p0, p0 + [10, 0], p0 + [10, 10], p0 + [0, 10])
# --- a coarse sheet around the city, a little lower, so that nothing falls off the world
fx, fz = np.meshgrid(np.arange(-3550, 3100, 50.0), np.arange(-3300, 2450, 50.0)); q = np.stack([fx.ravel(), fz.ravel()], 1); ki = lambda p: k[np.clip(((p[:, 1] + 3300) / 10).astype(int), 0, k.shape[0] - 1), np.clip(((p[:, 0] + 3550) / 10).astype(int), 0, k.shape[1] - 1)] * ((p[:, 0] < 2140) & (p[:, 1] < 1740)); q = q[~np.all([ki(q + o) > 0 for o in ([5, 5], [45, 5], [5, 45], [45, 45])], 0)]; Yo['far'] = -.6; quads('far', q, q + [50, 0], q + [50, 50], q + [0, 50])
# --- GLB
COL = {'far': [.30, .235, .145], 'ground': [.30, .235, .145], 'green': [.17, .17, .075], 'dirt': [.33, .25, .16], 'path': [.42, .37, .30], 'walk': [.36, .26, .19], 'curb': [.55, .53, .48], 'road': [.085, .082, .078], 'mark': [.62, .61, .57], 'blue': [.05, .11, .28], 'court': [.12, .2, .13], 'stone': [.45, .39, .30]}   # linear; Unreal swaps ground, walk and road for the centre's textured materials
gl = {'asset': {'version': '2.0'}, 'scene': 0, 'scenes': [{'nodes': []}], 'nodes': [], 'meshes': [], 'materials': [{'name': 'o_' + n, 'pbrMetallicRoughness': {'baseColorFactor': [*c, 1], 'metallicFactor': 0, 'roughnessFactor': .92}} for n, c in COL.items()], 'accessors': [], 'bufferViews': [], 'buffers': []}; blob = bytearray(); tot = {}; mi = {n: i for i, n in enumerate(COL)}; UVS = {'walk': 1.25, 'path': 1.25, 'road': 2.4}
for (mat, i, j), T in sorted(G.items()):
    P = np.concatenate(T).reshape(-1, 3); N0 = np.zeros_like(P); P, _, _ = heights.subdivide(P, N0, np.zeros((len(P), 2)), 8.0 if mat not in ('ground', 'far') else 99.0); P[:, 1] += Yo[mat]; P = heights.lift(P, ('slope', None)); t = P.reshape(-1, 3, 3); N = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]); ln = np.linalg.norm(N, axis=1); ok = ln > 1e-6; t = t[ok]; N = N[ok] / ln[ok][:, None]
    if not len(t): continue
    P = t.reshape(-1, 3); UV = P[:, [0, 2]] / UVS.get(mat, 3.0)
    if mat == 'stone': n3 = np.repeat(N, 3, 0); hor = np.hypot(n3[:, 0], n3[:, 2]); side = hor > .5; h_ = np.maximum(hor, 1e-6); UV[side] = (np.c_[(P[:, 0] * -n3[:, 2] + P[:, 2] * n3[:, 0]) / h_, -P[:, 1]] / 3.0)[side]   # walls: along the wall and up, not from above
    P = P.astype('<f4'); N = np.repeat(N, 3, 0).astype('<f4'); UV = UV.astype('<f4'); acc = []; tot[mat] = tot.get(mat, 0) + len(t)
    for A, ty in ((P, 'VEC3'), (N, 'VEC3'), (UV, 'VEC2')): gl['bufferViews'].append({'buffer': 0, 'byteOffset': len(blob), 'byteLength': A.nbytes}); blob += A.tobytes(); gl['accessors'].append({'bufferView': len(gl['bufferViews']) - 1, 'componentType': 5126, 'count': len(A), 'type': ty, 'min': A.min(0).tolist(), 'max': A.max(0).tolist()}); acc.append(len(gl['accessors']) - 1)
    nm = f'og_{mat}_{i}_{j}'.replace('-', 'm'); gl['meshes'].append({'name': nm, 'primitives': [{'attributes': dict(zip(('POSITION', 'NORMAL', 'TEXCOORD_0'), acc)), 'material': mi[mat]}]}); gl['nodes'].append({'name': nm, 'mesh': len(gl['meshes']) - 1}); gl['scenes'][0]['nodes'].append(len(gl['nodes']) - 1)
gl['buffers'].append({'byteLength': len(blob)}); js = json.dumps(gl).encode(); js += b' ' * (-len(js) % 4)
(R / 'unreal/city-outer.glb').write_bytes(struct.pack('<III', 0x46546C67, 2, 28 + len(js) + len(blob)) + struct.pack('<II', len(js), 0x4E4F534A) + js + struct.pack('<II', len(blob), 0x004E4942) + bytes(blob)); (R / 'data/trees-outer.json').write_text(json.dumps(trees))
print(len(gl['meshes']), 'meshes', round(len(blob) / 1e6), 'MB', tot); print('trees', {k: len(v) for k, v in trees.items()})
