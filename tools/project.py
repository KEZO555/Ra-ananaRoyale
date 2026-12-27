"""Projects map walls into a photo. boxes(photo) -> [(building, edge, [4 corners in photo pixels])]"""
import json, math
from pathlib import Path
R = Path(__file__).resolve().parent.parent
B = json.loads((R/'public/map.json').read_text())['b']; PH = {p['id']: p for p in json.loads((R/'source-assets/mapillary/photos.json').read_text())}
def cam(p, cy=1.5):
    lo, la = p['computed_geometry']['coordinates']; x0, z0 = (lo-34.8715)*94235, (32.18275-la)*110900
    r = p['computed_rotation']; t = math.hypot(*r); k = [v/t for v in r]; f = p['camera_parameters'][0]; W, H = p['width'], p['height']; c, s = math.cos(t), math.sin(t)
    def pr(x, y, z):
        v = [x-x0, -(z-z0), y-cy]; d = sum(a*b for a, b in zip(v, k)); w = [k[1]*v[2]-k[2]*v[1], k[2]*v[0]-k[0]*v[2], k[0]*v[1]-k[1]*v[0]]
        o = [v[i]*c+w[i]*s+k[i]*d*(1-c) for i in range(3)]
        return None if o[2] < .5 else (W/2+f*o[0]/o[2]*max(W, H), H/2+f*o[1]/o[2]*max(W, H))
    return x0, z0, pr
def boxes(p, h=6, far=70):
    x0, z0, pr = cam(p); out = []
    for bi, b in enumerate(B):
        for e, a in enumerate(b['p']):
            c = b['p'][(e+1) % len(b['p'])]; l = math.dist(a, c)
            if l < 4 or math.dist(a, (x0, z0)) > far: continue
            n = ((c[1]-a[1])/l, -(c[0]-a[0])/l)
            if (x0-a[0])*n[0]+(z0-a[1])*n[1] < 0: continue
            q = [pr(a[0], 0, a[1]), pr(c[0], 0, c[1]), pr(c[0], h, c[1]), pr(a[0], h, a[1])]
            if all(q): out.append((bi, e, q))
    return out
