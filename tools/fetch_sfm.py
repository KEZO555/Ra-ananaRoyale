"""Downloads only Mapillary's SfM point files (no photos) for the whole map: one photo per CELL metres of every kind
(ordinary and 360) from data/mapillary-city.json is asked for its reconstruction cluster; each cluster file is saved
once to source-assets/pilot-sfmcity/sfm/<cluster>.bin. Used by tools/facade/sfm_hints.py (heights and wall colours).
Mapillary, CC BY-SA. Resumable.   python tools/fetch_sfm.py [cell metres, default 25]"""
import json, math, subprocess, sys, zlib
from concurrent.futures import ThreadPoolExecutor
CELL = float(sys.argv[1]) if len(sys.argv) > 1 else 25.0; sys.argv = sys.argv[:1]
from mapillary import ROOT, token, get
A = json.loads((ROOT / 'data/mapillary-city.json').read_text(encoding='utf8'))
out = ROOT / 'source-assets/pilot-sfmcity/sfm'; out.mkdir(parents=True, exist_ok=True)
pick = {}
for p in A:
    lon, lat = p['geometry']['coordinates']; x = (lon - 34.8715) * 94235; z = (32.18275 - lat) * 110900
    if abs(x) > 720 or abs(z) > 650: continue
    k = (math.floor(x / CELL), math.floor(z / CELL), bool(p.get('is_pano')), p.get('sequence'))
    pick.setdefault(k, p['id'])
ids = list(pick.values()); tok = token()
print('photos asked', len(ids))
U = {}
with ThreadPoolExecutor(6) as ex:
    for r in ex.map(lambda k: get('https://graph.mapillary.com/?ids=' + ','.join(ids[k:k + 40]) + '&fields=id,sfm_cluster', tok, True) or {}, range(0, len(ids), 40)): U.update(r)
C = {str(v['sfm_cluster']['id']): v['sfm_cluster']['url'] for v in U.values() if (v.get('sfm_cluster') or {}).get('url')}
print('clusters', len(C))
def dl(cu):
    c, u = cu; f = out / f'{c}.bin'; q = f.with_suffix('.part')
    if f.exists(): return True
    subprocess.run(['curl', '-sSf', '--max-time', '120', '--max-filesize', '60000000', '-o', str(q), u], stderr=subprocess.DEVNULL)
    try: json.loads(zlib.decompress(q.read_bytes())); q.rename(f); return True
    except Exception: return False
with ThreadPoolExecutor(10) as ex: ok = list(ex.map(dl, C.items()))
print(sum(ok), 'of', len(ok), 'point files | MB', round(sum(f.stat().st_size for f in out.glob('*.bin')) / 1e6))
