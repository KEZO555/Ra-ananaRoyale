# The neighbourhoods of Raanana for the Unreal maps. Names and places are OpenStreetMap's (source-assets/osm-city/raanana.json): neighbourhoods are single points there,
# the park and the industrial areas are outlines. The BORDERS between the points are not in the data: each point grows outwards and a main street is hard to cross, so borders run along streets.
#   python tools/hoods.py -> data/hoods.json: names, centres, anchors (label places for the round map), grid (N x N, row = z, number of the neighbourhood, 0 = open ground), colours, border lines
# Then tools/hood_names.ps1 and tools/radar_map.ps1. Used by unreal/scripts/game_rules.py.
import heapq, json, math, os, sys, numpy as np
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'); sys.path.insert(0, R + '/unreal/scripts'); from city_frame import CX, CZ, HALF as H
E = json.load(open(R + '/source-assets/osm-city/raanana.json', encoding='utf8'))['elements']; G = lambda n: ((n['lon'] - 34.8715) * 94235, (32.18275 - n['lat']) * 110900)
ND = {e['id']: e for e in E if e['type'] == 'node'}; border = json.load(open(R + '/data/city-border.json'))['border']
N = 544; S = 2 * H / N; cell = lambda x, z: (int((z - CZ + H) / S), int((x - CX + H) / S)); pos = lambda j, i: (CX - H + (i + .5) * S, CZ - H + (j + .5) * S)
gx, gz = np.meshgrid(CX - H + (np.arange(N) + .5) * S, CZ - H + (np.arange(N) + .5) * S)
def fill(p):
    c = np.zeros((N, N), bool)
    for (x1, z1), (x2, z2) in zip(p, p[1:] + p[:1]):
        if z1 != z2: c ^= ((z1 > gz) != (z2 > gz)) & (gx < (x2 - x1) * (gz - z1) / (z2 - z1) + x1)
    return c
city = fill([tuple(p) for p in border]); names = []; seeds = []; NICE = {'רסקו (קריית בן צבי)': 'רסקו', 'אזור התעשייה רעננה': 'אזור התעשייה'}
SKIP = {'קרית אתגרים'}      # one point inside the outline of the industrial area
for e in E:                 # the points
    t = e.get('tags', {})
    if e['type'] == 'node' and t.get('place') in ('suburb', 'neighbourhood') and t.get('name') and t['name'] not in SKIP:
        x, z = G(e); j, i = cell(x, z)
        if 0 <= i < N and 0 <= j < N and city[j, i]: n = t['name']; names.append(NICE.get(n, 'שכונת ' + n if n.isdigit() else n)); seeds.append((x, z))
m = [json.load(open(R + f, encoding='utf8')) for f in ('/public/map.json', '/data/map-city.json')]
wall = np.zeros((N, N)); COST = {'motorway': 900, 'trunk': 900, 'primary': 380, 'secondary': 300, 'tertiary': 130}
for r in m[0]['r'] + m[1]['r']:
    c = COST.get(r['k'], 0)
    for a, b in zip(r['p'], r['p'][1:]) if c else ():
        k = int(math.dist(a, b) / S * 2) + 2
        for q in range(k): j, i = cell(a[0] + (b[0] - a[0]) * q / (k - 1), a[1] + (b[1] - a[1]) * q / (k - 1)); wall[j, i] = max(wall[j, i], c) if 0 <= i < N and 0 <= j < N else 0
built = np.zeros((N, N), bool)
for b in m[0]['b'] + m[1]['b']:
    x = sum(p[0] for p in b['p']) / len(b['p']); z = sum(p[1] for p in b['p']) / len(b['p']); j, i = cell(x, z); built[max(j - 7, 0):j + 8, max(i - 7, 0):i + 8] = True      # within 70 m of a house
ids = np.zeros((N, N), int); best = np.full((N, N), 1e9); q = []
for k, (x, z) in enumerate(seeds): j, i = cell(x, z); best[j, i] = 0; ids[j, i] = k + 1; q.append((0.0, j, i))
heapq.heapify(q)
while q:
    d, j, i = heapq.heappop(q)
    if d > best[j, i]: continue
    for dj, di in ((0, 1), (1, 0), (0, -1), (-1, 0), (1, 1), (1, -1), (-1, 1), (-1, -1)):
        a, b = j + dj, i + di
        if 0 <= a < N and 0 <= b < N and city[a, b]:
            w = S * math.hypot(dj, di) + (wall[a, b] if wall[a, b] > wall[j, i] else 0) / 1.0
            if d + w < best[a, b]: best[a, b] = d + w; ids[a, b] = ids[j, i]; heapq.heappush(q, (d + w, a, b))
far = best > 1500; ids[~built | far | ~city] = 0
for k in range(1, len(names) + 1):      # only the piece around the point itself: no loose islands
    w = ids == k; todo = [cell(*seeds[k - 1])]; own = np.zeros_like(w); own[todo[0]] = True
    while todo:
        j, i = todo.pop()
        for a, b in ((j, i + 1), (j + 1, i), (j, i - 1), (j - 1, i)):
            if 0 <= a < N and 0 <= b < N and w[a, b] and not own[a, b]: own[a, b] = True; todo.append((a, b))
    ids[w & ~own] = 0
for e in E:                 # the outlines go on top
    t = e.get('tags', {}); n = t.get('name')
    if e['type'] == 'way' and n in ('פארק רעננה', 'אזור התעשייה רעננה', 'אינפיניטי פארק'):
        w = fill([G(ND[i]) for i in e['nodes'] if i in ND]) & city; names.append(NICE.get(n, n)); ids[w] = len(names)
left = built & city & (ids == 0); print('built but nameless %.0f%% of the built area' % (100 * left.sum() / (built & city).sum()))
pad = np.pad(ids, 2); votes = np.stack([sum((np.roll(np.roll(pad, a, 0), b, 1) == k)[2:-2, 2:-2] for a in range(-2, 3) for b in range(-2, 3)) for k in range(len(names) + 1)]); ids = np.where(city, votes.argmax(0), 0)      # smooth edges
# label places: the middle of each, and more of them inside the big ones for the round map
inner = np.zeros((N, N)); cur = ids > 0
for a in range(1, 40):
    edge = np.zeros((N, N), bool)
    for dj, di in ((0, 1), (1, 0), (0, -1), (-1, 0)): edge |= np.roll(np.roll(ids, dj, 0), di, 1) != ids
    if a == 1: cur = (ids > 0) & ~edge
    else: cur = cur & np.roll(cur, 1, 0) & np.roll(cur, -1, 0) & np.roll(cur, 1, 1) & np.roll(cur, -1, 1)
    inner[cur] = a
out = []; anchors = []
for k in range(1, len(names) + 1):
    w = ids == k; n = int(w.sum())
    if not n: print('EMPTY', names[k - 1]); out.append({'name': names[k - 1], 'c': [0, 0], 'ha': 0}); continue
    x, z = gx[w].mean(), gz[w].mean(); s = np.where(w, inner - np.hypot(gx - x, gz - z) / 60, -1e9); j, i = np.unravel_index(s.argmax(), s.shape); out.append({'name': names[k - 1], 'c': [round(v) for v in pos(j, i)], 'ha': round(n * S * S / 1e4)})
    s = np.where(w & (inner > 2), inner, -1.0); anchors.append([k, *out[-1]['c']]); s[np.hypot(gx - out[-1]['c'][0], gz - out[-1]['c'][1]) < 230] = -1
    while s.max() > 0: j, i = np.unravel_index(s.argmax(), s.shape); x, z = pos(j, i); anchors.append([k, round(x), round(z)]); s[np.hypot(gx - x, gz - z) < 230] = -1
hue = {}      # neighbours get different colours
for k in sorted(range(1, len(names) + 1), key=lambda k: -out[k - 1]['ha']):
    w = np.pad(ids == k, 4); near = np.zeros_like(w)
    for a in range(-4, 5): near |= np.roll(w, a, 0) | np.roll(w, a, 1)
    used = {hue.get(int(v)) for v in np.unique(ids[near[4:-4, 4:-4]])}; free = [h for h in range(7) if h not in used] or [0]; hue[k] = min(free, key=lambda h: list(hue.values()).count(h))
G2 = 170; step = N / G2; small = [int(ids[int((j + .5) * step), int((i + .5) * step)]) for j in range(G2) for i in range(G2)]      # 32 m cells for the game
# border lines, the steps of the grid smoothed out
edges = [((j, i), (j + 1, i)) for j in range(N) for i in range(1, N) if ids[j, i] != ids[j, i - 1]] + [((j, i), (j, i + 1)) for j in range(1, N) for i in range(N) if ids[j, i] != ids[j - 1, i]]
link = {}
for a, b in edges: link.setdefault(a, []).append(b); link.setdefault(b, []).append(a)
at = {v: np.array([CX - H + v[1] * S, CZ - H + v[0] * S]) for v in link}
for _ in range(6): at = {v: (at[v] + sum(at[u] for u in link[v]) / len(link[v])) / 2 if len(link[v]) == 2 else at[v] for v in link}
lines = [[round(float(c), 1) for v in e for c in at[v]] for e in edges]
import struct, zlib
PAL = [(214, 92, 74), (76, 140, 214), (228, 168, 52), (92, 178, 104), (160, 108, 206), (66, 184, 186), (222, 122, 176)]      # tint per neighbourhood, for radar_map.ps1
rgba = np.zeros((N, N, 4), np.uint8)
for k, h in hue.items(): rgba[ids == k] = (*PAL[h], 255)
ch = lambda t, d: struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
open(R + '/source-assets/hud/hood_tint.png', 'wb').write(b'\x89PNG\r\n\x1a\n' + ch(b'IHDR', struct.pack('>IIBBBBB', N, N, 8, 6, 0, 0, 0)) + ch(b'IDAT', zlib.compress(b''.join(b'\0' + r.tobytes() for r in rgba), 9)) + ch(b'IEND', b''))
json.dump({'lines': lines, 'hoods': [dict(o, hue=hue[k + 1]) for k, o in enumerate(out)], 'anchors': anchors, 'n': G2, 'grid': small}, open(R + '/data/hoods.json', 'w', encoding='utf8'), ensure_ascii=False)
for o in out: print(o['name'], o['c'], o['ha'], 'ha')
print(len(anchors), 'anchors')
