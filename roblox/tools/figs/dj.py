# DJ Moan: a wall of sound that grew a body. Two speakers have grown into his shoulders, one of them bites; the turntables stick out of his belly.
from figs._h import *

SKIN, NIGHT, PINK, CYAN, SUN = '#86e03c', '#4334b4', '#ff3f9e', '#2fe3e6', '#ffd42e'


def speaker(f, at, size, R, cones, trim):
    """A cabinet with cones on its front. cones: [height, radius, colour of the ring]. Flesh has grown over its lower half."""
    at, s = A(at, float), A(size, float) / 2
    n = R @ A([0, 0, 1.0])
    f.hard('body', lambda D: turned_box(size, D, R, at), paint(NIGHT, (rgb(NIGHT) * 0.6, lambda V: 1 - step(-s[1], s[1] * 0.4, ((V - at) @ R)[:, 1]))))
    f.hard('body', lambda D: turned_box([size[0] + 0.05, 0.15, size[2] + 0.05], D, R, at + R @ A([0, s[1] - 0.04, 0])), trim)
    for y, r, c in cones:
        p = at + R @ A([0, y, s[2] - 0.01])
        hoop(f, 'body', p + n * 0.02, n, r, r * 0.16, c)
        dial(f, 'body', p, n, [[r * 0.98, 0.02], [r * 0.45, -0.01], [r * 0.4, 0.05], [r * 0.2, 0.085], [0, 0.095]], paint('#171127', (SUN, lambda V, p=p, r=r: (np.linalg.norm(V - p, axis=1) < r * 0.47).astype(float))))
    return None, n


def turned_box(size, D, R, at):
    V, N, T = B.boxy(*size, D)[:3]
    return V @ R.T + at, N @ R.T, T


def make():
    f = Fig('dj', 8200, seed=5)
    f.bones(hip=0.7, knee=0.37, legx=0.27, chest=1.36, neck=(1.42, 0.34), armx=0.78, elbow=0.94, armz=0.1, jaw=(1.6, 0.52))
    trunk = loft([[0.52, 0, 0.3, 0.24], [0.68, 0.0, 0.46, 0.33], [0.92, 0.02, 0.52, 0.38], [1.2, 0.0, 0.62, 0.35], [1.42, -0.02, 0.6, 0.31], [1.58, -0.02, 0.36, 0.22]], box=3.2)
    trunk = join(0.1, trunk, ell([0, 1.42, 0.12], [0.34, 0.2, 0.26]))
    vest = folds(grow(trunk, 0.025), 0.02, 9, 3, 0.7, 1.2)
    f.soft('body', trunk, skinned(SKIN, 5), 420)
    open_ = lambda p: np.maximum(np.abs(p[:, 0]) - 0.2 - 0.04 * zig(p[:, 1] * 34), 0.02 - p[:, 2])
    seam = lambda V: ((np.abs(V[:, 0]) > 0.4) & (np.abs(V[:, 0]) < 0.49) & (V[:, 1] < 1.45)).astype(float)
    f.soft('body', cut(below(torn(vest, 0.64, 0.13, 8, 2), 1.5), open_, 0.012), paint(NIGHT, (rgb(NIGHT) * 0.66, blots(2, 8)), (lambda V: np.where(V[:, :1] > 0, rgb(CYAN), rgb(PINK)), seam), (rgb(NIGHT) * 0.55, low(0.64, 0.84))), 620, under=0.75)
    f.soft('body', loft([[0.44, 0, 0.26, 0.2], [0.58, 0.0, 0.42, 0.29], [0.72, 0.0, 0.48, 0.345]], box=3), '#7a3fc4', 130)
    # the speakers: a tall one, and a squat one with teeth
    R1, R2 = spin(-0.1, 0.22, -0.13), spin(-0.14, -0.26, 0.2)
    b1, _ = speaker(f, [0.75, 1.86, -0.12], [0.58, 0.86, 0.48], R1, [(-0.14, 0.2, CYAN), (0.24, 0.115, PINK)], CYAN)
    a2, s2 = A([-0.76, 1.8, -0.1]), [0.7, 0.68, 0.48]
    b2, n2 = speaker(f, a2, s2, R2, [(0.0, 0.25, PINK)], PINK)
    for i in range(8):  # it bites
        a = i / 8 * 2 * math.pi + 0.2
        p = a2 + R2 @ A([math.cos(a) * 0.245, math.sin(a) * 0.245, 0.27])
        q = a2 + R2 @ A([math.cos(a) * 0.13, math.sin(a) * 0.13, 0.32])
        f.spike('body', p, q, 0.055, BONE)
    for g, b, at, R, w in ((1, b1, A([0.75, 1.86, -0.12]), R1, 0.29), (-1, b2, a2, R2, 0.35)):  # flesh climbs up the corners like roots
        low_ = -0.43 if g > 0 else -0.34
        P = lambda x, y, z: at + R @ A([x, y, z])
        roots = [path([[*P(sx * w * 0.9, low_ - 0.06, sz * 0.2), 0.14], [*P(sx * (w + 0.01), low_ + 0.16 * l, sz * 0.235), 0.075], [*P(sx * (w - 0.04), low_ + 0.42 * l, sz * 0.24), 0.02]]) for sx, sz, l in ((1, 1, 1.0), (-1, 1, 0.75), (1, -1, 0.8), (-1, -1, 1.1))]
        f.soft('body', join(0.05, ell(P(0, low_ - 0.05, 0), [w * 1.05, 0.13, 0.27], R), *roots), skinned(SKIN, 7 + g), 330)
    # the desk: grown out of his belly
    Q = spin(0.3)
    D0 = A([0, 0.95, 0.67])
    P = lambda x, y, z: D0 + Q @ A([x, y, z])
    up = Q @ A([0, 1.0, 0])
    f.soft('body', slab(D0, [0.56, 0.075, 0.27], [0.5, 0.23], 0.03, Q), paint('#b9b4e6', ('#6a5fc0', lambda V: 1 - step(-0.02, 0.0, ((V - D0) @ Q)[:, 1]))), 150, res=0.02)
    for g, c in ((1, PINK), (-1, CYAN)):
        at = P(g * 0.285, 0.075, -0.02)
        dial(f, 'body', at, up, [[0.235, 0.0], [0.235, 0.03], [0.12, 0.034], [0.112, 0.045], [0.05, 0.046], [0.042, 0.047], [0, 0.047]], paint('#17112a', (c, lambda V, at=at: (np.linalg.norm(V - at, axis=1) < 0.127).astype(float)), ('#ffffff', lambda V, at=at: (np.linalg.norm(V - at, axis=1) < 0.066).astype(float))))
        f.rod('body', [[*P(g * 0.5, 0.09, -0.21), 0.026], [*P(g * 0.5, 0.14, -0.05), 0.02], [*P(g * 0.39, 0.115, 0.07), 0.022]], '#ffffff')
        f.rod('body', [[g * 0.5, 0.7, 0.24, 0.1], [g * 0.47, 0.78, 0.55, 0.075], [*P(g * 0.42, -0.06, 0.2), 0.05]], skinned(SKIN, 3))  # ribs of flesh hold it
    for i, (hh, c) in enumerate(((0.1, PINK), (0.17, SUN), (0.13, CYAN), (0.2, PINK), (0.11, SUN), (0.16, CYAN))):  # lights that jump
        f.box('body', P(-0.375 + i * 0.15, -0.02 + hh * 0.5, 0.285), [0.085, hh, 0.05], c, rx=0.3)
    for g, c, a in ((1, CYAN, [0.6, 1.44, 0.24]), (-1, PINK, [-0.62, 1.42, 0.24])):  # wires as thick as veins
        f.rod('body', [[*a, 0.035], [g * 0.44, 1.36, 0.5, 0.032], [g * 0.52, 1.1, 0.56, 0.032], [*P(g * 0.5, 0.05, -0.2), 0.032]], c)
    dial(f, 'body', [0, 1.12, -0.33], [0, 0.15, -1], [[0.3, 0.0], [0.3, 0.06], [0.24, 0.07], [0.225, 0.05], [0.12, 0.01], [0.105, 0.06], [0, 0.09]], paint('#171127', (CYAN, lambda V: (np.hypot(V[:, 0], V[:, 1] - 1.12) > 0.232).astype(float)), (SUN, lambda V: (np.hypot(V[:, 0], V[:, 1] - 1.12) < 0.112).astype(float))))
    # legs like posts, moon boots
    for k, g in KIDS:
        f.leg(k, (0.19, 0.15, 0.13), 'boot', 1.35, SKIN, '#7a3fc4', to=0.26, shoe=PINK if g > 0 else CYAN, sole='#ffffff', wide=0.03)
        f.ring('shin' + k, [f.at('shin' + k)[0], 0.27, 0.0], 0.17, 0.055, SUN)
        f.arm(k, (0.2, 0.13, 0.1), wrist=0.6, hand=0.18, skin=SKIN, muscle=1.0, claws=0.9)
        x = f.at('fore' + k)[0]
        for i, c in enumerate((PINK, CYAN)):
            f.ring('fore' + k, [x, 0.8 - i * 0.1, 0.1], 0.145 - i * 0.01, 0.048, c)
    # the head
    C, h = [0, 1.75, 0.5], 0.33
    face, U = f.head(C, h, SKIN, wide=0.95, top=0.8, jaw=(0.82, 0.66), jawy=-0.42, jawh=0.46, out=0.34, chin=1.2, brow=0, cheek=1.0, gaunt=0, mouth=(-0.46, 0.7, 0.2), curl=0.22, teeth='wild', tooth_=1.15, nose='stub', ears=0, eyes=[], split=True)
    for g, c in ((1, CYAN), (-1, PINK)):  # star glasses
        n = [g * 0.22, 0.16, 1]
        at = U(g * 0.43, 0.2, 0.92)
        flat(f, 'head', star5(h * 0.56), 0.05, at, n, c)
        flat(f, 'head', star5(h * 0.4), 0.02, A(at) + unit(A(n, float)) * 0.045, n, '#1a1030')
        f.ball('head', A(at) + unit(A(n, float)) * 0.055, h * 0.15, '#fff36a', (1, 1, 0.5))
        side = [g, 0.12, 0.1]
        dial(f, 'head', U(g * 0.86, 0.05, -0.05), side, [[h * 0.42, 0.0], [h * 0.42, 0.07], [h * 0.34, 0.11], [0, 0.125]], PINK if g > 0 else CYAN)
    f.rod('head', [[*U(math.sin(a) * 1.02, 0.12 + math.cos(a) * 0.96, -0.12), 0.036] for a in np.linspace(-1.45, 1.45, 7)], SUN)
    f.rod('head', [[*U(-0.16, 0.24, 1.0), 0.02], [*U(0.16, 0.24, 1.0), 0.02]], '#ffffff')
    # a mohawk like a saw
    locks = []
    for i, (a, L) in enumerate(((0.75, 0.55), (0.4, 0.95), (0.0, 1.2), (-0.42, 1.2), (-0.86, 1.0), (-1.3, 0.75))):
        d = A([0.06 * (-1) ** i, math.cos(a), math.sin(a)])
        b = U(0, 0.1, -0.06) + d * h * 0.75
        locks.append(path([[*b, h * 0.27], [*(b + d * h * L * 0.55 + [0, 0, -0.02]), h * 0.2], [*(b + d * h * (L + 0.15) + [0, 0.03, -0.09]), h * 0.03]]))
    m0 = U(0, 0.1, -0.06)
    f.soft('head', join(0.03, *locks), paint(PINK, ('#c21d86', lambda V: 1 - step(0.27, 0.36, np.linalg.norm(V - m0, axis=1))), (SUN, lambda V: step(0.46, 0.6, np.linalg.norm(V - m0, axis=1)))), 420)
    return f
