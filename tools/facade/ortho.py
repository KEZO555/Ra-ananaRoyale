"""Top-down photo of the ground in the photo box, built from the aligned 360 photos (weighted median: passing cars drop out).
  python tools/facade/ortho.py [metres per pixel] [frame json, default data/photo-box-mid.json]
Writes source-assets/facades/ortho.png and ortho.json (box frame: column = along, row = across from +across to -across).
Used to measure kerbs, lanes and the median, not as a game texture."""
import json, math, sys
import numpy as np, cv2
from project_facade import R, PH, load_panos

K = 7
def main():
    mpp = float(sys.argv[1]) if len(sys.argv) > 1 else .04
    B = json.loads((R / (sys.argv[2] if len(sys.argv) > 2 else 'data/photo-box-mid.json')).read_text()); g0, g1, g2 = json.loads((R / 'public/assets/photo/beit-chabad.json').read_text())['ground']
    a = math.radians(B['dir_deg']); ua = np.array([math.cos(a), math.sin(a)]); us = np.array([-math.sin(a), math.cos(a)]); c = np.array(B['center'])
    W, H = int((B['along'][1] - B['along'][0]) / mpp), int((B['across'][1] - B['across'][0]) / mpp)
    t, s = np.meshgrid(B['along'][0] + (np.arange(W) + .5) * mpp, B['across'][1] - (np.arange(H) + .5) * mpp)
    xy = c + t.reshape(-1, 1) * ua + s.reshape(-1, 1) * us
    X = np.c_[xy, g0 * xy[:, 0] + g1 * xy[:, 1] + g2]
    best_w = np.zeros((K, len(X)), np.float32); best_c = np.zeros((K, len(X), 3), np.uint8); n = 0
    for pid, Rm, ctr, mask in load_panos():
        ray = X - ctr; dist = np.linalg.norm(ray, axis=1); down = -ray[:, 2] / dist
        ok = (dist < 25) & (down > .08)
        if ok.sum() < 1000: continue
        dp = ray @ Rm.T; lon = np.arctan2(dp[:, 0], dp[:, 2]); lat = np.arcsin(np.clip(-dp[:, 1] / dist, -1, 1))
        img = cv2.imread(str(PH / f'{pid}.jpg')); Hp, Wp = img.shape[:2]
        px = ((lon / (2 * np.pi) + .5) * Wp - .5).astype(np.float32); py = ((.5 - lat / np.pi) * Hp - .5).astype(np.float32)
        ok &= (py / Hp * 360) < mask[(px / Wp * 720).astype(int) % 720] - 4
        col = cv2.remap(img, px.reshape(H, W), py.reshape(H, W), cv2.INTER_LINEAR, borderMode=cv2.BORDER_WRAP).reshape(-1, 3)
        w = (down / (dist / 5) ** 2).astype(np.float32); w[~ok] = 0
        lo = np.argmin(best_w, 0); idx = np.nonzero(w > best_w[lo, np.arange(len(w))])[0]
        best_w[lo[idx], idx] = w[idx]; best_c[lo[idx], idx] = col[idx]; n += 1
    order = np.argsort(best_c.astype(np.int32).sum(2), 0)
    wc = np.take_along_axis(best_w, order, 0); cc = np.take_along_axis(best_c, order[..., None], 0)
    cum = np.cumsum(wc, 0); pick = np.argmax(cum >= cum[-1][None] / 2, 0)
    out = cc[pick, np.arange(cc.shape[1])].reshape(H, W, 3); out[(best_w.max(0) == 0).reshape(H, W)] = 0
    name = B.get('name', 'ortho')
    cv2.imwrite(str(R / f'source-assets/facades/{name}.png'), out)
    (R / f'source-assets/facades/{name}.json').write_text(json.dumps({'mpp': mpp, 'box': B, 'ground': [g0, g1, g2]}, indent=1))
    print('panos', n, 'size', W, H)

if __name__ == '__main__':
    main()
