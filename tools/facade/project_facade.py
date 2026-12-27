"""Builds a straight, clean photo texture for one building wall from the aligned street photos.

  python tools/facade/project_facade.py <building index in public/map.json> <edge index> [metres per pixel]

The wall is the footprint edge from public/map.json. Its exact position and height are refined from the
trained reconstruction (data/out-win/export_15000.ply). Every texel takes a weighted median over the best
views (frontal, close, not masked), so cars and people that moved between photos drop out.
Writes source-assets/facades/b<i>_e<j>.png (+ .json with the wall's corners in game metres).
Photos: Mapillary, CC BY-SA 4.0 (see CLAUDE.md)."""
import json, math, sys
from pathlib import Path
import numpy as np, cv2

R = Path(__file__).resolve().parents[2]
DS = R / 'data/splat-b'
PLY = R / 'data/out-win/export_15000.ply'
OX, OZ = 300.0, 245.0                       # game position of the reconstruction origin
K = 9                                       # views kept per texel

PH = R / 'source-assets/pilot-mid/photos'
ROOF = {'A': [[0,236],[45,240],[70,256],[110,264],[190,258],[240,243],[285,210],[325,186],[372,186],[405,204],[450,226],[490,238],[540,240],[565,236],[590,231],[640,228],[720,234]],
        'B': [[0,226],[40,230],[70,246],[100,262],[150,276],[200,278],[260,268],[310,242],[350,228],[385,230],[430,252],[480,264],[540,266],[590,244],[630,230],[680,225],[720,226]],
        'C': [[0,224],[60,230],[130,248],[200,264],[250,258],[285,246],[360,240],[420,244],[470,262],[540,276],[600,276],[650,258],[690,234],[720,224]]}
SEQ = {'zViNT': 'A', 'Ny2cn': 'A', 'LNj41': 'C', 'PNl4X': 'B', 'vMNbf': 'B', 'RvJIA': 'B', 'EJ0rU': 'B'}   # copied from tools/splat/roof.mjs

def load_panos():
    # full-resolution 360 photos with the jointly solved poses (data/align-mid.json); R maps world to the pano frame
    al = json.loads((R / 'data/align-mid.json').read_text())['poses']
    meta = {p['id']: p for p in json.loads((R / 'data/pilot-mid.json').read_text(encoding='utf8'))}
    for pid, ps in al.items():
        L = np.array(ROOF[SEQ[meta[pid]['sequence'][:5]]], float)
        yield pid, np.array(ps['R']), np.array(ps['c']), np.interp(np.arange(720), L[:, 0], L[:, 1])

def game_to_rec(x, z):  return np.array([x - OX, -(z - OZ)])

def load_cams():
    cams = []
    lines = [l for l in (DS / 'sparse/0/images.txt').read_text().splitlines() if l and not l.startswith('#')]
    for l in lines[::2]:
        p = l.split(); q = np.array(list(map(float, p[1:5]))); t = np.array(list(map(float, p[5:8])))
        w, x, y, z = q
        Rm = np.array([[1-2*(y*y+z*z), 2*(x*y-z*w), 2*(x*z+y*w)], [2*(x*y+z*w), 1-2*(x*x+z*z), 2*(y*z-x*w)], [2*(x*z-y*w), 2*(y*z+x*w), 1-2*(x*x+y*y)]])
        cams.append((p[9], Rm, t, -Rm.T @ t))
    f, cx, cy = map(float, (DS / 'sparse/0/cameras.txt').read_text().split()[4:7])
    return cams, f, cx, cy

def load_splats():
    b = PLY.read_bytes(); e = b.index(b'end_header\n') + 11; hd = b[:e].decode()
    n = int(hd.split('element vertex ')[1].split()[0]); props = [l.split()[-1] for l in hd.splitlines() if l.startswith('property')]
    a = np.frombuffer(b, np.float32, n * len(props), e).reshape(n, len(props)); ix = {p: i for i, p in enumerate(props)}
    op = 1 / (1 + np.exp(-a[:, ix['opacity']]))
    return a[op > .5][:, [ix['x'], ix['y'], ix['z']]]

CELL = .25
def simplify(D, step=.6, keep=1.0):
    # fewer, clearer steps: median over 1 m, then a new depth only where it moves by more than `step` and holds for `keep` metres
    D = np.array(D, float); n = len(D); k = 2
    D = np.array([np.median(D[max(0, j - k):j + k + 1]) for j in range(n)])
    out = D.copy(); cur = D[0]; run = int(keep / CELL)
    for j in range(n):
        if abs(D[j] - cur) > step and np.all(np.abs(D[j:j + run] - D[j]) < step / 2): cur = D[j]
        out[j] = cur
    return out.astype(np.float32)

def relief(P, A, u, n, L, ground, top, off, front=1.5, back=-7):
    # front-most solid surface per 25 cm cell; trees further out than `front` are ignored
    d = (P[:, :2] - A) @ n; s = (P[:, :2] - A) @ u; z = P[:, 2]
    keep = (s >= 0) & (s < L) & (z >= ground) & (z < top) & (d > back) & (d < front)
    gw, gh = int(np.ceil(L / CELL)), int(np.ceil((top - ground) / CELL))
    ci = np.minimum((s[keep] / CELL).astype(int), gw - 1); cj = np.minimum(((top - z[keep]) / CELL).astype(int), gh - 1)
    # one depth per height band (terraced floors, canopies): the dominant surface in that band
    prof = np.full(gh, np.nan, np.float32)
    for j in range(gh):
        v = d[keep][cj == j]
        if len(v) < 15: continue
        hcount, e = np.histogram(v, bins=int((front - back) / .2), range=(back, front))
        hcount = np.convolve(hcount, [1, 2, 1], 'same'); k = np.argmax(hcount)
        prof[j] = (e[k] + e[k + 1]) / 2
    ok = ~np.isnan(prof)
    prof = np.interp(np.arange(gh), np.nonzero(ok)[0], prof[ok]) if ok.any() else np.full(gh, off)
    prof = np.array([np.median(prof[max(0, j - 2):j + 3]) for j in range(gh)], np.float32)   # remove single-band spikes
    D = np.repeat(prof[:, None], gw, 1)
    np.save(Path(__file__).with_name('last_depth.npy'), D)
    return D

def main():
    bi, ei = int(sys.argv[1]), int(sys.argv[2]); mpp = float(sys.argv[3]) if len(sys.argv) > 3 else .02
    M = json.loads((R / 'public/map.json').read_text(encoding='utf8')); fp = M['b'][bi]['p']
    A, C = game_to_rec(*fp[ei]), game_to_rec(*fp[(ei + 1) % len(fp)])
    u = (C - A) / np.linalg.norm(C - A); L = np.linalg.norm(C - A)
    n = np.array([u[1], -u[0]])                         # outward normal candidate; flip to face the cameras
    cams, f, cx, cy = load_cams()
    centres = np.array([c[3][:2] for c in cams])
    if np.mean((centres - A) @ n) < 0: n = -n
    if np.dot(u, [-n[1], n[0]]) < 0: A, C, u = C, A, -u            # texture runs left to right for a viewer facing the wall

    # refine the wall plane and height from the reconstruction
    P = load_splats(); d = (P[:, :2] - A) @ n; s = (P[:, :2] - A) @ u
    sel = (s > .1 * L) & (s < .9 * L) & (np.abs(d) < 4) & (P[:, 2] > 1.0)
    hist, edges = np.histogram(d[sel], bins=80, range=(-4, 4)); off = edges[np.argmax(hist)] + .05
    wall = sel & (np.abs(d - off) < .6)
    g0, g1, g2 = json.loads((R / 'public/assets/photo/beit-chabad.json').read_text())['ground']   # fitted street surface
    mid = A + n * off + u * L / 2; ground = float(g0 * mid[0] + g1 * mid[1] + g2)
    top = ground + float(np.clip(np.percentile(P[wall, 2], 99.5) - ground + 2, 6, 22)) if wall.sum() > 50 else ground + 12   # generous; cropped at the skyline below
    A2 = A + n * off
    print(f'wall: length {L:.1f} m, plane offset {off:+.2f} m, ground {ground:.2f}, top {top:.2f} (height {top-ground:.1f} m), {wall.sum()} splats')

    W, H = int(L / mpp), int((top - ground) / mpp)
    depth = relief(P, A, u, n, L, ground, top, off); raw = depth[:, 0].copy()
    prof = simplify(raw); depth = np.repeat(prof[:, None], depth.shape[1], 1)   # sample the photos on the same steps the mesh will have                     # metres along n from the footprint line, per cell
    dfull = cv2.resize(depth, (W, H), interpolation=cv2.INTER_LINEAR)
    uu, vv = np.meshgrid((np.arange(W) + .5) * mpp, top - (np.arange(H) + .5) * mpp)
    X = np.stack([A[0] + u[0] * uu + n[0] * dfull, A[1] + u[1] * uu + n[1] * dfull, vv], -1).reshape(-1, 3)
    N3 = np.array([n[0], n[1], 0.])
    views = []
    for pid, Rm, ctr, mask in load_panos():
        if np.dot(ctr[:2] - A2, n) < 1: continue                       # camera behind the wall
        ray = X - ctr; dist = np.linalg.norm(ray, axis=1); cosang = -(ray @ N3) / dist
        ok = (cosang > .25) & (dist < 45)
        if ok.sum() > 1000: views.append((pid, Rm, ctr, mask))
    def sample(pid, Rm, ctr, mask):
        ray = X - ctr; dist = np.linalg.norm(ray, axis=1); cosang = -(ray @ N3) / dist
        ok = (cosang > .25) & (dist < 45)
        dp = ray @ Rm.T                                                 # pano frame: x right, y down, z forward
        lon = np.arctan2(dp[:, 0], dp[:, 2]); lat = np.arcsin(np.clip(-dp[:, 1] / dist, -1, 1))
        img = cv2.imread(str(PH / f'{pid}.jpg')); Hp, Wp = img.shape[:2]
        px = ((lon / (2 * np.pi) + .5) * Wp - .5).astype(np.float32); py = ((.5 - lat / np.pi) * Hp - .5).astype(np.float32)
        col = cv2.remap(img, px.reshape(H, W), py.reshape(H, W), cv2.INTER_CUBIC, borderMode=cv2.BORDER_WRAP).reshape(-1, 3)
        ok &= (py / Hp * 360) < mask[(px / Wp * 720).astype(int) % 720] - 4   # above the camera car's roofline
        w = (cosang ** 2 / (dist / 10) ** 2).astype(np.float32); w[~ok] = 0
        return col, w
    # pass 1: weighted median of the best K views per texel -> what the wall looks like without passing cars and people
    best_w = np.zeros((K, X.shape[0]), np.float32); best_c = np.zeros((K, X.shape[0], 3), np.uint8)
    for v in views:
        col, w = sample(*v)
        lo = np.argmin(best_w, 0); idx = np.nonzero(w > best_w[lo, np.arange(len(w))])[0]
        best_w[lo[idx], idx] = w[idx]; best_c[lo[idx], idx] = col[idx]
    order = np.argsort(best_c.astype(np.int32).sum(2), 0)
    wc = np.take_along_axis(best_w, order, 0); cc = np.take_along_axis(best_c, order[..., None], 0)
    cum = np.cumsum(wc, 0); pick = np.argmax(cum >= cum[-1][None] / 2, 0)
    med = cc[pick, np.arange(cc.shape[1])].astype(np.float32); del best_w, best_c, wc, cc, order, cum
    # pass 2: per 50 cm tile, prefer the single sharpest view that agrees with the median; soft blend between tiles
    T = max(4, int(.5 / mpp)); tw, th = max(1, W // T), max(1, H // T)
    acc = np.zeros((X.shape[0], 3), np.float32); accw = np.zeros(X.shape[0], np.float32)
    for v in views:
        col, w = sample(*v)
        diff = np.abs(col.astype(np.float32) - med).mean(1)
        valid = (w > 0).astype(np.float32).reshape(H, W)
        ws = cv2.resize(w.reshape(H, W), (tw, th), interpolation=cv2.INTER_AREA)
        ds = cv2.resize(diff.reshape(H, W) * valid, (tw, th), interpolation=cv2.INTER_AREA) / np.maximum(cv2.resize(valid, (tw, th), interpolation=cv2.INTER_AREA), 1e-3)
        cover = cv2.resize(valid, (tw, th), interpolation=cv2.INTER_AREA)
        score = ws * np.exp(-ds / 10) * (cover > .95)
        sc = cv2.resize(score, (W, H), interpolation=cv2.INTER_LINEAR).reshape(-1) ** 6 * (w > 0)
        acc += sc[:, None] * col; accw += sc
    out = np.where(accw[:, None] > 0, acc / np.maximum(accw, 1e-30)[:, None], med)
    out = np.clip(out, 0, 255).astype(np.uint8).reshape(H, W, 3)
    print(f'views used: {len(views)}')
    # skyline: sky (blue, bright) or nothing seen above each column's highest solid run becomes transparent; rows above the tallest part are cropped
    b_, g_, r_ = [out[..., k].astype(int) for k in range(3)]
    sky = ((b_ > r_ + 12) & (b_ > 110)) | (out.sum(2) == 0) | ((np.minimum(np.minimum(r_, g_), b_) > 215))
    solid = cv2.boxFilter((~sky).astype(np.float32), -1, (1, 21))
    coltop = np.array([np.argmax(solid[:, c] > .7) if (solid[:, c] > .7).any() else H for c in range(W)])
    k = max(3, int(1.0 / mpp)) | 1
    coltop = np.array([np.median(coltop[max(0, c - k // 2):c + k // 2 + 1]) for c in range(0, W)]).astype(int)
    drop = int(np.percentile(coltop, 5) * mpp / CELL)                 # whole 25 cm bands above every part of the building
    rows = int(round(drop * CELL / mpp)); top -= drop * CELL; prof = prof[drop:]
    alpha = np.full((H, W), 255, np.uint8)
    for c in range(W): alpha[:coltop[c], c] = np.where(sky[:coltop[c], c], 0, 255)
    out = np.dstack([out, alpha])[rows:]; H = out.shape[0]
    print(f'skyline: cropped {rows} rows, height now {top - ground:.1f} m')
    sky_j = int(np.ceil((np.median(coltop) - rows) * mpp / CELL)) + 1          # first band clearly below the typical skyline
    if 0 < sky_j < len(prof): prof = prof.copy(); prof[:sky_j] = prof[sky_j]
    dst = R / 'source-assets/facades'; dst.mkdir(parents=True, exist_ok=True)
    cv2.imwrite(str(dst / f'b{bi}_e{ei}.png'), out)
    corners = [A2, A2 + u * L]
    meta = {'building': bi, 'edge': ei, 'mpp': mpp, 'size_px': [W, H], 'coltop_m': [round(float(top - ground - max(0, c - rows) * mpp), 2) for c in coltop[::max(1, int(.5 / mpp))]], 'ground': ground, 'top': top,
            'corners_game': [[float(c[0] + OX), float(OZ - c[1])] for c in corners], 'normal_rec': [float(n[0]), float(n[1])],
            'line_game': [[float(A[0] + OX), float(OZ - A[1])], [float(A[0] + u[0] * L + OX), float(OZ - A[1] - u[1] * L)]], 'length': float(L),
            'cell': CELL, 'depth': [round(float(v), 3) for v in prof], 'depth_raw': [round(float(v), 3) for v in raw[drop:]],   # per 25 cm band from the top: metres along the normal (towards the street) from line_game
            'credit': 'Mapillary, CC BY-SA 4.0'}
    (dst / f'b{bi}_e{ei}.json').write_text(json.dumps(meta, indent=1))
    print('wrote', dst / f'b{bi}_e{ei}.png', W, 'x', H)

if __name__ == '__main__':
    main()
