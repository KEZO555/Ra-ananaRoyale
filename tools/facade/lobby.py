"""An entrance hall one can walk into, for every building (used by build_city.py and build_street.py).
After a building is finished and stands on the real ground, add() looks for the best place on its street side, cuts a doorway
through whatever is there (wall, glass, a window), and puts a furnished room behind it: a stair hall with a lift, post boxes and
stairs in blocks of flats, a shop behind a shop front, a living room in a house, a reception in public buildings.
The rooms are invented (nobody photographed them): plain, and without names. Sheds and garages get none.
Every hall is listed in data/lobbies-<part>.json: door, room, floor height, a place for a chest, sometimes a workbench."""
import math
import numpy as np
import heights
UP = np.array([0., 1., 0.])
# colour (linear), roughness, metal; Unreal puts its own textured materials on these (unreal/scripts/lobby_mats.py)
MATS = {'lobfloor': ([.42, .39, .34], .35, 0), 'lobwall': ([.62, .58, .50], .85, 0), 'lobdado': ([.30, .27, .22], .45, 0), 'lobceil': ([.70, .69, .66], .9, 0), 'loblight': ([1., .95, .82], .5, 0),
        'lobsteel': ([.45, .46, .48], .3, .9), 'lobwood': ([.20, .11, .055], .5, 0), 'lobdark': ([.03, .03, .035], .5, .3), 'lobgreen': ([.045, .11, .03], .8, 0), 'lobcloth': ([.12, .15, .19], .95, 0),
        'lobred': ([.42, .03, .025], .5, 0), 'lobgoods': ([.38, .24, .08], .7, 0), 'lobwhite': ([.72, .72, .70], .5, 0), 'lobbench': ([.09, .17, .07], .5, .4)}
ROOMS = {'flats': [(6.4, 7.0), (5.6, 6.4), (4.8, 5.8), (4.4, 5.0), (3.6, 4.4), (3.0, 3.6), (2.6, 3.0)], 'shop': [(10, 9), (8, 8), (7, 7), (6, 6), (5, 5), (4, 4.4), (3.2, 3.4), (2.8, 2.8)],
         'house': [(5.6, 5.2), (5, 4.6), (4.2, 4.2), (3.6, 3.6), (3.0, 3.0), (2.6, 2.6)], 'public': [(10, 9), (8, 8), (7, 7), (6, 6), (5, 5), (4, 4), (3, 3)]}
DOOR = {'flats': 1.8, 'shop': 2.4, 'house': 1.4, 'public': 2.2}; TALL = 2.25

def inside(x, y, poly):
    c = False
    for i in range(len(poly)):
        (x1, y1), (x2, y2) = poly[i], poly[i - 1]
        if (y1 > y) != (y2 > y) and x < x1 + (y - y1) * (x2 - x1) / (y2 - y1): c = not c
    return c
def rect_in(fp, A, u, n, s0, s1, d0, d1):      # is the rectangle (along the wall, and inwards) wholly inside the footprint
    for s in np.linspace(s0, s1, 5):
        for d in np.linspace(d0, d1, 5):
            q = A + u * s + n * d
            if not inside(q[0], q[1], fp): return False
    for p in fp:
        r = np.subtract(p, A); s, d = r @ u, r @ n
        if s0 < s < s1 and d0 < d < d1: return False
    return True

def cut(G, was, F, lo, hi):
    """Take the box lo..hi (in the frame F: point -> along, up, out) out of the triangles added since `was`."""
    for key, b in G.items():
        a = was.get(key, 0)
        if len(b[0]) <= a: continue
        P = np.array(b[0][a:], float).reshape(-1, 3, 3); Q = F(P.reshape(-1, 3)).reshape(-1, 3, 3)
        hit = np.all((Q.max(1) > lo + 1e-6) & (Q.min(1) < hi - 1e-6), 1)
        if not hit.any(): continue
        N = np.array(b[1][a:], float).reshape(-1, 3, 3); U = np.array(b[2][a:], float).reshape(-1, 3, 2); keep = ~hit; nP, nN, nU = [P[keep].reshape(-1, 3)], [N[keep].reshape(-1, 3)], [U[keep].reshape(-1, 2)]
        for t in np.nonzero(hit)[0]:
            poly = [np.concatenate([P[t, k], U[t, k], Q[t, k]]) for k in range(3)]; out = []
            for ax in range(3):
                for lim, sg in ((lo[ax], 1), (hi[ax], -1)):      # the part outside this side stays; go on with the rest
                    if not poly: break
                    f = [sg * (p[5 + ax] - lim) for p in poly]; inn, off = [], []
                    for i in range(len(poly)):
                        p, q, x, y = poly[i], poly[(i + 1) % len(poly)], f[i], f[(i + 1) % len(poly)]
                        (inn if x >= 0 else off).append(p)
                        if (x >= 0) != (y >= 0): m = p + (q - p) * (x / (x - y)); inn.append(m); off.append(m)
                    if len(off) >= 3: out.append(off)
                    poly = inn if len(inn) >= 3 else []
            for o in out:
                for i in range(1, len(o) - 1):
                    T = np.array([o[0], o[i], o[i + 1]])
                    if np.linalg.norm(np.cross(T[1, :3] - T[0, :3], T[2, :3] - T[0, :3])) < 1e-6: continue
                    nP.append(T[:, :3]); nN.append(np.repeat(N[t, :1], 3, 0)); nU.append(T[:, 3:5])
        b[0][a:] = list(np.concatenate(nP)); b[1][a:] = list(np.concatenate(nN)); b[2][a:] = list(np.concatenate(nU))

class Room:      # draws in the frame of one wall: s along it, d out of it, y up (real height)
    def __init__(s_, put, A, u, n): s_.put, s_.A, s_.u, s_.n = put, A, u, n; s_.U3 = np.array([u[0], 0, u[1]]); s_.N3 = np.array([n[0], 0, n[1]])
    def P(s_, s, d, y): q = s_.A + s_.u * s + s_.n * d; return (q[0], y, q[1])
    def quad(s_, mat, pts, N, uv):
        for t in ((0, 1, 2), (0, 2, 3)): s_.put(mat, [pts[i] for i in t], N, [uv[i] for i in t])
    def wall(s_, mat, s0, s1, d, y0, y1, sg):      # seen from +d (sg 1) or from -d (sg -1)
        if s1 - s0 > .005 and y1 - y0 > .005: s_.quad(mat, [s_.P(s0, d, y0), s_.P(s1, d, y0), s_.P(s1, d, y1), s_.P(s0, d, y1)], s_.N3 * sg, [(s0, y0), (s1, y0), (s1, y1), (s0, y1)])
    def side(s_, mat, s, d0, d1, y0, y1, sg):
        if y1 - y0 > .005: s_.quad(mat, [s_.P(s, d0, y0), s_.P(s, d1, y0), s_.P(s, d1, y1), s_.P(s, d0, y1)], s_.U3 * sg, [(d0, y0), (d1, y0), (d1, y1), (d0, y1)])
    def flat(s_, mat, s0, s1, d0, d1, y, sg): s_.quad(mat, [s_.P(s0, d0, y), s_.P(s1, d0, y), s_.P(s1, d1, y), s_.P(s0, d1, y)], UP * sg, [(s0, d0), (s1, d0), (s1, d1), (s0, d1)])
    def box(s_, mat, s0, s1, d0, d1, y0, y1, under=False):
        s_.wall(mat, s0, s1, d1, y0, y1, 1); s_.wall(mat, s0, s1, d0, y0, y1, -1); s_.side(mat, s0, d0, d1, y0, y1, -1); s_.side(mat, s1, d0, d1, y0, y1, 1); s_.flat(mat, s0, s1, d0, d1, y1, 1)
        if under: s_.flat(mat, s0, s1, d0, d1, y0, -1)

def furnish(R, kind, rng, r0, r1, back, front, F, hc, c, half, bench):
    """Furniture along the walls; the way from the door to the middle stays free. Returns the workbench's and the chest's places (s, d)."""
    w = r1 - r0; D = front - back; right = c < (r0 + r1) / 2 + .01; far = (lambda x: r1 - x) if right else (lambda x: r0 + x)      # far(x): x metres from the wall further from the door
    near = (lambda x: r0 + x) if right else (lambda x: r1 - x)
    def B(mat, a, b, d0, d1, y0, y1, under=False): R.box(mat, min(a, b), max(a, b), d0, d1, F + y0, F + y1, under)
    fs, ns = (1, -1) if right else (-1, 1)      # which way along s the far and near walls lie
    mid = (r0 + r1) / 2; chest = (mid, back + min(1.3, D * .35))
    def plant(s, d):
        B('lobwhite', s - .2, s + .2, d - .2, d + .2, 0, .42)
        for k in range(7):
            a = k * .9 + rng.random(); l = .35 + .25 * rng.random(); p0 = R.P(s, d, F + .42); p1 = R.P(s + l * math.cos(a), d + l * math.sin(a), F + 1.0 + .5 * rng.random()); wv = np.array([-math.sin(a), 0, math.cos(a)]) * .11
            for sg in (1, -1): R.put('lobgreen', [tuple(np.array(p0) - wv * .4), tuple(np.array(p1)), tuple((np.array(p0) + p1) / 2 + wv)], np.array([math.cos(a) * sg * .5, .8 * sg, math.sin(a) * sg * .5]), [(0, 0), (1, 0), (0, 1)])
    if kind == 'flats':
        stairs = w >= 4.2 and D >= 4.8
        if stairs:      # up along the far wall to a landing with a closed door
            n = 9; d0 = back + 1.1 + n * .28; a, b = far(0), far(1.25)
            for i in range(n): B('lobfloor', a, b, d0 - (i + 1) * .28, d0 - i * .28, 0, .17 * (i + 1))
            B('lobfloor', a, b, back, back + 1.1, 0, .17 * n)
            B('lobwood', far(.2), far(1.1), back, back + .05, .17 * n, min(.17 * n + 2.0, hc - .02)); t = far(1.25)
            for i in range(0, n + 1, 2): B('lobsteel', t - .02, t + .02, d0 - i * .28 - .02, d0 - i * .28 + .02, .17 * i, .17 * i + .95)
            B('lobsteel', t - .025, t + .025, back, back + 1.1, .17 * n + .9, .17 * n + .95)
        lifts = [near(.9)] + ([near(2.4)] if w >= 5.4 else [])
        for q in lifts:
            B('lobdark', q - .62, q + .62, back, back + .05, 0, 2.2); B('lobsteel', q - .52, q - .01, back + .05, back + .08, 0, 2.1); B('lobsteel', q + .01, q + .52, back + .05, back + .08, 0, 2.1)
            B('lobsteel', q + .7, q + .84, back, back + .03, 1.0, 1.35); R.wall('loblight', q - .15, q + .15, back + .06, F + 2.12, F + 2.18, 1)
        e = near(0); m0 = back + 1.0; m1 = min(m0 + 2.0, front - 1.6)      # post boxes on the near wall
        if m1 - m0 > .7:
            B('lobdark', e, near(.14), m0, m1, .85, 1.75)
            for i in range(int((m1 - m0) / .3)):
                for j in range(5): B('lobsteel', near(.14), near(.16), m0 + .03 + i * .3, m0 + .28 + i * .3, .88 + j * .172, 1.03 + j * .172)
            B('lobdark', e, near(.04), m1 + .15, m1 + .75, 1.0, 1.8); B('lobwhite', near(.04), near(.05), m1 + .2, m1 + .7, 1.05, 1.75)      # an empty notice board
        if w >= 3.4: plant(far(.45), front - .5)
        if w >= 3.4 and D >= 4: B('lobred', far(0), far(.18), front - 1.6, front - 1.1, .9, 1.6)      # fire hose cupboard
        chest = (near(2.0) if stairs else mid, back + 1.2)
    elif kind == 'shop':
        for x in (near, far):      # shelves on both side walls
            for d in np.arange(back + 1.2, front - 1.9, 1.25):
                B('lobdark', x(0), x(.06), d, d + 1.2, 0, 1.9)
                for j in range(4):
                    B('lobwhite', x(.02), x(.42), d, d + 1.2, .12 + j * .48, .16 + j * .48, True); k = d + .05
                    while k < d + 1.0:
                        g = .1 + .16 * rng.random()
                        if rng.random() < .55: B(('lobgoods', 'lobred', 'lobcloth', 'lobwhite', 'lobgreen')[rng.integers(5)], x(.06), x(.2 + .15 * rng.random()), k, k + g, .16 + j * .48, .16 + j * .48 + .12 + .2 * rng.random())
                        k += g + .03
        if w > 6.4:      # an island in the middle, away from the door's line
            q = far(w * .36)
            for d in np.arange(back + 2.6, front - 2.2, 1.3):
                B('lobdark', q - .06, q + .06, d, d + 1.2, 0, 1.35)
                for j in range(3):
                    B('lobwhite', q - .42, q + .42, d, d + 1.2, .1 + j * .45, .14 + j * .45, True)
                    for sg in (-1, 1):
                        if rng.random() < .7: B(('lobgoods', 'lobred', 'lobcloth')[rng.integers(3)], q + sg * .12, q + sg * .36, d + .1 + .3 * rng.random(), d + .6 + .5 * rng.random(), .14 + j * .45, .3 + j * .45 + .12 * rng.random())
        if D > 3.4: q0, q1 = far(.6), far(min(3.0, w * .6)); B('lobwood', q0, q1, back + 1.0, back + 1.55, 0, 1.0); B('lobdark', q0, q1, back + .95, back + 1.6, 1.0, 1.04); B('lobdark', (q0 + q1) / 2 - .2, (q0 + q1) / 2 + .2, back + 1.1, back + 1.15, 1.06, 1.4)
        chest = (near(1.3), back + .8)
    elif kind == 'house':
        B('lobcloth', far(.05), far(.95), back + .5, back + min(2.5, D - 1.6), 0, .42); B('lobcloth', far(.05), far(.28), back + .5, back + min(2.5, D - 1.6), .42, .85)
        for d in (back + .5, back + min(2.5, D - 1.6) - .2): B('lobcloth', far(.05), far(.95), d, d + .2, .42, .62)
        if w > 3.4: B('lobwood', far(1.4), far(2.0), back + .9, back + 1.9, .32, .4, True); [B('lobdark', far(x) - .03, far(x) + .03, back + d - .03, back + d + .03, 0, .32) for x in (1.46, 1.94) for d in (.97, 1.83)]
        B('lobwood', near(0), near(.42), back + .4, back + min(2.0, D - 1.4), 0, .55); B('lobdark', near(.05), near(.1), back + .6, back + min(1.8, D - 1.5), .7, 1.4)
        if D > 3.8: B('lobwhite', mid - .9, mid + .9, back, back + .58, 0, .88); B('lobdark', mid - .92, mid + .92, back, back + .6, .88, .92); B('lobwood', mid - .9, mid + .9, back, back + .34, 1.45, min(2.15, hc - .1), True)
        if w > 3.4: plant(far(.4), front - .45)
        chest = (mid, back + min(1.5, D * .45))
    else:
        q0, q1 = mid - min(1.7, w * .3), mid + min(1.7, w * .3); B('lobwood', q0, q1, back + 1.5, back + 2.1, 0, 1.08) if D > 4.5 else None; B('lobdark', q0 - .05, q1 + .05, back + 1.45, back + 2.15, 1.08, 1.12) if D > 4.5 else None
        for x in (near, far):
            for d in np.arange(back + 2.2, front - 2.4, 2.0): B('lobwood', x(.08), x(.5), d, d + 1.6, .4, .46, True); B('lobsteel', x(.2), x(.4), d + .15, d + .2, 0, .4); B('lobsteel', x(.2), x(.4), d + 1.4, d + 1.45, 0, .4)
        B('lobdark', mid - 1.0, mid + 1.0, back, back + .04, 1.3, 2.1); B('lobwhite', mid - .95, mid + .95, back + .04, back + .05, 1.35, 2.05)
        if w > 7:
            for q in (r0 + w * .22, r1 - w * .22): B('lobwall', q - .2, q + .2, back + D * .5 - .2, back + D * .5 + .2, 0, hc)
        if w > 3.4: plant(far(.45), front - .5); plant(near(.45), front - .5) if w > 6 else None
        chest = (mid, back + .8)
    spot = None
    if bench:      # the workbench for weapon upgrades: a steel table with a tool board and its own lamp, by the front wall on the far side
        x0 = c + half + .35 if right else c - half - .35; room = (r1 - x0) if right else (x0 - r0); L = min(1.7, room - .1)
        if L > .8:
            a = x0 + (.05 if right else -.05); b = a + (L if right else -L); f = front
            if kind != 'shop' and w >= 3.4 and room < 2.4: pass
            B('lobbench', a, b, f - .62, f, .82, .9, True); B('lobdark', a, b, f - .5, f - .05, .3, .36, True)
            for q in (min(a, b) + .05, max(a, b) - .05):
                for d in (f - .57, f - .06): B('lobbench', q - .035, q + .035, d - .035, d + .035, 0, .82)
            R.wall('lobbench', min(a, b), max(a, b), f - .03, F + 1.05, F + 1.95, -1); m_ = (a + b) / 2
            for k, (q, l) in enumerate(((-.5, .5), (-.1, .35), (.25, .6))): B('lobdark', m_ + q * L * .8, m_ + q * L * .8 + l * L * .4, f - .07, f - .035, 1.25 + .2 * (k % 2), 1.33 + .2 * (k % 2))
            B('lobsteel', m_ - .4, m_ + .35, f - .4, f - .3, .9, .97); B('lobdark', m_ - .1, m_ + .1, f - .45, f - .28, .9, 1.02); R.flat('loblight', m_ - .5, m_ + .5, f - .3, f - .15, F + 1.98, -1); B('lobdark', m_ - .52, m_ + .52, f - .32, f, 1.99, 2.02)
            spot = (m_, f - .3)
    return spot, chest

def add(G, was, key, fp, base, top, kind, rng, street, blocked, want_bench=False):
    """G: buckets {key: (P, N, UV)}; the building's triangles are those past `was`, already at real height. key(mat) names a bucket.
    base(x, z), top: real height of its ground floor and of its roof above that floor. street(p): distance to the street. Returns the hall or None."""
    fp = [tuple(map(float, p)) for p in fp]; walls = []
    for i in range(len(fp)):
        a, b = np.array(fp[i]), np.array(fp[(i + 1) % len(fp)]); L = float(np.hypot(*(b - a)))
        if L < 2.3: continue
        u = (b - a) / L; n = np.array([-u[1], u[0]]); m = (a + b) / 2 + n * .15
        if inside(m[0], m[1], fp): n = -n
        walls.append((street((a + b) / 2 + n * 2), L, a, u, n))
    if not walls: return None
    walls.sort(key=lambda w: w[0]); near = walls[0][0]; groups = [[w for w in walls if w[0] < near + 6], [w for w in walls if w[0] >= near + 6]]
    parts = [(k, np.array(v[0][was.get(k, 0):], float).reshape(-1, 3, 3)) for k, v in G.items() if len(v[0]) > was.get(k, 0)]
    half = DOOR[kind] / 2; best = None
    for group in groups:
        for sd, L, A, u, n in group:
            h = min(half, L / 2 - .2)
            if h < .6: continue
            for c in np.linspace(h + .2, L - h - .2, max(1, int((L - 2 * h - .4) / .8) + 1)):
                o = A + u * c + n * 1.1
                if blocked(o[0], o[1]) or inside(o[0], o[1], fp): continue
                for rank, (w, D) in enumerate(ROOMS[kind]):
                    if best and rank > best[0][1]: break
                    fit = None
                    for off in (0, w / 2 - h - .35, -(w / 2 - h - .35)):
                        r0, r1 = c + off - w / 2, c + off + w / 2
                        if r0 > c - h - .2 or r1 < c + h + .2: continue
                        if rect_in(fp, A, u, n, r0 - .12, r1 + .12, -D - .35, -.06): fit = (r0, r1, D); break
                    if fit:
                        q = (0, rank, abs(c - L / 2) / L)
                        if best is None or q < best[0]: best = (q, A, u, n, c, h, *fit)
                        break
        if best: break
    if not best: return None
    _, A, u, n, c, h, r0, r1, D = best
    g = lambda s, d: float(heights.H(*(A + u * s + n * d)))
    F = max(g(s, d) for s in np.linspace(r0, r1, 5) for d in np.linspace(-D - .2, .2, 5)) + .10; mid = A + u * c; roof = base(*mid) + top; hc = min({'flats': 2.7, 'shop': 3.3, 'house': 2.65, 'public': 3.2}[kind], roof - F - .12)
    if hc < 2.3: return None
    def frame(P): r = P[:, [0, 2]] - A; return np.stack([r @ u, P[:, 1], r @ n], 1)
    # how far out the front really is there (recipes set shop fronts back, or bring them forward)
    d0 = 0.0; hits = []
    for ds in (-.4, 0, .4):
        x = np.array([c + ds, F + 1.3]); far = -9.
        for k, T in parts:
            m = (np.abs(T[:, :, 0] - mid[0]).min(1) < 12) & (np.abs(T[:, :, 2] - mid[1]).min(1) < 40)
            if not m.any(): continue
            Q = frame(T[m].reshape(-1, 3)).reshape(-1, 3, 3); a, b, e = Q[:, 0], Q[:, 1], Q[:, 2]; v0, v1, v2 = b[:, :2] - a[:, :2], e[:, :2] - a[:, :2], x - a[:, :2]; den = v0[:, 0] * v1[:, 1] - v1[:, 0] * v0[:, 1]; ok = np.abs(den) > 1e-7; den = np.where(ok, den, 1)
            s = (v2[:, 0] * v1[:, 1] - v1[:, 0] * v2[:, 1]) / den; t = (v0[:, 0] * v2[:, 1] - v2[:, 0] * v0[:, 1]) / den; ok &= (s >= 0) & (t >= 0) & (s + t <= 1); d = a[:, 2] + s * (b - a)[:, 2] + t * (e - a)[:, 2]; ok &= (d > -4) & (d < 1.2)
            if ok.any(): far = max(far, float(d[ok].max()))
        hits.append(far)
    d0 = float(np.median(hits)); d0 = 0.0 if d0 < -3.9 else d0; d0 = min(d0, .3)
    front = min(-.2, d0 - .2); back = -D - .2
    if front - back < 2.2: return None
    lo, hi = np.array([c - h, F - .6, front - .02]), np.array([c + h, F + TALL, d0 + 1.3]); cut(G, was, frame, lo, hi)
    cut(G, was, frame, np.array([r0, F - .05, back]), np.array([r1, F + hc, front]))
    def put(mat, P, N, UV):
        b = G.setdefault(key(mat), ([], [], [])); P = [np.asarray(p, float) for p in P]
        if np.dot(np.cross(P[1] - P[0], P[2] - P[0]), N) < 0: P = [P[0], P[2], P[1]]; UV = [UV[0], UV[2], UV[1]]
        for p, uv in zip(P, UV): b[0].append(p); b[1].append(N); b[2].append(uv)
    R = Room(put, A, u, n); dado = 'lobdado' if kind in ('flats', 'public') else 'lobwall'; Y1 = F + 1.15
    R.flat('lobfloor', r0, r1, back, front, F, 1); R.flat('lobceil', r0, r1, back, front, F + hc, -1); R.flat('lobfloor', c - h, c + h, front, d0 + .02, F, 1)
    for m, y0, y1 in ((dado, F, Y1), ('lobwall', Y1, F + hc)):
        R.wall(m, r0, r1, back, y0, y1, 1); R.side(m, r0, back, front, y0, y1, 1); R.side(m, r1, back, front, y0, y1, -1); R.wall(m, r0, c - h, front, y0, y1, -1); R.wall(m, c + h, r1, front, y0, y1, -1)
    R.wall('lobwall', c - h, c + h, front, F + TALL, F + hc, -1)
    R.side('lobwall', c - h, front, d0, F, F + TALL, 1); R.side('lobwall', c + h, front, d0, F, F + TALL, -1); R.flat('lobwall', c - h, c + h, front, d0, F + TALL, -1)
    # door frame, the leaves standing open inside, a lamp and a small roof over the entrance of flats
    for a, b in ((c - h - .07, c - h), (c + h, c + h + .07)): R.box('lobdark', a, b, d0, d0 + .06, F, F + TALL + .07)
    R.box('lobdark', c - h, c + h, d0, d0 + .06, F + TALL, F + TALL + .07, True)
    leaf = min(h, .95); mat = 'lobwood' if kind == 'house' else 'lobsteel'
    for s in ((c - h - .06, c - h - .01), (c + h + .01, c + h + .06))[:1 if kind == 'house' else 2]:
        if s[0] > r0 + .02 and s[1] < r1 - .02: R.box(mat, s[0], s[1], front - leaf, front - .02, F + .02, F + TALL - .05)
    if kind in ('flats', 'public'): R.box('lobdark', c - h - .35, c + h + .35, d0, d0 + 1.0, F + TALL + .22, F + TALL + .34, True)
    R.flat('loblight', c - .35, c + .35, d0 + .3, d0 + .5, F + TALL + (.215 if kind in ('flats', 'public') else -.0), -1) if kind in ('flats', 'public') else None
    # steps outside, when the floor is higher than the pavement
    rise = F - min(g(s, d0 + .5) for s in (c - h, c, c + h)); k = int(math.ceil(max(0, rise - .16) / .17))
    R.box('lobfloor', c - h, c + h, front, d0 + .02, F - max(rise, 0) - .7, F)      # solid under the threshold (the front itself is cut away 60 cm below the floor): a thin edge of the shop front there caught the player's feet
    for i in range(k): R.box('lobfloor', c - h - .15, c + h + .15, d0, d0 + .3 * (i + 1), F - rise - .3, F - .17 * (i + 1))
    nx, ny = max(1, round((r1 - r0) / 3.2)), max(1, round((front - back) / 3.2))
    for i in range(nx):
        for j in range(ny): s, d = r0 + (r1 - r0) * (i + .5) / nx, back + (front - back) * (j + .5) / ny; R.box('lobdark', s - .62, s + .62, d - .17, d + .17, F + hc - .05, F + hc - .004); R.flat('loblight', s - .58, s + .58, d - .13, d + .13, F + hc - .052, -1)
    bench, chest = furnish(R, kind, rng, r0, r1, back, front, F, hc, c, h, want_bench)
    gp = lambda s, d: [round(float(v), 2) for v in A + u * s + n * d]
    return dict(kind=kind, door=gp(c, d0), out=gp(c, d0 + 1.6), mid=gp((r0 + r1) / 2, (back + front) / 2), entry=gp(c, front - .7), y=round(F, 2), h=round(hc, 2), w=round(r1 - r0, 2), D=round(front - back, 2), dw=round(2 * h, 2), n=[round(float(v), 4) for v in n], steps=k, chest=gp(*chest), bench=gp(*bench) if bench else None)
