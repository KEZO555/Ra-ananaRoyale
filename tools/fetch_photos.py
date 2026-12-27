"""Downloads the photos listed in data/mapillary-pick.json to source-assets/mapillary/ (CC BY-SA)."""
import json, subprocess
from concurrent.futures import ThreadPoolExecutor
from mapillary import ROOT, NAME, token, get
P = json.loads((ROOT/'data'/f'mapillary-pick{"" if NAME == "ahuza" else "-" + NAME}.json').read_text()); out = ROOT/'source-assets/mapillary'; out.mkdir(parents=True, exist_ok=True)
tok = token(); ids = [p['id'] for p in P]; U = {}
for k in range(0, len(ids), 40):
    U.update(get('https://graph.mapillary.com/?ids=' + ','.join(ids[k:k+40]) + '&fields=id,thumb_original_url,camera_parameters,camera_type,computed_rotation,computed_altitude', tok))
def dl(i):          # kept only when complete; an interrupted file resumes
    f = out/f'{int(i)}.jpg'; q = out/f'{int(i)}.part'
    if f.exists() and b'\xff\xd9' in f.read_bytes()[-64:]: return True
    f.unlink(missing_ok=True)
    for _ in range(4):
        if subprocess.run(['curl', '-sSf', '-C', '-', '--max-time', '40', '--max-filesize', '5000000', '-o', str(q), U[i]['thumb_original_url']], stderr=subprocess.DEVNULL).returncode == 0:
            q.rename(f); return f.read_bytes()[:2] == b'\xff\xd8'
    return False
with ThreadPoolExecutor(8) as ex: ok = list(ex.map(dl, ids))
for p in P: p.update({k: v for k, v in U[p['id']].items() if k != 'thumb_original_url'})
J = out/'photos.json'; old = json.loads(J.read_text()) if J.exists() else []
J.write_text(json.dumps([o for o in old if o['id'] not in U] + P, ensure_ascii=False))
print(sum(ok), 'of', len(ok), 'photos;', round(sum((out/f'{i}.jpg').stat().st_size for i in ids if (out/f'{i}.jpg').exists())/1e6, 1), 'MB')
