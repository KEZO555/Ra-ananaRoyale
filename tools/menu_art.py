# Art of the start menu: logo.png and shade.png in source-assets/hud; Splash.bmp and Application.ico of the packaged game in unreal/package/art. Run menu_text.ps1 first.
import os, struct, numpy as np, cv2
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'); H = R + '/source-assets/hud/'; A = R + '/unreal/package/art/'
read = lambda p: cv2.imdecode(np.fromfile(p, 'u1'), 0).astype('f') / 255; png = lambda im: cv2.imencode('.png', np.clip(im, 0, 255).astype('u1'))[1]; bgr = lambda rgb: np.array(rgb[::-1], 'f')
# the shade behind the menu: dark on the right, nothing on the left
x = np.linspace(0, 1, 1024); a = np.clip((x - .05) / .75, 0, 1); s = np.zeros((128, 1024, 4), 'f'); s[..., 3] = a * a * (3 - 2 * a) * 235; s[..., :3] = bgr((9, 11, 8)); png(s).tofile(H + 'shade.png')
# the logo: tall heavy letters with worn edges, a gold line under them
w, h = 2048, 512; M = np.zeros((h, w), 'f'); M[20:390, 34:2014] = read(A + 'logo-mask.png'); r = np.random.default_rng(7)
noise = lambda n: cv2.resize(r.random((h // n + 2, w // n + 2)).astype('f'), (w, h), interpolation=cv2.INTER_CUBIC)
wear = .5 * noise(48) + .3 * noise(12) + .2 * noise(3); keep = np.clip((wear - .30) / .03, 0, 1); t = np.clip((np.linspace(0, 1, h) - .06) / .66, 0, 1)[:, None, None]
c = (bgr((255, 226, 160)) + (bgr((222, 142, 40)) - bgr((255, 226, 160))) * t) * (.86 + .28 * noise(6)[..., None]); line = np.zeros((h, w), 'f'); line[424:434, 34:w - 34] = 1
al = np.maximum(M * keep, line); sh = cv2.GaussianBlur(np.maximum(M, line), (0, 0), 9) * .75; o = al + sh * (1 - al); logo = np.dstack([np.clip(c, 0, 255) * (al / np.maximum(o, 1e-3))[..., None], o * 255]); png(logo).tofile(H + 'logo.png')
# splash while the game loads, and the icon
s = np.zeros((400, 960, 3), 'f') + bgr((14, 16, 12)); q = cv2.resize(logo, (800, 200), interpolation=cv2.INTER_AREA); k = q[..., 3:] / 255; s[100:300, 80:880] = s[100:300, 80:880] * (1 - k) + q[..., :3] * k; cv2.imencode('.bmp', s.astype('u1'))[1].tofile(A + 'Splash.bmp')
i = np.zeros((1024, 1024, 4), 'u1'); bg, gold, sand = (16, 24, 20, 255), (55, 165, 235, 255), (215, 236, 245, 255)
def rounded(m, c, rad):
    n = 1024 - m; cv2.rectangle(i, (m + rad, m), (n - rad, n), c, -1); cv2.rectangle(i, (m, m + rad), (n, n - rad), c, -1); [cv2.circle(i, p, rad, c, -1) for p in ((m + rad, m + rad), (n - rad, m + rad), (m + rad, n - rad), (n - rad, n - rad))]
rounded(12, gold, 180); rounded(48, bg, 150); [cv2.line(i, p, q, sand, 34) for p, q in (((512, 90), (512, 230)), ((512, 794), (512, 934)), ((90, 512), (230, 512)), ((794, 512), (934, 512)))]
m = cv2.resize(read(A + 'icon-mask.png'), (400, 480), interpolation=cv2.INTER_CUBIC)[..., None]; i[272:752, 312:712] = (i[272:752, 312:712] * (1 - m) + np.array(gold) * m).clip(0, 255)
P = [png(cv2.resize(i, (n, n), interpolation=cv2.INTER_AREA)).tobytes() for n in (16, 32, 48, 64, 128, 256)]; at = 6 + 16 * len(P); head = struct.pack('<HHH', 0, 1, len(P))
for n, d in zip((16, 32, 48, 64, 128, 0), P): head += struct.pack('<BBBBHHII', n, n, 0, 0, 1, 32, len(d), at); at += len(d)
open(A + 'Application.ico', 'wb').write(head + b''.join(P)); open(A + 'icon.png', 'wb').write(P[-1])
