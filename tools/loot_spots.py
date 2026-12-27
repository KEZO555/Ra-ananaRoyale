# Where weapons, chests and supplies may lie: beside the walls of the houses (the side nearest a street first), at least 24 m apart, and every 60 m along paths away from houses.
#   python tools/loot_spots.py -> data/loot-candidates.json [[x, z], ...]; [x, z, street x, street z]; then `bash unreal/tests/run.sh loot_nav <log>` keeps those that can be walked to from the street (data/loot-spots.json)
import json, math, os, random
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'); m = [json.load(open(R + f, encoding='utf8')) for f in ('/public/map.json', '/data/map-city.json')]; B = [b['p'] for k in m for b in k['b'] if len(b['p']) > 2]; random.seed(5)
border = json.load(open(R + '/data/city-border.json'))['border']; grid = {}; road = {}; taken = {}
def inside(p, x, z):
    c = False
    for (x1, z1), (x2, z2) in zip(p, p[1:] + p[:1]):
        if (z1 > z) != (z2 > z) and x < (x2 - x1) * (z - z1) / (z2 - z1) + x1: c = not c
    return c
for p in B:
    xs, zs = zip(*p)
    for i in range(int(min(xs) // 40), int(max(xs) // 40) + 1):
        for j in range(int(min(zs) // 40), int(max(zs) // 40) + 1): grid.setdefault((i, j), []).append(p)
fast = ('motorway', 'trunk')
for k in m:
    for r in k['r']:
        for a, b in zip(r['p'], r['p'][1:]):
            n = int(math.dist(a, b) / 5) + 1
            for q in range(n): x, z = a[0] + (b[0] - a[0]) * q / n, a[1] + (b[1] - a[1]) * q / n; road.setdefault((int(x // 20), int(z // 20)), []).append((x, z, r.get('w', 5) / 2 if r['k'] not in ('footway', 'path', 'steps', 'pedestrian', 'service') else 0))
def clear(x, z, wide=1.3):
    for p in grid.get((int(x // 40), int(z // 40)), ()):
        if any(inside(p, x + dx, z + dz) for dx in (-wide, 0, wide) for dz in (-wide, 0, wide)): return False
    return True
def far(x, z, d):
    i, j = int(x // 30), int(z // 30)
    return all(math.hypot(x - a, z - b) >= d for u in range(i - 2, i + 3) for v in range(j - 2, j + 3) for a, b in taken.get((u, v), ()))
def near_road(x, z):
    i, j = int(x // 20), int(z // 20); return min((math.hypot(x - a, z - b) - w for u in range(i - 2, i + 3) for v in range(j - 2, j + 3) for a, b, w in road.get((u, v), ())), default=60)
out = []
def take(x, z): taken.setdefault((int(x // 30), int(z // 30)), []).append((x, z)); out.append([round(x, 2), round(z, 2)])
random.shuffle(B)
for p in B:
    area = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(p, p[1:] + p[:1])); s = 1 if area > 0 else -1; c = []
    for a, b in zip(p, p[1:] + p[:1]):
        L = math.dist(a, b)
        if L < 4: continue
        for q in range(max(1, int(L / 12))): t = (q + random.uniform(.3, .7)) / max(1, int(L / 12)); x, z = a[0] + (b[0] - a[0]) * t + s * (b[1] - a[1]) / L * 2.4, a[1] + (b[1] - a[1]) * t - s * (b[0] - a[0]) / L * 2.4; c.append((near_road(x, z), x, z))
    for d, x, z in sorted(c):
        if d > 1.0 and far(x, z, 24) and clear(x, z) and inside(border, x, z): take(x, z)
n = len(out)
for k in m:
    for r in k['r']:
        if r['k'] in fast: continue
        for x, z in r['p'][::2]:
            x += random.uniform(-3, 3); z += random.uniform(-3, 3)
            if far(x, z, 60) and clear(x, z) and inside(border, x, z): take(x, z)
def street(x, z):
    i, j = int(x // 20), int(z // 20); c = [(math.hypot(x - a, z - b), a, b) for u in range(i - 5, i + 6) for v in range(j - 5, j + 6) for a, b, w in road.get((u, v), ())]
    return [round(v, 2) for v in min(c)[1:]] if c else [x, z]
out = [o + street(*o) for o in out]
json.dump(out, open(R + '/data/loot-candidates.json', 'w')); print(n, 'by houses,', len(out) - n, 'on paths')
