# The six hats at the end of the seasons (src/shared/Season.luau), and the pale nail gun that the paints colour.
#   python3 tools/season_hats.py            makes the files in src/shared/Mesh
# The shapes are made by tools/blender-models.py, like all the other hats: see blender_friends.py. y = 0 is the top of the head.
import math
from sculpt import *
from buddies import eyes, smile, INK, CREAM
from toys import flower, star, TAU
H, GOLD = math.pi / 2, '#ffc31f'


def shapes(f):  # f: blender_friends, for its small helpers
    lathe, hoop, bead, tube, around = f.lathe, f.hoop, f.bead, f.tube, f.around

    def snowman():
        body = join(0.05, egg((0, 0.38, 0), (0.72, 0.52, 0.7)), egg((0, 1.08, 0.02), (0.47, 0.44, 0.45)))
        scarf = join(0.04, bow([(math.sin(a) * 0.44, 0.79 + 0.02 * math.sin(a * 3), math.cos(a) * 0.43) for a in np.linspace(0, TAU, 13)], [0.1] * 13, 3), limb((0.3, 0.74, 0.4), (0.42, 0.34, 0.62), 0.1, 0.11))
        extra = [lathe([(0, 1.43), (0.45, 1.43, 0.02), (0.45, 1.49, 0.02), (0.29, 1.5), (0.27, 1.86, 0.03), (0, 1.86)], 20, '#4a3f6a'), lathe([(0.295, 1.51), (0.3, 1.52), (0.29, 1.62), (0.27, 1.63)], 20, '#e8432f')]
        for g in (1, -1):
            extra += [bead((g * 0.16, 1.16, 0.43), (0.05, 0.06, 0.03), INK, 7), bead((g * 0.27, 1.02, 0.39), (0.06, 0.04, 0.03), '#ffb3c6', 6, ry=g * 0.5)]
            extra += [tube([(g * 0.66, 0.5, 0.05), (g * 0.95, 0.74, 0.1), (g * 1.1, 0.98, 0.1)], [0.045, 0.035, 0.022], '#8a5a3a', 5), tube([(g * 0.98, 0.79, 0.1), (g * 1.15, 0.8, 0.14)], [0.03, 0.016], '#8a5a3a', 4)]
        extra += [tube([(0, 1.06, 0.42), (0.0, 1.05, 0.6), (0.01, 1.03, 0.76)], [0.075, 0.05, 0.01], '#ff8a2e', 7), bead((0, 0.55, 0.66), 0.05, INK, 7), bead((0, 0.32, 0.69), 0.05, INK, 7)]
        extra.append(tube([(x, 0.93 + 2.2 * x * x, 0.45 - abs(x) * 0.2) for x in (-0.1, -0.05, 0, 0.05, 0.1)], 0.014, INK, 4))
        return {None: [(body, '#f4f9ff', 1.6), (scarf, '#e8432f', 1)], 'extra': {None: extra}}

    def flowerpot():
        extra = [lathe([(0, -0.06), (0.62, -0.06, 0.04), (0.78, 0.5), (0.86, 0.5, 0.03), (0.88, 0.72, 0.04), (0.76, 0.72, 0.03), (0.72, 0.62), (0, 0.66)], 26, '#d9693f')]
        extra[0] = f.tint(extra[0], lambda v: (np.hypot(v[:, 0], v[:, 2]) < 0.745) & (v[:, 1] > 0.6), '#6b4a3a')
        for i, (x, y, z) in enumerate(around(9, 0.75, 0.27)):
            extra.append(bead((x * 0.98, y, z * 0.98), (0.06, 0.06, 0.06), ('#ffe07a', '#fff6e6')[i % 2], 6))
        for (x, z, h, r, c, m) in ((0, 0, 1.45, 0.36, '#ffc62e', '#8a5a3a'), (0.38, 0.22, 1.08, 0.25, '#ff8fc0', '#ffe07a'), (-0.4, 0.14, 1.16, 0.26, '#b98af0', '#ffe07a')):
            extra.append(tube([(x * 0.5, 0.6, z * 0.5), (x * 0.8, 0.6 + (h - 0.6) * 0.5, z * 0.7), (x, h, z)], [0.045, 0.04, 0.035], '#4fa84e', 5))
            p, n = V3(x, h, z), V3(0, 0.75, 1)
            extra.append(flower(p, n, r, c, m))
        for a, h in ((0.9, 0.8), (2.6, 0.78), (4.1, 0.82), (5.4, 0.76)):
            d = V3(math.sin(a), 0, math.cos(a))
            extra.append(blade([d * 0.2 + V3(0, 0.62, 0), d * 0.5 + V3(0, h + 0.06, 0), d * 0.82 + V3(0, h + 0.02, 0), d * 1.02 + V3(0, h - 0.14, 0)], [0.05, 0.13, 0.11, 0.01], '#5fc05a', 0.02, 0.2, 0.85))
        return {'extra': {None: extra}}

    def sandcastle():
        S, D = '#f2cf8a', '#dcae62'
        def tower(x, z, r, h, top=True):
            out = [lathe([(r * 1.08, -0.06), (r * 1.06, 0.03), (r, 0.08), (r * 0.94, h - 0.1), (r * 1.1, h - 0.06, 0.02), (r * 1.1, h), (r * 0.8, h), (r * 0.78, h - 0.06), (0, h - 0.06)], 13, S, (x, 0, z))]
            n = 6
            for i in range(n):
                a = (i + 0.5) / n * TAU
                out.append(bead((x + math.sin(a) * r * 0.95, h + 0.04, z + math.cos(a) * r * 0.95), (r * 0.24, 0.08, r * 0.24), S, 5))
            return out
        wall = join(0.06, brick((0, 0.2, 0), (0.72, 0.28, 0.62), 0.07))
        extra = tower(0, -0.05, 0.42, 1.1) + sum((tower(g * 0.66, q * 0.5, 0.25, 0.74) for g in (1, -1) for q in (1, -1)), [])
        extra += [tube([(0, 1.0, -0.05), (0, 1.78, -0.05)], 0.025, CREAM, 5), blade([(0.01, 1.66, -0.05), (0.2, 1.68, -0.02), (0.46, 1.62, -0.07)], [0.13, 0.09, 0.01], '#e8432f', 0.02, 0, 1)]
        extra += [lathe([(0, 0), (0.15, 0.0), (0.15, 0.03), (0, 0.035)], 14, '#a9773c', (0, 0.17, 0.615), rx=H), star(V3(0.36, 0.3, 0.63), V3(0, 0, 1), 0.13, '#ff8a6a', 0.35)]
        for i in range(4):  # a small shell
            extra.append(bead((-0.36 + (i - 1.5) * 0.05, 0.26, 0.63), (0.04, 0.09 - abs(i - 1.5) * 0.015, 0.035), ('#ffd0e2', '#ff9fc8')[i % 2], 5, rz=-(i - 1.5) * 0.3))
        return {None: [(wall, S, 1)], 'extra': {None: extra}}

    def toadstool():
        cap = cut(0.06, egg((0, 0.18, 0), (1.06, 0.98, 1.06)), brick((0, -0.85, 0), (2, 0.95, 2), 0.02))
        extra = [f.spin([(1.0, 0.14), (0.9, 0.08), (0.5, 0.1), (0, 0.12)], 30, CREAM, flip=True, wave=lambda k, a: (0, 0.02 * math.cos(a * 15) if k in (1, 2) else 0)), hoop(0.66, 0.09, CREAM, (0, 0.0, 0), 24, 6)]
        for i, (a, b, r) in enumerate(((0.2, 0.75, 0.2), (1.5, 0.5, 0.16), (2.7, 0.8, 0.19), (3.9, 0.45, 0.15), (5.0, 0.85, 0.17), (0.9, 0.2, 0.11), (2.1, 0.22, 0.12), (5.7, 0.3, 0.13), (3.3, 0.15, 0.1), (4.5, 0.2, 0.11), (0.5, 1.4, 0.15))):
            d = V3(math.sin(a) * math.cos(b), math.sin(b), math.cos(a) * math.cos(b))
            e = V3(1.06, 0.98, 1.06)
            p = V3(0, 0.18, 0) + d / np.linalg.norm(d / e)
            v, n, t, c = bead((0, 0, 0), (r, 0.05, r), '#fff1d6', 9)
            w = d / (e * e); w /= np.linalg.norm(w)
            x = np.cross(w, V3(0.3, 0.1, 0.9)); x /= np.linalg.norm(x)
            m = np.stack([x, w, np.cross(x, w)])
            extra.append((v @ m + p, n @ m, t, c))
        # a small snail sits on it
        q = V3(0.5, 1.0, 0.36)
        extra += [tube([q + V3(-0.2, 0.02, 0.0), q + V3(0.06, 0.0, 0.04), q + V3(0.22, 0.05, 0.08), q + V3(0.27, 0.17, 0.1)], [0.03, 0.065, 0.065, 0.06], '#f2b98a', 6), bead(q + V3(0.0, 0.16, 0.03), (0.16, 0.16, 0.09), '#8a5fd0', 9), bead(q + V3(0.0, 0.16, 0.11), (0.085, 0.085, 0.04), '#b98af0', 7)]
        for g in (1, -1):
            extra += [tube([q + V3(0.28, 0.2, 0.1 + g * 0.03), q + V3(0.31, 0.32, 0.1 + g * 0.06)], 0.013, '#f2b98a', 4), bead(q + V3(0.31, 0.34, 0.1 + g * 0.06), 0.028, INK, 5)]
        return {None: [(cap, '#d98a2b', 1.6)], 'extra': {None: extra}}

    def lights():
        extra, cols = [], ['#ffd23e', '#ff6fae', '#4bd5f0', '#9be05a']
        n = 36
        ring = [(math.sin(i / n * TAU) * (0.84 + 0.03 * math.sin(i)), 0.02 + 0.1 * math.sin(i / n * TAU * 4), math.cos(i / n * TAU) * (0.84 + 0.03 * math.sin(i))) for i in range(n + 1)]
        extra += [hoop(0.78, 0.09, '#3a3560', (0, 0.0, 0), 20, 5), tube(ring, 0.03, '#2f9a5a', 4)]
        for i, (x, y, z) in enumerate(around(12, 0.86, 0.13)):
            c = cols[i % 4]
            up = 0.16 if i % 2 else 0.3
            extra += [lathe([(0.07, -0.05), (0.075, 0.0, 0.01), (0.07, 0.06), (0, 0.07)], 6, '#3a3560', (x, y, z)), bead((x, y + up * 0.5 + 0.1, z), (0.1, 0.1 + up * 0.4, 0.1), c, 6), bead((x * 1.07, y + up * 0.5 + 0.17, z * 1.07), 0.022, '#ffffff', 4)]
        arch = [tube([(0, 0.05, 0.78), (0, 0.62, 0.55), (0, 0.84, 0), (0, 0.62, -0.55), (0, 0.05, -0.78)], 0.04, '#3a3560', 5, 3), tube([(0.78, 0.05, 0), (0.55, 0.62, 0), (0, 0.84, 0), (-0.55, 0.62, 0), (-0.78, 0.05, 0)], 0.04, '#3a3560', 5, 3)]
        extra += arch
        for g in (1, -1):
            v, nn, t, c = star(V3(0, 0, 0), V3(0, 0, g), 0.42, GOLD, 0.3)
            v[:, 2] = np.where(np.abs(v[:, 2]) < 0.03, 0, v[:, 2])
            extra.append(f.moved((v, nn, t, c), V3(0, 1.22, 0)))
        return {'extra': {None: extra}}

    def icecream():  # upside down: it was dropped
        W = '#e8a95a'
        drip = lambda k, a: (0.02 * math.sin(a * 5), (0.5 + 0.5 * math.sin(a * 7 + math.sin(a * 2))) * -0.2) if k < 2 else (0, 0)
        scoop = lathe([(0.88, -0.02), (0.96, 0.03), (0.93, 0.22, 0.1), (0.74, 0.5, 0.12), (0.55, 0.62)], 42, '#ffb0cf', wave=drip, limit=1.2)
        cone = f.spin([(0.64, 0.5), (0.68, 0.56), (0.63, 0.62), (0.05, 1.95), (0, 1.97)], 22, W)
        extra = [scoop, cone, hoop(0.63, 0.06, '#c98236', (0, 0.57, 0), 22, 5)]
        at = lambda y: 0.63 - 0.58 * (y - 0.62) / 1.33
        for g in (1, -1):  # the waffle
            for i in range(6):
                a0 = i / 6 * TAU
                extra.append(tube([(math.sin(a0 + g * t * 1.7) * (at(0.64 + 1.16 * t) + 0.005), 0.64 + 1.16 * t, math.cos(a0 + g * t * 1.7) * (at(0.64 + 1.16 * t) + 0.005)) for t in np.linspace(0, 1, 7)], 0.02, '#c98236', 3))
        c = ['#4bd5f0', '#ffd23e', '#9be05a', '#ffffff', '#b98af0']
        for i in range(22):
            a, h = i * 2.4, 0.16 + (i * 0.37 % 1) * 0.3
            r = 0.945 - max(0, h - 0.2) * 0.62
            d = V3(math.cos(a), 0.6 * math.sin(i * 1.9), -math.sin(a)) * 0.055
            p = V3(math.sin(a) * r, h, math.cos(a) * r)
            extra.append(tube([p - d, p + d], 0.022, c[i % 5], 5))
        extra += [bead((0.42, 0.62, 0.55), 0.14, '#e8432f', 9), tube([(0.42, 0.74, 0.55), (0.46, 0.9, 0.5), (0.56, 1.0, 0.46)], 0.014, '#4f9440', 4)]
        return {'extra': {None: extra}}
    return dict(hatsnowman=snowman, hatflowerpot=flowerpot, hatsandcastle=sandcastle, hattoadstool=toadstool, hatlights=lights, haticecream=icecream)


NAMES = ['hatsnowman', 'hatflowerpot', 'hatsandcastle', 'hattoadstool', 'hatlights', 'haticecream']


def pale(folder):
    """The nail gun without its colours: light parts become nearly white, dark ones stay dark. A paint then colours it."""
    import base64, re, struct
    text = open(folder + '/nail.luau').read()
    def one(m):
        b = bytearray(base64.b64decode(m.group(1)))
        for i in range(struct.unpack('<3H', b[:6])[2]):
            r, g, l = b[6 + i * 3:9 + i * 3]
            top = max(r, g, l)
            n = top * 0.9 if top < 120 else min(255, 150 + top * 0.41)
            b[6 + i * 3:9 + i * 3] = bytes([int(n)] * 3)
        return 'data = "%s"' % base64.b64encode(bytes(b)).decode()
    open(folder + '/nailpale.luau', 'w').write(re.sub(r'data = "([^"]*)"', one, text).replace('Made by tools/export-models.js', 'Made from nail.luau by tools/season_hats.py'))


if __name__ == '__main__':
    import os, subprocess, sys
    here = os.path.dirname(os.path.abspath(__file__))
    folder = os.path.join(here, '../src/shared/Mesh')
    pale(folder)
    row = open(folder + '/hatcake.luau').read().split('\n')  # only its form: blender-models.py puts the new shape in
    for n in NAMES:
        open(f'{folder}/{n}.luau', 'w').write('\n'.join(['-- Made by tools/season_hats.py. Do not edit by hand.', *row[2:]]))
    sys.exit(subprocess.run([sys.executable, here + '/blender-models.py', *NAMES]).returncode)
