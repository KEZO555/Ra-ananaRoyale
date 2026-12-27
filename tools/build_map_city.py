"""All of Raanana for the game: source-assets/osm-city/raanana.json -> data/map-city.json, same format and coordinates as public/map.json.
Everything inside the municipal border; inside the old map's rectangle public/map.json stays the source (its buildings keep their numbers: recipes, signs).
Also writes data/city-border.json (game x, z)."""
import json, math, collections
from pathlib import Path
R = Path(__file__).resolve().parents[1]; E = json.loads((R / 'source-assets/osm-city/raanana.json').read_text(encoding='utf8'))['elements']; OLD = json.loads((R / 'public/map.json').read_text(encoding='utf8'))
N = {e['id']: [round((e['lon'] - 34.8715) * 94235, 2), round((32.18275 - e['lat']) * 110900, 2)] for e in E if e['type'] == 'node'}; W = {e['id']: e for e in E if e['type'] == 'way'}
rel = next(e for e in E if e['type'] == 'relation' and e.get('tags', {}).get('name') == 'רעננה' and e['tags'].get('boundary') == 'administrative')
parts = [[N[i] for i in W[m['ref']]['nodes'] if i in N] for m in rel['members'] if m['type'] == 'way' and m['ref'] in W]; border = parts.pop(0)
while parts:   # join the border's pieces end to end; a missing piece becomes a straight line
    k = min(range(len(parts)), key=lambda i: min(math.dist(border[-1], parts[i][0]), math.dist(border[-1], parts[i][-1]))); p = parts.pop(k); p = p if math.dist(border[-1], p[0]) <= math.dist(border[-1], p[-1]) else p[::-1]
    if math.dist(border[-1], p[0]) > 1: print('border gap', round(math.dist(border[-1], p[0])), 'm')
    border += p
def pip(q, p):
    c = False
    for i in range(len(p)):
        (x1, z1), (x2, z2) = p[i - 1], p[i]
        if (z1 > q[1]) != (z2 > q[1]) and q[0] < (x2 - x1) * (q[1] - z1) / (z2 - z1) + x1: c = not c
    return c
area = lambda p: sum(p[i - 1][0] * p[i][1] - p[i][0] * p[i - 1][1] for i in range(len(p))) / 2
HX, HZ = OLD['hx'], OLD['hz']; inold = lambda q: abs(q[0]) < HX and abs(q[1]) < HZ
def clean(p):
    p = p[:-1] if len(p) > 1 and p[0] == p[-1] else p; o = []
    for q in p:
        if not o or math.dist(o[-1], q) > .25: o.append(q)
    return o
lev = lambda s: max(1, int(float(s))) if str(s).replace('.', '', 1).isdigit() else 0
WID = dict(motorway=14, trunk=12, primary=14, secondary=13, tertiary=10, residential=7, unclassified=7, living_street=6, service=4.5, pedestrian=6, footway=2.2, path=2, cycleway=2.2, track=3)
b, r, a, poi, t = [], [], [], [], []
for e in E:
    g = e.get('tags', {})
    if not g: continue
    if e['type'] == 'node':
        q = N[e['id']]
        if inold(q) or not pip(q, border): continue
        if g.get('natural') == 'tree': t.append(q)
        k = g.get('shop') or g.get('amenity') or g.get('office') or ''
        if (g.get('name:he') or g.get('name')) and k and k not in ('parcel_locker', 'parking_entrance', 'parking', 'clock', 'bench', 'money_transfer'): poi.append(dict(x=q[0], z=q[1], n=g.get('name:he') or g['name'], k=k))
        continue
    rings = [[N[i] for i in e['nodes'] if i in N]] if e['type'] == 'way' else [[N[i] for i in W[m['ref']]['nodes'] if i in N] for m in e['members'] if m['type'] == 'way' and m.get('role') == 'outer' and m['ref'] in W] if 'building' in g else []
    for p in rings:
        if 'building' in g:
            p = clean(p)
            if len(p) < 3: continue
            A = area(p); c = [sum(q[k] for q in p) / len(p) for k in (0, 1)]
            if abs(A) < 14 or all(inold(q) for q in p) or not pip(c, border): continue
            o = dict(p=p if A > 0 else p[::-1], a=round(abs(A)), t=g['building'], l=lev(g.get('building:levels', '')))
            for k, v in (('n', g.get('name:he') or g.get('name')), ('c', g.get('shop') or g.get('amenity')), ('h', g.get('addr:housenumber')), ('st', g.get('addr:street')), ('r', g.get('roof:shape'))):
                if v: o[k] = v
            b.append(o)
        elif 'highway' in g:
            k = g['highway'].replace('_link', ''); w = WID.get(k, 0)
            if not w or g.get('footway') in ('sidewalk', 'crossing') or g.get('tunnel') or g.get('area') == 'yes': continue
            if k in ('motorway', 'trunk', 'primary', 'secondary', 'tertiary'):
                one = g.get('oneway') == 'yes'; ln = lev(g.get('lanes', '')) or (1 if one else 2); ln = max(2, ln) if k != 'tertiary' and one else ln; w = ln * 3.3 + (.6 if one and ln > 1 else 2.6)
            cur = []
            for q in p + [None]:
                if q and pip(q, border) and not inold(q): cur.append(q)
                else:
                    if q and cur and inold(q): cur.append(q)      # one step into the old map, so the two street nets meet
                    if len(cur) > 1: r.append(dict(p=cur, k=k, w=round(w, 1), n=g.get('name:he') or g.get('name') or '', o=int(g.get('oneway') == 'yes'), j=int('junction' in g), **({'br': 1} if g.get('bridge') else {})))
                    cur = [q] if q and inold(q) else []
                if q and inold(q): cur = [q]
        elif 'leisure' in g or g.get('landuse') in ('grass', 'recreation_ground', 'forest', 'village_green', 'orchard', 'farmland', 'meadow'):
            k = g.get('leisure') or {'orchard': 'orchard', 'farmland': 'field', 'forest': 'forest', 'meadow': 'field'}.get(g['landuse'], 'grass')
            if k not in ('park', 'pitch', 'playground', 'garden', 'grass', 'dog_park', 'track', 'orchard', 'field', 'forest'): continue
            p = clean(p)
            if len(p) > 2 and not all(inold(q) for q in p) and pip([sum(q[k_] for q in p) / len(p) for k_ in (0, 1)], border): a.append(dict(p=p if area(p) > 0 else p[::-1], k=k, n=g.get('name:he') or g.get('name') or ''))
json.dump(dict(border=border), open(R / 'data/city-border.json', 'w')); json.dump(dict(b=b, r=r, a=a, poi=poi, t=t, hx=HX, hz=HZ, first=len(OLD['b'])), open(R / 'data/map-city.json', 'w', encoding='utf8'), ensure_ascii=False, separators=(',', ':'))
xs, zs = zip(*border); print('border x %d..%d z %d..%d, %.1f km2' % (min(xs), max(xs), min(zs), max(zs), abs(area(border)) / 1e6)); print('new: %d buildings, %d roads (%.0f km), %d areas, %d places, %d trees' % (len(b), len(r), sum(math.dist(p, q) for x in r for p, q in zip(x['p'], x['p'][1:])) / 1000, len(a), len(poi), len(t)))
print(collections.Counter(x['k'] for x in r).most_common()); print(collections.Counter(x['t'] for x in b).most_common(10), 'with floors', sum(x['l'] > 0 for x in b)); print(sorted({x['n'] for x in r if x['n']})[:12], len({x['n'] for x in r if x['n']}), 'street names')
