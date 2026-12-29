# The zombie dog: runs on hands and feet. Its arms are the front legs, so Animate.luau can use the same ten joints.
from figure import *

FUR, SKIN, COLLAR = '#8b5fe6', '#b6ec4a', '#ff3355'


def make():
    f = Fig('mutt', 5250, seed=3)
    f.bones(hip=0.6, knee=0.33, legx=0.17, chest=0.72, neck=(0.86, 0.62), armx=0.2, elbow=0.4, armz=0.42, bodyz=-0.42, jaw=(0.86, 0.72))
    spine = join(0.08, ell([0, 0.74, 0.34], [0.29, 0.34, 0.32]), cone([0, 0.76, 0.2], [0, 0.72, -0.36], 0.21, 0.16), ell([0, 0.7, -0.42], [0.225, 0.22, 0.22]), *[ell([g * 0.17, 1.0, 0.36], [0.12, 0.15, 0.2]) for g in (1, -1)], cone([0, 0.9, 0.42], [0, 1.02, 0.68], 0.2, 0.15))
    hole = lambda p: (np.hypot((p[:, 2] + 0.09) / 0.25, (p[:, 1] - 0.7) / 0.19) - 1 - 0.25 * zig(np.arctan2(p[:, 1] - 0.7, p[:, 2] + 0.09) * 7)) * 0.13  # skin gone from both flanks
    inner = grow(spine, -0.045)
    fur = pit(lambda p: grow(spine, 0.024)(p) - 0.022 * crease(p[:, 2] * 45 + p[:, 1] * 30), lambda p: np.maximum(hole(p), 0.03 - np.abs(p[:, 0])), inner, 0.0)
    belly = lambda V: (1 - step(0.5, 0.66, V[:, 1])) * step(-0.1, 0.2, V[:, 2])
    f.soft('body', fur, paint(FUR, (rgb(FUR) * 0.6, blots(2, 9)), (np.clip(rgb(FUR) * 1.22 + 14, 0, 255), high(0.98, 1.12)), (SKIN, belly), ('#3a1f52', inside(hole, 0.025))), 760)
    f.soft('body', inner, '#451a4e', 170)
    for g in (1, -1):  # real ribs, thick enough to count from afar
        for i, z in enumerate((-0.27, -0.155, -0.04, 0.075)):
            R = (0.17, 0.185, 0.2, 0.21)[i]
            f.rod('body', [[g * R * 0.62, 0.9, z - 0.02, 0.026], [g * (R + 0.032), 0.79, z, 0.036], [g * (R + 0.034), 0.66, z + 0.02, 0.034], [g * R * 0.72, 0.55, z + 0.045, 0.022]], BONE, 5)
    for i in range(6):  # a mane of thorns along the back
        z = 0.52 - i * 0.18
        y = (1.17, 1.13, 1.0, 0.92, 0.89, 0.88)[i]
        f.spike('body', [0, y - 0.1, z], [0, y + (0.24, 0.26, 0.23, 0.19, 0.16, 0.12)[i], z - 0.2], 0.08 - i * 0.004, '#4b2f9c')
    # the tail is only bone: joints like beads, and a hook at the end
    tail = A([[0, 0.8, -0.62], [0.0, 0.93, -0.76], [0.01, 1.09, -0.83], [0.03, 1.25, -0.82], [0.06, 1.38, -0.74]])
    f.rod('body', [[*p, 0.034] for p in A([[0, 0.72, -0.5], *tail])], rgb(BONE) * 0.8, 5)
    for i, p in enumerate(tail[:-1]):
        f.ball('body', p, 0.082 - i * 0.008, BONE, (1.0, 0.72, 1.0))
        f.spike('body', p + A([0, 0, -0.03]), p + A([0, 0.04, -0.15 + i * 0.012]), 0.034, BONE)
    f.spike('body', tail[-1] - A([0, 0.03, 0.0]), [0.1, 1.47, -0.56], 0.062, BONE)
    f.ring('body', [0, 0.97, 0.58], 0.215, 0.042, COLLAR, rx=0.95)
    for a in (-1.9, -1.05, 1.05, 1.9):  # studs
        d = spin(0.95) @ A([math.sin(a), 0, math.cos(a)])
        f.spike('body', A([0, 0.97, 0.58]) + d * 0.22, A([0, 0.97, 0.58]) + d * 0.35, 0.04, '#ffd23c')
    # a chain that broke
    f.ring('body', [0.03, 0.74, 0.76], 0.06, 0.022, '#aeb8d0', rx=1.3)
    f.ring('body', [0.05, 0.64, 0.78], 0.055, 0.022, '#aeb8d0', rx=1.4, ry=1.4)
    for k, g in KIDS:
        f.leg(k, (0.17, 0.095, 0.06), 'claw', 0.95, FUR, None, muscle=1.15)
        f.arm(k, (0.165, 0.1, 0.075), wrist=0.17, hand=0.075, skin=FUR, muscle=1.25, claws=0.0)
        x = f.at('fore' + k)[0]
        f.S = [q for q in f.S if not (q.joint == 'fore' + k and q.want == 560)]  # a paw on the ground in place of a hand
        paw = join(0.02, cone([x, 0.4, 0.42], [x, 0.1, 0.43], 0.09, 0.066), ell([x, 0.08, 0.49], [0.12, 0.08, 0.14]), *[ell([x + t * 0.07, 0.055, 0.6], [0.046, 0.052, 0.07]) for t in (-1, 0, 1)])
        f.soft('fore' + k, above(paw, 0.005), paint(skinned(FUR, 5), (SKIN, low(0.1, 0.22))), 300, tag='limb')
        for t in (-1, 0, 1):
            f.spike('fore' + k, [x + t * 0.07, 0.06, 0.645], [x + t * 0.085, 0.014, 0.77], 0.03, NAIL)
        f.spike('fore' + k, [x, 0.38, 0.36], [x + g * 0.02, 0.44, 0.2], 0.045, BONE)
    # the head: a long snout that opens wide, one ear torn
    C, h = [0, 1.08, 0.86], h0
    face, U = f.head(C, h, SKIN, wide=0.88, top=0.76, jaw=(0.6, 0.5), jawy=-0.32, jawh=0.36, out=0.8, chin=1.0, cheek=1.0, gaunt=0, brow=2.0, nose=None, ears=0, split=True, mouth=(-0.34, 0.54, 0.24), curl=0.2, teeth='saw', tooth_=1.45,
                     eyes=[[-0.42, 0.18, 0.76, 0.23], [0.42, 0.18, 0.76, 0.27]], pupil='#ff2a2a', more=lambda q, U: join(0.03, q, slab(U(0, -0.08, 1.04), [h0 * 0.42, h0 * 0.2, h0 * 0.46], [h0 * 0.54, h0 * 0.48], h0 * 0.12)))
    f.ball('head', U(0, 0.06, 1.5), h * 0.2, '#2f2433', (1.3, 0.85, 0.8))
    for i in range(2):  # a snarl: folds across the snout
        f.rod('head', [[*(surface(face, U(x, 0.16 - i * 0.15 - abs(x) * 0.35, 1.1 + i * 0.12), 0.0)), h * 0.05] for x in (-0.28, 0.0, 0.28)], rgb(SKIN) * 0.55, 4)
    cap = lambda p: smax(grow(face, 0.024)(p) - 0.016 * crease(p[:, 0] * 70), U(0, 0.46, 0)[1] + 0.045 * zig(p[:, 0] * 50) + np.clip(p[:, 2] - U(0, 0, 0.1)[2], -0.3, 1) * 0.7 - p[:, 1], 0.01)
    f.soft('head', cap, paint(FUR, (rgb(FUR) * 0.65, blots(5, 14))), 330)
    for g, long in ((1, 1.0), (-1, 0.55)):
        ear = join(0.01, cone(U(g * 0.58, 0.62, -0.2), U(g * 1.0, 0.66 + 0.7 * long, -0.5), h * 0.32, h * 0.05))
        f.soft('head', cut(ear, cone(U(g * 0.62, 0.68, 0.12), U(g * 1.0, 0.64 + 0.6 * long, -0.18), h * 0.2, h * 0.03), 0.015), paint(rgb(FUR) * 0.85, ('#ff7fae', near(U(g * 0.72, 0.9, -0.05), h * 0.4))), 110, res=0.012)
    f.tufts('head', U(0, 0.75, -0.1), '#4b2f9c', 5, 0.17, 0.05, 1.1, (0, 0, -0.6), 3)
    return f


h0 = 0.31
