# The animals, sculpted. Each function gives { joint: [(shape, colour, weight)] } in metres, with the joints of tools/rigs.js.
import math
from sculpt import *

INK, CREAM = '#2c1a33', '#fff6e6'
SIDES = ((1, 'L'), (-1, 'R'))


def eyes(skull, x, y, r, white=None, look=0.0, shine=True):
    """Two eyes that sit in the skin, each with two little lights in it."""
    out = []
    for g in (1, -1):
        p = front(skull, g * x, y)
        n = out_of(skull, p)
        a = math.atan2(n[0], n[2])
        if white:
            w = r * 1.45
            out.append((egg(p - n * w * 0.35, (w, w * 1.12, w * 0.72), ry=a), white, 1.2))
            p = p + n * w * 0.3
        c = p - n * r * 0.2 - V3(g * look, 0, 0)
        e = egg(c, (r, r * 1.16, r * 0.62), ry=a)
        out.append((e, INK, 1.2))
        if shine:
            q = front(e, c[0] + r * 0.3, c[1] + r * 0.45)
            out.append((egg(q, (r * 0.33, r * 0.38, r * 0.16), ry=a), '#ffffff', 0.8))
            q = front(e, c[0] - r * 0.34, c[1] - r * 0.42)
            out.append((egg(q, (r * 0.16, r * 0.17, r * 0.1), ry=a), '#ffffff', 0.5))
    return out


def smile(skull, y, w, drop, r, colour, x0=0.0):
    pts = []
    for i in range(7):
        t = i / 3 - 1
        x = x0 + t * w
        pts.append(front(skull, x, y + drop * t * t))
    return (chain(pts, [r * (1 - 0.35 * abs(i / 3 - 1)) for i in range(7)], 0.002), colour, 0.9)


def dog():
    C, W, D, RED = '#e3a45a', CREAM, '#a5633a', '#e8432f'
    trunk = join(0.1, egg((0, 0.56, 0.24), (0.215, 0.235, 0.24)), egg((0, 0.555, -0.05), (0.19, 0.18, 0.28)), egg((0, 0.575, -0.3), (0.205, 0.205, 0.2)),
                 limb((0, 0.62, 0.3), (0, 0.8, 0.44), 0.17, 0.155), egg((0.14, 0.49, -0.31), (0.1, 0.16, 0.145)), egg((-0.14, 0.49, -0.31), (0.1, 0.16, 0.145)),
                 egg((0.145, 0.5, 0.28), (0.085, 0.15, 0.115)), egg((-0.145, 0.5, 0.28), (0.085, 0.15, 0.115)))
    n = (0, 0.85, 0.5)
    scarf = band(trunk, (0, 0.72, 0.385), n, 0.042, 0.026)
    flap = join(0.03, egg((0, 0.6, 0.5), (0.1, 0.075, 0.03), rx=-0.12), egg((0, 0.53, 0.505), (0.045, 0.06, 0.025), rx=-0.1))
    body = [(trunk, C), (patch(trunk, egg((0, 0.44, 0.42), (0.155, 0.2, 0.24)), 0.008), W), (patch(trunk, egg((0.05, 0.8, -0.16), (0.19, 0.17, 0.2)), 0.008), D),
            (patch(trunk, egg((-0.17, 0.62, -0.4), (0.08, 0.09, 0.09)), 0.008), D, 0.8), (scarf, RED), (flap, '#d93a28'), (egg((0.13, 0.735, 0.47), (0.045, 0.04, 0.04)), '#d93a28', 0.8)]
    skull = join(0.07, egg((0, 0.965, 0.52), (0.255, 0.235, 0.245)), egg((0.12, 0.865, 0.58), (0.13, 0.12, 0.14)), egg((-0.12, 0.865, 0.58), (0.13, 0.12, 0.14)),
                 bow([(0, 1.17, 0.54), (0.01, 1.26, 0.5), (0.05, 1.3, 0.45)], [0.05, 0.03, 0.008], 4), bow([(-0.03, 1.17, 0.52), (-0.06, 1.24, 0.49), (-0.1, 1.26, 0.45)], [0.045, 0.025, 0.008], 4))
    snout = join(0.05, egg((0, 0.86, 0.74), (0.12, 0.095, 0.15)), egg((0.055, 0.825, 0.79), (0.08, 0.07, 0.085)), egg((-0.055, 0.825, 0.79), (0.08, 0.07, 0.085)))
    chin = egg((0, 0.765, 0.76), (0.075, 0.045, 0.1))
    head = [(skull, C, 1.1), (patch(skull, egg((0, 1.06, 0.74), (0.045, 0.2, 0.2)), 0.007), W), (patch(skull, egg((0.135, 0.99, 0.7), (0.095, 0.11, 0.14)), 0.007), D), (snout, W, 1.1), (chin, '#7a2a3c', 0.8), (egg((0, 0.742, 0.75), (0.085, 0.04, 0.105)), W, 0.8),
            (join(0.02, egg((0.02, 0.765, 0.85), (0.05, 0.022, 0.07), rx=0.35), egg((0.022, 0.725, 0.9), (0.047, 0.04, 0.02), rx=-0.25)), '#ff7f9c', 1),
            (join(0.02, egg((0, 0.93, 0.885), (0.068, 0.042, 0.045)), egg((0, 0.9, 0.89), (0.035, 0.04, 0.035))), INK), (egg((0.022, 0.953, 0.92), (0.02, 0.01, 0.01)), '#ffffff', 0.5)]
    head += eyes(skull, 0.113, 0.985, 0.047)
    for g in (1, -1):
        p = front(skull, g * 0.115, 1.085)
        head.append((limb(p + V3(-0.03, 0.0 - g * 0.008, 0), p + V3(0.03, g * 0.008, 0), 0.014, 0.014), D if g < 0 else '#7d4526', 0.7))
    out = dict(body=body, head=head)
    for g, s in SIDES:
        ear = join(0.05, egg((g * 0.225, 1.06, 0.49), (0.075, 0.06, 0.085), rz=g * -0.5), egg((g * 0.285, 0.94, 0.5), (0.045, 0.135, 0.095), rz=g * 0.22), egg((g * 0.3, 0.855, 0.52), (0.04, 0.075, 0.07), rz=g * 0.1))
        out['ear' + s] = [(ear, D)]
    tail = bow([(0, 0.66, -0.44), (0, 0.76, -0.57), (0, 0.9, -0.62), (0, 1.02, -0.58)], [0.06, 0.056, 0.052, 0.03])
    out['tail'] = [(tail, C), (patch(tail, egg((0, 1.03, -0.58), (0.12, 0.13, 0.12)), 0.012), W)]
    for j, g, z in (('fl', 1, 0.3), ('fr', -1, 0.3), ('bl', 1, -0.32), ('br', -1, -0.32)):
        x = g * 0.165
        if z > 0:
            leg = join(0.05, limb((x, 0.44, z), (x, 0.13, z + 0.01), 0.088, 0.062), egg((x, 0.42, z - 0.005), (0.085, 0.11, 0.1)))
        else:
            leg = join(0.05, egg((x, 0.4, z + 0.01), (0.09, 0.135, 0.12)), limb((x, 0.33, z), (x, 0.2, z - 0.04), 0.08, 0.058), limb((x, 0.2, z - 0.04), (x, 0.09, z), 0.058, 0.06))
        out[j] = paw(leg, x, z, C, W)
    return out


def paw(leg, x, z, C, W, r=0.08, sock=0.13):
    foot = join(r * 0.3, egg((x, r * 0.7, z + r * 0.35), (r * 1.05, r * 0.72, r * 1.3)), *[egg((x + t * r * 0.62, r * 0.55, z + r * (1.42 - 0.18 * abs(t))), (r * 0.42, r * 0.5, r * 0.5)) for t in (-1, 0, 1)])
    out = [(leg, C), (foot, W, 1.25)]
    if sock:
        out.append((patch(leg, F(lambda p: p[..., 1] - sock - 0.012 * np.sin(np.arctan2(p[..., 0] - x, p[..., 2] - z) * 3), leg.lo - 0.02, leg.hi + 0.02), 0.009), W))
    return out


def cat():
    C, D, W, PINK = '#8d93b3', '#565b78', CREAM, '#ff9ac0'
    trunk = join(0.09, egg((0, 0.5, 0.24), (0.165, 0.18, 0.2)), egg((0, 0.49, -0.04), (0.155, 0.15, 0.27)), egg((0, 0.5, -0.27), (0.17, 0.175, 0.17)), limb((0, 0.56, 0.27), (0, 0.74, 0.39), 0.135, 0.12),
                 *[egg((g * 0.115, 0.42, -0.26), (0.08, 0.14, 0.13)) for g in (1, -1)], *[egg((g * 0.11, 0.43, 0.24), (0.07, 0.12, 0.095)) for g in (1, -1)])
    stripes = [(patch(trunk, egg((0, 0.74, z), (0.23, 0.26 - 0.02 * abs(i - 1), 0.034), rx=0.12 * (i - 1)), 0.007), D, 0.9) for i, z in enumerate((-0.31, -0.17, -0.03, 0.1))]
    body = [(trunk, C), *stripes, (patch(trunk, egg((0, 0.4, 0.36), (0.12, 0.18, 0.2)), 0.007), W), (band(trunk, (0, 0.645, 0.33), (0, 0.8, 0.55), 0.028, 0.022), '#ffc31f'),
            (join(0.01, egg((0, 0.56, 0.475), 0.045), ring((0, 0.56, 0.475), 0.045, 0.007, rx=1.57)), '#ffe27a'), (limb((0, 0.555, 0.515), (0, 0.53, 0.51), 0.01, 0.01), INK, 0.5)]
    skull = join(0.06, egg((0, 0.9, 0.46), (0.27, 0.225, 0.225)), *[egg((g * 0.14, 0.82, 0.52), (0.125, 0.105, 0.12)) for g in (1, -1)])
    snout = join(0.035, *[egg((g * 0.055, 0.795, 0.665), (0.072, 0.056, 0.055)) for g in (1, -1)], egg((0, 0.765, 0.64), (0.06, 0.05, 0.05)))
    head = [(skull, C, 1.15), (snout, W), (join(0.012, egg((0, 0.838, 0.715), (0.032, 0.018, 0.018)), egg((0, 0.823, 0.713), (0.014, 0.017, 0.016))), '#ff7f9c', 0.7)]
    head += [(patch(skull, egg((x, 1.09, 0.6), (0.024, 0.1 - abs(x) * 0.4, 0.2)), 0.007), D, 0.7) for x in (-0.085, 0, 0.085)]
    head += [(patch(skull, egg((g * 0.27, y, 0.52), (0.1, 0.02, 0.1), rz=g * 0.2), 0.007), D, 0.6) for g in (1, -1) for y in (0.87, 0.8)]
    head += eyes(skull, 0.12, 0.925, 0.05, '#fdf6d8', 0.004)
    for g in (1, -1):
        for y, a in ((0.812, 0.12), (0.785, -0.1)):
            head.append((limb((g * 0.1, y, 0.7), (g * 0.3, y + a * 0.35, 0.68), 0.0055, 0.003), '#ffffff', 0.4))
    out = dict(body=body, head=head)
    for g, s in SIDES:
        tip = (g * 0.2, 1.24, 0.42)
        ear = join(0.03, chain([(g * 0.165, 1.02, 0.43), (g * 0.185, 1.12, 0.425), tip], [0.085, 0.058, 0.014], 0.01), egg((g * 0.17, 1.03, 0.43), (0.085, 0.07, 0.05)))
        ear = both(0.02, ear, egg((g * 0.18, 1.1, 0.425), (0.14, 0.2, 0.048)))
        if g < 0:  # the ear that saw a fight
            ear = cut(0.012, ear, egg((-0.255, 1.15, 0.42), (0.05, 0.035, 0.1), rz=0.5))
        inner = patch(ear, egg((g * 0.18, 1.09, 0.49), (0.042, 0.09, 0.04), rz=g * -0.12), 0.005)
        out['ear' + s] = [(ear, C), (inner, PINK, 0.8)]
    tail = bow([(0, 0.56, -0.38), (0, 0.66, -0.52), (0, 0.84, -0.54), (0.02, 1.0, -0.49), (0.05, 1.12, -0.52)], [0.05, 0.048, 0.047, 0.046, 0.032])
    out['tail'] = [(tail, C, 1.2), (patch(tail, egg((0.05, 1.12, -0.52), (0.12, 0.11, 0.12)), 0.006), D), (band(tail, (0.0, 0.88, -0.54), (0, 1, 0.1), 0.026, 0.006), D), (band(tail, (0.0, 0.74, -0.545), (0, 1, 0), 0.026, 0.006), D)]
    for j, g, z in (('fl', 1, 0.26), ('fr', -1, 0.26), ('bl', 1, -0.26), ('br', -1, -0.26)):
        x = g * 0.125
        leg = join(0.04, limb((x, 0.37, z), (x, 0.1, z + 0.01), 0.07, 0.052), egg((x, 0.35, z), (0.07, 0.1, 0.085))) if z > 0 else join(0.04, egg((x, 0.33, z), (0.075, 0.12, 0.11)), limb((x, 0.27, z), (x, 0.17, z - 0.03), 0.066, 0.05), limb((x, 0.17, z - 0.03), (x, 0.08, z), 0.05, 0.052))
        out[j] = paw(leg, x, z, C, W, 0.068, 0.12)
    return out


def raccoon():
    C, D, W, BAG = '#8f8b9b', '#3b3546', '#f2eee6', '#e0a35c'
    trunk = join(0.1, egg((0, 0.47, 0.22), (0.195, 0.2, 0.21)), egg((0, 0.47, -0.12), (0.235, 0.215, 0.29)), limb((0, 0.55, 0.26), (0, 0.7, 0.38), 0.15, 0.13), *[egg((g * 0.14, 0.38, -0.25), (0.09, 0.14, 0.14)) for g in (1, -1)], *[egg((g * 0.13, 0.38, 0.25), (0.08, 0.12, 0.1)) for g in (1, -1)])
    straps = [(patch(trunk, brick((g * 0.115, 0.6, 0.12), (0.024, 0.4, 0.4), 0.004, rz=g * -0.12), 0.016, 0.012), '#e8432f') for g in (1, -1)]
    body = [(trunk, C), (patch(trunk, egg((0, 0.38, 0.36), (0.14, 0.19, 0.2)), 0.008), W), *straps, (brick((0, 0.78, -0.12), (0.145, 0.13, 0.125), 0.035), BAG),
            (join(0.02, brick((0, 0.905, -0.12), (0.15, 0.03, 0.13), 0.02), brick((0, 0.86, 0.0), (0.11, 0.05, 0.018), 0.012)), '#b9814a'), (egg((0, 0.835, 0.022), (0.02, 0.02, 0.012)), '#ffd23e', 0.6),
            (egg((0.05, 0.975, -0.11), (0.08, 0.075, 0.08)), '#e8432f'), (bow([(0.05, 1.04, -0.11), (0.055, 1.075, -0.11), (0.075, 1.1, -0.115)], [0.009, 0.008, 0.008], 3), '#6b4a3a', 0.5), (egg((0.095, 1.085, -0.105), (0.038, 0.01, 0.02), rz=0.35), '#5fbf4a', 0.6)]
    skull = join(0.07, egg((0, 0.86, 0.45), (0.27, 0.225, 0.23)), *[egg((g * 0.17, 0.8, 0.5), (0.14, 0.11, 0.12)) for g in (1, -1)], egg((0, 0.8, 0.62), (0.1, 0.09, 0.12)))
    mask = [(patch(skull, egg((g * 0.155, 0.865, 0.62), (0.135, 0.085, 0.2), rz=g * -0.35), 0.008), D) for g in (1, -1)]
    brows = [(patch(skull, egg((g * 0.15, 0.985, 0.62), (0.115, 0.042, 0.2), rz=g * -0.28), 0.012), W, 0.9) for g in (1, -1)]
    snout = join(0.04, egg((0, 0.79, 0.69), (0.095, 0.072, 0.13)), *[egg((g * 0.045, 0.77, 0.73), (0.062, 0.053, 0.07)) for g in (1, -1)])
    head = [(skull, C, 1.1), *mask, *brows, (patch(skull, egg((0, 0.98, 0.66), (0.03, 0.17, 0.15)), 0.009), D, 0.8), (snout, W), (egg((0, 0.832, 0.812), (0.05, 0.038, 0.034)), INK), (egg((0.016, 0.85, 0.838), (0.014, 0.008, 0.008)), '#ffffff', 0.4), *eyes(skull, 0.125, 0.875, 0.047), smile(snout, 0.752, 0.035, 0.014, 0.007, D)]
    for g in (1, -1):
        ear = join(0.03, egg((g * 0.215, 1.05, 0.41), (0.085, 0.085, 0.045), rz=g * -0.3), egg((g * 0.19, 1.0, 0.42), (0.07, 0.06, 0.045)))
        head += [(ear, D), (patch(ear, egg((g * 0.215, 1.05, 0.47), (0.052, 0.054, 0.05), rz=g * -0.3), 0.006), W, 0.8)]
    tail = bow([(0, 0.48, -0.36), (0, 0.55, -0.54), (0, 0.72, -0.68), (0, 0.92, -0.74), (0, 1.06, -0.72)], [0.09, 0.115, 0.13, 0.115, 0.045])
    path = [(0, 0.505, -0.44), (0, 0.6, -0.6), (0, 0.75, -0.7), (0, 0.9, -0.735)]
    dirs = [(0, 0.35, -0.9), (0, 0.72, -0.7), (0, 0.9, -0.43), (0, 1, -0.1)]
    out = dict(body=body, head=head, tail=[(tail, C, 1.2), *[(band(tail, c, n, 0.034, 0.009), D) for c, n in zip(path[1:3], dirs[1:3])], (patch(tail, F(lambda p: 0.93 - p[..., 1], tail.lo - 0.02, tail.hi + 0.02), 0.009), D)])
    for j, g, z in (('fl', 1, 0.26), ('fr', -1, 0.26), ('bl', 1, -0.26), ('br', -1, -0.26)):
        x = g * 0.155
        leg = join(0.04, limb((x, 0.34, z), (x, 0.09, z + 0.01), 0.08, 0.06), egg((x, 0.33, z), (0.085, 0.09, 0.1 if z > 0 else 0.12)))
        out[j] = paw(leg, x, z, D, D, 0.074, 0)
    return out


def hedgehog():
    S, F_, CONE = '#6b4a3a', '#f0cfa8', '#ff8a1f'
    coat = join(0.05, egg((0, 0.47, -0.06), (0.36, 0.335, 0.4)), egg((0, 0.56, 0.12), (0.29, 0.25, 0.27)))
    tum = join(0.06, egg((0, 0.31, 0.04), (0.3, 0.2, 0.36)), egg((0, 0.33, 0.3), (0.2, 0.17, 0.16)))
    body = [(coat, S), (tum, F_)]
    # quills lie back in rows, short in front and long behind, each bent a little
    gold, tris = math.pi * (3 - math.sqrt(5)), []
    core = V3(0, 0.42, -0.02)
    for i in range(120):
        y = 1 - (i + 0.5) / 60
        r = math.sqrt(max(0, 1 - y * y))
        d = V3(r * math.cos(i * gold), y, r * math.sin(i * gold))
        if d[1] < -0.22 or d[2] > 0.62 or (d[2] > 0.35 and d[1] < 0.35):
            continue
        t = np.linspace(0.1, 0.7, 200)
        p = core + d * t[int(np.argmax(coat(core + d * t[:, None]) > 0))]
        n = out_of(coat, p)
        a = n * 0.85 + V3(0, 0.12, -0.5)
        a /= np.linalg.norm(a)
        l = 0.17 + 0.05 * (d[2] < 0) + 0.03 * ((i * 7) % 3 - 1)
        tris.append(quill(p - n * 0.03, a, n, l, 0.052, ('#8a6450', '#543a2d', '#76523f')[i % 3]))
    skull = join(0.07, egg((0, 0.44, 0.4), (0.215, 0.2, 0.2)), limb((0, 0.4, 0.5), (0, 0.4, 0.68), 0.13, 0.055), *[egg((g * 0.1, 0.38, 0.5), (0.1, 0.09, 0.1)) for g in (1, -1)])
    fringe = [quill(front(skull, x, 0.585 - abs(x) * 0.35) - V3(0, 0, 0.05), V3(x * 1.6, 0.75, 0.42) / np.linalg.norm(V3(x * 1.6, 0.75, 0.42)), V3(0, 0, 1), 0.13, 0.045, ('#8a6450', '#543a2d')[i % 2]) for i, x in enumerate((-0.17, -0.12, -0.06, 0.06, 0.12, 0.17))]
    hat = join(0.02, limb((0, 0.7, 0.33), (0, 0.98, 0.3), 0.115, 0.035), brick((0, 0.665, 0.335), (0.16, 0.022, 0.16), 0.02, rx=-0.1))
    head = [(skull, F_, 1.1), (egg((0, 0.425, 0.745), (0.052, 0.046, 0.044)), INK), (egg((0.018, 0.446, 0.775), (0.015, 0.009, 0.009)), '#ffffff', 0.4), *eyes(skull, 0.1, 0.5, 0.045), smile(skull, 0.335, 0.045, 0.02, 0.008, '#8a5a4a'),
            *[(patch(skull, egg((g * 0.155, 0.4, 0.56), (0.05, 0.035, 0.08)), 0.005), '#ffab8f', 0.7) for g in (1, -1)], (hat, CONE), (band(hat, (0, 0.825, 0.317), (0, 1, -0.107), 0.034, 0.008), CREAM)]
    for g in (1, -1):
        ear = egg((g * 0.185, 0.6, 0.4), (0.075, 0.08, 0.04), rz=g * -0.35, ry=g * 0.3)
        head += [(ear, '#d9a984'), (patch(ear, egg((g * 0.19, 0.6, 0.445), (0.045, 0.048, 0.04)), 0.005), '#ffab8f', 0.7)]
    out = dict(body=body, head=head, tail=[(egg((0, 0.34, -0.47), (0.05, 0.045, 0.07)), F_)], extra=dict(body=tris, head=fringe))
    for j, g, z in (('fl', 1, 0.2), ('fr', -1, 0.2), ('bl', 1, -0.2), ('br', -1, -0.2)):
        x = g * 0.17
        out[j] = paw(join(0.03, limb((x, 0.24, z), (x, 0.08, z), 0.08, 0.065)), x, z, F_, F_, 0.07, 0)
    return out


def quill(p, a, n, l, r, col, sides=5):
    """A bent spike: 3 rings and a tip. Returns V, N, T, C."""
    t = np.cross(a, V3(0.31, 0.2, 0.93))
    t /= np.linalg.norm(t)
    b = np.cross(a, t)
    c = np.array([int(col[i:i + 2], 16) for i in (1, 3, 5)], float)
    V, N, C, T = [], [], [], []
    for k, (h, w, s) in enumerate(((0, 1, 0.75), (0.5, 0.62, 1), (1, 0.0, 1.45))):
        m = p + a * l * h + V3(0, 0.0, -0.03) * h * h
        for i in range(sides):
            q = i / sides * math.tau
            o = t * math.cos(q) + b * math.sin(q)
            V.append(m + o * r * w), N.append(o + a * 0.25), C.append(np.minimum(255, c * s))
            if k < 2:
                u, v = k * sides + i, k * sides + (i + 1) % sides
                T.append((u, v, u + sides))
                if k < 1:
                    T.append((v, v + sides, u + sides))
    return np.array(V), np.array(N), np.array(T), np.array(C)


def tortoise():
    G, S, Y, L = '#93c45c', '#2f7f6c', '#ffd23e', '#74cda6'
    dome = join(0.06, egg((0, 0.33, 0), (0.46, 0.45, 0.52)), egg((0, 0.33, 0), (0.49, 0.2, 0.55)))
    dome = cut(0.03, dome, brick((0, 0.02, 0), (0.7, 0.24, 0.7), 0.01))
    rim = join(0.02, *[ring((0, 0.3, 0), 0.475, 0.052, rx=math.pi / 2, sy=1.13)], *[egg((0.49 * math.sin(a), 0.3, 0.55 * math.cos(a)), (0.07, 0.057, 0.07)) for a in np.arange(12) * math.tau / 12 + 0.26])
    # raised plates: one on top, six around it, with a groove between them
    plates = []
    mids = [V3(0, 0.8, 0)] + [V3(0.33 * math.sin(a), 0.6, 0.38 * math.cos(a)) for a in np.arange(6) * math.tau / 6 + math.pi / 6]
    core = V3(0, 0.33, 0)
    dirs = np.array([(m - core) / np.linalg.norm(m - core) for m in mids])
    for i in range(7):
        def cell(p, i=i):
            q = (p - core) / np.maximum(np.linalg.norm(p - core, axis=-1, keepdims=True), 1e-6)
            d = q @ dirs.T
            rest = np.max(np.delete(d, i, -1), -1)
            return np.maximum((rest - d[..., i]) * 0.42 + 0.02, 0.43 - p[..., 1]) + (0.02 if i == 0 else 0)
        plates.append((patch(dome, F(cell, dome.lo - 0.05, dome.hi + 0.05), 0.024, 0.03), Y if i == 0 else L, 1.25))
    body = [(dome, S), *plates, (rim, Y), (egg((0, 0.24, 0), (0.42, 0.09, 0.48)), '#e9d49a', 0.7)]
    skull = join(0.05, egg((0, 0.585, 0.7), (0.19, 0.18, 0.18)), *[egg((g * 0.08, 0.53, 0.77), (0.11, 0.085, 0.1)) for g in (1, -1)], limb((0, 0.36, 0.42), (0, 0.5, 0.62), 0.12, 0.11))
    head = [(skull, G, 1.3), *eyes(skull, 0.105, 0.635, 0.047, '#ffffff', 0.004), smile(skull, 0.488, 0.09, 0.025, 0.009, '#4f7431'), *[(egg(front(skull, g * 0.025, 0.565), (0.009, 0.007, 0.006)), '#4f7431', 0.4) for g in (1, -1)], *[(patch(skull, egg((g * 0.16, 0.535, 0.78), (0.045, 0.03, 0.08)), 0.005), '#ffb08a', 0.6) for g in (1, -1)]]
    out = dict(body=body, head=head, tail=[(bow([(0, 0.27, -0.46), (0, 0.26, -0.62), (0, 0.29, -0.72)], [0.06, 0.04, 0.012], 5), G)])
    for j, g, z in (('fl', 1, 0.28), ('fr', -1, 0.28), ('bl', 1, -0.28), ('br', -1, -0.28)):
        x = g * 0.28
        leg = limb((x * 0.93, 0.24, z), (x, 0.09, z + 0.02), 0.115, 0.1)
        foot = egg((x, 0.06, z + 0.03), (0.115, 0.062, 0.125))
        out[j] = [(join(0.04, leg, foot), G, 1.5), *[(egg((x + t * 0.055, 0.035, z + 0.145 - abs(t) * 0.015), (0.024, 0.026, 0.026)), CREAM, 0.6) for t in (-1, 0, 1)]]
    return out


def duck():
    Y, O, R = '#ffd23e', '#ff8a1f', '#e8432f'
    trunk = join(0.12, egg((0, 0.43, 0.0), (0.285, 0.245, 0.31)), egg((0, 0.5, 0.14), (0.21, 0.2, 0.2)), limb((0, 0.5, -0.2), (0, 0.62, -0.4), 0.13, 0.035))
    body = [(trunk, Y, 1.2), (patch(trunk, egg((0, 0.4, 0.3), (0.17, 0.2, 0.2)), 0.007), '#ffe587')]
    skull = join(0.06, egg((0, 0.84, 0.15), (0.24, 0.235, 0.235)), *[egg((g * 0.12, 0.78, 0.22), (0.12, 0.11, 0.12)) for g in (1, -1)], limb((0, 0.56, 0.1), (0, 0.72, 0.13), 0.16, 0.16),
                 *[bow([(x * 0.3, 1.04, 0.13), (x * 0.8, 1.13, 0.1), (x * 1.6, 1.19, 0.05 + abs(x))], [0.035, 0.026, 0.01], 4) for x in (-0.05, 0.004, 0.055)])
    beak = join(0.03, egg((0, 0.8, 0.41), (0.125, 0.04, 0.11), rx=0.12), egg((0, 0.835, 0.36), (0.07, 0.05, 0.06)), egg((0, 0.79, 0.49), (0.075, 0.03, 0.05)))
    head = [(skull, Y, 1.3), (beak, O, 1.2), (egg((0, 0.755, 0.39), (0.095, 0.03, 0.095), rx=0.2), '#e06f12'), *[(egg((g * 0.03, 0.852, 0.41), (0.011, 0.007, 0.012)), '#b8520a', 0.4) for g in (1, -1)], *eyes(skull, 0.108, 0.905, 0.05), *[(patch(skull, egg((g * 0.17, 0.81, 0.33), (0.045, 0.03, 0.1)), 0.005), '#ffab4a', 0.7) for g in (1, -1)]]
    out = dict(body=body, head=head)
    for g, s in SIDES:
        w = join(0.05, egg((g * 0.275, 0.47, 0.02), (0.055, 0.13, 0.17), rz=g * 0.12), *[limb((g * 0.29, 0.45 - i * 0.05, -0.04), (g * 0.3, 0.5 - i * 0.07, -0.2 + i * 0.045), 0.05, 0.032) for i in range(3)])
        out['wing' + s] = [(w, '#ffbf2a')]
        j, x = 'fl' if g > 0 else 'fr', g * 0.12
        boot = join(0.04, limb((x, 0.09, 0), (x, 0.17, 0), 0.085, 0.085), egg((x, 0.07, 0.09), (0.09, 0.07, 0.12)))
        boot = cut(0.01, boot, brick((x, 0.25, 0), (0.2, 0.065, 0.2), 0.005))
        out[j] = [(limb((x, 0.16, 0), (x, 0.32, 0), 0.045, 0.05), O), (boot, R, 1.6), (ring((x, 0.178, 0), 0.075, 0.018, rx=math.pi / 2), '#ffe27a'), (both(0.01, grow(boot, 0.012), brick((x, 0.0, 0.05), (0.2, 0.028, 0.3), 0.004)), '#8f2320')]
    out['tail'] = [(join(0.03, *[bow([(x, 0.5, -0.27), (x * 1.5, 0.6, -0.4 + abs(x)), (x * 1.8, 0.68 - abs(x), -0.43 + abs(x))], [0.08, 0.055, 0.02], 4) for x in (-0.04, 0, 0.04)]), Y)]
    return out


SHAPES = dict(dog=dog, cat=cat, raccoon=raccoon, hedgehog=hedgehog, tortoise=tortoise, duck=duck)
SCALE = dict(dog=2.7, cat=2.6, raccoon=2.6, hedgehog=2.9, tortoise=2.7, duck=2.8)
