"""Downloads the photos and SfM points chosen by pick_pilot.py to source-assets/pilot-<name>/ (Mapillary, CC BY-SA). Resumable: run again until complete."""
import json, os, subprocess, sys, time, zlib
from concurrent.futures import ThreadPoolExecutor
n = sys.argv[1]; sys.argv = sys.argv[:1]
from mapillary import ROOT, token, get
P = json.loads((ROOT/f'data/pilot-{n}.json').read_text()); out = ROOT/f'source-assets/pilot-{n}'; (out/'photos').mkdir(parents=True, exist_ok=True); (out/'sfm').mkdir(exist_ok=True)
tok = token(); ids = [p['id'] for p in P]; end = time.time()+float(os.environ.get('RR_SECS', 95))   # RR_SECS: seconds per run; RR_NOSFM=1: skip the SfM point files
F = 'id,thumb_original_url,camera_parameters,camera_type,computed_rotation,computed_altitude,computed_geometry,sfm_cluster,merge_cc,atomic_scale'
U = {}
with ThreadPoolExecutor(6) as ex:
    for r in ex.map(lambda k: get('https://graph.mapillary.com/?ids='+','.join(ids[k:k+40])+'&fields='+F, tok), range(0, len(ids), 40)): U.update(r)
def dl(a):
    f, u, jpg = a; q = f.with_suffix('.part')
    if f.exists(): return True
    if time.time() > end: return False
    subprocess.run(['curl', '-sSf', '-C', '-', '--max-time', '60', '--max-filesize', '12000000', '-o', str(q), u], stderr=subprocess.DEVNULL)
    if not q.exists(): return False
    b = q.read_bytes(); good = b[:2] == b'\xff\xd8' and b'\xff\xd9' in b[-64:]
    if not jpg:
        try: json.loads(zlib.decompress(b)); good = True
        except Exception: good = False
    if good: q.rename(f)
    return good
C = {} if os.environ.get('RR_NOSFM') else {str(v['sfm_cluster']['id']): v['sfm_cluster']['url'] for v in U.values() if (v.get('sfm_cluster') or {}).get('url')}
jobs = [(out/'photos'/f'{int(i)}.jpg', U[i]['thumb_original_url'], 1) for i in ids if i in U] + [(out/'sfm'/f'{int(c)}.bin', u, 0) for c, u in C.items()]
with ThreadPoolExecutor(12) as ex: ok = list(ex.map(dl, jobs))
for p in P:
    p.update({k: v for k, v in U.get(p['id'], {}).items() if k != 'thumb_original_url'})
    if p.get('sfm_cluster'): p['sfm_cluster'] = str(p['sfm_cluster']['id'])
(out/'photos.json').write_text(json.dumps(P, ensure_ascii=False))
print(sum(ok), 'of', len(ok), '| photos', len(ids), 'point files', len(C), '| MB', round(sum(f.stat().st_size for f in out.rglob('*') if f.is_file())/1e6))
