"""Building height and wall colour from Mapillary's own 3D points (the SfM point files that tools/fetch_pilot.py saves
in source-assets/pilot-*/sfm). Only 45 of the map's buildings have a number of floors; the points measure the rest.
  python tools/facade/sfm_hints.py            -> data/photo-hints.json  {building index: {h, ground, rgb, n}}
Points are in each cluster's local east/north/up frame around reference_lla (metres). For every building: the points
within 1.5 m of its footprint walls (inside or just outside), the ground from the cameras nearby (car roof 2.5 m), the
height as a high percentile of those points, and the wall colour as the median of the brighter points between 3 m and
the top (windows and shade are darker)."""
import json, math, zlib, glob
from pathlib import Path
import numpy as np, cv2

R = Path(__file__).resolve().parents[2]
M = json.loads((R / 'public/map.json').read_text(encoding='utf8'))
LON0, LAT0, KX, KZ = 34.8715, 32.18275, 94235.0, 110900.0

def load(f):
    """One point file -> (points [x, z, up, r, g, b, recon], cameras [x, z, ground, recon]) with recon local to the
    file (0, 1, ...); cached as .npz next to it (parsing the JSON is the slow part)."""
    cf = Path(f).with_suffix('.npz')
    if cf.exists():
        d = np.load(cf); return d['p'], d['c']
    pts, cams = [], []
    try: recs = json.loads(zlib.decompress(Path(f).read_bytes()))
    except Exception: recs = []
    for ri, r in enumerate(recs):
        ref = r.get('reference_lla') or {}
        if 'longitude' not in ref or not r.get('points') or not r.get('shots'): continue
        gx0 = (ref['longitude'] - LON0) * KX; gz0 = (LAT0 - ref['latitude']) * KZ
        sx = KX / (111320 * math.cos(math.radians(ref['latitude']))); sz = KZ / 110574   # game units per local metre
        P = np.array([p['coordinates'] + p['color'] for p in r['points'].values()], np.float32)
        pts.append(np.c_[gx0 + P[:, 0] * sx, gz0 - P[:, 1] * sz, P[:, 2], P[:, 3:6], np.full(len(P), ri, np.float32)].astype(np.float32))
        sph = {k for k, c in r['cameras'].items() if c.get('projection_type') in ('spherical', 'equirectangular')}
        for s_ in r['shots'].values():   # camera centre = -R^T t; ground = centre minus the camera's height
            Rm, _ = cv2.Rodrigues(np.array(s_['rotation'], float)); c = -Rm.T @ np.array(s_['translation'], float)
            cams.append([gx0 + c[0] * sx, gz0 - c[1] * sz, c[2] - (2.5 if s_.get('camera') in sph else 1.4), ri])
    P = np.vstack(pts) if pts else np.zeros((0, 7), np.float32); C = np.array(cams, np.float64).reshape(-1, 4)
    np.savez(cf, p=P, c=C); return P, C

if __name__ == '__main__':
  from concurrent.futures import ProcessPoolExecutor
  files, seen = [], set()
  for f in sorted(glob.glob(str(R / 'source-assets/pilot-*/sfm/*.bin'))):
    if Path(f).name not in seen: seen.add(Path(f).name); files.append(f)
  pts, cams, cid = [], [], 0
  with ProcessPoolExecutor(16) as ex:
    for P, C in ex.map(load, files, chunksize=32):
        if not len(P) or not len(C): continue
        P = P.copy(); P[:, 6] += cid; C = C.copy(); C[:, 3] += cid; cid += int(max(P[:, 6].max(), C[:, 3].max()) - cid) + 1
        pts.append(P); cams.append(C)
  pts = np.vstack(pts) if pts else np.zeros((0, 7), np.float32); cams = np.vstack(cams)
  print('point files', len(files), 'reconstructions', cid, 'points', len(pts), 'cameras', len(cams))

  # grid index of points (5 m cells)
  cell = np.floor(pts[:, :2] / 5).astype(np.int64); key = cell[:, 0] * 100000 + cell[:, 1]
  order = np.argsort(key); key_s = key[order]
  def near(x0, x1, z0, z1):
      out = []
      for cx in range(int(math.floor(x0 / 5)), int(math.floor(x1 / 5)) + 1):
          k0 = cx * 100000 + int(math.floor(z0 / 5)); k1 = cx * 100000 + int(math.floor(z1 / 5))
          a, b = np.searchsorted(key_s, k0), np.searchsorted(key_s, k1, 'right')
          out.append(order[a:b])
      return np.concatenate(out) if out else np.zeros(0, int)

  def seg_dist(P, a, b):
      ab = b - a; t = np.clip(((P - a) @ ab) / max(ab @ ab, 1e-9), 0, 1); return np.linalg.norm(P - (a + t[:, None] * ab), axis=1)
  def inside(P, poly):
      c = np.zeros(len(P), bool); x, y = P[:, 0], P[:, 1]
      for i in range(len(poly)):
          (x1, y1), (x2, y2) = poly[i], poly[i - 1]
          m = (y1 > y) != (y2 > y); c[m] ^= x[m] < x1 + (y[m] - y1) * (x2 - x1) / (y2 - y1)
      return c

  hints = {}
  for bi, b in enumerate(M['b']):
      fp = np.array(b['p'], float)
      if len(fp) > 1 and np.linalg.norm(fp[0] - fp[-1]) < .01: fp = fp[:-1]
      if len(fp) < 3: continue
      idx = near(fp[:, 0].min() - 2, fp[:, 0].max() + 2, fp[:, 1].min() - 2, fp[:, 1].max() + 2)
      if len(idx) < 30: continue
      Q = pts[idx]; xy = Q[:, :2]
      d = np.min([seg_dist(xy, fp[i], fp[(i + 1) % len(fp)]) for i in range(len(fp))], 0)
      ins = inside(xy, fp)
      c = fp.mean(0); cn = cams[np.linalg.norm(cams[:, :2] - c, axis=1) < 60]
      gnd = {}
      for k in np.unique(cn[:, 3]): g_ = cn[cn[:, 3] == k, 2]; gnd[k] = np.median(g_) if len(g_) >= 2 else None
      G = np.array([gnd.get(k) if gnd.get(k) is not None else np.nan for k in Q[:, 6]], float)
      if np.all(np.isnan(G)): continue
      ground = float(np.nanmedian(G))
      rgb = Q[:, 3:6]; mx = rgb.max(1); sat = (mx - rgb.min(1)) / np.maximum(mx, 1); green = rgb[:, 1] > rgb[:, 0] + 6
      z = Q[:, 2] - G; ok = ~np.isnan(z) & (z > -1) & (z < 80)
      leaf = green | (rgb.sum(1) < 150)                                  # foliage: greenish or dark
      zin = z[ok & ins & (d > 1.5) & ~leaf]; zed = z[ok & (d < 1.5) & (sat < .2) & ~green]
      # each reconstruction gives its own top (90th percentile of the points inside the footprint, roof edges and
      # recesses); the median over reconstructions drops the ones that drifted or saw a taller neighbour. Checked on
      # Ahuza 95/96/104, 117 and the shop rows: within about 1-2 m, except where palms stand at the wall.
      rk = Q[:, 6]; mi = ok & ins & (d > 1.5) & ~leaf
      per = [np.percentile(z[mi & (rk == k)], 90) for k in np.unique(rk[mi]) if (mi & (rk == k)).sum() >= 30]
      if len(per) >= 3: h = float(np.median(per)); src = 'recons'
      elif len(zin) >= 80: h = float(np.percentile(zin, 90)); src = 'inside'
      elif len(zed) >= 40: h = float(np.percentile(zed, 80)); src = 'edge'
      else: continue
      W = Q[ok & (d < 1.5) & ~green & (z > 3) & (z < h - .5)]
      col = None
      if len(W) >= 15:
          v = W[:, 3:6].sum(1); W = W[v >= np.percentile(v, 40)]
          col = [int(x) for x in np.median(W[:, 3:6], 0)]
      hints[bi] = {'h': round(h, 1), 'src': src, 'rgb': col, 'n': int(len(zin) + len(zed))}
  # wall material by colour (chromaticity; the points' brightness depends on the exposure): warm -> cream/beige, pinkish -> pink,
  # neutral -> white, or concrete for the darkest quarter
  REF = {'wall_cream': [.92, .88, .79], 'wall_beige': [.78, .68, .55], 'wall_white': [.93, .92, .89], 'wall_pink': [.86, .72, .66]}
  vals = [sum(h['rgb']) for h in hints.values() if h['rgb']]; dark = np.percentile(vals, 25) if vals else 0
  for h in hints.values():
      if not h['rgb']: continue
      c = np.array(h['rgb'], float) + 1; c = c / c.sum()
      best = min(REF, key=lambda k: np.linalg.norm(c - np.array(REF[k]) / sum(REF[k])))
      if best == 'wall_white' and sum(h['rgb']) < dark: best = 'concrete'
      h['wall'] = best
  (R / 'data/photo-hints.json').write_text(json.dumps(hints))
  print('buildings with hints', len(hints))
  for k in (58, 396, 424, 398, 415, 420, 1153, 1140, 380, 239):
      print(k, hints.get(k), 'levels', M['b'][k].get('l'))
