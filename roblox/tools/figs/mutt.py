# The zombie dog: runs on hands and feet. Its arms are the front legs, so Animate.luau can use the same ten joints.
from figure import *

FUR, SKIN, COLLAR = '#8a6fd0', '#a9d86a', '#ff4f6d'


def make():
    f = Fig('mutt', 4800, seed=3)
    f.bones(hip=0.6, knee=0.33, legx=0.17, chest=0.72, neck=(0.86, 0.62), armx=0.2, elbow=0.4, armz=0.42, bodyz=-0.42, jaw=(0.86, 0.72))
    spine = join(0.1, ell([0, 0.66, 0.32], [0.24, 0.27, 0.3]), cone([0, 0.68, 0.2], [0, 0.66, -0.4], 0.17, 0.15), ell([0, 0.62, -0.42], [0.2, 0.2, 0.2]), cone([0, 0.76, 0.42], [0, 0.94, 0.68], 0.17, 0.13))
    side = lambda p: crease(p[:, 2] * 2 * math.pi / 0.1) * step(-0.32, -0.24, p[:, 2]) * (1 - step(0.12, 0.2, p[:, 2])) * (1 - step(0.7, 0.78, p[:, 1]))
    body = lambda p: spine(p) + 0.012 - 0.026 * side(p)
    hole = lambda p: (np.hypot((p[:, 2] + 0.06) / 0.24, (p[:, 1] - 0.64) / 0.13) - 1 - 0.25 * zig(np.arctan2(p[:, 1] - 0.64, p[:, 2] + 0.06) * 7)) * 0.1  # skin gone from both flanks
    fur = pit(lambda p: grow(spine, 0.024)(p) - 0.018 * crease(p[:, 2] * 45 + p[:, 1] * 30), lambda p: np.maximum(hole(p), 0.03 - np.abs(p[:, 0])), body)
    f.soft('body', fur, paint(FUR, (rgb(FUR) * 0.65, blots(2, 9)), (rgb(FUR) * 0.7, low(0.42, 0.62)), (rgb(FUR) * 0.5, inside(hole, 0.03))), 760)
    f.soft('body', body, paint('#4a2548', (BONE, lambda V: step(0.35, 0.8, side(V)))), 320)
    for i in range(6):  # a mane of thorns along the back
        z = 0.5 - i * 0.18
        y = 0.99 - abs(i - 0.6) * 0.045
        f.spike('body', [0, y - 0.1, z], [0, y + 0.13 - i * 0.012, z - 0.17], 0.062, rgb(FUR) * 0.55)
    f.rod('body', [[0, 0.72, -0.56, 0.05], [0, 0.86, -0.74, 0.042], [0.04, 1.0, -0.8, 0.032], [0.1, 1.08, -0.74, 0.012]], BONE)  # the tail is only bone
    for i, (y, z) in enumerate(((0.8, -0.67), (0.92, -0.77))):
        f.ball('body', [0.01, y, z], 0.062, BONE)
    f.ring('body', [0, 0.84, 0.56], 0.17, 0.034, COLLAR, rx=0.95)
    f.ball('body', [0, 0.69, 0.69], 0.055, '#ffd23c')
    for k, g in KIDS:
        f.leg(k, (0.14, 0.085, 0.055), 'claw', 0.8, FUR, None)
        f.arm(k, (0.13, 0.085, 0.065), wrist=0.17, hand=0.075, skin=FUR, muscle=0.9, claws=0.0)
        x = f.at('fore' + k)[0]
        f.S = [q for q in f.S if not (q.joint == 'fore' + k and q.want == 560)]  # a paw on the ground in place of a hand
        paw = join(0.02, cone([x, 0.4, 0.42], [x, 0.1, 0.43], 0.078, 0.055), ell([x, 0.075, 0.49], [0.095, 0.07, 0.13]), *[ell([x + t * 0.055, 0.05, 0.59], [0.036, 0.045, 0.06]) for t in (-1, 0, 1)])
        f.soft('fore' + k, above(paw, 0.005), paint(skinned(FUR, 5), (rgb(FUR) * 0.6, low(0.06, 0.2))), 300, tag='limb')
        for t in (-1, 0, 1):
            f.spike('fore' + k, [x + t * 0.055, 0.05, 0.63], [x + t * 0.065, 0.01, 0.72], 0.022, NAIL)
    # the head: a long snout that opens wide, one ear torn
    C, h = [0, 1.02, 0.82], 0.27
    face, U = f.head(C, h, SKIN, wide=0.86, top=0.78, jaw=(0.56, 0.46), jawy=-0.3, jawh=0.34, out=0.75, chin=0.8, cheek=0.8, gaunt=0, brow=1.4, nose=None, ears=0, split=True, mouth=(-0.34, 0.5, 0.2), curl=0.16, teeth='saw', tooth_=1.25,
                     eyes=[[-0.4, 0.2, 0.74, 0.22], [0.4, 0.2, 0.74, 0.26]], more=lambda q, U: join(0.03, q, slab(U(0, -0.08, 1.0), [h0 * 0.42, h0 * 0.2, h0 * 0.42], [h0 * 0.52, h0 * 0.44], h0 * 0.12)))
    f.ball('head', U(0, 0.04, 1.42), h * 0.2, '#2f2433', (1.25, 0.85, 0.8))
    cap = lambda p: smax(grow(face, 0.022)(p) - 0.012 * crease(p[:, 0] * 70), np.maximum(U(0, 0.42, 0)[1] + 0.04 * zig(p[:, 0] * 50) + np.clip(p[:, 2] - U(0, 0, 0.1)[2], -0.3, 1) * 0.7 - p[:, 1], -9), 0.01)
    f.soft('head', cap, paint(FUR, (rgb(FUR) * 0.65, blots(5, 14))), 330)
    for g, long in ((1, 1.0), (-1, 0.55)):
        ear = join(0.01, cone(U(g * 0.6, 0.62, -0.2), U(g * 0.95, 0.62 + 0.75 * long, -0.35), h * 0.3, h * 0.07))
        f.soft('head', cut(ear, cone(U(g * 0.62, 0.66, 0.1), U(g * 0.95, 0.6 + 0.65 * long, -0.05), h * 0.18, h * 0.03), 0.015), paint(rgb(FUR) * 0.85, ('#e58aa8', near(U(g * 0.7, 0.85, 0.0), h * 0.36))), 110, res=0.012)
    return f


h0 = 0.27
