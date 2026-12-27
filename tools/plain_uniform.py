# Takes the flag and the badges off the soldiers' sleeves: covers them with cloth from the same sleeve. source-assets/chars/*/*_body_color_acu.tga -> *_body_color_plain.tga (the originals stay)
import numpy as np, struct
K = 2048 / 966      # the places were read off a 966 pixel picture
LONG = [((125, 505, 203, 612), (0, 108)), ((764, 505, 842, 614), (0, 110))]
MEN = {'Military_Male_01/sm002': LONG, 'Military_Male_04/sm005': LONG, 'Military_Female_01/sf003': LONG, 'Military_Male_03/sm004': [((122, 476, 206, 573), (-84, 0)), ((758, 483, 836, 573), (78, 0))]}
for m, R in MEN.items():
    d = bytearray(open('source-assets/chars/%s_body_color_acu.tga' % m, 'rb').read()); w, h, b, f = struct.unpack('<HHBB', d[12:18]); o = 18 + d[0]; a = np.frombuffer(bytes(d), np.uint8, w * h * 3, o).reshape(h, w, 3); v = (a if f & 32 else a[::-1]).astype(float).copy()
    for (x0, y0, x1, y1), (dx, dy) in R:
        x0, y0, x1, y1, dx, dy = (int(q * K) for q in (x0, y0, x1, y1, dx, dy)); src = v[y0 + dy:y1 + dy, x0 + dx:x1 + dx].copy(); yy, xx = np.mgrid[0:y1 - y0, 0:x1 - x0]; e = np.minimum(np.minimum(yy, y1 - y0 - 1 - yy), np.minimum(xx, x1 - x0 - 1 - xx)); k = np.clip(e / 10, 0, 1)[..., None]
        v[y0:y1, x0:x1] = v[y0:y1, x0:x1] * (1 - k) + src * k
    v = v.astype(np.uint8); d[o:o + w * h * 3] = (v if f & 32 else v[::-1]).tobytes(); open('source-assets/chars/%s_body_color_plain.tga' % m, 'wb').write(d); print(m)
