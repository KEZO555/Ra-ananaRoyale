"""One sharp photo instead of a fused mosaic: straightens a rectangle of a recipe wall (s0..s1 m along it, z0..z1 m up,
d m in front) from single 360 photos, best view first. crop() is what build_city.py uses for a sign with 'photo'.
  python tools/facade/sign_view.py sheet <building> <out.jpg> [z0 z1]   contact sheet: 8 m pieces, 3 views each, labelled with photo ids"""
import json, math, sys
from pathlib import Path
import numpy as np, cv2
R = Path(__file__).resolve().parents[2]
REC = json.loads((R / 'data/buildings-city.json').read_text(encoding='utf8'))
_ph = None
def photos():
    global _ph
    if _ph is None:
        _ph = {}
        for st in ('ahuza360', 'city360'):
            q = R / f'source-assets/pilot-{st}'
            for p in json.loads((q / 'photos.json').read_text(encoding='utf8')):
                f = q / 'photos' / f"{int(p['id'])}.jpg"
                if str(p['id']) in _ph or not f.exists() or not p.get('computed_rotation') or 'computed_geometry' not in p or not p.get('is_pano', p.get('camera_type') == 'spherical'): continue
                lon, lat = p['computed_geometry']['coordinates']
                _ph[str(p['id'])] = (f, cv2.Rodrigues(np.array(p['computed_rotation'], float))[0], np.array([(lon - 34.8715) * 94235, (32.18275 - lat) * 110900]))
    return _ph
def line(fac):
    f = json.loads((R / f'source-assets/facades/{fac}.json').read_text()); a, b = map(np.array, f['line_game'])
    return a, (b - a) / f['length'], np.array([f['normal_rec'][0], -f['normal_rec'][1]]), f['length']
def crop(fac, pid, s, z, d=.2, mpp=.01, shift=(0, 0)):
    """shift: metres (along, up) that the photo has to move to line up with the wall."""
    a, u, n, _ = line(fac); f, Rm, c = photos()[str(pid)]
    ss = np.arange(s[0] + mpp / 2, s[1], mpp) - shift[0]; zz = np.arange(z[1] - mpp / 2, z[0], -mpp) - shift[1]; Sg, Z = np.meshgrid(ss, zz)
    G = a + Sg[..., None] * u + n * d; ray = np.stack([G[..., 0] - c[0], -(G[..., 1] - c[1]), Z - 2.5], -1); dp = ray @ Rm.T
    img = cv2.imread(str(f)); Hp, Wp = img.shape[:2]
    lon = np.arctan2(dp[..., 0], dp[..., 2]); lat = np.arcsin(-dp[..., 1] / np.linalg.norm(ray, axis=-1))
    return cv2.remap(img, ((lon / (2 * np.pi) + .5) * Wp - .5).astype(np.float32), ((.5 - lat / np.pi) * Hp - .5).astype(np.float32), cv2.INTER_CUBIC, borderMode=cv2.BORDER_WRAP)
def sign(fac, sg):
    """finished sign picture: crop s/z of one photo; 'quad' (4 corners as fractions, clockwise from top left) squares a slanted one;
    'patch' [photo, s0, s1, z0, z1, x0, x1, ...] fills the columns x0..x1 (fractions) from another photo, aligned by features."""
    fs, fz = sg['from']['s'], sg['from']['z']; im = crop(fac, sg['photo'], fs, fz); h, w = im.shape[:2]
    if 'patch' in sg:
        core = im; im = crop(fac, sg['photo'], (fs[0] - .7, fs[1] + .7), (fz[0] - .4, fz[1] + .4)); h0, w0 = im.shape[:2]   # margin: more to align on
        pid, a, b, c, d, *xs = sg['patch']; im2 = crop(fac, pid, (a, b), (c, d)); sf = cv2.SIFT_create(4000)
        (k1, d1), (k2, d2) = (sf.detectAndCompute(cv2.cvtColor(x, cv2.COLOR_BGR2GRAY), None) for x in (im, im2))
        m = [p for p, q in cv2.BFMatcher().knnMatch(d2, d1, k=2) if p.distance < .75 * q.distance]
        H, ok = cv2.findHomography(np.float32([k2[p.queryIdx].pt for p in m]), np.float32([k1[p.trainIdx].pt for p in m]), cv2.RANSAC, 3)
        assert ok.sum() >= 12, 'patch does not align'
        im2 = cv2.warpPerspective(im2, H, (w0, h0))[40:40 + h, 70:70 + w].astype(float); im = core; h, w = im.shape[:2]; al = np.zeros(w)
        for x0, x1 in zip(xs[::2], xs[1::2]): al[int(x0 * w):int(x1 * w)] = 1
        keep = al[None, :, None] * (im2.sum(2) > 0)[..., None] > 0
        im2 *= np.median(im[keep[..., 0] == 0], 0).clip(8) / np.median(im2[keep[..., 0] == 0], 0).clip(8)
        al = cv2.GaussianBlur(al[None].astype(np.float32), (0, 0), 3)[0][None, :, None]; im = (im * (1 - al) + im2.clip(0, 255) * al).astype(np.uint8)
    if 'quad' in sg:
        q = np.float32(sg['quad']) * [w, h]; W, Hh = int(np.linalg.norm(q[1] - q[0])), int(np.linalg.norm(q[3] - q[0]))
        im = cv2.warpPerspective(im, cv2.getPerspectiveTransform(q.astype(np.float32), np.float32([[0, 0], [W, 0], [W, Hh], [0, Hh]])), (W, Hh))
    top = np.percentile(im.max(2), 97); return (im * float(np.clip(225 / max(top, 1), 1, 2.4))).clip(0, 255).astype(np.uint8)      # signs in the shade: brighter
def ranked(fac, sm, d=.2):
    a, u, n, _ = line(fac); q = a + u * sm + n * d; out = []
    for i, (f, Rm, c) in photos().items():
        r = c - q; k = np.linalg.norm(r); co = r @ n / k
        if k < 35 and co > .45: out.append((k / co ** .5, i, k, co))
    return sorted(out)
if __name__ == '__main__':
    b, out = sys.argv[2:4]; z = tuple(map(float, sys.argv[4:6])) if len(sys.argv) > 5 else (2.2, 6.2); fac = REC[b]['facade']; L = line(fac)[3]; rows = []
    for s0 in np.arange(0, L - 1, 8):
        row = []; used = []
        for _, i, k, co in ranked(fac, s0 + 4):
            if any(np.linalg.norm(photos()[i][2] - photos()[j][2]) < 1.5 for j in used): continue
            used.append(i); im = cv2.resize(crop(fac, i, (s0, s0 + 8), z, mpp=.0125), None, fx=1, fy=1)
            cv2.putText(im, f'{b} s{s0:.0f}-{s0 + 8:.0f} {i} {k:.0f}m', (5, 16), 0, .5, (0, 255, 255), 1); row.append(im)
            if len(row) == 3: break
        while row and len(row) < 3: row.append(np.zeros_like(row[0]))
        if row: rows.append(np.hstack(row))
    cv2.imwrite(out, np.vstack(rows))
