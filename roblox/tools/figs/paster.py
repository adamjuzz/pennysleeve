# The poster man: a pear in an apron stiff with glue. A huge bucket pulls him down on one side, rolls of wallpaper stick out behind him.
from figs._figsd import *

SKIN, SHIRT, APRON, GLUE, PANTS = '#f58f35', '#2f6fe0', '#f4e6bd', '#fffbe6', '#30467f'


def make():
    f = Fig('paster', 5250, seed=6)
    f.bones(hip=0.66, knee=0.36, legx=0.175, chest=1.25, neck=(1.34, 0.26), armx=(0.49, 0.43), elbow=(0.9, 0.87), armz=0.1)
    trunk = loft([[0.48, 0, 0.2, 0.16], [0.62, 0.03, 0.34, 0.28], [0.8, 0.06, 0.385, 0.345], [1.0, 0.04, 0.34, 0.29], [1.2, 0.03, 0.3, 0.2], [1.36, 0.08, 0.17, 0.14]], box=2.3)
    trunk = join(0.07, trunk, cone([0.1, 1.27, 0.06], [0.48, 1.22, 0.1], 0.12, 0.1), cone([-0.1, 1.3, 0.06], [-0.4, 1.27, 0.1], 0.12, 0.1))
    shirt = folds(grow(trunk, 0.02), 0.018, 7, 2, 0.8, 1.25)
    f.soft('body', shirt, paint(SHIRT, (rgb(SHIRT) * 0.7, blots(2, 8)), (PANTS, low(0.62, 0.7))), 640)
    # the apron: a bib and a wide skirt, drawn over the belly
    edge = lambda p: np.abs(p[:, 0]) - np.where(p[:, 1] > 1.0, 0.17, 0.17 + 0.2 * step(1.02, 0.86, p[:, 1]))
    skirt = folds(grow(join(0.05, trunk, loft([[0.36, 0.07, 0.34, 0.3], [0.5, 0.07, 0.36, 0.32], [0.8, 0.06, 0.385, 0.345]])), 0.045), 0.02, 9, 1, 0.5, 0.95)
    apron = torn(lambda p: smax(smax(skirt(p), edge(p), 0.02), np.maximum(p[:, 1] - 1.2, 0.05 - p[:, 2]), 0.012), 0.36, 0.13, 6, 3)
    apron = lambda p, a=apron: np.maximum(a(p), -trunk(p) - 0.004)
    f.soft('body', apron, paint(APRON, (rgb(APRON) * 0.8, blots(3, 10, 0.6)), (rgb(APRON) * 0.72, low(0.38, 0.5))), 460, under=0.55)
    for a, b, size, c, turn in ((-0.18, 0.84, 0.105, '#ff4f8a', 0.4), (0.19, 0.6, 0.1, '#19c2b4', 1.3), (0.0, 1.07, 0.075, '#ffc62e', 0.9), (-0.13, 0.55, 0.07, '#ffc62e', 2.0)):
        f.soft('body', scrap(skirt, a, b, size, turn), c, 60, res=0.013)  # torn posters that stick to it
    f.soft('body', join(0.012, *[drip(x, y, surface(skirt, [x, y - l * 0.5, 0.4], 0.0)[2], l, r) for x, y, l, r in ((0.13, 1.0, 0.2, 0.034), (0.21, 0.98, 0.1, 0.03), (0.05, 0.86, 0.1, 0.026))], ell([0.15, 1.0, 0.33], [0.1, 0.045, 0.05])), GLUE, 130, res=0.014)
    # the rolls on his back, in a crate with straps
    f.box('body', [0, 0.98, -0.42], [0.5, 0.3, 0.24], paint('#8a4f2c', ('#b8713c', bands(0.83, 0.05))))
    for g in (1, -1):
        f.rod('body', [[g * 0.2, 1.12, -0.3, 0.035], [g * 0.22, 1.37, -0.02, 0.035], [g * 0.23, 1.2, 0.26, 0.035], [g * 0.26, 0.98, 0.3, 0.03]], '#7a3f22')
    for x, z, long, r, rz, rx, a, b in ((-0.17, -0.42, 0.9, 0.115, 0.32, -0.12, '#ff4f8a', '#ffe3ee'), (0.01, -0.47, 1.05, 0.12, 0.02, -0.2, '#ffc62e', '#e8622c'), (0.19, -0.42, 0.85, 0.11, -0.36, -0.1, '#19c2b4', '#dffbf0')):
        roll(f, 'body', [x, 0.92, z], long, r, a, b, rx, rz)
    # one of them comes undone
    f.soft('body', lambda p: smax(np.abs(p[:, 2] + 0.6 + 0.07 * np.sin(p[:, 1] * 9)) - 0.016, np.maximum(np.abs(p[:, 0] + 0.03 - 0.1 * (1.3 - p[:, 1])) - 0.11, np.maximum(p[:, 1] - 1.45, 0.42 + 0.05 * zig(p[:, 0] * 60) - p[:, 1])), 0.008), paint('#ffc62e', ('#fff3b8', bands(0.3, 0.11))), 130, box=([-0.2, 0.35, -0.72], [0.28, 1.5, -0.48]), res=0.015)
    f.leg('L', (0.15, 0.115, 0.085), 'boot', 1.15, SKIN, PANTS, to=0.2, shoe='#a8552c', wide=0.03)
    f.leg('R', (0.15, 0.115, 0.08), 'boot', 1.15, SKIN, PANTS, to=0.27, shoe='#a8552c', wide=0.05, hole=True, rag=0.08)
    # the left arm is stretched by the bucket
    f.arm('L', (0.13, 0.1, 0.075), wrist=0.62, hand=0.15, skin=SKIN, sleeve=SHIRT, to=1.0, fist=True)
    f.arm('R', (0.14, 0.11, 0.085), wrist=0.6, hand=0.165, skin=SKIN, sleeve=SHIRT, to=0.98, fist=True, muscle=1.3)
    H = f.hold('L', 0.62, 0.15) + A([0.015, 0, 0])
    x, z, y0, y1 = H[0], H[2], 0.05, 0.37
    f.wheel('foreL', [x, y0, z], [[0, 0], [0.165, 0], [0.175, 0.03], [0.225, y1 - y0], [0.245, y1 - y0 + 0.012], [0.225, y1 - y0 + 0.03]], paint('#e8304f', ('#ffd23c', lambda V: ((V[:, 1] > 0.15) & (V[:, 1] < 0.21)).astype(float)), (rgb('#e8304f') * 0.7, low(0.05, 0.11))))
    f.rod('foreL', [[x, y1, z - 0.23, 0.016], [x, y1 + 0.1, z - 0.17, 0.016], [x, H[1] - 0.01, z, 0.022], [x, y1 + 0.1, z + 0.17, 0.016], [x, y1, z + 0.23, 0.016]], '#5a6078', 5)
    gl = [ell([x, y1 + 0.01, z], [0.235, 0.05, 0.235])]
    for a, l, r in ((0.2, 0.2, 0.036), (0.95, 0.1, 0.034), (1.7, 0.23, 0.038), (2.6, 0.13, 0.034), (-0.55, 0.12, 0.036), (3.7, 0.2, 0.036)):
        gl.append(cone([x + math.sin(a) * 0.243, y1 + 0.02, z + math.cos(a) * 0.243], [x + math.sin(a) * 0.226, y1 + 0.02 - l, z + math.cos(a) * 0.226], r, r * 0.85))
        gl.append(ell([x + math.sin(a) * 0.226, y1 - l, z + math.cos(a) * 0.226], r * 1.12))
    f.soft('foreL', join(0.02, *gl), paint(GLUE, ('#e9dca6', near([x, y1 + 0.05, z], 0.13, 0.5))), 330, res=0.015)
    # the brush: as wide as his face
    q = f.hold('R', 0.6, 0.165)
    T_ = spin(0.62, 0, 0)  # points down here, so that it sticks out in front of him once the arm is up, below the face
    at_ = lambda x, y, z: q + T_ @ A([x, y, z])
    f.rod('foreR', [[*at_(0, 0, -0.14), 0.03], [*at_(0, 0, 0.1), 0.034], [*at_(0, 0, 0.26), 0.028]], '#ffc62e', 6)
    f.hard('foreR', lambda D: (lambda m: (m[0] @ T_.T + at_(0, 0, 0.29), m[1] @ T_.T, m[2]))(B.boxy(0.41, 0.085, 0.12, D)), '#e8304f')
    hair = lambda p: smax(np.abs(p[:, 0]) - 0.195 - 0.03 * step(0.33, 0.53, p[:, 2]), smax(np.abs(p[:, 1]) - 0.045 + 0.012 * crease(p[:, 0] * 90), np.maximum(0.33 - p[:, 2], p[:, 2] - 0.52 - 0.035 * zig(p[:, 0] * 75)), 0.012), 0.012)
    f.soft('foreR', placed(hair, q, T_), paint('#b98a4a', (GLUE, lambda V: step(0.39, 0.43, ((V - q) @ T_)[:, 2]))), 220, res=0.014)
    # the head: small eyes close together, a moustache stiff with glue, a hat folded from newspaper
    C, h = [0.02, 1.52, 0.42], 0.32
    face, U = f.head(C, h, SKIN, wide=0.94, top=0.76, jaw=(0.84, 0.72), jawh=0.5, mouth=(-0.64, 0.5, 0.2), curl=-0.12, nose='long', teeth='pegs', gaunt=0.2, brow=1.5, ears=0.95, earup=0.25, eyes=[[-0.36, 0.12, 0.8, 0.29], [0.36, 0.12, 0.8, 0.25]])
    m = [path([[*U(g * 0.05, -0.3, 1.14), h * 0.13], [*U(g * 0.42, -0.36, 1.08), h * 0.17], [*U(g * 0.8, -0.5, 0.86), h * 0.13], [*U(g * 1.08, -0.3, 0.78), h * 0.08], [*U(g * 1.2, -0.05, 0.78), h * 0.025]]) for g in (1, -1)]
    f.soft('head', lambda p: join(0.02, *m)(p) - 0.006 * crease(p[:, 0] * 80 + p[:, 1] * 40), paint('#5d2a4a', (GLUE, lambda V: step(0.95, 1.1, np.abs(V[:, 0] - C[0]) / h))), 240, res=0.012)
    R = spin(-0.3, 0.12, -0.16)
    hat = join(0.012, slab([0, 0.13, 0], [0.012, 0.17, 0.02], [0.25, 0.17], 0.012), slab([0, 0.0, 0], [0.33, 0.075, 0.24], [0.25, 0.19], 0.02))
    hat = cut(hat, slab([0, 0.08, 0], [0.3, 0.05, 0.21], [0.255, 0.17], 0.012), 0.008)
    hat = join(0.008, hat, slab([0, 0.13, 0], [0.014, 0.18, 0.02], [0.24, 0.155], 0.012))
    f.soft('head', placed(hat, U(-0.04, 0.86, -0.1), R), paint('#fdf6df', ('#a9b4cf', lambda V: 0.85 * ((np.floor(((V - A(U(0, 0.5, 0))) @ R)[:, 1] / 0.032) % 2 == 0) & (np.sin(V[:, 0] * 22 + 1) > -0.35))), ('#ff4f8a', near(U(0.35, 1.0, 0.45), 0.09, 0.1))), 330, res=0.014)
    return f
