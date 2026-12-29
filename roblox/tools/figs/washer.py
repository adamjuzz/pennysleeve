# One of the pair with the washing line: she stands in her own laundry basket like in a swimming ring. A towel tower on the head, a peg on the nose.
from figs._figsd import *

SKIN, ROBE, TOWEL, BASKET, WHITE = '#cfe23c', '#ff5f9e', '#3fb9f2', '#ff9a2e', '#fffaf0'


def make():
    f = Fig('washer', 5250, seed=5)
    f.bones(hip=0.66, knee=0.35, legx=0.15, chest=1.2, neck=(1.29, 0.24), armx=0.34, elbow=0.88, armz=0.1)
    trunk = loft([[0.5, 0, 0.22, 0.2], [0.66, 0, 0.25, 0.22], [0.85, 0.0, 0.17, 0.14], [1.05, 0.02, 0.23, 0.17], [1.2, 0.05, 0.25, 0.16], [1.33, 0.1, 0.13, 0.12]], box=2.3)
    f.soft('body', join(0.03, trunk, cone([0, 1.28, 0.12], [0, 1.36, 0.24], 0.1, 0.09)), skinned(rgb(SKIN) * 0.92, 3), 170)
    robe = folds(grow(trunk, 0.025), 0.016, 8, 1, 0.8, 1.3)
    neck = lambda p: np.maximum(np.abs(p[:, 0]) - np.clip((p[:, 1] - 1.0) * 0.5, 0, 1), 0.02 - p[:, 2])  # crossed over at the front
    robe_ = lambda p: np.maximum(smax(robe(p), -neck(p), 0.01), np.maximum(p[:, 1] - 1.26, -trunk(p) - 0.02))
    f.soft('body', robe_, paint(ROBE, (rgb(ROBE) * 0.74, blots(2, 9)), ('#ffd0e2', lambda V: (np.abs(np.abs(V[:, 0]) - np.clip((V[:, 1] - 1.0) * 0.5, 0, 1)) < 0.03) * (V[:, 2] > 0.05) * (V[:, 1] > 1.0) * 1.0)), 430)
    skirt = torn(folds(loft([[0.22, 0, 0.36, 0.33], [0.4, 0, 0.32, 0.29], [0.68, 0, 0.25, 0.22]]), 0.03, 10, 2, 0.3, 0.7), 0.24, 0.16, 7, 2)
    f.soft('body', skirt, paint(ROBE, (rgb(ROBE) * 0.7, blots(4, 10)), (rgb(ROBE) * 0.62, low(0.28, 0.42))), 380, under=0.4)
    # the basket sits on her hips: bars with holes between them
    wall = lambda p: np.hypot(p[:, 0], p[:, 2] * 0.98) - (0.36 + 0.12 * step(0.6, 0.9, p[:, 1]))
    bars = lambda p: smax(np.abs(wall(p)) - 0.018, np.maximum(0.6 - p[:, 1], p[:, 1] - 0.9), 0.01)
    slots = lambda p: np.maximum(np.abs(np.sin(np.arctan2(p[:, 0], p[:, 2]) * 7)) * -0.12 + 0.045, np.abs(p[:, 1] - 0.745) - 0.07)
    f.soft('body', smaxed(bars, slots), paint(BASKET, (rgb(BASKET) * 0.72, low(0.6, 0.72))), 620, res=0.022)
    f.ring('body', [0, 0.905, 0], 0.485, 0.034, '#ffb75a')
    f.soft('body', loft([[0.61, 0, 0.3, 0.3], [0.68, 0, 0.36, 0.36], [0.86, 0, 0.42, 0.42]]), '#5a3b7a', 80)
    # the laundry heaps up all around her
    heap, C_ = [], []
    for i, (a, c, r, y) in enumerate(((0.1, WHITE, 0.15, 0.93), (0.95, TOWEL, 0.14, 0.95), (1.75, '#ffd84a', 0.15, 0.94), (2.6, WHITE, 0.16, 0.98), (3.5, '#8a5fe0', 0.16, 0.97), (4.4, '#4bd08a', 0.15, 0.93), (5.35, '#ff5a4a', 0.14, 0.94))):
        c0 = A([math.sin(a) * 0.32, y, math.cos(a) * 0.32])
        heap.append(ell(c0, [r * 1.12, r * 0.72, r * 1.12]))
        C_.append((c0, rgb(c)))
    def cloth(V):
        d = np.stack([np.linalg.norm(V - c, axis=1) for c, _ in C_], 1)
        return A([c for _, c in C_])[d.argmin(1)]
    f.soft('body', lambda p: join(0.004, *heap)(p) - 0.022 * (crease(p[:, 0] * 34 + p[:, 2] * 27 + 5 * np.sin(p[:, 1] * 16)) - 0.4), cloth, 420, res=0.018)
    # some of it hangs over the edge: a striped sock, a sleeve, a pair of shorts
    f.soft('body', path([[0.24, 0.93, 0.42, 0.05], [0.27, 0.9, 0.5, 0.052], [0.28, 0.66, 0.5, 0.05], [0.29, 0.56, 0.5, 0.054], [0.34, 0.53, 0.55, 0.048]]), paint(WHITE, ('#ff3d5a', lambda V: ((V[:, 1] < 0.61) | (V[:, 1] > 0.86) | (np.abs(V[:, 1] - 0.73) < 0.035)) * 1.0)), 190, res=0.014)
    shorts = lambda p: smax(np.abs(p[:, 2] - 0.505 - 0.02 * np.sin(p[:, 0] * 30)) - 0.022, np.maximum(np.abs(p[:, 0] + 0.17) - 0.115 - (0.9 - p[:, 1]) * 0.12, np.maximum(np.maximum(p[:, 1] - 0.935, 0.6 - p[:, 1]), 0.7 - p[:, 1] - np.abs(p[:, 0] + 0.17) * 3 + 0.0)), 0.012)
    f.soft('body', shorts, paint('#8a5fe0', ('#ffd84a', lambda V: ((np.sin(V[:, 0] * 48) * np.sin(V[:, 1] * 48)) > 0.35) * 1.0)), 190, box=([-0.36, 0.56, 0.42], [0.02, 0.96, 0.58]), res=0.014)
    f.soft('body', path([[-0.38, 0.94, -0.2, 0.07], [-0.5, 0.9, -0.24, 0.07], [-0.53, 0.62, -0.25, 0.085], [-0.53, 0.55, -0.25, 0.09]]), paint('#4bd08a', (WHITE, low(0.55, 0.57))), 110, res=0.016)
    peg(f, 'body', [0.02, 0.95, 0.49], '#ffd84a', 0.085)
    peg(f, 'body', [-0.36, 0.95, 0.34], '#ff5a4a', 0.085, ry=-0.8)
    peg(f, 'body', [0.46, 0.95, 0.16], '#3fb9f2', 0.085, ry=1.2)
    for k, g in KIDS:
        f.leg(k, (0.12, 0.085, 0.06), 'boot', 1.1, SKIN, None, shoe='#fff0f6', sole='#ff8fbd', muscle=1.2)
        x, z = f.at('leg' + k)[0], 0.0
    # yellow-green arms in wide sleeves; she holds the line in both fists
    f.arm('L', (0.1, 0.075, 0.055), wrist=0.6, hand=0.15, skin=SKIN, sleeve=ROBE, to=0.99, flare=1.9, rag=0.07, fist=True)
    f.arm('R', (0.1, 0.075, 0.055), wrist=0.6, hand=0.15, skin=SKIN, sleeve=ROBE, to=0.94, flare=1.9, rag=0.09, fist=True)
    for k, g in KIDS:
        q = f.hold(k, 0.6, 0.15)
        f.rod('fore' + k, [[*(q + A([0, 0.0, -0.2])), 0.02], [*q, 0.024], [*(q + A([0, 0, 0.16])), 0.024], [*(q + A([g * 0.05, -0.05, 0.27])), 0.02], [*(q + A([g * 0.04, -0.16, 0.3])), 0.012]], WHITE)
    # the head: a wedge with eyes that nearly fall out
    C, h = [0, 1.48, 0.4], 0.31
    face, U = f.head(C, h, SKIN, wide=0.96, top=0.8, jaw=(0.62, 0.36), jawy=-0.4, chin=1.3, mouth=(-0.52, 0.5, 0.17), curl=0.18, slant=0.12, nose='long', teeth='fangs', tooth_=0.85, ears=0.8, brow=0.9, gaunt=0.6, eyes=[[-0.4, 0.14, 0.82, 0.34], [0.4, 0.12, 0.8, 0.25]], eye='#fff27a')
    peg(f, 'head', U(0, -0.02, 1.42), '#ff5a4a', 0.12, rx=-0.25)
    # the towel: wound around and around, higher than the head
    axis = lambda y: (0.03 + 0.16 * np.clip((y - 1.65) / 0.5, 0, 1.2) ** 2, 0.33 - 0.32 * np.clip((y - 1.6) / 0.6, 0, 1.2))
    def tower(p):
        ax, az = axis(p[:, 1])
        t = np.clip((p[:, 1] - 1.6) / 0.5, -0.2, 1)
        r = np.interp(t, [-0.2, 0.0, 0.15, 0.45, 0.8, 1], [0.3, 0.36, 0.385, 0.33, 0.2, 0.1])
        a = np.arctan2(p[:, 0] - ax, p[:, 2] - az)
        wind = crease(a * 2 + p[:, 1] * 26)
        d = np.hypot(p[:, 0] - ax, (p[:, 2] - az) * 0.96) - r - 0.055 * (wind - 0.45)
        front = 1.62 + 0.0 + 0.28 * np.clip(p[:, 2] - 0.4, 0, 1) - 0.25 * np.clip(0.4 - p[:, 2], 0, 0.6)
        return smax(d * 0.8, np.maximum(front - p[:, 1], p[:, 1] - 2.1), 0.02)
    def band(V):
        ax, az = axis(V[:, 1])
        return (crease(np.arctan2(V[:, 0] - ax, V[:, 2] - az) * 2 + V[:, 1] * 26) > 0.8) * 1.0
    f.soft('head', tower, paint(TOWEL, (rgb(TOWEL) * 0.62, lambda V: 1 - step(0.0, 0.35, crease(np.arctan2(V[:, 0] - axis(V[:, 1])[0], V[:, 2] - axis(V[:, 1])[1]) * 2 + V[:, 1] * 26))), ('#dff5ff', band)), 640, box=([-0.42, 1.4, -0.35], [0.45, 2.25, 0.8]), res=0.018)
    f.soft('head', lambda p: smax(path([[0.12, 1.62, 0.1, 0.1], [0.2, 1.45, 0.0, 0.1], [0.24, 1.22, -0.07, 0.12]])(p) , 1.2 + 0.03 * zig(p[:, 0] * 60) - p[:, 1], 0.01), paint(TOWEL, ('#dff5ff', bands(1.24, 0.07))), 120)
    for at, c, rz, ry in (([-0.32, 1.84, 0.4], '#ffd84a', 0.9, 0), ([0.38, 1.93, 0.25], '#ff5a4a', -0.8, 0.3), ([-0.14, 2.0, 0.36], '#4bd08a', 0.5, 0)):
        peg(f, 'head', at, c, 0.11, rz=rz, ry=ry)
    return f


def smaxed(a, hole):
    return lambda p: smax(a(p), -hole(p), 0.008)
