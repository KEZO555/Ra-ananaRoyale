"""Chooses photos for a 3D reconstruction (Gaussian splat) test of one 70 m stretch: every 360 photo, plus ordinary ones spread evenly
along the street, both directions, midday, from as few weeks as possible so the shops match. Reads metadata only.
Run: python3 tools/pick_pilot.py mid 265 335 300"""
import json, math, sys, datetime, collections
from pathlib import Path
R = Path(__file__).resolve().parent.parent; n, x0, x1, N = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), int(sys.argv[4])
def xy(i): a, b = i['computed_geometry']['coordinates']; return (a-34.8715)*94235, (32.18275-b)*110900
T = lambda i: datetime.datetime.fromtimestamp(i['captured_at']/1000)
d = [i for i in json.loads((R/f'data/mapillary-{n}.json').read_text()) if 'computed_geometry' in i and x0-15 <= xy(i)[0] <= x1+15 and 9 <= T(i).hour <= 15]
pano = [i for i in d if i['is_pano']]; flat = [i for i in d if not i['is_pano']]
def spread(l, cell):     # how many different (place, direction) cells a set covers
    return len({(round(xy(i)[0]/cell), round(xy(i)[1]/cell), int(i['computed_compass_angle']//30)) for i in l})
best = max(((spread([i for i in flat if 0 <= (T(i)-datetime.datetime(2025, 3, 1)).days-s < 90], 2), s) for s in range(0, 640, 15)))
cand = [i for i in flat if 0 <= (T(i)-datetime.datetime(2025, 3, 1)).days-best[1] < 90]
pick = []; seen = collections.Counter()
while cand and len(pick) < N:       # always take the photo whose place and direction is least covered so far
    key = lambda i: (round(xy(i)[0]/2), round(xy(i)[1]/2), int(i['computed_compass_angle']//30))
    i = min(cand, key=lambda i: (seen[key(i)], i['id'])); seen[key(i)] += 1; pick.append(i); cand.remove(i)
print(n, 'pano', len(pano), 'places', len({(round(xy(i)[0]), round(xy(i)[1])) for i in pano}), '| flat', len(pick), 'cells', len(seen), 'from', datetime.date(2025, 3, 1)+datetime.timedelta(best[1]), 'authors', dict(collections.Counter(i['creator']['username'] for i in pick+pano)))
(R/f'data/pilot-{n}.json').write_text(json.dumps(pano+pick, ensure_ascii=False))
