# Draws the pictures the trees are made of (own drawings, nothing downloaded): python3 godot/tools/leaves.py
# leaf_twig: a twig full of small leaves; leaf_frond: a frond of a date palm; leaf_cypress: a spray of a cypress
import math, os, random
from PIL import Image, ImageDraw, ImageFilter
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'pics')
K = 3
def save(im, name, w, h):
    im = im.resize((w, h), Image.LANCZOS); a = im.getchannel('A'); rgb = im.convert('RGB'); s = Image.composite(rgb, Image.new('RGB', im.size, (0, 0, 0)), a)
    base = tuple(int(sum(p[i] for p in im.getdata() if p[3] > 200) / max(1, sum(1 for p in im.getdata() if p[3] > 200))) for i in range(3))
    b = Image.new('RGB', im.size, base); b.paste(rgb, mask=a.point(lambda v: 255 if v > 90 else 0))      # the colour goes on under the empty parts, or dark rims appear far away
    b.putalpha(a); b.save(os.path.join(OUT, name + '.webp'), lossless=True, exact=True, quality=80); print(name, im.size, base)
def leaf(d, x, y, a, l, w, c):
    ca, sa = math.cos(a), math.sin(a); L = []; R = []
    for i in range(9):
        t = i / 8; q = math.sin(math.pi * t ** .8) * w; px, py = x + ca * l * t, y + sa * l * t; L.append((px - sa * q, py + ca * q)); R.append((px + sa * q, py - ca * q))
    mid = [(x + ca * l * t / 8, y + sa * l * t / 8) for t in range(9)]; f = lambda k: tuple(min(255, int(v * k)) for v in c) + (255,)
    d.polygon(L + mid[::-1], fill=f(1.1)); d.polygon(R + mid[::-1], fill=f(.86)); d.line(mid, fill=f(1.35), width=max(1, K // 2))
def twig():
    random.seed(4); n = 512 * K; im = Image.new('RGBA', (n, n), (0, 0, 0, 0)); d = ImageDraw.Draw(im); ends = []
    def grow(x, y, a, l, w, depth):
        for i in range(8):
            x2, y2 = x + math.cos(a) * l / 8, y + math.sin(a) * l / 8; d.line([(x, y), (x2, y2)], fill=(92, 78, 56, 255), width=max(2, int(w))); x, y = x2, y2; a += random.uniform(-.12, .12); w *= .93
            if depth < 2 and i in (1, 2, 3, 4, 5, 6): s = 1 if i % 2 else -1; grow(x, y, a + s * random.uniform(.55, 1.0), l * random.uniform(.42, .6), w * .6, depth + 1)
            if depth > 0 or i > 4: ends.append((x, y, a))
        ends.append((x, y, a))
    grow(n * .5, n * .97, -math.pi / 2, n * .62, 7 * K, 0); random.shuffle(ends); l = []
    for x, y, a in ends:
        for s in (-1, 1, random.choice((-1, 1))): l.append((x, y, a + s * random.uniform(.3, 1.2)))
    for i, (x, y, a) in enumerate(l):
        k = .62 + .5 * i / len(l) + random.uniform(-.1, .1); g = random.random(); c = (int((84 + 26 * g) * k), int((122 + 16 * g) * k), int((48 + 6 * g) * k)); z = random.uniform(17, 27) * K; leaf(d, x, y, a, z, z * .2, c)
    m = Image.new('L', (n, n), 0); ImageDraw.Draw(m).rectangle([4 * K, 4 * K, n - 4 * K, n], fill=255); im.putalpha(Image.composite(im.getchannel('A'), Image.new('L', (n, n), 0), m)); save(im, 'leaf_twig', 512, 512)
def frond():
    random.seed(7); w, h = 256 * K, 1024 * K; im = Image.new('RGBA', (w, h), (0, 0, 0, 0)); d = ImageDraw.Draw(im); N = 74
    for i in range(N):
        t = i / (N - 1); y = h * (.90 - .84 * t); l = w * .47 * min(1, .35 + t * 3.2) * (1 - max(0, t - .55) * 1.25); a = math.radians(38 - 14 * t + random.uniform(-5, 5))
        for s in (-1, 1):
            k = random.uniform(.72, 1.14); c = (int(98 * k), int(124 * k), int(62 * k), 255); x2, y2 = w / 2 + s * l * math.cos(a) * 1.18, y - l * math.sin(a) * 1.18; b = 4.6 * K
            x2 = min(w - 2 * K, max(2 * K, x2)); mx, my = (w / 2 + x2) / 2, (y + y2) / 2 - 3 * K; d.polygon([(w / 2, y - b * .7), (mx, my - b * .8), (x2, y2), (mx, my + b * .8), (w / 2, y + b * .7)], fill=c); d.line([(w / 2, y), (mx, my), (x2, y2)], fill=(int(c[0] * 1.25), int(c[1] * 1.2), int(c[2] * 1.2), 255), width=K)
    d.polygon([(w / 2 - 7 * K, h), (w / 2 + 7 * K, h), (w / 2 + 1.5 * K, h * .05), (w / 2 - 1.5 * K, h * .05)], fill=(150, 144, 92, 255)); save(im, 'leaf_frond', 256, 1024)
def cypress():
    random.seed(9); w, h = 256 * K, 512 * K; im = Image.new('RGBA', (w, h), (0, 0, 0, 0)); d = ImageDraw.Draw(im); l = []
    for i in range(1500):
        t = random.random() ** .8; hw = w * .42 * math.sin(math.pi * min(1, (.1 + .9 * t)) ** .85) ** .8; x = w / 2 + random.uniform(-1, 1) * hw; l.append((random.random(), x, h * (.98 - .84 * t), (x - w / 2) / w))
    for q, x, y, s in sorted(l):
        k = .5 + .62 * q; c = (int(62 * k), int(92 * k), int(50 * k), 255); a = -math.pi / 2 + s * 1.5 + random.uniform(-.35, .35); z = random.uniform(16, 34) * K; d.line([(x, y), (x + math.cos(a) * z, y + math.sin(a) * z)], fill=c, width=int(3.6 * K))
        for e in (-.5, .5): d.line([(x + math.cos(a) * z * .4, y + math.sin(a) * z * .4), (x + math.cos(a) * z * .4 + math.cos(a + e) * z * .45, y + math.sin(a) * z * .4 + math.sin(a + e) * z * .45)], fill=c, width=int(2.6 * K))
    save(im, 'leaf_cypress', 256, 512)
twig(); frond(); cypress()
