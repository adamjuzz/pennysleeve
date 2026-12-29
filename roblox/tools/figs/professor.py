# Professor Sparks: all brain and one eye, on two thin legs. The coil on his bent back has arms of its own.
from figs._h import *

SKIN, COAT, GLOVE, BRASS, BLUE, BOLT = '#f58ac0', '#f4f6ff', '#ff5a2a', '#ffb52e', '#3fdcff', '#fff04a'


def make():
    f = Fig('professor', 8200, seed=8)
    f.bones(hip=0.86, knee=0.46, legx=0.18, chest=1.3, neck=(1.36, 0.22), armx=0.46, elbow=0.96, armz=0.12, jaw=(1.5, 0.52))
    # a small bent body
    trunk = loft([[0.68, -0.02, 0.19, 0.15], [0.82, -0.02, 0.24, 0.18], [1.0, -0.06, 0.25, 0.2], [1.2, -0.08, 0.33, 0.25], [1.38, -0.02, 0.28, 0.24], [1.5, 0.06, 0.15, 0.15]], box=2.5)
    trunk = join(0.12, trunk, ell([0, 1.3, -0.2], [0.33, 0.24, 0.24]), *[cone([g * 0.2, 1.32, 0.05], [g * 0.44, 1.3, 0.12], 0.12, 0.11) for g in (1, -1)])
    vest = lambda V: ((V[:, 1] > 0.8) & (V[:, 1] < 1.3)).astype(float)
    f.soft('body', trunk, paint('#5a4ab0', ('#2fd6b8', vest)), 260)
    skirt = loft([[0.42, -0.1, 0.4, 0.34], [0.7, -0.05, 0.31, 0.27], [0.95, -0.05, 0.28, 0.23], [1.1, -0.06, 0.3, 0.25]], box=2.3)
    coat = folds(join(0.05, below(skirt, 1.05), grow(trunk, 0.035)), 0.05, 7, 5, 0.42, 1.0)
    front = lambda p: np.maximum(np.abs(p[:, 0]) - 0.09 - 0.2 * np.clip(1.05 - p[:, 1], 0, 0.6) - 0.1 * step(1.15, 1.4, p[:, 1]), 0.02 - p[:, 2])
    burn = [rip(2.3, 0.72, 0.34, 0.12, 2, (0, -0.06)), rip(-2.5, 0.98, 0.3, 0.1, 4, (0, -0.06)), rip(0.95, 0.78, 0.24, 0.09, 1, (0, -0.06))]
    c_ = cut(torn(coat, 0.42, 0.18, 7, 3), front, 0.012)
    f.soft('body', c_, paint(COAT, ('#b9c0e8', blots(3, 9)), ('#8d95cc', low(0.44, 0.72)), *[(INK, inside(h, 0.03)) for h in burn], *[('#ff9a2f', lambda V, h=h: 0.9 * np.exp(-((h(V) - 0.035) / 0.014) ** 2)) for h in burn], ('#6be04a', near([0.24, 0.85, 0.2], 0.1))), 820, under=0.8)
    for g in (1, -1):  # lapels
        f.soft('body', slab(surface(c_, [g * 0.17, 1.27, 0.2], 0.0), [0.075, 0.14, 0.03], [0.02, 0.02], 0.015, spin(-0.25, g * 0.5, g * 0.25)), '#ffffff', 60, res=0.015)
    for i, c in enumerate(('#ff5a8a', BLUE)):  # glass tubes in his pocket
        p = A(surface(c_, [0.21 + i * 0.075, 1.06, 0.2], 0.02))
        f.rod('body', [[*p, 0.03], [*(p + [0.01, 0.13, 0.02]), 0.03]], c)
    # legs like sticks, boots like boats
    for k, g in KIDS:
        f.leg(k, (0.12, 0.085, 0.065), 'boot', 1.3, SKIN, '#5a4ab0', to=0.3, shoe='#2fae8e', sole=BOLT, wide=0.03, hole=g < 0)
        f.arm(k, (0.13, 0.09, 0.07), wrist=0.62, hand=0.21, skin=SKIN, sleeve=COAT, to=0.88, rag=0.06, muscle=0.6, claws=0, glove=GLOVE)
        x = f.at('fore' + k)[0]
        f.ring('fore' + k, [x, 0.79, 0.12], 0.115, 0.042, '#ff8a4a')
    # the head: more brain than head
    C, h = [0, 1.76, 0.42], 0.46
    lobes = lambda V: step(0.35, 0.75, (V[:, 1] - 1.76) / 0.46)
    def brain(face, U):
        dome = ell(U(0, 0.5, -0.22), [h * 1.02, h * 0.74, h * 0.98])
        def folded(p):
            q = (p - A(C)) / h
            w = crease(9 * q[:, 1] + 3.2 * np.sin(q[:, 0] * 4.4 + 1) + 3 * np.sin(q[:, 2] * 4.6)) ** 2
            return dome(p) + h * 0.05 * w + h * 0.13 * np.exp(-(q[:, 0] / 0.09) ** 2) * step(0.6, 0.9, q[:, 1])
        return join(h * 0.05, face, folded)
    def furrow(V):
        q = (V - A(C)) / h
        w = crease(9 * q[:, 1] + 3.2 * np.sin(q[:, 0] * 4.4 + 1) + 3 * np.sin(q[:, 2] * 4.6)) ** 2
        return 0.8 * np.maximum(step(0.35, 0.8, w), np.exp(-(q[:, 0] / 0.09) ** 2)) * step(0.45, 0.65, q[:, 1] + 0.25 * np.clip(-q[:, 2], 0, 1))
    face, U = f.head(C, h, SKIN, wide=0.88, top=0.8, jaw=(0.56, 0.4), jawy=-0.52, jawh=0.4, out=0.3, chin=1.3, brow=0, cheek=0.7, gaunt=0, mouth=(-0.62, 0.42, 0.15), curl=0.2, teeth='pegs', tooth_=0.85, nose=None, ears=0.75, split=True, eyes=[], more=brain, want=1500, tint=[('#ff5fa8', furrow)])
    n = unit(A([0.05, 0.16, 1.0]))
    E = U(0.0, 0.14, 0.72)
    f.ball('head', E, h * 0.5, '#fffdf0')
    R = toward(n)
    off = unit(A([0.02, 0.02, 1.0]))
    dial(f, 'head', A(E) + off * h * 0.4, off, [[h * 0.33, 0.0], [h * 0.3, h * 0.075], [h * 0.17, h * 0.115], [h * 0.155, h * 0.12], [0, h * 0.125]], paint('#2fd64a', ('#c8ff3a', lambda V: 1 - step(h * 0.18, h * 0.3, np.linalg.norm(V - A(E) - off * h * 0.5, axis=1))), (INK, lambda V: (np.linalg.norm(V - A(E) - off * h * 0.52, axis=1) < h * 0.164).astype(float))))
    f.ball('head', A(E) + unit(A([0.28, 0.32, 1.0])) * h * 0.52, h * 0.075, '#ffffff')
    dial(f, 'head', A(E) + n * h * 0.02, n, [[h * 0.5, 0.0], [h * 0.62, h * 0.02], [h * 0.64, h * 0.3], [h * 0.52, h * 0.36], [h * 0.47, h * 0.24]], paint(BRASS, ('#c9762a', lambda V: 1 - step(0.02, 0.09, (V - A(E)) @ n))))
    for i in range(6):
        a = i * math.pi / 3 + 0.3
        f.ball('head', A(E) + R @ A([math.cos(a) * h * 0.59, h * 0.35, math.sin(a) * h * 0.59]), h * 0.055, '#c9762a')
    for g in (1, -1):  # the strap
        f.rod('head', [[*U(g * 0.55, 0.16, 0.85), 0.05], [*U(g * 0.92, 0.12, 0.35), 0.045], [*U(g * 0.93, 0.14, -0.2), 0.045], [*U(g * 0.6, 0.12, -0.88), 0.045]], '#7a4a2c')
    tuft = lambda g: [path([[*U(g * 0.84, 0.02 + y, z), h * 0.17], [*U(g * (1.1 + 0.1 * l), 0.1 + y * 1.6, z - 0.12), h * 0.14], [*U(g * (1.15 + 0.5 * l), 0.2 + y * 2.6, z - 0.26), h * 0.02]]) for y, z, l in ((0.32, 0.1, 0.75), (0.12, -0.05, 1.0), (-0.1, -0.1, 0.7), (0.22, -0.42, 0.95), (-0.02, -0.5, 0.75))]
    f.soft('head', join(0.02, *tuft(1), *tuft(-1), *[path([[*U(x, -0.05, -0.85), h * 0.17], [*U(x * 1.7, 0.0, -1.35), h * 0.02]]) for x in (-0.45, 0, 0.45)]), paint('#ffffff', ('#bcd3ff', lambda V: 1 - step(0.36, 0.55, np.abs(V[:, 0])))), 420, res=0.018)
    mo = [path([[*U(g * 0.06, -0.38, 0.98), h * 0.1], [*U(g * 0.38, -0.42, 0.98), h * 0.11], [*U(g * 0.74, -0.2, 0.86), h * 0.02]]) for g in (1, -1)]
    f.soft('head', join(0.02, *mo), '#ffffff', 120, res=0.016)
    # the coil on his back
    T = lambda y, x=0.0: A([x, 1.28 + y, -0.44 - 0.1 * y])
    up = unit(A([0, 1.0, -0.1]))
    dial(f, 'body', T(-0.28), up, [[0.2, 0.0], [0.26, 0.05], [0.26, 0.26], [0.2, 0.32], [0, 0.33]], paint('#5a4ab0', (BRASS, lambda V: (np.abs((V - T(-0.28)) @ up - 0.03) < 0.045).astype(float))))
    dial(f, 'body', T(0.0), up, [[0.1, 0.0], [0.075, 0.85], [0.17, 0.9], [0.17, 0.95], [0.05, 0.98]], '#4a3c9a')
    w = np.linspace(0, 1, 26)
    f.rod('body', [[*(T(0.1 + 0.72 * t) + A([math.sin(t * 26) * (0.19 - 0.06 * t), 0, math.cos(t * 26) * (0.19 - 0.06 * t)])), 0.036] for t in w], '#ff8a2a')
    ball_ = T(1.12)
    f.ball('body', ball_, 0.2, paint(BLUE, ('#e8ffff', lambda V: step(0.02, 0.16, (V - ball_) @ unit(A([0.3, 1, 0.5]))))))
    for a, L, y in ((1.3, 0.42, 0.55), (-1.2, 0.42, 0.35), (0.1, 0.3, 1.2), (2.9, 0.36, 0.3)):
        d = unit(A([math.sin(a), y, math.cos(a)]))
        s_ = unit(np.cross(d, [0.3, 0.2, 1.0]))
        p = ball_ + d * 0.17
        f.rod('body', [[*p, 0.03], [*(p + d * L * 0.4 + s_ * 0.08), 0.036], [*(p + d * L * 0.42 - s_ * 0.05), 0.036], [*(p + d * L), 0.005]], BOLT, 4)
    # the arms of the machine
    def arm(pts, c):
        f.rod('body', [[*p, 0.045] for p in pts], '#8b93c4')
        for p in pts[1:-1]:
            f.ball('body', p, 0.085, c)
        return A(pts[-1]), unit(A(pts[-1], float) - A(pts[-2], float))
    a, d = arm([[0.2, 1.35, -0.45], [0.66, 1.62, -0.5], [0.86, 2.08, -0.22], [0.82, 2.12, 0.16]], BRASS)
    f.ball('body', a, 0.1, '#8b93c4')
    for g in (1, -1):  # a claw that snaps
        f.rod('body', [[*(a + d * 0.05 + A([0, g * 0.05, 0])), 0.045], [*(a + d * 0.2 + A([0, g * 0.2, 0])), 0.05], [*(a + d * 0.4 + A([0, g * 0.12, 0])), 0.045], [*(a + d * 0.48 + A([0, g * 0.02, 0])), 0.012]], GLOVE)
    a, d = arm([[-0.2, 1.35, -0.45], [-0.66, 1.55, -0.52], [-0.84, 1.92, -0.26], [-0.8, 1.95, 0.08]], BRASS)
    b = a + A([0, -0.1, 0.1])
    f.ring('body', b + [0, 0.15, 0], 0.09, 0.032, '#8b93c4')  # a flask that bubbles over
    f.wheel('body', b - A([0, 0.16, 0]), [[0.13, 0.0], [0.185, 0.05], [0.165, 0.15], [0.075, 0.27], [0.07, 0.38], [0.095, 0.41]], paint('#7dff3a', ('#d9fff0', lambda V: step(b[1] + 0.02, b[1] + 0.08, V[:, 1])), ('#2fc24a', lambda V: 1 - step(b[1] - 0.16, b[1] - 0.05, V[:, 1]))))
    for x, y, z, r in ((0.02, 0.29, 0.02, 0.085), (-0.06, 0.4, 0.05, 0.05), (0.06, 0.47, 0.0, 0.035)):
        f.ball('body', b + A([x, y, z]), r, '#a8ff4a')
    return f
