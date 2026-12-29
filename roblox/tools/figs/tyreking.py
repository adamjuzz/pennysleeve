# Tyre King: a tower of tyres with a tyrant stuck in it. The flesh comes out between them; one fist wears a wheel.
from figs._figs_g import *

SKIN, RUBBER, GOLD, ROYAL, WALL = '#ff5fa8', '#34304f', '#ffc62b', '#7a3fe0', '#fff1cf'


def make():
    f = Fig('tyreking', 8200, seed=6)
    f.bones(hip=0.62, knee=0.32, legx=0.24, chest=1.44, neck=(1.6, 0.26), armx=(0.72, 0.72), elbow=(1.0, 1.0), armz=0.08, jaw=(1.7, 0.5))
    # the flesh, squeezed out between the tyres
    core = loft([[0.46, 0, 0.3, 0.27], [0.6, 0, 0.4, 0.38], [0.98, 0.02, 0.48, 0.45], [1.3, 0.0, 0.5, 0.42], [1.52, 0.02, 0.36, 0.33], [1.7, 0.08, 0.24, 0.24]])
    rolls = join(0.03, core, *[ell([0, y, z], [r, 0.085, r * 0.96]) for y, z, r in ((0.79, 0.02, 0.6), (1.115, 0.0, 0.66), (1.42, 0.02, 0.55))])
    f.soft('body', rolls, paint(skinned(SKIN, 3), (np.clip(rgb(SKIN) * 1.1 + 40, 0, 255), blots(6, 6, 0.5))), 620)
    f.soft('body', loft([[0.42, 0, 0.24, 0.2], [0.52, 0, 0.42, 0.32], [0.62, 0, 0.42, 0.34]]), ROYAL, 130)
    for y, x, z, r, t, w, rx, rz, wall, seed in ((0.63, 0.03, 0.0, 0.62, 0.26, 0.125, 0.05, 0.07, WALL, 0.0), (0.95, -0.07, 0.03, 0.75, 0.3, 0.135, -0.06, -0.09, GOLD, 0.3), (1.27, 0.05, 0.0, 0.67, 0.28, 0.125, 0.07, 0.1, WALL, 0.7), (1.54, -0.01, 0.02, 0.5, 0.22, 0.1, 0.2, -0.1, '#ff4d4d', 0.2)):
        tyre(f, 'body', [x, y, z], r, t, w, RUBBER, wall, spin(rx, seed, rz), 11 if r > 0.55 else 9)
    # a chain of gold with a hubcap
    for g in (1, -1):
        chain(f, 'body', [[g * 0.46, 1.5, 0.36], [g * 0.4, 1.32, 0.62], [g * 0.16, 1.02, 0.8]], 0.24, GOLD)
    f.wheel('body', [0, 0.88, 0.8], [[0.0, 0.0], [0.25, 0.0], [0.255, 0.05], [0.19, 0.075], [0.0, 0.06]], '#dfe8f5', rx=math.pi / 2 - 0.1)
    put(f, 'body', lambda D: gem(0.19, 0.08), [0, 0.886, 0.875], spin(-0.1, 0, 0.1), GOLD)
    # nails that he drove over stick out of the back
    for x, y, z, u, v in ((0.3, 0.98, -0.62, 0.4, 0.1), (-0.34, 1.26, -0.55, -0.4, 0.15), (0.12, 1.3, -0.66, 0.1, 0.12)):
        f.rod('body', [[x, y, z, 0.026], [x + u * 0.3, y + v, z - 0.25, 0.026]], '#b9c7da', 5)
        f.wheel('body', [x + u * 0.3, y + v, z - 0.25], [[0.0, -0.015], [0.065, -0.015], [0.065, 0.015], [0.0, 0.015]], '#b9c7da', rx=math.pi / 2 - 0.4)
    # short thick legs, each with a small tyre
    for k, g in KIDS:
        f.leg(k, (0.2, 0.16, 0.13), 'boot', 1.35, SKIN, ROYAL, to=0.26, shoe='#ffb01f', sole='#5a2f9e', wide=0.02)
    f.arm('L', (0.23, 0.17, 0.13), wrist=0.63, hand=0.23, skin=SKIN, muscle=1.35, claws=0.8)
    f.arm('R', (0.23, 0.17, 0.14), wrist=0.6, hand=0.25, skin=SKIN, muscle=1.35, fist=True)
    x, y, z = f.at('armL')
    tyre(f, 'armL', [x + 0.03, y + 0.02, z], 0.36, 0.18, 0.1, RUBBER, '#ff4d4d', spin(0.1, 0, 0.75), 9)  # stands around the shoulder
    for t in (-0.9, 0.0, 0.9):
        a = A([x + 0.03, y + 0.02, z]) + spin(0.1, 0, 0.75) @ A([math.cos(t) * 0.33, 0, math.sin(t) * 0.33])
        b = A([x + 0.03, y + 0.02, z]) + spin(0.1, 0, 0.75) @ A([math.cos(t) * 0.55, 0, math.sin(t) * 0.55])
        f.spike('armL', a, b, 0.055, '#e8eefa')
    x, y, z = f.at('armR')
    f.wheel('armR', [x - 0.04, y + 0.1, z], [[0.3, -0.06], [0.33, 0.0], [0.24, 0.16], [0.09, 0.23], [0.0, 0.24]], GOLD, rz=0.3)  # a hub for a shoulder plate
    f.spike('armR', [x - 0.1, y + 0.3, z], [x - 0.26, y + 0.62, z], 0.08, '#e8eefa')
    x, y, z = f.at('foreR')
    tyre(f, 'foreR', [x, 0.65, z], 0.4, 0.22, 0.13, RUBBER, GOLD, spin(0, 0.2, 0.06), 9)  # the wheel that he hits with
    for i in range(5):
        t = i / 5 * 2 * math.pi + 0.3
        f.spike('foreR', [x + math.sin(t) * 0.37, 0.65, z + math.cos(t) * 0.37], [x + math.sin(t) * 0.55, 0.65, z + math.cos(t) * 0.55], 0.055, '#e8eefa')
    x, y, z = f.at('foreL')
    f.ring('foreL', [x, 0.71, z], 0.165, 0.045, GOLD)
    f.ring('foreL', [x, 0.81, z], 0.18, 0.045, GOLD)
    # the head: a toad of a tyrant with a crown
    C, h = [0, 1.9, 0.42], 0.36
    face, U = f.head(C, h, SKIN, wide=1.02, top=0.7, jaw=(1.02, 0.86), jawy=-0.4, jawh=0.46, out=0.3, chin=0.7, brow=1.5, gaunt=0, cheek=1.4, mouth=(-0.46, 0.8, 0.24), curl=0.14, teeth='tusks', tooth_=1.15, nose='stub', ears=0.8, earup=0.2, split=True,
                     eye='#e4ff4a', pupil='#7a1fd0', eyes=[[-0.4, 0.14, 0.82, 0.32], [0.4, 0.14, 0.82, 0.27]])
    B_ = spin(-0.16, 0, -0.1)
    c0 = U(0.02, 0.66, -0.16)
    n = 7
    a = np.arange(n * 2) / n * math.pi
    ring = lambda y, r, tip: np.stack([np.sin(a) * (r + tip * (np.arange(n * 2) % 2) * 0.28), y + tip * (np.arange(n * 2) % 2), np.cos(a) * (r + tip * (np.arange(n * 2) % 2) * 0.28)], 1)
    P = [ring(0.1, 0.27, 0), ring(0.16, 0.29, 0.23), ring(0.17, 0.335, 0.24), ring(0.1, 0.33, 0), ring(0.1, 0.33, 0), ring(-0.02, 0.3, 0)]
    mid = np.stack([np.sin(a) * 0.3, 0 * a, np.cos(a) * 0.3], 1)
    put(f, 'head', grid(P, lambda V: V - np.tile(mid, (6, 1)) * [1, 0, 1]), c0, B_, listed(('#e08a10', '#ffb01f', '#fff0a0', '#ffd23c', '#ffd23c', '#ffa21c'), n * 2))
    f.ring('head', c0 + B_ @ A([0, 0.01, 0]), 0.305, 0.042, '#ff9a1c', rx=-0.16, rz=-0.1)
    f.soft('head', ell(c0 + B_ @ A([0, 0.05, 0]), [0.27, 0.2, 0.27], B_), ROYAL, 130)
    for i in range(5):  # lights of a car for jewels
        t = (i - 2) * 2 * math.pi / 7
        f.ball('head', c0 + B_ @ A([math.sin(t) * 0.335, 0.115, math.cos(t) * 0.335]), 0.055, ('#ff3d4f', '#35e0ff', '#ff3d4f', '#35e0ff', '#ff3d4f')[i])
    for i in range(n):
        t = (i + 0.5) / n * 2 * math.pi
        plate(f, 'head', star(0.05, 1.0, 3), 0.075, '#fff6d8', c0 + B_ @ A([math.sin(t) * 0.385, 0.42, math.cos(t) * 0.385]), B_ @ spin(0, t))
    return f
