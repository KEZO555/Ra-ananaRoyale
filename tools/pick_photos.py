"""Picks Mapillary photos that see the street-side walls of the first Ahuza stretch.
Asks for sizes only; downloads no photos. Writes data/mapillary-pick.json"""
import json, math, re, subprocess, collections, datetime
from concurrent.futures import ThreadPoolExecutor
from mapillary import ROOT, NAME, X0, X1, Z0, Z1, token, get
M = json.loads((ROOT/'public/map.json').read_text()); D = json.loads((ROOT/'data'/f'mapillary-{NAME}.json').read_text())
ah = [(a, b) for r in M['r'] if r['n'] == 'אחוזה' for a, b in zip(r['p'], r['p'][1:])]
def seg(p, a, b):
    dx, dz = b[0]-a[0], b[1]-a[1]; t = max(0, min(1, ((p[0]-a[0])*dx+(p[1]-a[1])*dz)/((dx*dx+dz*dz) or 1)))
    return math.hypot(p[0]-a[0]-t*dx, p[1]-a[1]-t*dz)
walls = []; edges = []
for bi, b in enumerate(M['b']):
    P = b['p']
    if not any(X0-60 < x < X1+60 and Z0-60 < z < Z1+60 for x, z in P): continue
    for i, a in enumerate(P):
        c = P[(i+1) % len(P)]; L = math.dist(a, c)
        if L < .3: continue
        edges.append((a, c)); n = ((c[1]-a[1])/L, -(c[0]-a[0])/L); mid = ((a[0]+c[0])/2, (a[1]+c[1])/2)
        if L < 5 or not (X0 < mid[0] < X1 and Z0 < mid[1] < Z1): continue
        d = min(seg(mid, *s) for s in ah); d2 = min(seg((mid[0]+n[0]*3, mid[1]+n[1]*3), *s) for s in ah)
        if d < 35 and d2 < d-2:
            k = max(1, round(L/10))
            for j in range(k): walls.append((bi, i, (a[0]+(c[0]-a[0])*(j+.5)/k, a[1]+(c[1]-a[1])*(j+.5)/k), n))
def cross(p, q, a, b):
    f = lambda o, s, t: (s[0]-o[0])*(t[1]-o[1])-(s[1]-o[1])*(t[0]-o[0])
    return f(p, q, a)*f(p, q, b) < 0 and f(a, b, p)*f(a, b, q) < 0
cams = []
for i in D:
    if i.get('is_pano') or not i.get('computed_geometry') or i.get('computed_compass_angle') is None: continue
    if NAME != 'ahuza' and not 5.5 <= i['captured_at']/3.6e6 % 24 <= 13: continue   # daylight only (UTC)
    lo, la = i['computed_geometry']['coordinates']; h = math.radians(i['computed_compass_angle'])
    cams.append((i, (lo-34.8715)*94235, (32.18275-la)*110900, math.sin(h), -math.cos(h)))
picks = {}; best = {}; cover = 0
for bi, ei, m, n in walls:
    c = []
    for i, x, z, hx, hz in cams:
        vx, vz = m[0]-x, m[1]-z; d = math.hypot(vx, vz)
        if not 5 < d < 40: continue
        face = -(vx*n[0]+vz*n[1])/d; axis = (vx*hx+vz*hz)/d
        if face < .45 or axis < .86: continue          # within about 30 degrees of the view axis
        c.append((face*1.5+axis-abs(d-16)/40+(i['captured_at']/1000-1.7e9)/3e8, i, face, x, z))
    c.sort(key=lambda t: -t[0]); used = set(); best.setdefault((bi, ei), 0)
    for s, i, f, x, z in c:
        if i['sequence'] in used or any(cross((x, z), (m[0]+n[0]*.3, m[1]+n[1]*.3), a, b) for a, b in edges): continue
        used.add(i['sequence']); picks.setdefault(i['id'], dict(i, walls=[]))['walls'].append([bi, ei, round(f, 2)])
        best[bi, ei] = max(best[bi, ei], f)
        if len(used) == 3: break
    cover += bool(used)
print(f'{len(D)} photos, {len(cams)} usable; wall pieces {len(walls)} on {len({w[0] for w in walls})} buildings; seen {cover}; picked {len(picks)}')
print('walls seen nearly straight on (<35 deg):', sum(v > .82 for v in best.values()), 'of', len(best), '; not seen:', list(best.values()).count(0))
print('years', collections.Counter(datetime.datetime.fromtimestamp(p['captured_at']/1000).year for p in picks.values()))
print('authors', collections.Counter(p['creator']['username'] for p in picks.values()))
(ROOT/'data'/f'mapillary-pick{"" if NAME == "ahuza" else "-" + NAME}.json').write_text(json.dumps(list(picks.values()), ensure_ascii=False))
tok = token(); ids = list(picks); U = {}
for k in range(0, len(ids), 40):
    U.update(get('https://graph.mapillary.com/?ids=' + ','.join(ids[k:k+40]) + '&fields=id,thumb_2048_url,thumb_original_url', tok))
def size(u):                                            # HEAD request: headers only
    if not u: return 0
    r = subprocess.run(['curl', '-sSI', '--max-time', '20', u], capture_output=True, text=True).stdout
    m = re.findall(r'(?im)^content-length:\s*(\d+)', r); return int(m[-1]) if m else 0
with ThreadPoolExecutor(8) as ex:
    for key in ('thumb_2048_url', 'thumb_original_url'):
        s = list(ex.map(lambda i: size(U.get(i, {}).get(key)), ids))
        print(key, f'{sum(s)/1e6:.1f} MB, unknown size: {s.count(0)}, largest {max(s, default=0)/1e6:.1f} MB')
