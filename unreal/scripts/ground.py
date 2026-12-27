# The real ground height inside Unreal's Python (no numpy there): z(x, y) in cm for Unreal x, y in cm. Data: tools/facade/heights.py.
import array, json, os
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')); J = json.load(open(os.path.join(ROOT, 'data', 'heights.json'))); A = array.array('f'); A.frombytes(open(os.path.join(ROOT, 'data', 'heights.bin'), 'rb').read())
X0, Z0, S, W, HH = J['x0'] * 100, J['z0'] * 100, J['step'] * 100, J['w'], J['h']
def z(x, y):
    i = min(max((x - X0) / S, 0), W - 1.001); j = min(max((y - Z0) / S, 0), HH - 1.001); a = int(i); b = int(j); u = i - a; v = j - b; k = b * W + a
    return 100 * ((A[k] * (1 - u) + A[k + 1] * u) * (1 - v) + (A[k + W] * (1 - u) + A[k + W + 1] * u) * v)
