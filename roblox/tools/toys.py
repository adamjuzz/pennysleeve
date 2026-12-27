# Things sculpted from scratch: trees, the car, birds, a banana peel, a tyre... Each function gives { joint or None: [(shape, colour, weight)], 'extra': { joint: [finished pieces] } }, in metres.
import math
from sculpt import *
from buddies import eyes, smile, INK, CREAM, SIDES

TAU = math.tau


def tree():
    crown = join(0.16, *[egg((x, y, z), (r, r * 0.9, r)) for x, y, z, r in ((0, 1.98, 0, 0.74), (0.62, 1.86, 0.2, 0.5), (-0.64, 1.82, 0.14, 0.5), (0.12, 1.84, -0.62, 0.5), (0.05, 1.7, 0.6, 0.44), (0.42, 2.42, 0.02, 0.46), (-0.36, 2.44, -0.1, 0.48), (0.02, 2.7, 0.08, 0.4), (-0.5, 2.1, 0.42, 0.3), (0.46, 2.12, 0.46, 0.3), (0.62, 2.04, -0.34, 0.34), (-0.5, 2.0, -0.44, 0.34))])
    trunk = join(0.1, bow([(0, 0.0, 0), (0.02, 0.5, 0), (-0.02, 1.0, 0.01), (0, 1.6, 0)], [0.2, 0.135, 0.125, 0.15]), *[limb((math.sin(a) * 0.08, 0.16, math.cos(a) * 0.08), (math.sin(a) * 0.27, 0.02, math.cos(a) * 0.27), 0.1, 0.045) for a in (0.3, 1.6, 2.9, 4.0, 5.2)],
                 limb((0.02, 1.05, 0.02), (0.36, 1.5, 0.08), 0.07, 0.055), limb((0, 1.15, 0), (-0.34, 1.52, 0.02), 0.065, 0.05))
    trunk = cut(0.01, trunk, brick((0, -0.25, 0), (1, 0.25, 1), 0.001))
    return {None: [(crown, '#ffffff', 1.5), (trunk, '#7a4b3a')]}


def planter():
    box = join(0.01, brick((0, 0.27, 0), (1.2, 0.27, 0.5), 0.07), brick((0, 0.52, 0), (1.25, 0.07, 0.55), 0.045))
    box = join(0.02, box, *[brick((g * 0.85, 0.035, 0), (0.12, 0.035, 0.45), 0.02) for g in (1, -1)])
    bush = join(0.12, *[egg((x, y, z), (r * 1.1, r * 0.85, r)) for x, y, z, r in ((-0.76, 0.8, 0, 0.42), (0.0, 0.84, 0, 0.45), (0.76, 0.8, 0, 0.42), (-0.38, 0.86, 0.12, 0.3), (0.4, 0.88, -0.05, 0.31), (-0.98, 0.72, 0.18, 0.24), (0.98, 0.74, 0.14, 0.24), (0.2, 0.76, 0.28, 0.24), (-0.55, 0.74, 0.28, 0.24), (0.62, 0.74, 0.28, 0.23))])
    out, extra = [(box, '#cf7f70', 1), (bush, '#ffffff', 1.5), (brick((0, 0.56, 0), (1.12, 0.045, 0.43), 0.01), '#5a3a34', 0.5)], []
    for i, (x, z) in enumerate(((-0.92, 0.14), (-0.5, -0.1), (-0.66, 0.36), (0.12, 0.08), (-0.14, 0.33), (0.58, 0.12), (0.97, 0.06), (0.8, 0.33), (0.3, 0.36))):
        y = np.linspace(1.6, 0.4, 900)
        p = V3(x, y[int(np.argmax(bush(np.stack([np.full(900, x), y, np.full(900, z)], -1)) < 0))], z)
        extra.append(flower(p, out_of(bush, p), 0.1, ('#ff9ac0', '#ffe27a', '#ffffff')[i % 3], '#ff8a1f'))
    return {None: out, 'extra': {None: extra}}


def flower(p, n, r, col, heart, petals=5):
    """Five round petals and a button, lying on a skin."""
    k = petals * 4
    v, nn, t, c = spin([(0, 0.35 * r), (0.34 * r, 0.42 * r), (0.8 * r, 0.42 * r), (r, 0.2 * r), (0.6 * r, 0)], k, col, wave=lambda i, a: ((0.22 * math.cos(a * petals + math.pi / 4) - 0.1) * r if i >= 2 else 0, 0), limit=1.2, flip=True)
    c[(np.hypot(v[:, 0], v[:, 2]) < 0.35 * r)] = hue(heart)
    z = n / np.linalg.norm(n)
    x = np.cross(z, V3(0.2, 0.1, 0.97))
    x /= np.linalg.norm(x)
    m = np.stack([x, z, np.cross(x, z)], 1)
    return v @ m.T + p, nn @ m.T, t, c


def palm():
    extra, P, R = [], [(0.0, 0, 0), (0.02, 0.6, 0), (0.09, 1.2, 0), (0.21, 1.8, 0), (0.36, 2.35, 0), (0.45, 2.75, 0)], [0.2, 0.14, 0.13, 0.12, 0.115, 0.13]
    # the trunk: a curve with a ring at every old leaf
    pts, rr = [], []
    for i in range(27):
        t = i / 26 * 5
        k = min(4, int(t))
        a, b = np.array(P[k], float), np.array(P[k + 1], float)
        pts.append(a + (b - a) * (t - k))
        pts[-1][0] += 0.012 * math.sin(t * math.pi)
        rr.append((R[k] + (R[k + 1] - R[k]) * (t - k)) * (0.93, 1.02, 1.2)[i % 3])
    v, n, t, c = tube(pts, rr, '#bd8653', 10)
    c = c * np.where(np.round(v[:, 1] / 2.75 * 26).astype(int) % 3 == 2, 1.06, 0.86)[:, None]
    extra.append((v, n, t, np.minimum(255, c)))
    top = V3(0.45, 2.8, 0)
    for i in range(10):
        a, up, l = i * 2.4, (0.42, 0.2, 0.02)[i % 3], (1.35, 1.6, 1.45)[i % 3]
        d = V3(math.sin(a), 0, math.cos(a))
        q = [top + d * l * t + V3(0, up * math.sin(t * 2.2) * 1.3 - (0.75 - up * 0.5) * t * t, 0) for t in (0, 0.15, 0.34, 0.54, 0.74, 0.9, 1)]
        extra.append(blade(q, [0.04, 0.18, 0.26, 0.26, 0.19, 0.1, 0.012], ('#58cf8a', '#3dbb78', '#2fa56c')[i % 3], 0.018, 0.42, 0.75, 0.0))
    nuts = [(egg((0.45 + math.sin(a) * 0.17, 2.66, math.cos(a) * 0.17), (0.125, 0.14, 0.125)), c, 0.8) for a, c in ((0.6, '#7a4b2e'), (2.6, '#6b3f26'), (4.6, '#84533a'))]
    return {None: [(egg((0.45, 2.78, 0), (0.17, 0.14, 0.17)), '#8f5a33', 0.8), *nuts], 'extra': {None: extra}}


def pine():
    extra = [spin([(0.26, 0), (0.19, 0.1), (0.16, 0.7), (0, 0.72)], 10, '#6b4636')]
    for i, (r, h, y) in enumerate(((1.08, 1.12, 0.52), (0.87, 1.0, 1.24), (0.64, 0.86, 1.9), (0.42, 0.72, 2.46))):
        m = (8, 7, 6, 5)[i]
        n = m * 4
        # branches: the rim swings in and out, and hangs lower where it sticks out
        f = lambda k, a, r=r, m=m, i=i: (r * (0.0, 0.03, 0.075, 0.06, 0.03, 0)[k] * math.cos(a * m + i), -r * (0, 0.03, 0.07, 0.06, 0.02, 0)[k] * math.cos(a * m + i))
        extra.append(spin([(0, y + h * 0.16), (r * 0.6, y + h * 0.1), (r * 0.93, y - h * 0.02), (r * 0.9, y + h * 0.1), (r * 0.56, y + h * 0.46), (0.02, y + h * 1.02)], n, ('#3f8f86', '#4a9c90')[i % 2], wave=f, limit=0.7))
        s = lambda k, a, r=r, m=m, i=i: (r * (0.05, 0.07, 0.02, 0)[k] * math.cos(a * m + i + 0.0) - r * (0.05, 0.05, 0, 0)[k] * math.cos(a * 3 + i * 2), -r * (0.08, 0.05, 0.02, 0)[k] * math.cos(a * m + i))
        top = 1.13 if i == 3 else 1.0
        extra.append(spin([(r * 0.7, y + h * 0.3), (r * 0.71, y + h * 0.37), (r * 0.46, y + h * 0.63), (0, y + h * top)], n, '#ffffff', wave=s, limit=1.2))
    balls = [(egg((math.sin(a) * r, y, math.cos(a) * r), 0.075), c, 0.6) for i, (r, y) in enumerate(((1.0, 0.6), (0.8, 1.31), (0.58, 1.96))) for j in range(4 - i) for a, c in ((j * TAU / (4 - i) + i * 0.8 + 0.4, ('#e8432f', '#ffd23e', '#4bd5f0')[(i + j) % 3]),)]
    return {None: balls, 'extra': {None: extra}}


def puff():
    return {None: [(join(0.12, egg((0, 0, 0), (1.15, 0.72, 0.95)), egg((1.1, -0.1, 0.1), (0.85, 0.55, 0.75)), egg((-1.12, -0.12, 0.1), (0.78, 0.5, 0.7)), egg((0.45, 0.4, 0), (0.66, 0.55, 0.62)), egg((-0.45, 0.3, 0.1), (0.5, 0.42, 0.5)), egg((1.85, -0.25, 0), (0.48, 0.3, 0.42)), egg((0.35, -0.15, 0.62), (0.55, 0.42, 0.42))), '#ffffff')]}


def cactus():  # the one that wants a hug
    G, L, D = '#5fae5a', '#74c268', '#4c9450'
    def ribs(f, c, n, deep):  # soft ribs up and down
        c = np.array(c, float)
        return F(lambda p: f(p) + deep * (0.5 - 0.5 * np.cos(np.arctan2(p[..., 0] - c[0], p[..., 2] - c[2]) * n)) * np.clip(np.hypot(p[..., 0] - c[0], p[..., 2] - c[2]) * 4 - 0.4, 0, 1), f.lo, f.hi)
    body = ribs(join(0.16, egg((0, 0.85, 0), (0.56, 0.58, 0.5)), egg((0, 1.5, 0), (0.5, 0.55, 0.44))), (0, 0, 0), 11, 0.05)
    head = egg((0, 2.1, 0.05), (0.47, 0.44, 0.44))
    head = ribs(head, (0, 0, 0.05), 11, 0.03)
    skins = [(body, G, 1.2), (head, L, 1.1)]
    for g in (1, -1):
        skins.append((join(0.08, bow([(g * 0.42, 1.55, 0.05), (g * 0.68, 1.5, 0.15), (g * 0.7, 1.52, 0.45), (g * 0.6, 1.6, 0.8)], [0.17, 0.17, 0.155, 0.13]), egg((g * 0.58, 1.62, 0.86), (0.17, 0.17, 0.16)), limb((g * 0.5, 1.66, 0.84), (g * 0.42, 1.74, 0.88), 0.07, 0.055)), L))
    skins += eyes(head, 0.17, 2.17, 0.085, '#fffdf4', 0.01)
    p = front(head, 0, 1.97)
    skins += [(egg(p + V3(0, 0, -0.01), (0.13, 0.085, 0.05)), '#4a1f36'), (egg(p + V3(0, -0.04, 0.025), (0.08, 0.035, 0.03)), '#ff7f9c', 0.7)]
    skins += [(patch(head, egg((g * 0.29, 2.05, 0.4), (0.075, 0.05, 0.12)), 0.008), '#ff9fb0', 0.6) for g in (1, -1)]
    q = V3(0.2, 2.5, 0.1)
    extra = [flower(q, V3(0.35, 1, 0.15), 0.2, '#ff8fc0', '#ffd23e', 6), spin([(0, 0), (0.6, 0), (0.6, 0.02), (0.66, 0.26), (0.74, 0.27), (0.75, 0.38), (0.69, 0.4), (0.64, 0.35), (0, 0.36)], 22, '#c98f74'), spin([(0.62, 0.36), (0.3, 0.41), (0, 0.42)], 14, '#7a5240')]
    for i in range(34):  # little prickles
        a, y = i * 2.4, 0.56 + (i * 0.618 % 1) * 0.95
        d = V3(math.sin(a), 0.05, math.cos(a))
        t = np.linspace(0.8, 0, 300)
        z = V3(0, y, 0) + d * t[int(np.argmax(body(V3(0, y, 0) + d * t[:, None]) < 0))]
        extra.append(tuple(prickle(z, d)))
    return {None: skins, 'extra': {None: extra}}


def prickle(p, d, l=0.07, r=0.014):
    t = np.cross(d, V3(0, 1, 0))
    t /= np.linalg.norm(t)
    b = np.cross(d, t)
    V = np.array([p - d * 0.01 + (t * math.cos(a) + b * math.sin(a)) * r for a in (0, TAU / 3, TAU * 2 / 3)] + [p + d * l])
    T = np.array([(0, 1, 3), (1, 2, 3), (2, 0, 3)])
    if np.dot(np.cross(V[1] - V[0], V[3] - V[0]), V[0] + V[1] - 2 * p) < 0:
        T = T[:, ::-1]
    N = V - (p - d * 0.05)
    return V, N / np.linalg.norm(N, axis=1, keepdims=True), T, np.tile(hue('#fff6d8'), (4, 1))


def bigduck():  # the giant bath duck with a hard hat
    Y, O = '#ffd23e', '#ff8a2e'
    trunk = join(0.3, egg((0, 0.8, -0.08), (0.98, 0.76, 1.2)), egg((0, 1.05, 0.35), (0.72, 0.6, 0.62)), limb((0, 1.2, 0.36), (0, 1.6, 0.44), 0.52, 0.5), bow([(0, 0.9, -0.9), (0, 1.1, -1.3), (0, 1.36, -1.45)], [0.42, 0.22, 0.06], 5))
    trunk = cut(0.03, trunk, brick((0, -0.4, 0), (3, 0.45, 3), 0.01))
    skull = join(0.16, egg((0, 1.98, 0.5), (0.62, 0.58, 0.6)), *[egg((g * 0.3, 1.82, 0.68), (0.3, 0.27, 0.3)) for g in (1, -1)])
    beak = join(0.08, egg((0, 1.84, 1.14), (0.36, 0.1, 0.3), rx=0.12), egg((0, 1.93, 1.02), (0.2, 0.14, 0.16)), egg((0, 1.83, 1.36), (0.22, 0.075, 0.14)))
    hat = join(0.06, egg((0, 2.38, 0.42), (0.53, 0.44, 0.55), rx=-0.12), egg((0, 2.36, 0.48), (0.68, 0.085, 0.72), rx=-0.12))
    ridge = [(patch(hat, brick((x, 2.75, 0.4), (0.055 if x == 0 else 0.035, 0.42, 0.46), 0.01), 0.045 if x == 0 else 0.025, 0.03), CREAM, 0.9) for x in (0, 0.2, -0.2)]
    skins = [(trunk, Y, 1.2), (skull, Y, 1.1), (beak, O), (egg((0, 1.74, 1.08), (0.27, 0.075, 0.26), rx=0.2), '#e06f1f', 0.8), (hat, '#e8432f'), *ridge, *eyes(skull, 0.26, 2.13, 0.105, '#ffffff', 0.0),
             *[(patch(skull, egg((g * 0.42, 1.88, 0.95), (0.12, 0.08, 0.3)), 0.012), '#ffb04a', 0.6) for g in (1, -1)]]
    for g in (1, -1):
        skins.append((join(0.14, egg((g * 0.92, 0.98, 0.05), (0.2, 0.42, 0.52), rz=g * -0.15), *[limb((g * 0.96, 0.95 - i * 0.17, -0.2), (g * 1.02, 1.12 - i * 0.24, -0.78 + i * 0.16), 0.16, 0.08) for i in range(3)]), '#ffc21f'))
    pool = spin([(0, 0), (1.42, 0), (1.42, 0.03), (1.36, 0.085), (0, 0.085)], 40, '#6fd0f0', wave=lambda k, a: ((0.05 * math.sin(a * 5) if k in (1, 2, 3) else 0), 0))
    rings = spin([(1.18, 0.09), (1.14, 0.105), (1.1, 0.09)], 36, '#bdeeff', wave=lambda k, a: (0.05 * math.sin(a * 5), 0))
    for q in (pool, rings):
        q[0][:, 2] *= 1.15
    return {None: skins, 'extra': {None: [pool, rings]}}


def snowball():
    W, B = '#f4faff', '#cfe2f6'
    core = join(0.2, egg((0, 0, 0), 0.72), *[egg((math.cos(a) * r * 0.56, y * 0.56, math.sin(a) * r * 0.56), 0.22 + 0.03 * (i % 3)) for i in range(11) for y in (1 - (i + 0.5) / 5.5,) for r in (math.sqrt(1 - y * y),) for a in (i * 2.4,)])
    return {None: [(core, W, 1.5), *[(patch(core, egg((math.cos(a) * r * 0.74, y * 0.74, math.sin(a) * r * 0.74), (0.17, 0.15, 0.16)), 0.02, 0.03), B, 0.7) for i in range(7) for y in (1 - (i + 0.5) / 3.5,) for r in (math.sqrt(1 - y * y),) for a in (i * 2.4 + 1,)]],
            'extra': {None: [tube([(0.3, 0.5, 0.2), (0.45, 0.72, 0.3), (0.62, 0.86, 0.33)], [0.03, 0.026, 0.016], '#6b4636', 6), tube([(0.45, 0.72, 0.3), (0.43, 0.88, 0.38)], [0.02, 0.012], '#6b4636', 5)]}}


def banana():
    skins, Y, I = [], '#ffd23c', '#fff3c8'
    core = join(0.05, limb((0, 0.3, 0), (0, 0.44, 0), 0.115, 0.06))
    skins.append((core, Y))
    for i in range(4):
        a = i * TAU / 4 + 0.4
        d, s = V3(math.sin(a), 0, math.cos(a)), V3(math.cos(a), 0, -math.sin(a))
        path = [d * r + V3(0, y, 0) + s * b for r, y, b in ((0.05, 0.34, 0), (0.2, 0.3, 0.01), (0.36, 0.17, 0.03), (0.52, 0.075, 0.06), (0.7, 0.055, 0.1))]
        peel = both(0.03, bow(path, [0.1, 0.135, 0.135, 0.105, 0.03], 5), F(lambda p, q=bow(path, [0.035, 0.045, 0.045, 0.04, 0.03], 5): q(p) - 0.0 - 0.0, V3(-1, -0.02, -1), V3(1, 1, 1)))
        # a strip: wide sideways, thin up and down
        m = np.stack([s, V3(0, 1, 0), d], 1)
        def strip(p, path=path, m=m, thin=2.6, r=(0.1, 0.13, 0.135, 0.1, 0.03)):
            q = (p @ m) * V3(1, thin, 1)
            best = None
            pts = [np.array(x) @ m * V3(1, thin, 1) for x in path]
            for u, v, ra, rb in zip(pts, pts[1:], r, r[1:]):
                w = v - u
                t = np.clip((q - u) @ w / (w @ w), 0, 1)
                e = np.linalg.norm(q - u - t[..., None] * w, axis=-1) - ra - (rb - ra) * t
                best = e if best is None else np.where(np.abs(best - e) < 0.08, np.minimum(best, e) - (0.08 - np.abs(best - e)) ** 2 / 0.32, np.minimum(best, e))
            return best / thin * 1.15
        lo, hi = np.min(path, 0) - 0.16, np.max(path, 0) + 0.16
        f = F(strip, lo, hi)
        skins.append((f, Y))
        inner = both(0.02, grow(f, 0.012), F(lambda p, path=path, m=m, d=d, s=s: np.abs((p @ s) - np.interp(p @ d, [0.05, 0.2, 0.36, 0.52, 0.7], [0, 0.01, 0.03, 0.06, 0.1])) - np.interp(p @ d, [0.1, 0.2, 0.4, 0.6, 0.68], [0.02, 0.075, 0.08, 0.045, 0.0]), lo, hi))
        up = F(lambda p, path=path, d=d: np.interp(p @ d, [0.05, 0.2, 0.36, 0.52, 0.7], [0.34, 0.3, 0.17, 0.075, 0.055]) - p[..., 1] + 0.02, lo, hi)
        skins.append((both(0.01, inner, up), I, 0.9))
        skins.append((egg(path[-1] + d * 0.02, (0.035, 0.03, 0.035)), '#6b4a2a', 0.5))
    skins.append((limb((0, 0.46, 0), (0.015, 0.57, 0), 0.05, 0.042), '#8a6a2a', 0.8))
    return {None: skins}


def tyre():
    K = 12
    def tread(k, a):  # chunky blocks, shifted on both shoulders
        side = {2: 0, 3: 0, 4: 0.5, 5: 0.5, 6: 1, 7: 1}.get(k)
        if side is None:
            return 0, 0
        w = (a / TAU * K + side * 0.5) % 1
        return (0.035 if w < 0.55 else -0.035), 0
    prof = [(0.44, -0.13), (0.62, -0.215), (0.79, -0.2), (0.845, -0.13), (0.855, -0.045), (0.855, 0.045), (0.845, 0.13), (0.79, 0.2), (0.62, 0.215), (0.44, 0.13)]
    extra = [spin(prof, K * 4, '#3a3346', axis='x', wave=tread, limit=0.5)]
    for g in (1, -1):
        rim = spin([(0.7, 0), (0.685, 0.02), (0.66, 0.0)], 24, CREAM, axis='x', limit=1.2)
        hub = spin([(0.45, 0.0), (0.44, 0.05), (0.38, 0.04), (0.3, -0.03), (0.17, -0.02), (0.14, 0.08), (0, 0.1)], 16, '#d5d3dd', axis='x', limit=0.8)
        nuts = [spin([(0.045, 0), (0.035, 0.05), (0, 0.055)], 5, '#e8432f' if i % 2 else '#ffc31f', at=(0, math.cos(i * TAU / 5) * 0.24, math.sin(i * TAU / 5) * 0.24), axis='x') for i in range(3 if g < 0 else 5)]
        for q, x in ((rim, 0.207), (hub, 0.1), *[(z, 0.07) for z in nuts]):
            v, n, t, c = q
            v = v + V3(x, 0, 0)
            if g < 0:
                v, n, t = v * V3(-1, 1, 1), n * V3(-1, 1, 1), t[:, ::-1]
            extra.append((v, n, t, c))
    return {None: [], 'extra': {None: extra}}


def nightcap():
    P = '#5a4a9a'
    cap_ = join(0.06, bow([(0, 0.06, 0), (0.0, 0.4, 0), (0.06, 0.78, -0.02), (0.26, 1.08, -0.05), (0.58, 1.16, -0.08), (0.84, 0.95, -0.1), (0.94, 0.62, -0.1)], [0.68, 0.64, 0.48, 0.32, 0.23, 0.17, 0.1], 8))
    cap_ = cut(0.02, cap_, brick((0, -0.75, 0), (2, 0.72, 2), 0.01))
    fur = join(0.08, *[egg((math.sin(a) * 0.68, 0.0 + 0.02 * (i % 2), math.cos(a) * 0.68), (0.2, 0.185, 0.2)) for i, a in enumerate(np.arange(14) * TAU / 14)])
    tip = join(0.04, *[egg((0.95 + math.sin(a) * 0.09, 0.42 + 0.09 * math.cos(b), -0.1 + math.cos(a) * 0.09), 0.13) for a, b in ((0, 0), (1.6, 1), (3.1, 2), (4.7, 3), (0.8, 2.6))])
    stars = []
    for x, y, r in ((-0.32, 0.36, 0.13), (0.1, 0.62, 0.11), (0.42, 0.3, 0.12), (-0.05, 0.27, 0.07)):
        p = front(cap_, x, y)
        n = out_of(cap_, p)
        stars.append(star(p + n * 0.005, n, r, '#ffd23e'))
    p = front(cap_, -0.2, 0.45, back=True)
    stars += [star(front(cap_, x, y, back=True), out_of(cap_, front(cap_, x, y, back=True)), r, '#ffd23e') for x, y, r in ((-0.3, 0.5, 0.12), (0.3, 0.38, 0.13))]
    return {None: [(cap_, P, 1.3), (fur, CREAM, 1.2), (tip, '#ffd23e')], 'extra': {None: stars}}


def star(p, n, r, col, deep=0.35):
    v, nn, t, c = spin([(0, r * deep), (r * 0.7, r * deep * 0.7), (r * 0.72, -0.02)], 20, col, wave=lambda k, a: ((0, 0) if k == 0 else (r * (0.33 if math.cos(a * 5) > 0.9 else -0.02 if abs(math.cos(a * 5)) < 0.5 else -0.22 if math.cos(a * 5) < -0.9 else 0), 0)), limit=0.7, flip=True)
    z = n / np.linalg.norm(n)
    up = V3(0, 1, 0) - z * z[1]
    up /= np.linalg.norm(up)
    m = np.stack([np.cross(z, up), z, up], 1)
    if np.linalg.det(m) < 0:
        m[:, 0] *= -1
    return v @ m.T + p, nn @ m.T, t, c


def bird(c, gull=False):
    y = 1.0
    trunk = join(0.1, egg((0, y, 0), (0.235, 0.22, 0.38)), egg((0, y + 0.0, 0.2), (0.2, 0.2, 0.2)), limb((0, y + 0.02, -0.25), (0, y + 0.05, -0.5), 0.13, 0.05))
    skull = join(0.07, egg((0, y + 0.26, 0.44), (0.175, 0.17, 0.175)), limb((0, y + 0.05, 0.26), (0, y + 0.2, 0.4), 0.175, 0.14))
    head = [(skull, c['head'], 1.2), (patch(skull, F(lambda p: (p - V3(0, y + 0.155, 0.37)) @ V3(0, 0.8, 0.6), skull.lo - 0.02, skull.hi + 0.02), 0.007), c['neck'])]
    if gull:
        beak = join(0.02, limb((0, y + 0.235, 0.58), (0, y + 0.225, 0.74), 0.055, 0.036), limb((0, y + 0.225, 0.74), (0, y + 0.18, 0.765), 0.034, 0.012))
        head += [(beak, c['beak'], 1.2), (egg((0, y + 0.185, 0.725), (0.026, 0.02, 0.03)), '#e8432f', 0.4)]
    else:
        beak = join(0.015, limb((0, y + 0.225, 0.58), (0, y + 0.195, 0.72), 0.045, 0.014))
        head += [(beak, c['beak']), (join(0.01, *[egg((g * 0.024, y + 0.262, 0.605), (0.032, 0.024, 0.036)) for g in (1, -1)]), c['cere'], 0.6)]
    head += eyes(skull, 0.108, y + 0.3, 0.038, '#ffb340')
    body = [(trunk, c['body'], 1.3), (patch(trunk, egg((0, y - 0.05, 0.3), (0.2, 0.22, 0.24)), 0.007), c['chest'])]
    for g in (1, -1):
        body += [(limb((g * 0.08, y - 0.17, -0.1), (g * 0.085, y - 0.24, -0.24), 0.03, 0.022), c['feet'], 0.5), *[(limb((g * 0.085, y - 0.24, -0.24), (g * 0.085 + t * 0.045, y - 0.27, -0.33), 0.018, 0.01), c['feet'], 0.35) for t in (-1, 0, 1)]]
    out = dict(body=body, head=head, extra={})
    for g, s in SIDES:
        arm = join(0.06, egg((g * 0.2, y + 0.1, 0.05), (0.16, 0.055, 0.14)), limb((g * 0.18, y + 0.1, 0.08), (g * 0.56, y + 0.1, 0.1), 0.05, 0.042), egg((g * 0.4, y + 0.095, 0.03), (0.2, 0.034, 0.12)))
        out['wing' + s] = [(arm, c['wing'], 1.2)]
        out['extra']['wing' + s] = [feather((g * (0.16 + i * 0.105), y + 0.085 + 0.004 * i, 0.0), (g * (0.2 + i * 0.12), y + 0.07, -0.34 - 0.02 * math.sin(i)), 0.075, c['dark'] if i % 2 else c['wing']) for i in range(4)]
        out['extra']['wing' + s] += [feather((g * (0.18 + i * 0.12), y + 0.128, 0.02), (g * (0.2 + i * 0.13), y + 0.115, -0.17), 0.075, c['wing']) for i in range(3)]
        hand = join(0.05, limb((g * 0.53, y + 0.1, 0.1), (g * 0.88, y + 0.1, 0.05), 0.045, 0.025), egg((g * 0.68, y + 0.096, 0.03), (0.17, 0.028, 0.085)))
        out['tip' + s] = [(hand, c['wing'], 1.2)]
        out['extra']['tip' + s] = [feather((g * (0.58 + i * 0.065), y + 0.09 + 0.004 * i, 0.02), (g * (0.64 + i * 0.125), y + 0.075, -0.35 + i * 0.05), 0.07 - i * 0.004, c['tip'] if i > 2 else c['dark'] if i % 2 else c['wing']) for i in range(5)]
    out['tail'] = [(egg((0, y + 0.03, -0.4), (0.09, 0.045, 0.13)), c['dark'], 0.8)]
    out['extra']['tail'] = [feather((i * 0.025, y + 0.02 - abs(i) * 0.006, -0.36), (i * 0.085, y + 0.02 - abs(i) * 0.01, -0.72 + abs(i) * 0.03), 0.065, c['tip'] if i % 2 == 0 else c['dark']) for i in range(-2, 3)]
    return out


def feather(a, b, w, col):
    a, b = np.array(a, float), np.array(b, float)
    return blade([a + (b - a) * t for t in (0, 0.3, 0.65, 0.88, 1)], [w * 0.55, w * 0.95, w, w * 0.72, w * 0.12], col, 0.014, 0.12, 0.8)


def car():
    W, GLASS, DARK, CHROME = '#ffffff', '#35495c', '#332a3a', '#c9c6d4'
    side = lambda p: np.abs(p[..., 0])
    slab_ = brick((0, 0.66, 0), (0.9, 0.35, 1.94), 0.2)
    def shape(p):  # the nose and the tail drop a little
        z = p[..., 2]
        top = 1.0 - 0.1 * np.clip((z - 0.85) / 1.1, 0, 1) ** 1.5 - 0.05 * np.clip((-z - 1.3) / 0.7, 0, 1)
        return (p[..., 1] - top) * 0.96
    body = both(0.12, slab_, F(shape, slab_.lo, slab_.hi))
    body = join(0.16, body, *[egg((g * 0.78, 0.6, z), (0.17, 0.33, 0.62)) for g in (1, -1) for z in (1.2, -1.2)])
    body = cut(0.07, body, F(lambda p: np.maximum(np.minimum(np.hypot(p[..., 1] - 0.4, p[..., 2] - 1.2), np.hypot(p[..., 1] - 0.4, p[..., 2] + 1.2)) - 0.48, 0.55 - side(p)), body.lo, body.hi))
    def cabin(p, more=0.0):
        t = np.clip((p[..., 1] - 0.9) / 0.65, -0.3, 1.2)
        q = np.stack([side(p) - (0.75 - 0.09 * t) + 0.12, np.abs(p[..., 1] - 1.2) - 0.36 + 0.12, np.abs(p[..., 2] + 0.2 + 0.13 * t) - (1.21 - 0.58 * t) + 0.12], -1)
        return (np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - 0.12) * 0.84
    glass = F(cabin, (-0.85, 0.8, -1.6), (0.85, 1.6, 1.2))
    roof = patch(glass, F(lambda p: 1.475 - p[..., 1], glass.lo - 0.05, glass.hi + 0.05), 0.03, 0.04)
    bars = join(0.02, *[limb((g * 0.76, 0.88, z0), (g * 0.67, 1.5, z1), 0.05, 0.05) for g in (1, -1) for z0, z1 in ((1.03, 0.42), (-0.32, -0.32), (-1.42, -0.92))])
    skins = [(body, W, 1.5), (glass, GLASS), (roof, W), (patch(glass, bars, 0.018, 0.012), W, 0.9), (brick((0, 0.44, 0), (0.72, 0.14, 1.8), 0.05), DARK, 0.5)]
    bow_ = lambda z, y: bow([(-0.9, y, z * 0.9), (-0.78, y, z * 1.0), (0, y, z * 1.035), (0.78, y, z * 1.0), (0.9, y, z * 0.9)], [0.07, 0.09, 0.09, 0.09, 0.07], 4)
    skins += [(bow_(1.93, 0.43), '#6b6275', 0.9), (bow_(-1.93, 0.45), '#6b6275', 0.9)]
    for g in (1, -1):
        p = front(body, g * 0.6, 0.72, 2.4)
        skins += [(egg(p + V3(0, 0, -0.03), (0.165, 0.165, 0.09)), CHROME), (egg(p + V3(0, 0, 0.0), (0.13, 0.13, 0.085)), '#fff2b0')]
        p = front(body, g * 0.6, 0.76, 2.4, back=True)
        skins += [(brick(p, (0.17, 0.075, 0.035), 0.03), '#e23b2e', 0.8), (egg(p + V3(g * -0.23, 0, 0.01), (0.05, 0.055, 0.035)), '#ffd27a', 0.5)]
        # mirrors on an arm that starts at the window
        skins += [(join(0.04, limb((g * 0.7, 1.0, 0.72), (g * 0.86, 1.06, 0.68), 0.045, 0.035), egg((g * 0.94, 1.1, 0.67), (0.13, 0.095, 0.075), ry=g * -0.15)), W, 1.1), (egg((g * 0.945, 1.1, 0.625), (0.105, 0.073, 0.045), ry=g * -0.15), '#8fb9cc', 0.6)]
        skins += [(brick((g * 0.915, 0.83, z), (0.025, 0.026, 0.1), 0.02), CHROME, 0.5) for z in (-0.14, -0.6)]
    p = front(body, 0, 0.7, 2.4)
    skins += [(brick(p, (0.36, 0.075, 0.03), 0.028), DARK, 0.8), *[(brick(p + V3(0, y, 0.015), (0.3, 0.01, 0.022), 0.009), CHROME, 0.4) for y in (-0.03, 0.03)], (brick(front(body, 0, 0.66, 2.4, back=True), (0.22, 0.07, 0.02), 0.012), CREAM, 0.5)]
    extra = [w for x in (-1, 1) for z in (1.2, -1.2) for w in wheel(x * 0.82, 0.4, z, 0.4, 0.13, x)]
    return {None: skins, 'extra': {None: extra}}


def wheel(x, y, z, r, half, g, tyre_='#33283c', rim='#d5d3dd', n=22):
    """A round wheel with a rim and a cap; g: the side that is seen."""
    a = spin([(r * 0.55, -half), (r * 0.93, -half), (r, -half * 0.6), (r, half * 0.6), (r * 0.93, half), (r * 0.66, half), (r * 0.6, half * 0.7)], n, tyre_, axis='x', limit=0.75)
    b = spin([(r * 0.66, half * 0.8), (r * 0.62, half * 1.05), (r * 0.52, half * 0.75), (r * 0.26, half * 0.85), (r * 0.22, half * 1.2), (0, half * 1.3)], 14, rim, axis='x', limit=0.8)
    out = []
    for v, nn, t, c in (a, b):
        if g < 0:
            v, nn, t = v * V3(-1, 1, 1), nn * V3(-1, 1, 1), t[:, ::-1]
        out.append((v + V3(x, y, z), nn, t, c))
    return out


SHAPES = dict(tree=tree, planter=planter, palm=palm, pine=pine, puff=puff, hedgie=cactus, bigduck=bigduck, snowball=snowball, banana=banana, tyre=tyre, hatnightcap=nightcap, car=car,
              pigeon=lambda: bird(dict(body='#9aa4bd', chest='#b0889f', neck='#3fa384', head='#5f6f91', beak='#4a4152', cere='#fff6e6', wing='#aab4cc', dark='#5b6480', tip='#3d4258', feet='#ff7d6b')),
              gull=lambda: bird(dict(body='#ffffff', chest='#fffaf0', neck='#ffffff', head='#ffffff', beak='#ffb520', cere='#f0892a', wing='#c5d2e4', dark='#aebdd3', tip='#3a3346', feet='#ffb520'), True))
SCALE = dict(tree=3.5, planter=3.1, palm=3.9, pine=3.6, puff=3, hedgie=2.8, bigduck=2.7, snowball=3.4, banana=3.6, tyre=2.5, hatnightcap=1, car=3.1, pigeon=3.6, gull=5)
LIFT = dict(tyre=2.25, snowball=2.7)
BUDGET = dict(tree=2000, planter=2300, palm=2300, pine=2300, puff=1100, hedgie=3300, bigduck=3300, snowball=1300, banana=1500, tyre=1500, hatnightcap=2200, car=4200, pigeon=3200, gull=3200)
