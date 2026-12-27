# The whole city and its edges from OpenStreetMap (ODbL, credit "OpenStreetMap contributors"), through the OSM API in small tiles, one at a time.
#   python tools/fetch_osm_city.py  -> source-assets/osm-city/tile_<i>_<j>.json, then raanana.json (all elements once: nodes, ways, relations)
import json, pathlib, time, urllib.error, urllib.request
W, S, E, N = 34.840, 32.160, 34.905, 32.210; K = 5
D = pathlib.Path(__file__).resolve().parents[1] / 'source-assets/osm-city'; D.mkdir(exist_ok=True)
for i in range(K):
    for j in range(K):
        f = D / f'tile_{i}_{j}.json'
        if f.exists(): continue
        b = (W + (E - W) * i / K, S + (N - S) * j / K, W + (E - W) * (i + 1) / K, S + (N - S) * (j + 1) / K)
        r = urllib.request.Request('https://api.openstreetmap.org/api/0.6/map.json?bbox=%.5f,%.5f,%.5f,%.5f' % b, headers={'User-Agent': 'city-map-tool/1.0'})
        try: f.write_bytes(urllib.request.urlopen(r, timeout=60).read(20_000_000))
        except urllib.error.HTTPError as e: print(i, j, e, e.read(200)); raise SystemExit(1)
        time.sleep(1)
f = D / 'tile_west.json'      # the industrial edge west of the first grid
if not f.exists():
    r = urllib.request.Request('https://api.openstreetmap.org/api/0.6/map.json?bbox=34.83300,%.5f,%.5f,%.5f' % (S + .01, W, N), headers={'User-Agent': 'city-map-tool/1.0'}); f.write_bytes(urllib.request.urlopen(r, timeout=60).read(20_000_000))
all_ = {}
for f in D.glob('tile_*.json'):
    for x in json.loads(f.read_text(encoding='utf8'))['elements']: all_[x['type'], x['id']] = {k: v for k, v in x.items() if k not in ('user', 'uid', 'changeset', 'timestamp', 'version')}
(D / 'raanana.json').write_text(json.dumps({'elements': list(all_.values())}, ensure_ascii=False), encoding='utf8')
print(len(all_), 'elements; tiles', sum(f.stat().st_size for f in D.glob('tile_*.json')) // 1000, 'kB')
