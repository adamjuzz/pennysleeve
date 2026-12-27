# Weapons, icons and other hard things, sculpted from scratch. Same rules as tools/toys.py.
import math
from sculpt import *
from buddies import eyes, smile, INK, CREAM, SIDES
from toys import flower, star, wheel, TAU

STEEL, CHROME = '#c9ced8', '#dfe3ea'


def other(q):
    """The same piece on the other side."""
    v, n, t, c = q
    return v * V3(-1, 1, 1), n * V3(-1, 1, 1), t[:, ::-1], c


def move(q, x=0, y=0, z=0):
    return (q[0] + V3(x, y, z), *q[1:])


def mower():
    RED, Y, GREEN = '#e8432f', '#ffc31f', '#4fae5a'
    deck = join(0.06, brick((0, 0.3, -0.32), (0.33, 0.09, 0.2), 0.06), brick((0.5, 0.24, 0.02), (0.14, 0.085, 0.19), 0.04, rz=-0.12))
    shell = [spin([(0.565, 0.17), (0.56, 0.28), (0.53, 0.345), (0.47, 0.385), (0.36, 0.415), (0.2, 0.43)], 36, RED, limit=1.2), spin([(0.54, 0.125), (0.585, 0.13), (0.592, 0.16), (0.585, 0.19), (0.56, 0.2)], 36, Y, limit=1.0)]
    shell = [(v * V3(1, 1, 1.1) + V3(0, 0, 0.05), n, t, c) for v, n, t, c in shell]
    tank = join(0.03, brick((0.25, 0.53, 0.12), (0.075, 0.075, 0.13), 0.035), puck((0.25, 0.61, 0.12), 0.035, 0.02, 0.01, 1))
    box_ = join(0.02, brick((0, 0.45, -0.72), (0.31, 0.2, 0.24), 0.08), brick((0, 0.52, -0.5), (0.2, 0.08, 0.1), 0.03))
    body = [(deck, RED), (tank, Y), (brick((0, 0.655, -0.72), (0.335, 0.045, 0.265), 0.03), '#33283c'), (box_, GREEN, 0.8), (join(0.05, *[egg((x, 0.69, z), (0.12, 0.045, 0.1)) for x, z in ((-0.17, -0.7), (0, -0.78), (0.15, -0.68), (0.02, -0.62))]), '#7cc94a', 0.8),
            (join(0.02, limb((-0.22, 0.5, 0.16), (-0.33, 0.5, 0.2), 0.035, 0.035), limb((-0.33, 0.5, 0.17), (-0.33, 0.5, 0.36), 0.052, 0.045)), STEEL, 0.8)]
    extra = [*shell, spin([(0.3, 0.4), (0.29, 0.45), (0.22, 0.47)], 24, '#4b3b57', at=(0, 0, 0.08)), spin([(0.2, 0.46), (0.2, 0.67)], 16, '#33283c', at=(0, 0, 0.08)),
             *[spin([(0.22, y - 0.014), (0.27, y - 0.012), (0.27, y + 0.012), (0.22, y + 0.014)], 22, CHROME, at=(0, 0, 0.08), limit=0.9) for y in (0.5, 0.55, 0.6)]]
    for g in (1, -1):
        bar = [(g * 0.3, 0.36, -0.36), (g * 0.29, 0.52, -0.5), (g * 0.28, 0.82, -0.77), (g * 0.27, 1.05, -0.97), (g * 0.25, 1.12, -1.02), (g * 0.2, 1.14, -1.035)]
        extra += [tube(bar, 0.032, '#d5d3dd', 9), move(spin([(0, -0.05), (0.05, -0.05), (0.055, 0), (0.05, 0.05), (0, 0.05)], 10, Y, axis='x'), g * 0.285, 0.62, -0.59)]
    extra += [tube([(-0.29, 1.12, -1.02), (-0.2, 1.14, -1.035), (0, 1.145, -1.04), (0.2, 1.14, -1.035), (0.29, 1.12, -1.02)], [0.04, 0.047, 0.047, 0.047, 0.04], '#33283c', 12), tube([(-0.26, 1.03, -0.93), (-0.12, 1.06, -0.93), (0.12, 1.06, -0.93), (0.26, 1.03, -0.93)], 0.017, Y, 7)]
    for i in range(7):
        x, z, a = -0.21 + i * 0.07, -0.72 + (i % 3 - 1) * 0.09, i * 2.1
        extra.append(blade([(x, 0.66, z), (x + math.sin(a) * 0.02, 0.78, z + math.cos(a) * 0.02), (x + math.sin(a) * 0.08, 0.87 + 0.03 * (i % 2), z + math.cos(a) * 0.08)], [0.03, 0.028, 0.003], '#9be05a', 0.012, 0.1))
    fan = [spin([(0.17, 0.655), (0.205, 0.66), (0.205, 0.7), (0.18, 0.715), (0, 0.72)], 24, RED, at=(0, 0, 0.08)), spin([(0.05, 0.72), (0.045, 0.75), (0, 0.765)], 10, Y, at=(0, 0, 0.08))]
    for i in range(8):
        a = i * TAU / 8
        fan.append(blade([(math.sin(a) * r, 0.735, 0.08 + math.cos(a) * r) for r in (0.03, 0.1, 0.165, 0.185)], [0.012, 0.034, 0.036, 0.015], CREAM, 0.02, 0.0, 0.9))
    out = dict(body=body, extra=dict(body=extra, fan=fan, front=[], back=[]))
    for j, z, r, x in (('front', 0.44, 0.17, 0.52), ('back', -0.4, 0.23, 0.5)):
        knob = lambda k, a, r=r: ((0.055 * r * (1 if ((a / TAU * 9 + (0 if k < 3 else 0.5)) % 1) < 0.5 else -1), 0) if 1 <= k <= 4 else (0, 0))
        w = [spin([(r * 0.55, -0.065), (r * 0.92, -0.065), (r, -0.03), (r, 0.03), (r * 0.92, 0.065), (r * 0.7, 0.07), (r * 0.62, 0.05)], 36, '#2f2638', axis='x', wave=knob, limit=0.5),
             spin([(r * 0.64, 0.05), (r * 0.6, 0.078), (r * 0.52, 0.07), (r * 0.46, 0.045), (0, 0.045)], 16, CREAM, axis='x', limit=0.8), spin([(r * 0.2, 0.05), (r * 0.18, 0.085), (0, 0.095)], 8, Y, axis='x', limit=0.9)]
        w += [tube([(0.062, math.cos(a) * q, math.sin(a) * q) for q in (r * 0.15, r * 0.52)], [r * 0.1, r * 0.075], RED, 5) for a in np.arange(5) * TAU / 5]
        for g in (1, -1):
            out['extra'][j] += [move(q if g > 0 else other(q), g * x, r, z) for q in w]
    out['extra']['blade'] = [blade([(x, 0.08, 0.05) for x in (-0.6, -0.5, -0.1, 0.1, 0.5, 0.6)], [0.035, 0.06, 0.045, 0.045, 0.06, 0.035], '#e8edf5', 0.02, 0.05, 0.85)]
    return out


def boombox():
    RED, DARK, Y, C = '#e8432f', '#33283c', '#ffc31f', '#4bd5f0'
    case = brick((0, 0.45, 0), (0.75, 0.39, 0.21), 0.12)
    face = patch(case, brick((0, 0.395, 0.3), (0.695, 0.275, 0.2), 0.09), 0.014, 0.014)
    body = [(case, RED, 1.2), (band(case, (0, 0.735, 0), (0, 1, 0), 0.04, 0.012), CREAM), (face, DARK), (brick((0, 0.45, 0.225), (0.185, 0.125, 0.02), 0.018), '#fff0cf', 0.8), (brick((0, 0.45, 0.243), (0.13, 0.055, 0.01), 0.009), '#5b4a6b', 0.6),
            (bow([(-0.62, 0.82, 0), (-0.62, 0.98, 0), (-0.52, 1.07, 0), (0, 1.09, 0), (0.52, 1.07, 0), (0.62, 0.98, 0), (0.62, 0.82, 0)], [0.042, 0.042, 0.045, 0.058, 0.045, 0.042, 0.042], 5), DARK, 1.3)]
    body += [(brick((g * 0.55, 0.035, 0), (0.09, 0.035, 0.15), 0.02), INK, 0.5) for g in (1, -1)]
    body += [(brick((-0.14 + i * 0.07, 0.205, 0.235), (0.028, 0.025, 0.024), 0.01), c, 0.5) for i, c in enumerate((C, Y, '#9be05a', '#ff8fc0', CREAM))]
    extra = [tube([(0.45, 0.8, -0.13), (0.6, 1.1, -0.14), (0.62, 1.14, -0.14), (0.75, 1.5, -0.15)], [0.02, 0.02, 0.012, 0.01], '#d5d3dd', 8), spin([(0, -0.03), (0.026, -0.018), (0.033, 0), (0.026, 0.018), (0, 0.03)], 10, '#d5d3dd', at=(0.755, 1.52, -0.15), limit=1.5)]
    for g in (1, -1):
        extra += [spin([(0.285, 0.0), (0.29, 0.03), (0.265, 0.055), (0.235, 0.045), (0.222, 0.0)], 32, '#d3d8e2', at=(g * 0.46, 0.4, 0.215), axis='z', limit=1.2), spin([(0.068, 0), (0.062, 0.05), (0.05, 0.06)], 16, STEEL, at=(g * 0.62, 0.82, 0)),
                  spin([(0.052, 0), (0.05, 0.02), (0.02, 0.022), (0, 0.012)], 12, CREAM, at=(g * 0.082, 0.45, 0.25), axis='z')]
        extra += [spin([(0.018, 0), (0.014, 0.012), (0, 0.014)], 6, '#8a90a0', at=(g * 0.46 + math.cos(a) * 0.255, 0.4 + math.sin(a) * 0.255, 0.262), axis='z') for a in np.arange(4) * TAU / 4 + TAU / 8]
    extra += [spin([(0.054, 0), (0.054, 0.045), (0.045, 0.057), (0, 0.06)], 16, Y if i % 2 else C, at=(-0.27 + i * 0.18, 0.825, 0.05), limit=0.8) for i in range(4)]
    cones = []
    for g in (1, -1):
        cones += [spin([(0.228, 0.03), (0.205, 0.04), (0.19, 0.02), (0.1, -0.005), (0.09, -0.01)], 26, '#4b3b57', at=(g * 0.46, 0.4, 0.225), axis='z', limit=0.7), spin([(0.1, -0.02), (0.095, 0.02), (0.07, 0.052), (0.035, 0.068), (0, 0.072)], 20, Y, at=(g * 0.46, 0.4, 0.225), axis='z', limit=1.2)]
    return dict(body=body, extra=dict(body=extra, cones=cones))


def vacuum():
    T, Y, D = '#2fa58c', '#ffc31f', '#33283c'
    pot = join(0.08, egg((0, 0.5, 0), (0.5, 0.385, 0.6)), brick((0, 0.36, 0.0), (0.42, 0.14, 0.5), 0.12), limb((0, 0.44, 0.45), (0, 0.42, 0.56), 0.18, 0.17))
    body = [(pot, T, 1.4), (band(pot, (0, 0.46, 0), (0, 1, 0), 0.036, 0.02), CREAM), (join(0.02, limb((0, 0.86, 0.16), (0, 1.02, 0.02), 0.045, 0.045), limb((0, 1.02, 0.02), (0, 1.03, -0.24), 0.045, 0.045), limb((0, 1.03, -0.24), (0, 0.86, -0.32), 0.045, 0.045)), D), *eyes(pot, 0.2, 0.68, 0.055, '#ffffff', 0.0)]
    extra = []
    for g in (1, -1):
        extra += wheel(g * 0.5, 0.24, -0.2, 0.24, 0.07, g, INK, Y, 22) + wheel(g * 0.36, 0.12, 0.4, 0.12, 0.05, g, INK, STEEL, 14)
    c0 = V3(0, 1.02, -0.62)  # a bag with pleats
    sack = join(0.1, egg(c0, (0.4, 0.47, 0.4)), limb((0, 0.72, -0.4), (0, 0.86, -0.5), 0.15, 0.2))
    pleat = F(lambda p: sack(p) + 0.022 * (0.5 - 0.5 * np.cos(np.arctan2(p[..., 0], p[..., 2] - c0[2]) * 10)) * np.clip(np.hypot(p[..., 0], p[..., 2] - c0[2]) * 5 - 0.5, 0, 1), sack.lo, sack.hi)
    bag = [(pleat, '#ff8a4c', 1.4), (band(sack, (0, 0.8, -0.46), (0, 0.8, -0.55), 0.035, 0.02), CREAM), (brick((0, 1.05, -1.03), (0.16, 0.11, 0.025), 0.02, rx=0.08), CREAM, 0.7), (join(0.02, puck((0, 1.49, -0.62), 0.08, 0.03, 0.02, 1), limb((0, 1.5, -0.62), (0, 1.55, -0.62), 0.045, 0.03)), D, 0.6)]
    mouth = [spin([(0.13, -0.045), (0.19, -0.02), (0.205, 0), (0.19, 0.02), (0.13, 0.045)], 20, '#4b3b57' if i % 2 else '#6b5a7a', at=(0, 0.42 - i * 0.015, 0.56 + i * 0.075), axis='z', limit=1.2) for i in range(5)]
    for v, n, t, c in (spin([(0.15, 0), (0.18, 0.06), (0.27, 0.2), (0.4, 0.36), (0.455, 0.44), (0.47, 0.455), (0.46, 0.475), (0.435, 0.47)], 32, Y, limit=0.8, axis='z'), spin([(0.44, 0.47), (0.36, 0.33), (0.2, 0.2), (0, 0.14)], 28, '#4a3a5a', limit=1.0, axis='z')):
        s = V3(1, 0.75, 1)
        n = n / s
        mouth.append((v * s + V3(0, 0.36, 0.84), n / np.linalg.norm(n, axis=1, keepdims=True), t, c))
    for a in (np.arange(9) / 8 - 0.5) * 2:  # a soft brush along the lower lip
        mouth.append(tube([(math.sin(a) * 0.44, 0.36 - math.cos(a) * 0.33, 1.28), (math.sin(a) * 0.46, 0.36 - math.cos(a) * 0.355, 1.36)], [0.035, 0.018], CREAM, 6))
    return dict(body=body, bag=bag, extra=dict(body=extra, mouth=mouth))


def gnome():
    B, SKIN, RED = '#4d8fd6', '#f3c096', '#e8432f'
    coat = cut(0.04, join(0.06, egg((0, 0.45, 0), (0.41, 0.36, 0.37)), egg((0, 0.7, 0), (0.28, 0.24, 0.26))), brick((0, 0.02, 0), (1, 0.1, 1), 0.01))
    face = egg((0, 0.95, 0.03), (0.265, 0.24, 0.25))
    beard = join(0.06, egg((0, 0.79, 0.2), (0.23, 0.17, 0.13)), egg((0, 0.62, 0.27), (0.15, 0.17, 0.1)), egg((0, 0.48, 0.32), (0.07, 0.1, 0.055)), *[egg((g * 0.2, 0.88, 0.12), (0.08, 0.14, 0.1)) for g in (1, -1)], *[egg((g * 0.12, 0.66, 0.26), (0.1, 0.13, 0.08), rz=g * 0.3) for g in (1, -1)])
    tash = join(0.03, *[bow([(g * 0.02, 0.875, 0.31), (g * 0.12, 0.86, 0.32), (g * 0.21, 0.89, 0.27)], [0.05, 0.045, 0.014], 4) for g in (1, -1)])
    hat = join(0.05, bow([(0, 1.13, 0.0), (0, 1.35, -0.01), (0.015, 1.58, -0.05), (0.05, 1.76, -0.14)], [0.275, 0.18, 0.085, 0.035], 6), egg((0, 1.12, 0.0), (0.32, 0.055, 0.31), rx=-0.12))
    skins = [(coat, B, 1.2), (band(coat, (0, 0.43, 0), (0, 1, 0), 0.036, 0.02), INK), (brick((0, 0.43, 0.392), (0.075, 0.062, 0.022), 0.02), '#ffc31f', 0.7), (face, SKIN), (beard, '#ffffff', 1.2), (tash, '#f3f3f8'), (egg((0, 0.935, 0.31), (0.07, 0.062, 0.062)), '#f09a86'), (hat, RED, 1.2)]
    skins += eyes(face, 0.1, 1.0, 0.036)
    for g in (1, -1):
        skins += [(limb((g * 0.25, 0.76, 0), (g * 0.45, 0.56, 0.06), 0.1, 0.085), B, 0.9), (egg((g * 0.49, 0.5, 0.08), (0.088, 0.09, 0.09)), SKIN, 0.8), (limb((g * 0.445, 0.565, 0.06), (g * 0.455, 0.55, 0.063), 0.096, 0.096), '#ffffff', 0.6), (join(0.03, egg((g * 0.17, 0.09, 0.1), (0.15, 0.09, 0.22)), egg((g * 0.18, 0.13, 0.28), (0.07, 0.06, 0.06))), '#6b4030')]
    return {None: skins}


def boxgloves():
    skins, R = [], '#e8432f'
    for g in (1, -1):
        x = g * 0.38
        fist = join(0.09, egg((x, 0.72, 0.02), (0.31, 0.32, 0.32)), egg((x, 0.82, 0.14), (0.29, 0.22, 0.25)), limb((x, 0.42, -0.02), (x, 0.55, 0), 0.21, 0.24))
        thumb = bow([(g * 0.13, 0.5, 0.12), (g * 0.08, 0.66, 0.24), (g * 0.14, 0.82, 0.32)], [0.1, 0.115, 0.095], 4)
        cuff = cut(0.04, limb((x, 0.12, 0), (x, 0.34, 0), 0.215, 0.215), brick((x, -0.06, 0), (0.5, 0.08, 0.5), 0.01))
        skins += [(fist, R, 1.4), (thumb, '#d8351f'), (cuff, CREAM), (ring((x, 0.34, 0), 0.215, 0.04, rx=TAU / 4), '#ffc31f')]
    return {None: skins}


def wellies():
    skins, G = [], '#3fa66a'
    for g in (1, -1):
        x = g * 0.27
        boot = join(0.1, limb((x, 0.2, -0.1), (x, 0.82, -0.1), 0.19, 0.215), egg((x, 0.17, 0.16), (0.205, 0.16, 0.28)))
        boot = cut(0.03, cut(0.03, boot, brick((x, -0.1, 0), (0.6, 0.12, 0.8), 0.01)), brick((x, 1.05, -0.1), (0.5, 0.21, 0.5), 0.01))
        skins += [(boot, G, 1.5), (patch(boot, F(lambda p: p[..., 1] - 0.085, boot.lo - 0.05, boot.hi + 0.05), 0.026, 0.02), '#2c1a33'), (ring((x, 0.84, -0.1), 0.195, 0.042, rx=TAU / 4), '#ffc31f'), (puck((x, 0.84, -0.1), 0.18, 0.02, 0.01, 1), '#1f5a3a', 0.6)]
    return {None: skins}


def raincoat():
    Y, D = '#ffc62e', '#f0a81a'
    coat = cut(0.05, join(0.07, limb((0, 0.32, 0), (0, 0.8, 0), 0.4, 0.25), egg((0, 0.2, 0), (0.47, 0.26, 0.36))), brick((0, -0.25, 0), (1, 0.27, 1), 0.01))
    hood = cut(0.04, join(0.06, egg((0, 1.05, -0.04), (0.285, 0.275, 0.26)), limb((0, 1.24, -0.12), (0, 1.33, -0.24), 0.13, 0.05)), egg((0, 1.03, 0.17), (0.18, 0.19, 0.14)))
    skins = [(coat, Y, 1.3), (hood, Y, 1.3), (egg((0, 1.03, 0.02), (0.21, 0.215, 0.17)), '#3a2a45'), (patch(coat, brick((0, 0.5, 0.4), (0.035, 0.42, 0.4), 0.01), 0.016), D)]
    skins += [(egg(front(coat, 0.085, y), (0.04, 0.04, 0.022)), CREAM, 0.5) for y in (0.28, 0.5, 0.7)]
    for g in (1, -1):
        skins += [(limb((g * 0.24, 0.82, 0), (g * 0.5, 0.42, 0.04), 0.115, 0.13), Y), (patch(coat, brick((g * 0.25, 0.32, 0.4), (0.1, 0.08, 0.3), 0.03), 0.016), D, 0.7)]
    return {None: skins}


def clover():
    skins = []
    for i in range(4):
        a = i * TAU / 4 + TAU / 8
        d, o = V3(math.cos(a), math.sin(a), 0), V3(0, 0.7, 0)
        s = V3(-d[1], d[0], 0)
        leaf = join(0.06, *[egg(o + d * 0.36 + s * g * 0.12, (0.16, 0.16, 0.085)) for g in (1, -1)], limb(o + d * 0.06, o + d * 0.28, 0.05, 0.12))
        skins += [(leaf, '#4fae4a', 1.2), (patch(leaf, F(lambda p, d=d, o=o: np.abs(np.linalg.norm((p - o) * V3(1, 1, 0) - d * 0.1, axis=-1) - 0.2) - 0.032, leaf.lo - 0.02, leaf.hi + 0.02), 0.006, 0.008), '#8bdc72', 0.7)]
    skins.append((bow([(0, 0.68, 0), (0.05, 0.42, 0), (0.0, 0.2, 0.02), (0.13, -0.02, 0.04)], [0.045, 0.045, 0.045, 0.055], 5), '#3a8a3c'))
    return {None: skins}


def crown():
    GOLD, K = '#ffc31f', 6
    def points(k, a):
        c = (0.5 + 0.5 * math.cos(a * K)) ** 1.5
        return (0.05 * c, 0.52 * c) if k in (2, 3) else (0, 0)
    extra = [spin([(0.72, -0.05), (0.735, 0.1), (0.765, 0.4), (0.725, 0.4), (0.69, 0.1)], 48, GOLD, wave=points, limit=0.7), *[spin([(0.74, y - 0.05), (0.8, y - 0.04), (0.815, y), (0.8, y + 0.04), (0.76, y + 0.05)], 30, '#ffe07a', limit=1.0) for y in (-0.02, 0.24)]]
    skins = [(egg((0, 0.2, 0), (0.67, 0.52, 0.67)), '#c9264e', 1.3)]
    for i in range(K):
        a, b = i * TAU / K, (i + 0.5) * TAU / K
        skins += [(egg((math.sin(a) * 0.82, 0.96, math.cos(a) * 0.82), 0.1), '#4bd5f0', 0.8), (egg((math.sin(b) * 0.785, 0.11, math.cos(b) * 0.785), (0.095, 0.085, 0.095)), '#9be05a' if i % 2 else '#e8432f', 0.8)]
    return {None: skins, 'extra': {None: extra}}


def woolhat():
    dome = cut(0.03, egg((0, 0.18, 0), (0.5, 0.58, 0.5)), brick((0, -0.3, 0), (1, 0.4, 1), 0.01))
    r = ring((0, 0.16, 0), 0.47, 0.115, rx=TAU / 4)
    knit = F(lambda p: r(p) + 0.025 * (0.5 - 0.5 * np.cos(np.arctan2(p[..., 0], p[..., 2]) * 18)), r.lo, r.hi)
    return {None: [(dome, '#e8432f', 1.3), (band(dome, (0, 0.43, 0), (0, 1, 0), 0.05, 0.012), '#4bd5f0'), (knit, CREAM, 1.7),
                   (join(0.05, *[egg((math.cos(a) * r * 0.1, 0.83 + y * 0.1, math.sin(a) * r * 0.1), 0.085) for i in range(12) for y in (1 - (i + 0.5) / 6,) for r in (math.sqrt(1 - y * y),) for a in (i * 2.4,)]), CREAM)]}


def pinwheel():
    C = ('#ff5d7e', '#ffd23e', '#4bd5f0', '#9be05a')
    foot = cut(0.02, join(0.05, egg((0, 0.08, 0), (0.38, 0.12, 0.38)), limb((0, 0.1, 0), (0, 0.26, 0), 0.14, 0.09)), brick((0, -0.2, 0), (1, 0.2, 1), 0.005))
    extra = [tube([(0, 0.15, 0), (0, 1.2, 0), (0, 2.24, 0)], [0.075, 0.066, 0.06], CREAM, 12), spin([(0.06, 2.2), (0.075, 2.22), (0.07, 2.27), (0, 2.3)], 12, '#ff5d7e'), tube([(0, 2.15, 0.0), (0, 2.15, 0.26)], 0.045, INK, 8)]
    for g, y in ((1, 0.5), (-1, 0.75)):
        extra.append(blade([(g * r, y + 0.25 * r, 0.03 * g) for r in (0.03, 0.14, 0.28, 0.4)], [0.03, 0.1, 0.085, 0.008], '#57b85a', 0.02, 0.25))
    vanes = [spin([(0.17, 0.27), (0.16, 0.33), (0.09, 0.37), (0, 0.38)], 16, '#ffc31f', at=(0, 2.15, 0), axis='z', limit=1.2)]
    for i in range(8):  # folded paper: each vane curls away from the wheel
        a = i * TAU / 8
        d, s, V, T = V3(math.sin(a), math.cos(a), 0), V3(math.cos(a), -math.sin(a), 0), [], []
        for t in np.linspace(0, 1, 7):
            r, w = 0.06 + 0.92 * math.sin(t * math.pi / 2), (0.02 + 0.5 * math.sin(t * math.pi * 0.62)) * (1 if t < 0.95 else 0.72)
            V += [V3(0, 2.15, 0.2) + d * (r - 0.1 * u * t) + s * u * w + V3(0, 0, 0.2 * math.sin(u * math.pi * 0.62) * (0.35 + 0.65 * t)) for u in (0, 1 / 3, 2 / 3, 1)]
        V += [v - V3(0, 0, 0.022) for v in V]
        for k in range(6):
            for x in range(k * 4, k * 4 + 3):
                T += [(x, x + 4, x + 1), (x + 1, x + 4, x + 5), (28 + x, 29 + x, 32 + x), (29 + x, 33 + x, 32 + x)]
            for x, f in ((k * 4, 1), (k * 4 + 3, -1)):
                T += [(x, 28 + x, x + 4)[::f], (x + 4, 28 + x, 32 + x)[::f]]
        for x in (24, 25, 26):
            T += [(x, 28 + x, x + 1), (x + 1, 28 + x, 29 + x)]
        V, T = np.array(V), np.array(T)
        if np.cross(V[8] - V[4], V[5] - V[4])[2] < 0:
            T = T[:, ::-1]
        v, n, t = facets(V, T, 0.8)
        vanes.append((v, n, t, np.tile(hue(C[i % 4]), (len(v), 1))))
    return dict(body=[(foot, '#5fa08c')], extra=dict(body=extra, wheel=vanes))


def bolt():
    head = spin([(0.36, 0.76), (0.42, 0.8), (0.42, 0.98), (0.35, 1.03), (0.29, 1.03), (0.27, 1.0), (0, 1.0)], 24, '#c4bfd0', wave=lambda k, a: ((0.035 * math.cos(a * 6) if k < 3 else 0), 0), limit=0.65)
    prof = lambda t: 0.055 * max(0, 1 - abs((t % 1) - 0.5) * 3.2)
    shaft = spin([(0, 0.0), (0.14, 0.0), *[(0.17, 0.05 + 0.7 * i / 26) for i in range(27)]], 14, '#b9b3c4', wave=lambda k, a: ((prof((k - 2) / 26 * 5 - a / TAU), 0) if k > 1 else (0, 0)), limit=1.0)
    return {None: [], 'extra': {None: [head, shaft, spin([(0.1, 0.76), (0.36, 0.76)], 24, '#98a2ae', wave=lambda k, a: (0.035 * math.cos(a * 6) * k, 0), flip=True)]}}


SHAPES = dict(mower=mower, boombox=boombox, vacuum=vacuum, gnome=gnome, boxgloves=boxgloves, wellies=wellies, raincoat=raincoat, clover=clover, hatcrown=crown, woolhat=woolhat, pinwheel=pinwheel, bolt=bolt)
SCALE = dict(mower=3.6, boombox=3.6, vacuum=3, gnome=4.4, boxgloves=2.7, wellies=2.8, raincoat=2.8, clover=3, hatcrown=1, woolhat=2.8, pinwheel=2.9, bolt=2.7)
BUDGET = dict(mower=4300, boombox=3800, vacuum=4200, gnome=2000, boxgloves=1100, wellies=1100, raincoat=1100, clover=900, hatcrown=1400, woolhat=1200, pinwheel=1700, bolt=1100)
