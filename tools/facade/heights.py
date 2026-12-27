"""The real ground height of Raanana, from two satellite surveys (source-assets/terrain: Copernicus GLO-30 and SRTM, both about 30 m).
  python tools/facade/heights.py   -> data/heights.npz (h: metres, x0, z0, step) and a check image in the scratch path given as argument
Both measure roofs and tree tops too, so the ground is a smooth sheet fitted under the measurements: pixels full of buildings count
less, and pixels above the sheet count much less than pixels below it. Height 0 = the street in front of Beit Chabad (game 264, 251).
  from heights import H;  H(x, z) -> metres (arrays or numbers, game coordinates)"""
import gzip, json, sys
from pathlib import Path
import numpy as np, cv2
R = Path(__file__).resolve().parents[2]; F = R / 'data/heights.npz'; _d = None
def H(x, z):
    global _d
    if _d is None: q = np.load(F); _d = q['h'].astype(np.float64), float(q['x0']), float(q['z0']), float(q['step'])
    h, x0, z0, s = _d; x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float))
    i = np.clip((x - x0) / s, 0, h.shape[1] - 1.001); j = np.clip((z - z0) / s, 0, h.shape[0] - 1.001); a = i.astype(int); b = j.astype(int); u = i - a; v = j - b
    return (h[b, a] * (1 - u) + h[b, a + 1] * u) * (1 - v) + (h[b + 1, a] * (1 - u) + h[b + 1, a + 1] * u) * v
def lift_kind(fp, shops):
    """How a building meets the slope: ('level', y) = stands level at one height; ('slope', None) = follows the street (long buildings and shop rows, so no door is buried)."""
    q = np.array(fp, float); h = H(q[:, 0], q[:, 1]); r = float(h.max() - h.min())
    return ('slope', None) if r > .9 or (shops and r > .25) else ('level', float(h.mean()))
def lift(P, kind):   # P: n x 3 (x, y up, z)
    P = np.array(P, float); P[:, 1] += H(P[:, 0], P[:, 2]) if kind[0] == 'slope' else kind[1]; return P
def subdivide(P, N, UV, L=8.0):
    """Triangles (3n x 3, 3n x 3, 3n x 2) cut until no edge is longer than L on the ground plan. Edges are only ever halved, so neighbours still meet."""
    P = np.asarray(P, float).reshape(-1, 3, 3); N = np.asarray(N, float).reshape(-1, 3, 3); UV = np.asarray(UV, float).reshape(-1, 3, 2); done = []
    while len(P):
        e = np.hypot(*(np.roll(P, -1, 1) - P)[:, :, [0, 2]].transpose(2, 0, 1)); k = e.argmax(1); big = e.max(1) > L
        done.append((P[~big], N[~big], UV[~big])); P, N, UV, k = P[big], N[big], UV[big], k[big]; r = np.arange(len(P)); new = []
        for A in (P, N, UV):
            a, b, c = A[r, k], A[r, (k + 1) % 3], A[r, (k + 2) % 3]; m = (a + b) / 2; new.append(np.concatenate([np.stack([a, m, c], 1), np.stack([m, b, c], 1)]))
        P, N, UV = new
    return tuple(np.concatenate([d[i] for d in done]).reshape(-1, n) for i, n in ((0, 3), (1, 3), (2, 2)))
if __name__ == '__main__':
    X0, X1, Z0, Z1, S = -3560.0, 3150.0, -3310.0, 2520.0, 10.0
    x, z = np.meshgrid(np.arange(X0, X1 + .1, S), np.arange(Z0, Z1 + .1, S)); lon = 34.8715 + x / 94235; lat = 32.18275 - z / 110900
    T = R / 'source-assets/terrain'
    srtm = np.frombuffer(gzip.decompress((T / 'srtm_N32E034.hgt.gz').read_bytes()), '>i2').reshape(3601, 3601).astype(np.float32); cop = cv2.imread(str(T / 'copernicus_N32E034.tif'), cv2.IMREAD_UNCHANGED)
    get = lambda A: cv2.remap(A, ((lon - 34) * 3600).astype(np.float32), ((33 - lat) * 3600).astype(np.float32), cv2.INTER_LINEAR).astype(float)
    s, c = get(srtm), get(cop); print('surveys differ by', round(float(np.median(s - c)), 2), 'm, spread', round(float(np.std(s - c)), 2)); d = (2 * c + s - np.median(s - c)) / 3
    # how much of the ~30 m around each point is roof
    E = json.loads((R / 'source-assets/osm-city/raanana.json').read_text(encoding='utf8'))['elements']; N = {e['id']: ((e['lon'] - 34.8715) * 94235, (32.18275 - e['lat']) * 110900) for e in E if e['type'] == 'node'}
    m = np.zeros(((x.shape[0]) * 5, x.shape[1] * 5), np.uint8); nb = 0
    for e in E:
        if e['type'] == 'way' and 'building' in e.get('tags', {}): p = np.array([N[i] for i in e['nodes'] if i in N]); cv2.fillPoly(m, [np.round((p - [X0 - S / 2, Z0 - S / 2]) / S * 5).astype(np.int32)], 255); nb += 1
    roof = cv2.GaussianBlur(cv2.resize(m, x.shape[::-1], interpolation=cv2.INTER_AREA).astype(np.float32) / 255, (0, 0), 1.5); print(nb, 'buildings')
    def lap2(h):   # bending of the sheet (and its transpose: the operator is symmetric with free edges)
        g = np.zeros_like(h)
        q = h[:, 2:] - 2 * h[:, 1:-1] + h[:, :-2]; g[:, 2:] += q; g[:, 1:-1] -= 2 * q; g[:, :-2] += q
        q = h[2:] - 2 * h[1:-1] + h[:-2]; g[2:] += q; g[1:-1] -= 2 * q; g[:-2] += q
        q = h[1:, 1:] - h[1:, :-1] - h[:-1, 1:] + h[:-1, :-1]; g[1:, 1:] += 2 * q; g[1:, :-1] -= 2 * q; g[:-1, 1:] -= 2 * q; g[:-1, :-1] += 2 * q; return g
    base = np.exp(-4 * roof); w = base.copy(); h = cv2.GaussianBlur(d, (0, 0), 5); LAM = 60.0
    for it in range(8):
        A = lambda v: w * v + LAM * lap2(v); r = w * d - A(h); p = r / (w + 20 * LAM); y = p.copy(); rz = (r * y).sum()
        for k in range(250):
            q = A(p); a = rz / (p * q).sum(); h += a * p; r -= a * q; y = r / (w + 20 * LAM); n = (r * y).sum(); p = y + n / rz * p; rz = n
        e = d - h; w = base * np.where(e > 0, 1 / (1 + (e / 1.0) ** 2), 1.0)
    i, j = round((264 - X0) / S), round((251 - Z0) / S); z0 = h[j, i]; h -= z0; np.savez(F, h=h.astype(np.float32), x0=X0, z0=Z0, step=S, sea=z0); (R / 'data/heights.bin').write_bytes(h.astype('<f4').tobytes()); (R / 'data/heights.json').write_text(json.dumps(dict(x0=X0, z0=Z0, step=S, w=h.shape[1], h=h.shape[0], sea=float(z0))))
    gx, gz = np.gradient(h, S, axis=1), np.gradient(h, S, axis=0); sl = np.hypot(gx, gz) * 100; I = (abs(x) < 706) & (abs(z) < 640)
    print('street at Beit Chabad: %.1f m above sea; centre of the city from %.1f to %.1f; everything %.1f to %.1f' % (z0, h[I].min(), h[I].max(), h.min(), h.max())); print('slope % in the centre: median, 90, 99, max', np.percentile(sl[I], [50, 90, 99, 100]).round(1)); print('measured minus ground, percentiles', np.percentile((d - z0 - h)[I], [5, 25, 50, 75, 95]).round(1))
    M = json.loads((R / 'public/map.json').read_text(encoding='utf8')); steep = []
    for r in M['r']:
        if r['n'] and r.get('w', 0) > 4:
            for a, b in zip(r['p'], r['p'][1:]):
                L = np.hypot(b[0] - a[0], b[1] - a[1])
                if L > 60: t = np.linspace(0, 1, 9); q = H(a[0] + t * (b[0] - a[0]), a[1] + t * (b[1] - a[1])); steep.append((round(abs(q[-1] - q[0]) / L * 100, 1), r['n'], [round(v) for v in a]))
    print('steepest streets', sorted(steep, reverse=True)[:8]); A = np.arange(-650, 700, 150); az = []
    if len(sys.argv) > 1:
        v = cv2.applyColorMap(((h - h.min()) / np.ptp(h) * 255).astype(np.uint8), cv2.COLORMAP_VIRIDIS); sh = np.clip(.75 + (gx + gz) * 6, .35, 1.25)[..., None]; v = np.clip(v * sh, 0, 255).astype(np.uint8); v = cv2.resize(v, None, fx=2, fy=2); t = lambda a: tuple(int(round(q)) for q in ((a[0] - X0) / S * 2, (a[1] - Z0) / S * 2))
        for e in E:
            if e['type'] == 'way' and e.get('tags', {}).get('highway') in ('primary', 'secondary', 'tertiary', 'residential'):
                P = [t(N[i]) for i in e['nodes'] if i in N]; cv2.polylines(v, [np.array(P)], False, (255, 255, 255) if e['tags']['highway'] in ('primary', 'secondary') else (160, 160, 160), 1)
        cv2.rectangle(v, t((-706, -638)), t((706, 638)), (0, 0, 255), 2); cv2.imwrite(sys.argv[1], v)
