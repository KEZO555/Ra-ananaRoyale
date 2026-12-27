"""Age a facade photo for the game's light post-apocalyptic look: faded warm colours, dust rising from the pavement,
rain-and-soot streaks running down from ledges, a few soot patches and uneven grime. Signs stay readable.
Usage: python tools/facade/weather.py <name> [<name> ...]   (source-assets/facades/<name>.png -> <name>_aged.png)"""
import sys, json, zlib
from pathlib import Path
import numpy as np, cv2
FAC = Path(__file__).resolve().parents[2] / 'source-assets/facades'

def noise(h, w, cell, rng):
    # smooth value noise in [0, 1], features about `cell` pixels across
    g = rng.random((max(2, h // cell + 2), max(2, w // cell + 2))).astype(np.float32)
    return cv2.resize(g, (w, h), interpolation=cv2.INTER_CUBIC).clip(0, 1)

def age(name):
    src = FAC / f'{name}.png'; im = cv2.imread(str(src), cv2.IMREAD_UNCHANGED); H, W = im.shape[:2]
    meta = json.loads((FAC / f'{name.removesuffix("_clean")}.json').read_text()); mpp = meta['mpp']; m = lambda x: max(1, int(x / mpp))
    rng = np.random.default_rng(zlib.crc32(name.encode()))
    c = im[:, :, :3].astype(np.float32) / 255; a = im[:, :, 3]
    g = c.mean(2, keepdims=True); c = g + (c - g) * .8                       # faded
    c *= np.array([.9, 1.0, 1.05], np.float32)                               # warmer (BGR)
    y = (np.arange(H, dtype=np.float32) * mpp)[:, None]; ht = H * mpp       # metres from the top
    gnd = np.clip(1 - (ht - y) / 1.6, 0, 1) ** 2                             # dust rising from the pavement
    dust = np.array([.55, .66, .74], np.float32)                             # beige (BGR)
    c = c * (1 - .35 * gnd[:, :, None]) + dust * .35 * gnd[:, :, None]
    # streaks: thin vertical noise, stronger just below horizontal edges (ledges, sills, balcony fronts)
    st = cv2.GaussianBlur(rng.random((H, W)).astype(np.float32), (0, 0), sigmaX=m(.04), sigmaY=m(.9))
    st = np.clip((st - st.mean()) / (st.std() + 1e-6), 0, 3) / 3
    ed = np.abs(cv2.Sobel(cv2.GaussianBlur(g[:, :, 0], (0, 0), m(.05)), cv2.CV_32F, 0, 1, ksize=3))
    ed = (ed > np.percentile(ed, 92)).astype(np.float32)
    run = cv2.filter2D(ed, -1, np.r_[np.zeros(m(1.2)), np.linspace(1, 0, m(1.2))][:, None].astype(np.float32) / 8)   # trails downward
    streak = np.clip(st * (.35 + 2.0 * run), 0, 1) * noise(H, W, m(3), rng)
    c *= (1 - .28 * streak)[:, :, None]
    soot = np.clip((noise(H, W, m(4.5), rng) - .65) * 2.5, 0, 1) * np.clip((ht - y - 3) / 2, 0, 1)   # patches above shop level
    c *= (1 - .2 * soot)[:, :, None]
    c *= (.9 + .16 * noise(H, W, m(1.5), rng))[:, :, None]                  # uneven grime
    out = np.dstack([np.clip(c * 255, 0, 255).astype(np.uint8), a])
    cv2.imwrite(str(FAC / f'{name}_aged.png'), out); print('aged', name, W, 'x', H)

for n in sys.argv[1:]: age(n)
