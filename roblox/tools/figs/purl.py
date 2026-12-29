# Auntie Purl: a spider made of wool. The body is one huge ball, four bent needles stand up behind it, and two more are in her hands.
from figs._figs_i import *

SKIN, WOOL, DARK, YELLOW, TEAL, HAIR = '#9adcff', '#ff58ae', '#b52a88', '#ffd23c', '#22c7b8', '#ff8a2e'


def ball_of(f, joint, c, r, loops, want, seed=1, sc=(1, 1, 1)):
    """A ball of wool: belts of thread that lie over each other, and a few thick loose rounds."""
    c, sc = A(c, float), A(sc, float)
    rnd = np.random.RandomState(seed)
    belts = [(unit(rnd.randn(3)), 0.2 + 0.14 * rnd.rand()) for _ in range(6)]
    def level(p):
        u = unit((p - c) / sc)
        out, tone = np.zeros(len(p)), np.zeros(len(p))
        for i, (n, w) in enumerate(belts):
            on = np.abs(u @ n) < w
            out, tone = np.where(on, 0.25 + 0.15 * i + 0.4 * crease((u @ n) * 2 * math.pi / 0.17), out), np.where(on, i % 3, tone)
        return out, tone
    def g(p):
        return ell(c, sc * r)(p) - r * 0.055 * level(p)[0]
    def col(V):
        up, tone = level(V)
        out = A([rgb(WOOL), rgb('#ff90cb'), rgb('#dd3a9c')])[tone.astype(int)]
        return out + (rgb(DARK) - out) * (0.75 * (1 - step(0.2, 0.75, up % 0.55 / 0.55 + 0.2 * (up > 0))))[:, None]
    f.soft(joint, g, col, want)
    for n, off, a0, a1, colour, thick in loops:
        n = unit(A(n, float))
        u = unit(np.cross(n, [0.3, 1, 0.2]))
        v = np.cross(n, u)
        a = np.linspace(a0, a1, max(5, int((a1 - a0) * 2.6)))
        k = math.sqrt(1 - off * off)
        f.rod(joint, [[*(c + sc * r * 1.085 * (n * off + k * (u * math.cos(t) + v * math.sin(t)))), thick * (0.6 if i in (0, len(a) - 1) else 1)] for i, t in enumerate(a)], colour, 4)


def needle(f, joint, a, b, r, col, knob, sides=6):
    """A knitting needle with its knob at a and its point at b."""
    a, b = A(a, float), A(b, float)
    d = unit(b - a)
    f.rod(joint, [[*a, r], [*(b - d * r * 4), r], [*b, r * 0.08]], col, sides)
    f.ball(joint, a, r * 2.1, knob)


def make():
    f = Fig('purl', 8200, seed=7)
    f.bones(hip=0.6, knee=0.32, legx=0.27, chest=1.42, neck=(1.5, 0.36), armx=0.72, elbow=1.05, armz=0.12, jaw=(1.66, 0.56))
    f.joint('scarf', 'body', [0.2, 1.62, -0.42])
    f.joint('wool', 'head', [0, 2.16, 0.42])
    # the body
    ball_of(f, 'body', [0, 1.12, -0.12], 0.68, [
        ([0.1, 1, 0.25], 0.1, 0, 6.2, TEAL, 0.04), ([0.1, 1, 0.25], 0.24, 0, 6.2, TEAL, 0.04), ([1, 0.35, -0.2], 0.3, 0.5, 6.0, YELLOW, 0.04),
        ([1, 0.35, -0.2], 0.16, 0, 5.6, YELLOW, 0.036), ([-0.8, 0.7, 0.4], -0.2, 0, 6.1, '#ff9ccc', 0.038), ([-0.4, 0.3, 1], 0.72, 0, 6.2, '#ff9ccc', 0.034), ([0.5, 0.1, -1], 0.62, 0, 6.2, DARK, 0.036)], 1150, seed=5, sc=(1.02, 0.98, 1.0))
    # threads that have come loose drag behind her
    f.rod('body', [[-0.35, 0.62, 0.34, 0.034], [-0.45, 0.4, 0.42, 0.03], [-0.42, 0.24, 0.5, 0.028], [-0.5, 0.12, 0.56, 0.02]], WOOL, 4)
    f.rod('body', [[0.3, 0.55, -0.5, 0.034], [0.36, 0.3, -0.62, 0.03], [0.3, 0.1, -0.74, 0.028], [0.12, 0.05, -0.9, 0.024], [0.2, 0.05, -1.05, 0.016]], WOOL, 4)
    # four needles, bent like the legs of a spider
    for k, g in KIDS:
        for (y0, z0), (x1, y1, z1), (x2, y2, z2), col in (((1.45, -0.3), (0.8, 2.24, -0.36), (1.0, 1.42, -0.1), TEAL), ((1.3, -0.55), (0.64, 2.1, -0.9), (0.88, 1.12, -1.08), YELLOW)):
            y1 += 0.1 * g
            f.rod('body', [[g * 0.42, y0, z0, 0.055], [g * x1, y1, z1, 0.05]], col, 5)
            f.rod('body', [[g * x1, y1, z1, 0.05], [g * (x1 + (x2 - x1) * 0.8), y1 + (y2 - y1) * 0.8, z1 + (z2 - z1) * 0.8, 0.042], [g * x2, y2, z2, 0.004]], col, 5)
            f.ball('body', [g * x1, y1, z1], 0.095, '#ff4f5e')
    # legs in striped stockings, one has slid down
    for k, g in KIDS:
        n = len(f.S)
        f.leg(k, (0.17, 0.125, 0.09), 'boot', 1.3, SKIN, TEAL, to=0.16 if g > 0 else 0.24, shoe='#7a3fc8', sole='#ffd23c', wide=0.02, toes=0.4, rag=0.03, hole=g < 0)
        f.S = f.S[:n] + f.S[n + 3:]
        x = f.at('leg' + k)[0]
        end = 0.17 if g > 0 else 0.25
        rad = lambda y: np.interp(y, [0.1, 0.24, 0.4, 0.66], [0.095, 0.12, 0.135, 0.18])
        ys = np.arange(0.27, 0.68, 0.075)
        banded(f, 'leg' + k, [x, 0, 0], [[0.05, 0.25]] + [[rad(y), y] for y in ys], [TEAL, '#fff1d6'], 9)
        ys = np.append(np.arange(end, 0.36, 0.065), 0.36)
        banded(f, 'shin' + k, [x, 0, 0], [[rad(end) + 0.035, end - 0.03]] + [[rad(y) + 0.012, y] for y in ys] + [[0.09, 0.42]], ['#fff1d6', TEAL], 9)
        turned(f, 'shin' + k, [x, 0, 0], [[0.085, 0.12], [0.1, 0.3]], SKIN, 8)
    # thin arms in knitted sleeves
    for k, g in KIDS:
        n = len(f.S)
        f.arm(k, (0.16, 0.11, 0.075), wrist=0.86, hand=0.2, skin=SKIN, sleeve=YELLOW, to=0.96, fist=True, muscle=0.8, rag=0.03, flare=1.25)
        f.S = f.S[:n] + [q for q in f.S[n:] if not (isinstance(q, Soft) and q.want in (260, 240))]
        x, y, z = f.at('arm' + k)
        banded(f, 'arm' + k, [x + g * 0.02, 0, z], [[0.06, 0.98], [0.13, 1.03], [0.145, 1.11], [0.16, 1.19], [0.185, 1.28], [0.205, 1.37], [0.19, 1.47], [0.13, 1.56], [0.0001, 1.61]], [YELLOW, HAIR], 9)
        banded(f, 'fore' + k, [x + g * 0.02, 0, z], [[0.09, 0.86], [0.175, 0.84], [0.165, 0.91], [0.13, 0.93], [0.135, 1.0], [0.13, 1.07], [0.07, 1.14]], [HAIR, '#ff4f5e', HAIR, YELLOW, HAIR], 9)
        x, _, z = f.at('fore' + k)
        d = unit(A([g * -0.16, -0.86, 0.46]))
        p = A([x, 0.7, z + 0.02])
        needle(f, 'fore' + k, p - d * 0.62, p + d * 0.76, 0.05, TEAL if g > 0 else '#ff4f5e', YELLOW)
    # scarf: a round of it on her neck, and two ends down her back
    f.ring('body', [0, 1.6, 0.3], 0.27, 0.115, YELLOW, rx=0.6)
    for g, L in ((1, 1.0), (-1, 0.7)):
        w = [[0.2 + g * 0.05, 1.74, -0.1], [0.2 + g * 0.11, 1.82, -0.42], [0.2 + g * 0.14, 1.63, -0.7], [0.2 + g * 0.17, 1.6 - 0.3 * L, -0.86], [0.2 + g * 0.2, 1.6 - 0.6 * L, -0.93], [0.2 + g * 0.21, 1.6 - 0.88 * L, -0.92], [0.2 + g * 0.22, 1.6 - 1.12 * L, -0.96]]
        w = A(w)
        run = [w[0]] + [q for i in range(6) for q in ((w[i] + w[i + 1]) / 2, w[i + 1])]
        ribbon(f, 'scarf', run, 0.25, 0.05, [YELLOW, TEAL, HAIR], (0, 0.5, -1))
        for i in range(4):
            q = run[-1]
            thorn(f, 'scarf', [q[0] - 0.1 + i * 0.066, q[1], q[2]], [q[0] - 0.12 + i * 0.08, q[1] - 0.16, q[2]], 0.03, HAIR)
    # the head: glasses, fangs, and two eyes more than an aunt should have
    C, h = [0, 1.8, 0.66], 0.375
    face, U = f.head(C, h, SKIN, wide=0.98, top=0.8, jaw=(0.7, 0.52), jawy=-0.42, jawh=0.46, out=0.3, chin=1.0, brow=1.2, gaunt=0.0, mouth=(-0.52, 0.56, 0.23), curl=0.2, teeth='fangs', tooth_=1.15, nose='long', ears=0.8,
                     eyes=[[-0.4, 0.04, 0.8, 0.3], [0.4, 0.04, 0.8, 0.3], [-0.2, 0.52, 0.8, 0.13], [0.24, 0.55, 0.78, 0.13]], split=True, want=900, tint=[('#ff7a9a', lambda V: 0.75 * (1 - step(0.1, 0.24, np.linalg.norm((np.abs((V - A([0, 1.8, 0.66])) / 0.375) - [0.68, 0.3, 0.62]) * [1, 1, 0.7], axis=1))))])
    for g in (1, -1):
        f.ring('head', U(g * 0.41, 0.02, 1.03), h * 0.34, h * 0.055, '#e02c58', rx=math.pi / 2 - 0.05, ry=g * 0.18)
        thorn(f, 'head', U(g * 0.7, 0.18, 1.0), U(g * 1.06, 0.5, 0.8), h * 0.1, '#e02c58')
    f.rod('head', [[*U(-0.1, 0.06, 1.1), h * 0.05], [*U(0.1, 0.06, 1.1), h * 0.05]], '#e02c58', 4)
    # hair of loose wool
    front = U(0, 0, 0.42)[2]
    hair = lambda p: smax(join(0.05, ell(U(0, 0.3, -0.2), [h * 1.12, h * 0.85, h * 1.0]), ell(U(0.85, 0.1, -0.15), h * 0.4), ell(U(-0.85, 0.1, -0.15), h * 0.4))(p) - 0.035 * crease(np.arctan2(p[:, 0], p[:, 1] - C[1]) * 16), p[:, 2] - front + 0.28 * np.abs(p[:, 0]), 0.01)
    f.soft('head', hair, paint(HAIR, (rgb('#d8551c'), blots(3, 12)), ('#ffb347', high(U(0, 0.8, 0)[1], U(0, 1.1, 0)[1]))), 380)
    for i, (x, y, z) in enumerate(((0.95, 0.5, 0.1), (-0.95, 0.52, 0.1), (1.05, -0.25, 0.1), (-1.05, -0.2, 0.1), (0.45, 0.98, 0.35), (-0.45, 0.98, 0.35))):
        p = U(x, y, z)
        a = i * 1.3
        f.rod('head', [[*(p + 0.1 * A([math.sin(a + t) * (0.4 + t * 0.12), math.cos(a + t) * (0.4 + t * 0.12), 0.1 * t])), 0.026] for t in np.linspace(0, 5.5, 7)], '#ffb347' if i % 2 else HAIR, 4)
    # a bun that is a ball of wool, run through with needles
    c = A([0, 2.4, 0.4])
    ball_of(f, 'wool', c, 0.27, [([0.3, 1, 0.2], 0.0, 0, 6.2, YELLOW, 0.026), ([1, 0.2, 0.3], 0.15, 0, 6.2, '#ff9ccc', 0.026), ([0.5, -0.4, 1], -0.2, 0, 6.2, TEAL, 0.026)], 260, seed=3)
    needle(f, 'wool', c + [0.46, 0.4, -0.05], c - [0.5, 0.3, -0.08], 0.035, TEAL, '#ff4f5e', 5)
    needle(f, 'wool', c + [-0.42, 0.44, 0.02], c - [-0.5, 0.3, 0.05], 0.035, YELLOW, '#7a3fc8', 5)
    return f
