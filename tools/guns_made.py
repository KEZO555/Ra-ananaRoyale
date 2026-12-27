# Two guns modelled here from simple parts (no download) -> unreal/guns/smg.glb, shotgun.glb. Same frame as tools/guns.py: metres, barrel along +z, up +y, hand at the origin.
import json, math, os, struct, numpy as np
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'unreal', 'guns')
MATS = {'steel': ((.05, .052, .058), .85, .38), 'black': ((.018, .018, .02), .05, .55), 'wood': ((.17, .07, .028), .0, .5), 'brass': ((.5, .32, .1), .9, .35), 'green': ((.045, .055, .025), .1, .6), 'tan': ((.16, .115, .065), .0, .6)}
class Gun:
    def __init__(s): s.t = {}
    def face(s, m, pts):
        p = np.array(pts, float); n = np.cross(p[1] - p[0], p[2] - p[0]); n /= max(np.linalg.norm(n), 1e-9)
        for i in range(1, len(p) - 1): s.t.setdefault(m, []).append((p[[0, i, i + 1]], n))
    def loft(s, m, rings):      # rings of points in the same order, closed at both ends
        c = np.mean([np.mean(r, 0) for r in rings], 0)
        def add(q):
            p = np.array(q); n = np.cross(p[1] - p[0], p[2] - p[0]); s.face(m, q if n @ (p.mean(0) - c) > 0 else q[::-1])
        for a, b in zip(rings, rings[1:]):
            mid = (np.mean(a, 0) + np.mean(b, 0)) / 2
            for i in range(len(a)):
                j = (i + 1) % len(a); q = [a[i], a[j], b[j], b[i]]; p = np.array(q); n = np.cross(p[1] - p[0], p[2] - p[0]); s.face(m, q if n @ (p.mean(0) - mid) > 0 else q[::-1])
        for r, o in ((rings[0], rings[1]), (rings[-1], rings[-2])): p = np.array(r); n = np.cross(p[1] - p[0], p[2] - p[0]); s.face(m, r if n @ (np.mean(r, 0) - np.mean(o, 0)) > 0 else r[::-1])
    def bar(s, m, a, b, w, h, w2=None, h2=None, cut=.25):      # a box with cut corners from a to b (points in the y-z plane), w wide, h thick
        a, b = np.array(a, float), np.array(b, float); d = (b - a) / np.linalg.norm(b - a); up = np.array([0, d[2], -d[1]]); up = up if up[1] > 0 or abs(up[1]) < 1e-6 else -up; x = np.array([1., 0, 0]); rings = []
        for c, W, H in ((a, w, h), (b, w2 or w, h2 or h)):
            k = cut * min(W, H); rings.append([c + x * u + up * v for u, v in ((W / 2 - k, H / 2), (W / 2, H / 2 - k), (W / 2, -H / 2 + k), (W / 2 - k, -H / 2), (-W / 2 + k, -H / 2), (-W / 2, -H / 2 + k), (-W / 2, H / 2 - k), (-W / 2 + k, H / 2))])
        s.loft(m, rings)
    def tube(s, m, y, z0, z1, r, n=14, x=0): s.loft(m, [[(x + r * math.cos(6.28319 * i / n), y + r * math.sin(6.28319 * i / n), z) for i in range(n)] for z in (z0, z1)])
    def save(s, name):
        blob = bytearray(); views = []; accs = []; prims = []; mats = []
        def put(a, ty):
            b = a.tobytes(); views.append({'buffer': 0, 'byteOffset': len(blob), 'byteLength': len(b)}); blob.extend(b); x = {'bufferView': len(views) - 1, 'componentType': 5125 if a.dtype == np.uint32 else 5126, 'count': len(a), 'type': ty}
            if ty == 'VEC3': x.update(min=a.min(0).tolist(), max=a.max(0).tolist())
            accs.append(x); return len(accs) - 1
        for k, (m, t) in enumerate(s.t.items()):
            P = np.concatenate([p for p, n in t]).astype('f4'); N = np.concatenate([np.repeat(n[None], 3, 0) for p, n in t]).astype('f4'); U = (P[:, [2, 1]] * 4).astype('f4')
            prims.append({'attributes': {'POSITION': put(P, 'VEC3'), 'NORMAL': put(N, 'VEC3'), 'TEXCOORD_0': put(U, 'VEC2')}, 'indices': put(np.arange(len(P), dtype=np.uint32), 'SCALAR'), 'material': k}); c, me, ro = MATS[m]; mats.append({'name': name + '_' + m, 'pbrMetallicRoughness': {'baseColorFactor': [*c, 1], 'metallicFactor': me, 'roughnessFactor': ro}})
        j = json.dumps({'asset': {'version': '2.0'}, 'scene': 0, 'scenes': [{'nodes': [0]}], 'nodes': [{'mesh': 0, 'name': name}], 'meshes': [{'name': name, 'primitives': prims}], 'materials': mats, 'accessors': accs, 'bufferViews': views, 'buffers': [{'byteLength': len(blob)}]}).encode(); j += b' ' * (-len(j) % 4)
        open(f'{OUT}/{name}.glb', 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(j) + len(blob)) + struct.pack('<I4s', len(j), b'JSON') + j + struct.pack('<I4s', len(blob), b'BIN\0') + blob); print(name, sum(len(t) for t in s.t.values()), 'triangles')
P = lambda y, z: (0, y, z)
g = Gun()      # compact submachine gun: box magazine, folding wire stock, top rail
g.bar('black', P(.062, -.07), P(.062, .25), .046, .062); g.bar('steel', P(.098, -.06), P(.098, .25), .03, .014)
for i in range(13): g.bar('steel', P(.107, -.05 + .022 * i), P(.107, -.039 + .022 * i), .026, .007, cut=.1)
g.bar('black', P(.055, .25), P(.055, .345), .042, .05, .038, .042); g.tube('steel', .064, .33, .43, .0105); g.tube('black', .064, .405, .45, .0165)
g.bar('black', P(.035, .012), P(-.088, -.03), .034, .05, .032, .044); g.bar('steel', P(.036, .145), P(-.085, .152), .026, .044); g.bar('steel', P(-.083, .152), P(-.185, .168), .026, .044, .026, .042)
g.bar('black', P(.03, .045), P(.004, .05), .01, .008); g.bar('black', P(.002, .03), P(.002, .11), .012, .006); g.bar('steel', P(.074, .1), P(.074, .16), .05, .016)
for x in (-.017, .017):
    r = Gun.tube; g.tube('steel', .078, -.29, -.06, .0045, 8, x)
g.bar('black', P(.09, -.295), P(-.03, -.3), .042, .02); g.bar('steel', P(.122, -.03), P(.122, -.018), .026, .024); g.bar('steel', P(.12, .235), P(.12, .243), .006, .028); g.save('smg')
g = Gun()      # pump shotgun: wooden stock and pump
g.tube('steel', .078, .12, .70, .0125, 16); g.tube('steel', .046, .12, .60, .0135, 16); g.bar('steel', P(.06, -.09), P(.06, .17), .042, .072); g.bar('steel', P(.062, .595), P(.062, .615), .03, .05)
g.bar('wood', P(.046, .30), P(.046, .47), .05, .05, .046, .046, .3)
for i in range(6): g.bar('wood', P(.046, .325 + .022 * i), P(.046, .333 + .022 * i), .054, .054, cut=.3)
g.bar('wood', P(.045, -.08), P(.012, -.16), .036, .05, .034, .046, .3); g.bar('wood', P(.013, -.155), P(-.022, -.42), .034, .052, .044, .125, .3); g.bar('black', P(-.023, -.42), P(-.026, -.435), .044, .125, cut=.2)
g.bar('steel', P(.024, -.06), P(-.012, -.045), .008, .006); g.bar('steel', P(-.012, -.045), P(-.012, .02), .012, .005); g.bar('steel', P(-.012, .02), P(.026, .03), .008, .006); g.bar('black', P(.02, -.015), P(-.004, -.008), .007, .007)
g.tube('brass', .094, .682, .69, .0035, 8); g.bar('steel', P(.098, -.06), P(.098, .16), .012, .005); g.bar('black', P(.066, .02), P(.066, .1), .0435, .026); g.save('shotgun')

g = Gun()      # light machine gun: long barrel, belt box, carrying handle, folded bipod
g.bar('black', P(.058, -.10), P(.058, .30), .052, .085); g.bar('steel', P(.108, -.08), P(.108, .24), .04, .016)
for i in range(14): g.bar('steel', P(.119, -.07 + .022 * i), P(.119, -.059 + .022 * i), .026, .007, cut=.1)
g.bar('black', P(.056, .30), P(.056, .47), .05, .058, .044, .05); g.tube('steel', .072, .45, .70, .0125, 16); g.tube('black', .072, .66, .72, .0185, 16); g.tube('steel', .042, .45, .60, .008)
for i in range(5): g.bar('steel', P(.056, .32 + .028 * i), P(.056, .332 + .028 * i), .056, .064, cut=.25)
g.bar('black', P(.035, .012), P(-.088, -.03), .036, .052, .034, .046); g.bar('black', P(.03, .045), P(.004, .05), .01, .008); g.bar('black', P(.002, .03), P(.002, .11), .012, .006)
g.bar('green', P(-.01, .125), P(-.13, .13), .085, .12, .085, .13, .12); g.bar('steel', P(.02, .12), P(-.012, .125), .06, .07)
for i in range(7): g.tube('brass', .03 + .008 * i, .10, .16, .0055, 8, x=-.034 - .004 * i)
g.bar('black', P(.064, -.10), P(.05, -.20), .036, .055, .034, .06, .3); g.bar('black', P(.05, -.19), P(.022, -.36), .036, .062, .044, .125, .25); g.bar('steel', P(.022, -.36), P(.021, -.372), .044, .125)
g.bar('steel', P(.092, .29), P(.15, .285), .012, .014); g.bar('black', P(.152, .20), P(.152, .31), .024, .022)
for x in (-1, 1):
    r = [[(x * .02 + dx, .035 + dy, z) for dx, dy in ((-.006, -.006), (.006, -.006), (.006, .006), (-.006, .006))] for z in (.42, .63)]; g.loft('steel', r)
g.bar('steel', P(.078, .60), P(.125, .60), .008, .01); g.bar('steel', P(.128, -.06), P(.128, -.05), .024, .02); g.save('lmg')

g = Gun()      # marksman rifle: long semi-automatic rifle with a slim fore-end
g.bar('black', P(.062, -.08), P(.062, .20), .044, .07); g.bar('steel', P(.10, -.07), P(.10, .50), .026, .012)
for i in range(25): g.bar('steel', P(.108, -.062 + .022 * i), P(.108, -.051 + .022 * i), .024, .006, cut=.1)
g.bar('tan', P(.064, .20), P(.064, .50), .046, .052, .042, .048, .3)
for i in range(6): g.bar('black', P(.064, .235 + .043 * i), P(.064, .255 + .043 * i), .0465, .018, cut=.3)
g.tube('steel', .066, .50, .74, .0105, 16); g.tube('black', .066, .71, .785, .0155, 16); g.bar('tan', P(.035, .005), P(-.088, -.035), .034, .05, .032, .044)
g.bar('steel', P(.034, .10), P(-.04, .108), .026, .066); g.bar('black', P(-.038, .108), P(-.10, .118), .028, .07, .028, .068); g.bar('black', P(.03, .042), P(.004, .046), .01, .008); g.bar('black', P(.002, .03), P(.002, .085), .012, .006)
g.bar('steel', P(.066, -.08), P(.064, -.17), .028, .028); g.bar('tan', P(.055, -.14), P(.030, -.37), .036, .065, .042, .12, .25); g.bar('tan', P(.090, -.17), P(.084, -.31), .03, .02, .03, .02, .3); g.bar('black', P(.030, -.37), P(.029, -.385), .042, .12); g.save('dmr')

# --- parts that can be put on a weapon: origin where they touch it
g = Gun()      # red-dot sight: base clamp and an open frame; the dot itself is 3.8 cm above the rail
g.bar('steel', P(.005, -.03), P(.005, .03), .032, .01); g.bar('black', P(.014, -.028), P(.014, .034), .026, .012)
for x in (-.0165, .0165): g.loft('black', [[(x + a * .0022, y, z) for a, y, z in ((-1, .016, z0), (1, .016, z0), (1, .058, z0 + .004), (-1, .058, z0 + .004))] for z0 in (.004, .026)])
g.bar('black', P(.0585, .006), P(.0585, .031), .0375, .0045); g.bar('black', P(.018, .004), P(.018, .026), .036, .005); g.save('reddot')
g = Gun(); g.tube('black', 0, -.012, .006, .0135, 18); g.tube('black', 0, .006, .165, .0185, 20); [g.tube('steel', 0, .03 + .034 * i, .034 + .034 * i, .0192, 20) for i in range(4)]; g.tube('steel', 0, .165, .169, .012, 16); g.save('suppressor')
g = Gun(); g.bar('steel', P(-.004, -.024), P(-.004, .024), .03, .01); g.bar('black', P(-.006, 0), P(-.092, -.006), .030, .034, .027, .03, .35); [g.bar('black', P(-.025 - .013 * i, -.0012 - .0009 * i), P(-.030 - .013 * i, -.0015 - .0009 * i), .033, .037, cut=.35) for i in range(5)]; g.save('foregrip')
g = Gun(); g.bar('black', P(.03, -.004), P(-.055, .012), .028, .066, .030, .068, .15); g.bar('steel', P(-.055, .012), P(-.062, .0133), .033, .072, cut=.15); g.save('bigmag')
