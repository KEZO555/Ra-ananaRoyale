"""Wall colours as the engine needs them. glTF BaseColorFactor is LINEAR reflectance; the first palette held screen values
(.92 cream), so every sunlit wall came out white. Colours are written here in Lab and converted.
Lightness was lowered about 10-12 after seeing it in Unreal: with exposure bias 11.9 anything above L 75 burns out in the sun.
wall_p<k><l|d>: k = colour cast measured in the photos (data/photo-hints.json), l light / d dark. Also writes data/palette.json
for unreal/scripts/set_palette.py (the pilot street's materials)."""
import json, pathlib, numpy as np, cv2
R = pathlib.Path(__file__).resolve().parents[2]
def lin(L, a, b):
    c = cv2.cvtColor(np.float32([[[L, a, b]]]), cv2.COLOR_Lab2RGB)[0, 0].clip(0, 1)
    return [round(float(x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4), 3) for x in c]
CAST = [(0, 3), (0, 7), (1, 11), (2, 16), (4, 24), (9, 15)]            # neutral ... ochre, pinkish (stronger than measured: the mood grade takes 28% off)
WALLS = {'wall_cream': lin(68, 2, 15), 'wall_beige': lin(62, 4, 20), 'wall_white': lin(72, 0, 6), 'concrete': lin(57, 0, 5),
         'wall_pink': lin(62, 10, 13), 'wall_grey': lin(61, 0, 3), 'stone_clad': lin(65, 3, 17), 'roof_flat': lin(59, 1, 6), 'roof_tile': lin(48, 30, 28)}
for i, (a, b) in enumerate(CAST): WALLS[f'wall_p{i}l'] = lin(69, a, b); WALLS[f'wall_p{i}d'] = lin(57, a, b)
def wall_of(rgb, dark):
    """nearest cast of a measured colour; greenish points are leaves, so a < 0 counts as 0"""
    L, a, b = cv2.cvtColor(np.float32([[rgb]]) / 255, cv2.COLOR_RGB2Lab)[0, 0]
    i = 5 if a > 2.8 and b < 15 else int(np.argmin([abs(b - x) for x in (2.5, 5.5, 8.5, 12, 17)]))
    return f'wall_p{i}' + ('d' if L < dark else 'l')
def dark_level(hints): return float(np.percentile([cv2.cvtColor(np.float32([[h['rgb']]]) / 255, cv2.COLOR_RGB2Lab)[0, 0, 0] for h in hints.values() if h.get('rgb')], 30))
if __name__ == '__main__': (R / 'data/palette.json').write_text(json.dumps(WALLS, indent=1)); print(WALLS)
