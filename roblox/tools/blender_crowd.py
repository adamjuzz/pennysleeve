# The body of the ordinary zombies. blender_people.py calls body() here for everybody who is not a boss.
# The look: a lean crooked figure with planes and hard creases, not balls and sausages. A skull with cheekbones, hollow cheeks and
# deep eye sockets, cloth that is torn so the ribs show, long arms, big claws. Cartoon bones, never blood.
# Each zombie gets its own details in tools/crowd_*.py. Those files may have:
#   TUNE = {name: {number: value}}          other numbers for the body (see O below, and human() in rigs.js)
#   DROP = {name: function(part) -> bool}   leaves out things from rigs.js (part has joint, kind, args, col, x, y, z)
#   MORE = {name: function(o, joints, S) -> S}   adds or changes shapes, before the figure is stretched by warp()
# O, on top of the numbers in rigs.js:
#   rips   [[angle, height 0..1 from hip to chest, half width in radians, half height in metres], ...]: holes in the shirt; angle 0 is the front
#   hem    how deep the lower edge of the shirt is torn (0.09)      knee  'L', 'R' or '': the trouser leg with a hole
#   bone   'L', 'R' or '': the forearm where you can see the bones  gaunt 0..1: how hollow the cheeks and the waist are
#   nose   'hook', 'hole' or 'stub'       headSize 0.72             leg, arm, lean: see warp()
import glob, importlib, math, os
import numpy as np
import blender_people as B
from blender_people import A, BONE, INK, MOUTH, Hard, Soft, cone, cut, dim, disc, ell, hair, join, mix, move, path, rgb, smax, smin, sole, step, surface, tooth, tube, turned, unit, yawed

TUNE, DROP, MORE = {}, {}, {}
NAIL = '#2f2733'


def zig(x):
    """A zigzag from -1 to 1, once every 2 pi: torn edges have points, not waves."""
    return 2 * np.abs(2 * (x / (2 * math.pi) - np.floor(x / (2 * math.pi) + 0.5))) - 1


def crease(x):
    """A fold with a sharp ridge and a wide valley, 0 to 1."""
    return 1 - np.abs(np.sin(x / 2))


def slab(c, top, low, k=0.03, rot=None):
    """A block with soft edges that gets narrower: half sizes [x, y, z] at the top, [x, z] at the bottom."""
    c, t, l = A(c, float), A(top, float), A(low, float)
    def f(p):
        q = p - c
        if rot is not None:
            q = q @ rot
        u = np.clip((q[:, 1] + t[1]) / (2 * t[1]), 0, 1)
        return smax(smax(np.abs(q[:, 0]) - (l[0] + (t[0] - l[0]) * u), np.abs(q[:, 2]) - (l[1] + (t[2] - l[1]) * u), k), np.abs(q[:, 1]) - t[1], k)
    return f


def plane(f, n, d, k=0.02):
    """Shaves a field flat: everything beyond n.p = d goes."""
    n = unit(A(n, float))
    return lambda p: smax(f(p), p @ n - d, k)


def pit(outer, hole, inner, depth=0.014):
    """Cloth with a hole that is as deep as what is under it."""
    return lambda p: smax(outer(p), -np.maximum(hole(p), -(inner(p) + depth)), 0.006)


def tune(o):
    """The numbers of rigs.js, made crooked and lean."""
    seed = o.get('seed', 1)
    fat = o['belly'] > o['w'] * 1.12
    base = dict(gaunt=0.35 if fat or o['w'] > 0.35 else 1.0, hem=0.09, headSize=0.72, leg=1.3, arm=1.16, lean=0.1, nose=('hook', 'hole', 'stub')[seed % 3],
                knee='' if o['bareShin'] == 2 else 'R' if o['bareShin'] == 1 else 'LR'[seed % 2], bone='' if o.get('glove') else 'LR'[(seed // 2) % 2] if seed % 3 else '',
                rips=[[0.85 if seed % 2 else -0.85, 0.5, 0.48, 0.12], [2.6 if seed % 2 else -2.5, 0.62, 0.36, 0.1]])
    for k, v in {**base, **TUNE.get(o['name'], {})}.items():
        if k in TUNE.get(o['name'], {}) or k not in o:
            o[k] = v
    return o


def warp(o, joints):
    """Longer legs and arms, a back that bends forward. Moves the points of a joint, and the joints themselves."""
    hip, chest = o['hip'], o['chest']
    L, R, lean = o['leg'], o['arm'], o['lean']
    up = lambda y: np.where(y < hip, y * L, hip * L + (y - hip) * 1.03)
    y0 = chest - 0.04
    tip = y0 - o['al'] - o['fl'] - o['hand'] * (1.3 if o.get('mitten') else 2.65)
    R = min(R, (float(up(y0)) - 0.1) / (y0 - tip))  # claws stay off the ground
    fwd = lambda y: lean * np.clip((y - hip) / (chest - hip), 0, 1.25) ** 1.6
    chain = lambda j: j if joints[j][0] in (None, 'body') else chain(joints[j][0])
    def f(j, V):
        V = A(V, float).copy()
        root = chain(j)
        if root.startswith('arm'):
            y0, e0 = joints[root][1][1], joints['fore' + root[-1]][1][1]
            top = float(up(y0))
            y = V[:, 1]
            V[:, 1] = np.where(y > e0, top + (y - y0) * R, top + (e0 - y0) * R + (y - e0) * R)
            V[:, 2] += float(fwd(y0))
        elif root == 'body' or joints[root][0] is None:
            V[:, 2] += fwd(V[:, 1])
            V[:, 1] = up(V[:, 1])
        else:  # the head and what hangs on it stay in shape
            y0 = joints[root][1][1]
            V[:, 1] += float(up(y0)) - y0
            V[:, 2] += float(fwd(y0))
        return V
    return f


def body(o, joints, held):
    S = []
    g_ = o.get
    F = {'tilt': 0, 'mouth': 'open', 'ears': 1, 'teeth': 5, 'nose': 1, **g_('face', {})}
    F['tilt'] = F['tilt'] * 1.4
    seed, gaunt = g_('seed', 1), o['gaunt']
    c = rgb(o['skin'])
    if c[0] > c[1] > c[2]:  # nobody looks like a living person
        o['skin'] = mix(o['skin'], '#7fb45a', 0.65)
    grey = float(rgb(o['skin']).mean())
    dull = lambda q, a, b: '#%02x%02x%02x' % tuple(int(v) for v in np.clip((rgb(q) * (1 - a) + float(rgb(q).mean()) * a) * b, 0, 255))
    o['skin'], o['shirt'], o['pants'], o['shoes'] = dull(o['skin'], 0.24, 0.92), dull(o['shirt'], 0.16, 0.9), dull(o['pants'], 0.12, 0.92), dull(o['shoes'], 0.12, 0.92)
    skin, shirt, pants, shoes = o['skin'], o['shirt'], o['pants'], o['shoes']
    deep = mix(dim(skin, 0.42), '#2b1f3a', 0.35)  # the shade of hollows
    hip, w, belly, d, chest, sh = (o[k] for k in ('hip', 'w', 'belly', 'd', 'chest', 'sh'))
    al, fl, at, ft, lt, h, hz, hy, hand = (o[k] for k in ('al', 'fl', 'at', 'ft', 'lt', 'head', 'hz', 'hy', 'hand'))
    sleeve, bare, knee, jaw = o['sleeve'], o['bareShin'], hip * 0.52, o['jaw']
    C = A([0, hy, hz])
    U = lambda x, y, z: C + h * A([x, y, z], float)

    # ----- the chest: ribs under a torn shirt -----
    H = chest - hip
    nohem = g_('noHem', False)
    lo = hip - (0.02 if nohem else 0.1)
    waist = belly * (1 - 0.2 * gaunt)
    ys = [lo - 0.06, hip - 0.02, hip + H * 0.28, hip + H * 0.6, chest - 0.12, chest - 0.02, chest + 0.055]
    rs = [w * 0.93 if nohem else waist * 1.14 + 0.02, w * 0.93 if nohem else waist * 1.06 + 0.01, waist * 0.99, (waist + w * 1.1) * 0.5, w * 1.05, w * 0.74, 0.11]
    trunk = turned(ys, rs, d)
    hunch = g_('hunch', 0.05)
    back = ell([0, chest - 0.17, -w * d * 0.5], [w * 0.8, 0.21, w * d * 0.6 + hunch])
    neck_r = 0.095 + h * 0.05
    parts = [trunk, back]
    for g in (1, -1):
        parts.append(cone([g * w * 0.3, chest + 0.012, 0], [g * (sh - at * 0.15), chest - 0.045, 0.012], at * 0.95, at * 1.02))
        parts.append(cone([g * w * 0.42, chest - 0.08, -w * d * 0.8 - hunch * 0.5], [g * w * 0.6, chest - 0.26, -w * d * 0.72], 0.06, 0.035))  # shoulder blade
    soft = join(0.07, *parts)
    front = w * d * 1.0
    soft = plane(plane(soft, [0, 0.3, 1], front + chest * 0.287 - 0.02, 0.04), [0, -0.35, 1], front * 0.99 + 0.03 - hip * 0.33 if gaunt > 0.5 else 9, 0.05)  # a flat chest over a hollow belly
    thick = 0.02
    flesh = lambda p: soft(p) + thick
    y0, y1 = hip + H * 0.24, chest - 0.1
    def rib(p):
        return crease((p[:, 1] - np.abs(p[:, 0]) * 0.32 + 0.1 * np.clip(p[:, 2], 0, 1)) * 2 * math.pi / 0.082) * step(y0, y0 + 0.05, p[:, 1]) * (1 - step(y1, y1 + 0.05, p[:, 1])) * step(0.03, 0.07, np.abs(p[:, 0]))
    inner = lambda p: flesh(p) + 0.012 - 0.024 * rib(p)
    holes = []
    for n, (a0, u, wa, hh) in enumerate(o['rips']):
        def hole(p, a0=a0, yy=hip + H * u, wa=wa, hh=hh, n=n):
            a = (np.arctan2(p[:, 0], p[:, 2]) - a0 + math.pi) % (2 * math.pi) - math.pi
            q, v = a / wa, (p[:, 1] - yy) / hh
            return (np.hypot(q, v) - 1 - 0.3 * zig(np.arctan2(v, q) * 6 + seed + n)) * hh * 0.8
        holes.append(hole)
    if g_('collar', True):
        col = [0, chest + 0.035, hz * 0.42]
        ring = lambda p: np.hypot(np.hypot(p[:, 0], (p[:, 2] - col[2]) * 1.02) - (neck_r + 0.034), (p[:, 1] - col[1] + (p[:, 2] - col[2]) * 0.3) * 0.7) - 0.022
        top = join(0.02, soft, ring)
    else:
        top = soft
    def shirt_f(p):
        a, y = np.arctan2(p[:, 0], p[:, 2]), p[:, 1]
        dd = top(p)
        low_ = 1 - step(lo + 0.02, lo + H * 0.75, y)
        dd = dd - 0.026 * (crease(a * 8 + 1.6 * np.sin(y * 6 + seed)) - 0.35) * low_ * (0.4 if nohem else 1)  # folds that hang
        dd = dd - 0.017 * (crease((y + np.abs(p[:, 0]) * 0.7) * 55 + seed) - 0.3) * step(hip + H * 0.35, hip + H * 0.55, y) * (1 - step(chest - 0.13, chest - 0.05, y)) * step(0.4, 1.0, np.abs(np.sin(a)))  # creases from the armpits
        if nohem:
            return smax(dd, lo - y, 0.012)
        rag = lo + o['hem'] * (0.5 + 0.5 * zig(a * 6 + seed) * (0.65 + 0.35 * np.sin(a * 2 + seed)))
        return smax(dd, (rag - y) * 0.7, 0.006)
    cloth_ = shirt_f
    for hole in holes:
        cloth_ = pit(cloth_, hole, inner)
    def shirt_c(V):
        y = V[:, 1]
        t = 1 - step(lo + 0.02, lo + 0.26, y)
        dirt = 0.3 * step(0.25, 0.7, np.sin(V[:, 0] * 13 + seed) * np.sin(y * 11 + seed * 2) * np.sin(V[:, 2] * 12 + 1))
        out = rgb(shirt) * (1 - (0 if nohem else 0.32) * t[:, None]) * (1 - dirt)[:, None]
        for hole in holes:  # frayed and dark around a hole
            e = step(0.03, 0.0, hole(V)) if False else 1 - step(0.0, 0.03, hole(V))
            out = out * (1 - 0.55 * e)[:, None]
        return out
    big = max(waist, w)
    X, zz = max(big * 1.25 + 0.03, sh), big * d * 1.25 + 0.1 + hunch
    S.append(Soft('body', cloth_, [-X, lo - 0.02, -zz], [X, chest + 0.13, zz], shirt_c, 760, 62, 'big'))
    if not nohem:
        S[-1].under = lo + 0.05
    if holes:
        S.append(Soft('body', inner, [-X, hip - 0.02, -zz], [X, chest + 0.06, zz], lambda V: rgb(deep) + (mix(BONE, skin, 0.25) - rgb(deep)) * step(0.3, 0.75, rib(V))[:, None], 620, 62))

    # ----- hips and neck -----
    seat = turned([hip - 0.17, hip - 0.1, hip - 0.02, hip + 0.045], [w * 0.56, w * 0.8, w * 0.92, w * 0.9], d)
    belt = lambda p: np.hypot(np.hypot(p[:, 0], p[:, 2] / d) - w * 0.91, (p[:, 1] - hip - 0.03) * 0.7) - 0.022
    S.append(Soft('body', join(0.012, seat, belt), [-w * 1.1, hip - 0.18, -w * d * 1.1], [w * 1.1, hip + 0.07, w * d * 1.1], pants, 130, 30, 'big'))
    nb, nt = A([0, chest - 0.06, -0.01]), A([0, chest + 0.12, hz * 0.62])
    cords = [cone(nb + [g * neck_r * 0.35, 0.02, neck_r * 0.75], nt + [g * neck_r * 0.75, 0, neck_r * 0.5], 0.026, 0.026) for g in (1, -1)]
    S.append(Soft('body', join(0.015, cone(nb, nt, neck_r, neck_r * 0.8), *cords), nb - neck_r * 1.3, nt + neck_r * 1.3, lambda V: rgb(skin) * 0.78, 110, 30))

    # ----- the head: a skull with skin on it -----
    eyes = g_('eyes', 1)
    E = []
    if eyes:
        spec = eyes if isinstance(eyes, list) else [[-0.36, 0.06, 0.76, 0.17], [0.36, 0.06, 0.76, 0.205]] if seed % 2 else [[-0.36, 0.06, 0.76, 0.205], [0.36, 0.06, 0.76, 0.17]]
        E = [(U(*e[:3]), h * e[3]) for e in spec]
    m_y, bend, slant, m_w, m_h = {'open': (-0.5, 0.10, 0.0, 0.46, 0.2), 'grin': (-0.45, 0.3, 0.0, 0.54, 0.15), 'frown': (-0.45, -0.22, 0.05, 0.47, 0.16), 'wonky': (-0.48, 0.05, 0.22, 0.47, 0.18), 'moan': (-0.52, 0.0, 0.0, 0.34, 0.27), 'smirk': (-0.46, 0.18, -0.25, 0.47, 0.14)}[F['mouth']]
    has_mouth = g_('mouth', True) is not False
    curve = lambda x: m_y + bend * x * x + slant * x
    def lips(p, grow, z, depth):
        q = (p - C) / h
        q = np.stack([q[:, 0] / (m_w + grow), (q[:, 1] - curve(q[:, 0])) / (m_h + grow), (q[:, 2] - z) / depth], 1)
        a = (np.abs(q[:, 0]) ** 2.6 + np.abs(q[:, 1]) ** 2.6 + np.abs(q[:, 2]) ** 2.6) ** (1 / 2.6)
        return (a - 1) * h * min(m_h + grow, depth) * 0.8
    lean_ = 1 - 0.13 * gaunt
    skull = ell(U(0, 0.13, -0.06), [h * 0.95, h * 0.84, h * 0.98])
    skull = plane(plane(skull, [1, 0.1, 0.35], h * 0.9 + C @ unit(A([1, 0.1, 0.35])), h * 0.08), [-1, 0.1, 0.35], h * 0.9 + C @ unit(A([-1, 0.1, 0.35])), h * 0.08)  # temples
    muzzle = slab(U(0, -0.42, 0.28), [h * 0.72 * lean_, h * 0.46, h * 0.62], [h * 0.52, h * 0.52], h * 0.16)
    bones = [path([[*U(g * 0.3, -0.13, 0.86), h * 0.1], [*U(g * 0.68, -0.1, 0.62), h * 0.13], [*U(g * 0.92, 0.0, 0.15), h * 0.08]]) for g in (1, -1)]
    brow = [path([[*U(g * 0.05, 0.2, 0.96), h * 0.1], [*U(g * 0.42, 0.37, 0.84), h * 0.125], [*U(g * 0.8, 0.47, 0.42), h * 0.07]]) for g in (1, -1)]
    chin = slab(U(0, -0.86, 0.52), [h * 0.34, h * 0.13, h * 0.34], [h * 0.24, h * 0.28], h * 0.08)
    ears = []
    for g in (1, -1):
        rot = B.matrix(0, 0, 0, {'rz': g * -0.45, 'ry': g * 0.5})[0]
        e = join(h * 0.05, ell(U(g * 0.97, 0.0, -0.08), h * A([0.09, 0.26, 0.2]) * F['ears'], rot), cone(U(g * 1.0, 0.1, -0.14), U(g * (1 + 0.24 * F['ears']), 0.1 + 0.42 * F['ears'], -0.3), h * 0.1 * F['ears'], h * 0.012))
        e = cut(e, ell(U(g * 1.08, 0.02, 0.03), h * A([0.07, 0.17, 0.11]) * F['ears'], rot), h * 0.04)
        if g == (1 if seed % 2 else -1):  # bites out of one ear
            for yy in (0.34, 0.16):
                e = cut(e, ell(U(g * 1.22, yy, -0.14), h * A([0.14, 0.05, 0.2])), h * 0.015)
        ears.append(e)
    lip = lambda p: smax(lips(p, 0.07, 0.86, 0.22), -(p[:, 2] - C[2] - h * 0.3), 0.02)
    fs = [skull] + ([] if jaw else [muzzle])
    face = join(h * 0.16, *fs)
    if not jaw:
        face = join(h * 0.08, face, chin)
    face = join(h * 0.08, face, *bones, *(brow if eyes else []))
    if has_mouth:
        face = join(h * 0.05, face, lip if not jaw else (lambda p: np.maximum(lips(p, 0.07, 0.86, 0.22), C[1] + h * m_y - p[:, 1])))
    hollow = [ell(U(g * 0.8, -0.45, 0.5), h * A([0.2, 0.24, 0.34]) * (0.75 + 0.35 * gaunt)) for g in (1, -1)]
    if not jaw:
        for q in hollow:
            face = cut(face, q, h * 0.1)
    if F['nose']:
        if o['nose'] == 'hole':
            for g in (1, -1):
                face = cut(face, cone(U(g * 0.03, -0.04, 1.0), U(g * 0.085, -0.2, 0.98), h * 0.035, h * 0.06), h * 0.02)
        elif o['nose'] == 'hook':
            face = join(h * 0.04, face, path([[*U(0, 0.14, 0.9), h * 0.07], [*U(0.02, 0.02, 1.08), h * 0.085], [*U(0.0, -0.15, 1.12), h * 0.075], [*U(0, -0.2, 1.02), h * 0.05]]))
        else:
            face = join(h * 0.05, face, slab(U(0.01, -0.09, 0.98), [h * 0.06, h * 0.11, h * 0.08], [h * 0.14, h * 0.13], h * 0.05))
    if F['ears']:
        face = join(h * 0.04, face, *ears)
    if E and not isinstance(eyes, list):
        for c, r in E:  # a socket that is much bigger than the eye
            face = cut(face, ell(c + h * A([0, -0.03, 0.14]), [r * 1.5, r * 1.2, r * 1.3]), h * 0.05)
    for c, r in E:
        face = cut(face, ell(c, r * 1.02), h * 0.03)
    if F.get('crown'):
        face = (lambda f: lambda p: smax(f(p), p[:, 1] - C[1] - h * F['crown'], h * 0.1))(face)
    if has_mouth:
        face = cut(face, lambda p: lips(p, 0.0, 0.92, 0.34), h * 0.03)
    scar = g_('scar', [0.5, 0.62, 0.72, 0.2, 0.55, 0.95] if seed % 2 else [-0.62, 0.66, 0.6, -0.3, 0.5, 0.92])
    def head_c(V):
        q = (V - C) / h
        out = np.tile(rgb(skin), (len(V), 1))
        def tint(c, t):
            nonlocal out
            out = out + (rgb(c) - out) * np.clip(t, 0, 1)[:, None]
        tint(dim(skin, 0.7), 0.85 * step(0.35, 0.75, np.sin(q[:, 0] * 5 + seed) * np.sin(q[:, 1] * 6 + seed * 2) * np.sin(q[:, 2] * 5 + 1)))
        for c, r in E:
            t = np.linalg.norm((V - c - h * A([0, -0.05, 0])) * [1, 1.1, 0.8], axis=1)
            tint(deep, 0.97 * (1 - step(r * 1.15, r * 1.75, t)))
        for g in (1, -1):
            tint(deep, 0.6 * (1 - step(0.12, 0.36, np.linalg.norm((q - [g * 0.72, -0.45, 0.6]) * [1.3, 1, 0.8], axis=1))) * gaunt)
            tint(np.clip(rgb(skin) * 1.16, 0, 255), 0.6 * (1 - step(0.06, 0.16, np.linalg.norm((q - [g * 0.6, -0.08, 0.72]) * [0.6, 1.4, 1], axis=1))))  # light on the cheekbones
            tint(dim(skin, 0.7), 0.7 * step(1.0, 1.15, g * q[:, 0]))
        if o['nose'] == 'hole' and F['nose']:
            tint(INK, 0.95 * (1 - step(0.09, 0.15, np.linalg.norm((q - [0, -0.13, 0.95]) * [1, 0.8, 0.6], axis=1))))
        if has_mouth:
            tint(mix(dim(skin, 0.5), MOUTH, 0.5), 0.85 * (1 - step(0.0, 0.09, lips(V, 0.02, 0.92, 0.4) / h)) * step(0.45, 0.7, q[:, 2]))
        tint(dim(skin, 0.62), 0.7 * (1 - step(-1.0, -0.72, q[:, 1])))
        return out
    S.append(Soft('head', face, U(-1.4, -1.08, -1.1), U(1.4, 1.02, 1.28), head_c, 1050, 76, 'big'))
    if g_('scar', True) and not g_('noScar'):  # a seam with three stitches
        a, b = A(scar[:3]), A(scar[3:])
        for t in (0.0, 0.5, 1.0):
            m = a + (b - a) * t
            n_ = unit(np.cross(b - a, m)) * 0.075
            pts = [surface(face, U(*(m - n_)) * [1, 1, 0] + [0, 0, C[2] + h * 0.6], 0.004) + [h * 0.022], surface(face, U(*m) * [1, 1, 0] + [0, 0, C[2] + h * 0.6], h * 0.035) + [h * 0.026], surface(face, U(*(m + n_)) * [1, 1, 0] + [0, 0, C[2] + h * 0.6], 0.004) + [h * 0.022]]
            S.append(Hard('head', lambda D, pts=pts: tube(pts, min(D, 0.69), 1, 4), INK))
    J = 'jaw' if jaw else 'head'
    if has_mouth:
        back_ = lambda p: smax(lips(p, 0.06, 0.62, 0.26), -(p[:, 2] - C[2] - h * 0.3), 0.01)
        S.append(Soft('head', back_, U(-0.75, -0.95, 0.25), U(0.75, 0.1, 1.0), lambda V: mix(MOUTH, '#1d0714', step(0.25, 0.0, ((V - C) / h)[:, 1] - m_y)[:, None]), 60, 26))
        if F['mouth'] in ('open', 'moan') and not o.get('noTongue'):
            S.append(Hard(J, lambda D: move(B.ball(h * 0.17, D * 0.8), U(0.05, m_y - m_h * 0.75, 0.8), [1.0, 0.4, 0.8]), '#8f4a66'))
        # long teeth, no two the same, with gaps
        rows = [(-0.8, 0.055, -1, 1.5), (-0.55, 0.075, -1, 2.6), (-0.28, 0.06, -1, 1.7), (-0.04, 0.07, -1, 2.2), (0.24, 0.055, -1, 1.5), (0.5, 0.08, -1, 2.8), (0.78, 0.055, -1, 1.6), (-0.62, 0.07, 1, 2.3), (-0.3, 0.06, 1, 1.6), (0.12, 0.07, 1, 2.1), (0.4, 0.055, 1, 1.5), (0.68, 0.07, 1, 2.4)]
        for n, (x, r, s_, tall) in enumerate(rows):
            x = x * m_w
            y = curve(x) - s_ * m_h * 1.0 * max(0.1, 1 - abs(x / m_w) ** 2.6) ** (1 / 2.6)
            z = 0.93 - 0.5 * x * x - (0.03 if s_ > 0 else 0)
            tilt = 0.25 * math.sin(n * 2.4 + seed)
            a, b = U(x, y, z), U(x + tilt * r, y + s_ * r * tall, z + 0.03)
            pts = [[*(a - (b - a) * 0.4), h * r], [*(a + (b - a) * 0.5), h * r * 0.9], [*b, h * r * 0.18]]
            S.append(Hard(J if s_ > 0 else 'head', lambda D, pts=pts: tooth(pts, min(D, 0.9)), mix(BONE, '#c9a94e', 0.25 + 0.2 * math.sin(n * 1.7))))
    if jaw:
        bowl = join(h * 0.1, slab(U(0, -0.6, 0.34), [h * 0.78, h * 0.3, h * 0.66], [h * 0.52, h * 0.52], h * 0.14), chin, lambda p: lips(p, 0.07, 0.84, 0.22))
        if has_mouth:
            under = lambda p: smax(bowl(p), (p[:, 1] - (C[1] + h * (curve((p[:, 0]) / h) - m_h * 0.1))), h * 0.03)
            under = cut(under, lambda p: lips(p, 0.0, 0.88, 0.42), h * 0.03)
        else:
            under = lambda p: smax(bowl(p), p[:, 1] - (C[1] - h * 0.34), h * 0.06)
        S.append(Soft('jaw', under, U(-1.0, -1.1, -0.45), U(1.0, 0.1, 1.2), lambda V: head_c(V) * 0.96, 300, 46))
    gz = F.get('gaze', [0, 0])
    glow = g_('glow', '#ffe14a')
    for i, (c, r) in enumerate(E):
        look = A([gz[0] * 0.3 - math.copysign(0.05, c[0]), -0.04, 1.0])
        S.append(Hard('head', lambda D, c=c, r=r: move(B.ball(r, D * 0.8), c, [1, 1, 0.94]), glow))
        S.append(Hard('head', lambda D, c=c, r=r, look=look: disc(c, r, look, 0.42, D, 1.0, 11), mix(glow, g_('pupil', '#c3202f'), 0.45)))
        S.append(Hard('head', lambda D, c=c, r=r, look=look: disc(c, r, look, 0.16, D, 1.04, 8), INK))
    if eyes and F.get('brow', 1) and g_('brow'):  # hair on the brow, in the colour of this zombie
        for g in (1, -1):
            pts = [surface(face, A([*U(g * x, y, 0)[:2], C[2] + h * 0.6]), h * 0.02) + [h * r] for x, y, r in ((0.1, 0.27, 0.05), (0.42, 0.45, 0.075), (0.74, 0.55, 0.02))]
            S.append(Hard('head', lambda D, pts=pts: tube(pts, min(D * 0.85, 0.69)), g_('brow')))
    if g_('hair'):
        S += hair(o['hair'], C, h, face, seed)

    # ----- arms -----
    for k, g in (('L', 1), ('R', -1)):
        x, y, z = g * sh, chest - 0.04, 0.02
        ex, ey = g * (sh + 0.02), y - al
        wy, er = ey - fl, ft * 1.02
        cuff = y - al * (0.8 if sleeve >= 1 else 0.55) - 0.03 * (g > 0)
        rag = 1.3 + g
        if sleeve:
            s_out = join(0.045, ell([x, y - 0.0, z], [at * 1.12, at * 1.1, at * 1.16]), cone([x, y, z], [ex, cuff - 0.05, z], at * 1.02, at * 1.36))
            def sl(p, s_out=s_out, cx=ex, cuff=cuff, rag=rag, y=y):
                a = np.arctan2(p[:, 0] - cx, p[:, 2] - z)
                dd = s_out(p) - 0.02 * (crease(a * 5 + p[:, 1] * 30 + rag) - 0.3) * (1 - step(cuff + 0.02, y + 0.03, p[:, 1]))
                return smax(dd, (cuff + 0.03 + 0.034 * zig(a * 5 + rag * 3 + seed) - p[:, 1]) * 0.7, 0.006)
            r = at * 1.6
            S.append(Soft('arm' + k, sl, [min(x, ex) - r, cuff - 0.02, z - r], [max(x, ex) + r, y + at * 1.4, z + r], lambda V, cuff=cuff: rgb(shirt) * (1 - 0.32 * (1 - step(cuff + 0.02, cuff + 0.12, V[:, 1])))[:, None], 190, 40, 'big'))
            S[-1].under = cuff + 0.05
        upper = join(0.03, cone([x, y - 0.005, z], [ex, ey, z], at * (0.9 if sleeve else 0.94), er * 0.86), ell([x + g * at * 0.2, y - al * 0.45, z + at * 0.16], [at * 0.8, al * 0.27, at * 0.86]))
        if not sleeve:
            upper = join(0.04, upper, ell([x, y - 0.005, z], [at * 1.16, at * 1.2, at * 1.2]))
        upper = plane(upper, [g, 0, 0.25], abs(ex) + at * 0.86 + z * 0.25, 0.02)
        r, top_y = at * 1.45, y + at * 1.3 if not sleeve else cuff + 0.1
        S.append(Soft('arm' + k, (lambda p, u=upper, cuff=cuff: np.maximum(u(p), p[:, 1] - cuff - 0.09)) if sleeve else upper, [min(x, ex) - r, ey - er * 1.1, z - r], [max(x, ex) + r, top_y, z + r], dim(skin, 0.92), 80 if sleeve else 140, 32, 'limb'))
        S[-1].calm = ([ex, ey, z], er * 1.9)

        # a forearm like a club, a thin wrist, big crooked fingers that end in claws
        wr = ft * o.get('wrist', 0.85) * 0.8
        fore = join(0.03, cone([ex, ey, z], [ex, wy, z], er * 0.94, wr), ell([ex + g * ft * 0.16, ey - fl * 0.33, z - 0.004], [ft * 1.08, fl * 0.3, ft * 1.14]), cone([ex, ey + 0.004, z - er * 0.7], [ex, ey - 0.03, z - er * 0.75], er * 0.4, er * 0.3))
        n = hand
        palm = slab([ex, wy - n * 0.42, z], [n * 0.36, n * 0.52, n * 0.52], [n * 0.36, n * 0.68], n * 0.22)
        fist, fingers = k in held, []
        for f in (-1, 0, 1):
            zf = z + f * n * 0.47
            if fist:
                fingers.append(path([[ex + g * n * 0.32, wy - n * 0.45, zf, n * 0.22], [ex + g * n * 0.46, wy - n * 0.95, zf, n * 0.26], [ex - g * n * 0.05, wy - n * 1.24, zf, n * 0.23], [ex - g * n * 0.45, wy - n * 0.92, zf, n * 0.18]]))
            else:
                L, sp = 1.12 if f == 0 else 1.0, 1 + 0.45 * (f != 0)
                fingers.append(path([[ex, wy - n * 0.7, zf, n * 0.18], [ex + g * n * 0.24, wy - n * 1.22 * L, z + f * n * 0.52 * sp, n * 0.215], [ex + g * n * 0.1, wy - n * 1.72 * L, z + f * n * 0.6 * sp + n * 0.06, n * 0.16], [ex - g * n * 0.28, wy - n * 2.35 * L, z + f * n * 0.6 * sp + n * 0.2, n * 0.03]]))
        if fist:
            thumb = path([[ex - g * n * 0.05, wy - n * 0.2, z + n * 0.5, n * 0.2], [ex - g * n * 0.45, wy - n * 0.5, z + n * 0.74, n * 0.22], [ex - g * n * 0.35, wy - n * 0.98, z + n * 0.62, n * 0.17]])
        else:
            thumb = path([[ex, wy - n * 0.2, z + n * 0.4, n * 0.2], [ex - g * n * 0.1, wy - n * 0.6, z + n * 1.0, n * 0.21], [ex - g * n * 0.24, wy - n * 1.05, z + n * 1.18, n * 0.15], [ex - g * n * 0.42, wy - n * 1.5, z + n * 1.12, n * 0.03]])
        paw = join(n * 0.1, join(n * 0.2, fore, palm), join(n * 0.03, *fingers), thumb)
        gl = g_('glove')
        r = max(ft * 1.35, n * 0.9)
        if gl:
            fat = 0.018
            if o.get('mitten'):
                paw = join(n * 0.2, join(n * 0.3, fore, palm), path([[ex, wy - n * 0.6, z, n * 0.52], [ex - g * n * 0.05, wy - n * 1.35, z + 0.01, n * 0.42]]), thumb)
            cy = wy + gl[1]
            wide = np.interp(cy, [wy, ey - fl * 0.3], [wr, ft * 1.2]) + 0.02
            cuff_ = cone([ex, cy, z], [ex, wy, z], wide * 1.2, wr + 0.01)
            glove = lambda p, paw=paw, cuff_=cuff_, cy=cy: smax(smin(paw(p) - fat, cuff_(p) - 0.008 * crease(p[:, 1] * 90), 0.02), p[:, 1] - cy - 0.012 * zig(np.arctan2(p[:, 0], p[:, 2] - z) * 5), 0.008)
            S.append(Soft('fore' + k, glove, [ex - r - 0.05, wy - n * 2.8, z - max(r, n * 1.2) - 0.04], [ex + r + 0.05, cy + 0.02, z + max(r, n * 1.5) + 0.04], dull(gl[0], 0.12, 0.9), 300, 54, 'big'))
            S.append(Soft('fore' + k, lambda p, fore=fore, cy=cy: np.maximum(fore(p), cy - 0.06 - p[:, 1]), [ex - r, cy - 0.07, z - r], [ex + r, ey + er * 1.1, z + r], skin, 80, 26, 'limb'))
            S[-1].calm = ([ex, ey, z], er * 1.9)
        else:
            wound = None
            if o['bone'] == k:  # two bones where the skin is gone
                wound = ell([ex + g * ft * 0.75, ey - fl * 0.56, z + ft * 0.55], [ft * 0.95, fl * 0.26, ft * 0.95])
                paw = cut(paw, wound, 0.006)
                for u in (-0.3, 0.42):
                    S.append(Hard('fore' + k, lambda D, u=u, ex=ex, ey=ey, g=g: tube([[ex + g * ft * (0.25 + u * -0.35), ey - fl * 0.28, z + ft * (0.2 + u * 0.8), ft * 0.24], [ex + g * ft * (0.3 + u * -0.45), ey - fl * 0.56, z + ft * (0.18 + u * 0.8), ft * 0.17], [ex + g * ft * (0.12 + u * -0.35), ey - fl * 0.86, z + ft * (0.1 + u * 0.7), ft * 0.24]], min(D, 0.69), 1, 5), BONE))
            def paw_c(V, wy=wy, ex=ex, wound=wound, fist=fist):
                t = step(wy + 0.05, wy - n * 1.3, V[:, 1])[:, None] if False else (1 - step(wy - n * 1.3, wy + 0.06, V[:, 1]))[:, None]
                out = rgb(skin) + (dim(skin, 0.6) - rgb(skin)) * t * 0.85
                if wound:
                    out = out + (rgb(deep) - out) * (0.9 * (1 - step(0.0, 0.012, wound(V))))[:, None]
                if not fist:  # nails
                    tip = np.maximum(1 - step(wy - n * 2.0, wy - n * 1.78, V[:, 1]), (1 - step(wy - n * 1.2, wy - n * 1.05, V[:, 1])) * step(z + n * 0.86, z + n * 0.95, V[:, 2]))[:, None]
                    out = out + (rgb(NAIL) - out) * tip
                return out
            S.append(Soft('fore' + k, paw, [ex - r, wy - n * 2.9, z - max(r, n * 1.25)], [ex + r, ey + er * 1.1, z + max(r, n * 1.5)], paw_c, 470, 66, 'limb'))
            S[-1].calm = ([ex, ey, z], er * 1.9)

        # ----- legs -----
        lx, kx = g * w * 0.52, g * w * 0.54
        b = bare == 2 or bare == 1 and g > 0
        lt_ = lt * (1 - 0.08 * gaunt)
        s = (o.get('foot') or 1) * 0.94
        thigh = join(0.03, cone([lx, hip, 0], [kx, knee, 0], lt_ * 1.14, lt_ * 0.9), ell([lx, hip - (hip - knee) * 0.35, 0.012], [lt_ * 1.08, (hip - knee) * 0.5, lt_ * 1.12]))
        thigh = plane(thigh, [0, 0, 1], lt_ * 1.0, 0.02)
        fold = lambda f, amp: (lambda p, kx=kx: f(p) - amp * (crease(p[:, 1] * 75 + 1.4 * np.abs(np.arctan2(p[:, 0] - kx, p[:, 2])) + seed + g) - 0.3) * (0.35 + 0.65 * np.abs(np.sin(p[:, 1] * 9 + g))))
        r = lt * 1.35
        kn = [ell([kx, knee, 0], lt_ * 0.8), ell([kx, knee + 0.01, lt_ * 0.5], [lt_ * 0.5, lt_ * 0.58, lt_ * 0.42])]
        skin_leg = join(0.02, *kn, cone([kx, knee, 0], [kx, knee - 0.1, 0], lt_ * 0.8, lt_ * 0.6))
        gone = o['knee'] == k and not b
        def tear(p, kx=kx, g=g):
            q, v = (p[:, 0] - kx) / (lt_ * 0.66), (p[:, 1] - knee - 0.005) / (lt_ * 0.72)
            return np.maximum((np.hypot(q, v) - 1 - 0.28 * zig(np.arctan2(v, q) * 6 + g)) * lt_ * 0.6, -p[:, 2])
        pant_c = lambda V: rgb(pants) * (1 - 0.25 * step(0.2, 0.7, np.sin(V[:, 0] * 17 + seed) * np.sin(V[:, 1] * 15 + g)))[:, None] * (1 - 0.35 * ((1 - step(0.0, 0.02, tear(V))) if gone else 0 * V[:, 0]))[:, None]
        tf = fold(thigh, 0.016)
        S.append(Soft('leg' + k, pit(tf, tear, skin_leg) if gone else tf, [lx - r, knee - lt, -r], [lx + r, hip + lt * 1.25, r], pant_c, 140, 32, 'limb'))
        S[-1].calm = ([kx, knee, 0], lt * 1.3)
        end = knee - 0.05 * hip if b else 0.15 * max(1, s)
        cuffy = cone([kx, knee, 0], [kx, end - 0.06, 0], lt_ * 0.93, lt_ * 1.2 if b else max(lt_ * 1.12, 0.125 * s))
        def leg(p, kx=kx, end=end, cuffy=cuffy, g=g):
            a = np.arctan2(p[:, 0] - kx, p[:, 2])
            dd = cuffy(p) - 0.02 * (crease(p[:, 1] * 70 + 1.5 * np.abs(a) + g) - 0.3) * (1 - step(knee - 0.05, knee + 0.01, p[:, 1])) - 0.012 * (crease(a * 5 + seed) - 0.4) * (1 - step(end, end + 0.12, p[:, 1]))
            return smax(dd, (end + 0.028 + 0.034 * zig(a * 5 + seed + g) - p[:, 1]) * 0.7, 0.006)
        r = max(lt * 1.5, 0.17 * s)
        shin_c = lambda V, end=end: pant_c(V) * (1 - 0.38 * (1 - step(end + 0.01, end + 0.13, V[:, 1])))[:, None]
        S.append(Soft('shin' + k, pit(leg, tear, skin_leg) if gone else leg, [kx - r, end - 0.03, -r], [kx + r, knee + lt * 1.05, r], shin_c, 190, 40, 'limb'))
        S[-1].calm = ([kx, knee, 0], lt * 1.3)
        S[-1].under = end + 0.05
        if gone:
            S.append(Soft('shin' + k, skin_leg, [kx - lt, knee - 0.11, -lt], [kx + lt, knee + lt, lt], dim(skin, 0.85), 70, 28))
        yaw = g * F.get('toes', 0.24)
        spin = lambda m, kx=kx, yaw=yaw: yawed(m, kx, 0.0, yaw)
        if b:
            calf = join(0.03, cone([kx, end + 0.06, 0], [kx, 0.12 * s, -0.005], lt_ * 0.68, lt_ * 0.44), ell([kx, 0.14 * s + (knee - 0.14 * s) * 0.58, -lt_ * 0.2], [lt_ * 0.6, (knee - 0.1) * 0.26, lt_ * 0.64]), cone([kx, knee - 0.05, lt_ * 0.42], [kx, 0.16 * s, lt_ * 0.22], lt_ * 0.2, lt_ * 0.15))
            S.append(Soft('shin' + k, calf, [kx - lt, 0.1 * s, -lt], [kx + lt, end + 0.1, lt], lambda V: rgb(skin) * (0.72 + 0.28 * step(0.1, 0.28, V[:, 1]))[:, None], 110, 30))
            if end > 0.29 * s:
                S.append(Hard('shin' + k, lambda D, kx=kx, r=lt_ * 0.6, s=s: move(B.turn_profile([(r * 0.98, 0, 1, 0), (r * 1.2, 0.055 * s, 1, 0.1), (r * 1.1, 0.085 * s, 1, 0.3), (r * 0.86, 0.095 * s, 0.1, 1)], B.sides(D, r, 9, 7, 12)), [kx, 0.16 * s, -0.004]), o.get('sock') or '#cfc8b4'))
        # a worn boot: a square toe cap, a tongue, a heel
        toe = plane(slab([kx + g * 0.004, 0.082 * s, 0.17 * s], [0.088 * s, 0.056 * s, 0.1 * s], [0.112 * s, 0.128 * s], 0.05 * s), [0, 1, 0.55], (0.082 + 0.17 * 0.55 + 0.052) * s * 0.876, 0.02)
        heel = slab([kx, 0.1 * s, -0.03 * s], [0.08 * s, 0.09 * s, 0.09 * s], [0.092 * s, 0.1 * s], 0.05 * s)
        inst = cone([kx, 0.17 * s, -0.012 * s], [kx, 0.092 * s, 0.13 * s], 0.08 * s, 0.062 * s)
        tongue = slab([kx, 0.21 * s, 0.06 * s], [0.046 * s, 0.05 * s, 0.016 * s], [0.05 * s, 0.03 * s], 0.015)
        shoe = join(0.018 * s, join(0.03 * s, toe, heel, inst), tongue)
        crack = lambda p, kx=kx: np.abs(p[:, 2] - 0.105 * s - 0.03 * s * np.cos((p[:, 0] - kx) * 14)) - 0.008 * s  # the seam behind the toe cap
        shoe = (lambda f: lambda p: f(p) + 0.008 * s * (1 - step(0, 0.012, crack(p))))(shoe)
        S.append(Soft('shin' + k, (lambda p, f=shoe: smax(f(p), 0.032 - p[:, 1], 0.008)), [kx - 0.16 * s, 0.02, -0.16 * s], [kx + 0.16 * s, 0.28 * s, 0.34 * s], lambda V, crack=crack: rgb(shoes) * ((0.7 + 0.3 * step(0.05, 0.14 * s, V[:, 1])) * (1 - 0.4 * (1 - step(0.0, 0.014, crack(V)))))[:, None], 230, 44))
        S[-1].turn = spin
        S.append(Hard('shin' + k, lambda D, kx=kx, s=s, g=g: sole(kx, s, g, min(D, 0.95)), dull(g_('sole'), 0.15, 0.85) if g_('sole') else dim(shoes, 0.5)))
        S[-1].turn = spin
        if o.get('laces', True) and s < 1.35 and o['name'] != 'frog':
            yy, zz_ = 0.158 * s, 0.098 * s
            S.append(Hard('shin' + k, lambda D, kx=kx, yy=yy, zz=zz_, s=s: tube([[kx - 0.052 * s, yy - 0.016 * s, zz, 0.011 * s], [kx, yy, zz + 0.012 * s, 0.012 * s], [kx + 0.052 * s, yy - 0.016 * s, zz, 0.011 * s]], min(D, 0.69), 1, 4), g_('lace') or '#cfc8b4'))
            S[-1].turn = spin
    return S, F


# Last, because these files use what is above
for _f in sorted(glob.glob(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'crowd_*.py'))):
    _m = importlib.import_module(os.path.basename(_f)[:-3])
    TUNE.update(getattr(_m, 'TUNE', {})), DROP.update(getattr(_m, 'DROP', {})), MORE.update(getattr(_m, 'MORE', {}))
