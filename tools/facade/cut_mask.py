# Raster of the cut footprints for unreal/scripts/cut_city.py (fast lookup instead of polygon tests).
# 1 = inside a cut footprint (data/cut-city.json + data/cut-mid.json [1:]); 2 = within GROW m of one
# (old building pieces there, above 2.5 m, are leftovers of balconies and walls the new model replaced).
# Writes data/cut-mask.bin (uint8, row = z) + data/cut-mask.json. Game frame, metres.
import json, os, sys, numpy as np, cv2
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
S = 2.0; GROW = float(sys.argv[1]) if len(sys.argv) > 1 else 4.0
polys = json.load(open(os.path.join(ROOT, 'data/cut-city.json')))['polygons']
cm = os.path.join(ROOT, 'data/cut-mid.json')
if os.path.exists(cm): polys += json.load(open(cm))['polygons'][1:]
ox, oz = -740.0, -690.0; W = int(1480 * S); H = int(1380 * S)
inn = np.zeros((H, W), np.uint8)
for p in polys: cv2.fillPoly(inn, [np.round((np.array(p) - [ox, oz]) * S).astype(np.int32)], 1)
r = int(GROW * S); k = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * r + 1, 2 * r + 1))
near = cv2.dilate(inn, k)
m = np.where(inn > 0, 1, np.where(near > 0, 2, 0)).astype(np.uint8)
m.tofile(os.path.join(ROOT, 'data/cut-mask.bin'))
json.dump({'ox': ox, 'oz': oz, 's': S, 'w': W, 'h': H, 'grow': GROW}, open(os.path.join(ROOT, 'data/cut-mask.json'), 'w'))
print('cut mask', W, H, 'inside', int((m == 1).sum()), 'near', int((m == 2).sum()))
