"""Lists Mapillary photos for the first stretch of Ahuza (city hall to clock tower).
Reads metadata only; downloads no photos. Token: MAPILLARY_TOKEN in .env.local
Run: python3 tools/mapillary.py"""
import json, subprocess, sys, time, collections, datetime
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from urllib.parse import urlencode
ROOT = Path(__file__).resolve().parent.parent
# stretches of Ahuza in game metres (x east, z south): python3 tools/mapillary.py mid
STRETCH = {'ahuza': (430, 640, 230, 350), 'mid': (220, 430, 140, 300), 'all': (-720, 730, -40, 390), 'city': (-720, 720, -650, 650)}
NAME = sys.argv[1] if len(sys.argv) > 1 else 'ahuza'; X0, X1, Z0, Z1 = STRETCH[NAME]
lon = lambda x: 34.8715 + x / 94235
lat = lambda z: 32.18275 - z / 110900

def token():
    f = ROOT / '.env.local'
    for l in f.read_text().splitlines() if f.exists() else []:
        k, _, v = l.partition('=')
        if k.strip() == 'MAPILLARY_TOKEN' and v.strip().strip('"\''):
            return v.strip().strip('"\'')
    sys.exit('No token yet: paste it after MAPILLARY_TOKEN= in .env.local')

def get(url, tok, soft=False):
    if any(c in tok for c in '"\\\n\r'): sys.exit('The token has unexpected characters')
    # the header goes through stdin, so the token is in neither the URL nor the process list
    for attempt in range(4):   # Mapillary sometimes answers 500 to a busy or large query: wait and ask again
        r = subprocess.run(['curl', '-sS', '--max-time', '60', '-w', '\n%{http_code}', '-K', '-', url],
                           input=f'header = "Authorization: OAuth {tok}"\n', capture_output=True, text=True)
        body, _, code = r.stdout.rpartition('\n')
        if code == '200' or not (code.startswith('5') or code in ('', '000', '429')): break
        time.sleep(3 * (attempt + 1))
    if soft and code != '200' and (code.startswith('5') or code in ('', '000')): return None
    if soft and 'smaller bbox' in body: return None
    if code != '200': sys.exit(f'Mapillary answered {code or "nothing"}: {(body or r.stderr)[:300].replace(tok, "***")}')
    return json.loads(body)

def main():
    tok = token()
    # Only cells along Ahuza, 2025 onwards. A cell with too many photos is split by date.
    road = [q for r in json.loads((ROOT / 'public/map.json').read_text())['r'] if NAME == 'city' or r['n'] == 'אחוזה'
            for a, b in zip(r['p'], r['p'][1:]) for q in [(a[0]+(b[0]-a[0])*k/20, a[1]+(b[1]-a[1])*k/20) for k in range(21)]]
    S = 80 if NAME == 'city' else 30; iso = lambda s: datetime.datetime.fromtimestamp(s, datetime.timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ')
    T0 = datetime.datetime(2025, 1, 1).timestamp(); T1 = datetime.datetime.now().timestamp(); NS = 2 if NAME == 'city' else 8; W = (T1 - T0) / NS
    jobs = [(x, z, T0 + W*k, T0 + W*(k+1)) for x in range(X0, X1, S) for z in range(Z0, Z1, S) for k in range(NS)
            if any(x-6 < px < x+S+6 and z-6 < pz < z+S+6 for px, pz in road)]
    def ask(j):
        x, z, t0, t1 = j
        q = dict(bbox=f'{lon(x):.6f},{lat(z+S):.6f},{lon(x+S):.6f},{lat(z):.6f}', limit=500, start_captured_at=iso(t0), end_captured_at=iso(t1),
                 fields='id,captured_at,computed_compass_angle,compass_angle,computed_geometry,geometry,width,height,is_pano,sequence,creator')
        return j, get('https://graph.mapillary.com/images?' + urlencode(q), tok, soft=True)
    seen = {}; lost = n = 0; end = time.time() + 5400
    with ThreadPoolExecutor(16) as ex:
        while jobs and time.time() < end:
            again = []
            for (x, z, t0, t1), r in ex.map(ask, jobs):
                n += 1; full = r is None or len(r['data']) >= 500
                if r: seen.update((i['id'], i) for i in r['data'])
                if full and t1 - t0 > 86400: m = (t0 + t1) / 2; again += [(x, z, t0, m), (x, z, m, t1)]
                elif full: lost += 1
            jobs = again
    d = list(seen.values()); print(n, 'requests; incomplete slices:', lost + len(jobs))
    out = ROOT / 'data' / f'mapillary-{NAME}.json'
    out.parent.mkdir(exist_ok=True); out.write_text(json.dumps(d, ensure_ascii=False))
    y = collections.Counter(datetime.datetime.fromtimestamp(i['captured_at'] / 1000).year for i in d if i.get('captured_at'))
    print(len(d), 'photos;', sum(bool(i.get('is_pano')) for i in d), 'panoramas;', len({i.get('sequence') for i in d}), 'drives')
    print('by year:', dict(sorted(y.items())))
if __name__ == '__main__': main()
