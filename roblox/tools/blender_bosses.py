# The bosses' own clothes, hats and tools. tools/blender_people.py makes the body (head, hands, legs, shoes) and calls shapes().
# Clothes are cut from the same soft field as the body under them, so they fit; straps, sashes and buttons are laid on that field.
# Everything is in metres, y up, looking at +z. Angles around the body: 0 is the front, + is the boss's left.
import math
import numpy as np
from blender_people import (A, INK, BONE, Soft, Hard, rgb, dim, mix, step, unit, ell, cone, path, turned, smin, smax, join, cut, slope, matrix,
                            ball, torus, tube, boxy, star, rings, soften, turn_profile, own, fine, smooth)

PI = math.pi
SIDES = (('L', 1), ('R', -1))


def rot(rx=0, ry=0, rz=0):
    return matrix(0, 0, 0, dict(rx=rx, ry=ry, rz=rz))[0]


def warped(w, V, N):
    """Bends finished points, and turns their directions along."""
    e = 1e-3
    J = np.stack([(w(V + A(d) * e) - w(V - A(d) * e)) / (2 * e) for d in np.eye(3)], 2)
    return w(V), unit(np.einsum('nij,nj->ni', np.linalg.inv(J + np.eye(3) * 1e-6).transpose(0, 2, 1), N))


def onto(f, a, y, z0=0.0):
    """Where the surface of a field is, seen from the middle line: angle, height -> point."""
    a, y = np.broadcast_arrays(A(a, float), A(y, float))
    s = a.shape
    a, y = a.ravel(), y.ravel()
    t = np.linspace(1.3, 0.02, 129)
    P = np.stack([np.sin(a)[:, None] * t, np.repeat(y[:, None], 129, 1), z0 + np.cos(a)[:, None] * t], -1)
    d = f(P.reshape(-1, 3)).reshape(len(a), 129)
    k = np.clip(np.argmax(d < 0, 1), 1, 128)
    i = np.arange(len(a))
    u = np.clip(d[i, k - 1] / np.maximum(d[i, k - 1] - d[i, k], 1e-9), 0, 1)
    r = np.where((d < 0).any(1), t[k - 1] + (t[k] - t[k - 1]) * u, 0.05)
    return np.stack([np.sin(a) * r, y, z0 + np.cos(a) * r], -1).reshape(*s, 3)


def plain(pts):
    """An outline without extra rounds: [radius, height, normal out, normal up]."""
    p = A([q[:2] for q in pts], float)
    d = np.diff(p, axis=0)
    n = unit(np.stack([d[:, 1], -d[:, 0]], 1))
    m = np.concatenate([n[:1], unit(n[:-1] + n[1:]), n[-1:]])
    return [(*a, *b) for a, b in zip(p, m)]


def facing(n, up=(0, 1, 0)):
    """A turn that brings +z to n."""
    n = unit(A(n, float))
    x = unit(np.cross(A(up, float), n))
    return np.stack([x, np.cross(n, x), n], 1)


def noise(p, k, seed=0):
    return (np.sin(p[:, 0] * k + seed) * np.cos(p[:, 1] * k * 1.13 + seed * 2.1) + np.sin(p[:, 2] * k * 0.94 + p[:, 0] * k * 0.5 + seed * 0.7) * np.cos(p[:, 1] * k * 0.71 + seed)) * 0.5


class Kit:
    def __init__(s, name, o, joints, S):
        s.o, s.joints, s.S = o, joints, list(S)
        s.C, s.h = A([0, o['hy'], o['hz']]), o['head']
        s.arms = {k: (A(joints['arm' + k][1]), A(joints['fore' + k][1])) for k, _ in SIDES}
        s.wy = o['chest'] - 0.04 - o['al'] - o['fl']  # height of the wrists

    def U(s, x, y, z):
        return s.C + s.h * A([x, y, z], float)

    def drop(s, joint, kind=None, first=None):
        """Leaves out what the body had there."""
        hit = [q for q in s.S if q.joint == joint and (kind is None or type(q).__name__ == kind)][:first]
        s.S = [q for q in s.S if not any(q is x for x in hit)]

    def soft(s, joint, f, lo, hi, col, want, cells=40, tag='big', under=None, calm=None):
        q = Soft(joint, f, lo, hi, col, want, cells, tag)
        q.under, q.calm = under, calm
        s.S.append(q)
        return f

    def hard(s, joint, make, col, at=(0, 0, 0), R=None, sc=(1, 1, 1), warp=None, tag=''):
        at, sc = A(at, float), A(np.broadcast_to(sc, 3), float)
        def f(D):
            V, N, T = make(D)
            V, N = V * sc, unit(N / sc)
            if R is not None:
                V, N = V @ R.T, N @ R.T
            V = V + at
            if warp:
                V, N = warped(warp, V, N)
            return V, N, T
        s.S.append(Hard(joint, f, col, tag))

    def spin(s, joint, pts, col, at=(0, 0, 0), n=26, sc=(1, 1, 1), R=None, warp=None, bevel=0.018, curve=False, tag=''):
        """Turned on a lathe, from the bottom to the top."""
        pts = [list(p) for p in (fine([[*p, 0, 0] for p in pts]) if curve else pts)]
        prof = soften([p[:2] for p in pts], bevel) if bevel else plain(pts)
        s.hard(joint, lambda D: turn_profile(prof, max(7, int(round(n * D)))), col, at, R, sc, warp, tag)

    def ball(s, joint, c, r, col, R=None, n=1.0):
        r = A(np.broadcast_to(r, 3), float)
        s.hard(joint, lambda D: ball(1.0, D * n, (r.max(),) * 3), col, c, R, r)

    def tube(s, joint, pts, col, n=1.0, lo=5, at=(0, 0, 0), R=None, sc=(1, 1, 1), warp=None):
        s.hard(joint, lambda D: tube(pts, D, n, lo), col, at, R, sc, warp)

    def ring(s, joint, c, R_, t, col, R=None, sc=(1, 1, 1), warp=None):
        s.hard(joint, lambda D: torus(R_, t, D), col, c, R, sc, warp)

    def box(s, joint, c, size, col, R=None, r=None, warp=None):
        s.hard(joint, lambda D: boxy(*size, D, r), col, c, R, warp=warp)

    def star(s, joint, c, r, d, col, R=None):
        s.hard(joint, lambda D: star(r, d, D), col, c, R)

    def grid(s, joint, fn, nu, nv, col, closed=False, core=None, tag=''):
        """A skin fn(u, v) with u and v from 0 to 1. closed: u goes around."""
        def f(D):
            a, b = max(3, int(round(nu * D))), max(1, int(round(nv * D)))
            u = np.arange(a) / a if closed else np.linspace(0, 1, a + 1)
            g = lambda du, dv: fn(*np.broadcast_arrays((u + du)[None, :], (np.linspace(0, 1, b + 1) + dv)[:, None]))
            P, e = g(0, 0), 2e-3
            N = np.cross(g(e, 0) - g(-e, 0), g(0, e) - g(0, -e))
            L = np.linalg.norm(N, axis=-1)
            bad = L < 1e-9
            N = unit(N)
            for r, q in ((0, 1), (-1, -2)):
                if bad[r].any():
                    N[r] = unit(N[q].mean(0))
            mid = P.reshape(-1, 3).mean(0) if core is None else core(P)
            if (N * (P - mid)).sum() < 0:
                N = -N
            return rings(P, N, closed)
        s.S.append(Hard(joint, f, col, tag))

    def strip(s, joint, f, pts, th, col, m=14, closed=False, z0=0.0, puff=0.12):
        """A strap laid on a field: [angle, height, half width] and so on."""
        p = A(fine([list(q) + [0] for q in pts]) if len(pts) > 2 else pts, float)[:, :3]
        def make(D):
            k = max(2, int(round(m * D)))
            t = np.linspace(0, 1, k + 1)
            src = np.linspace(0, 1, len(p))
            c = np.stack([np.interp(t, src, p[:, i]) for i in range(3)], 1)
            R = np.maximum(np.linalg.norm((onto(f, c[:, 0], c[:, 1], z0) - [0, 0, z0])[:, [0, 2]], axis=1), 0.05)
            d = np.gradient(c[:, :2], axis=0) * np.stack([R, np.ones(k + 1)], 1)
            d = d / np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9)
            wide = p[:, 2].max()
            inner = [(-0.35, th * (1 + puff)), (0.35, th * (1 + puff))] if wide > 0.09 else [(0, th * (1 + puff))] if wide > 0.035 else []
            cross = [(-1, -0.02), (-0.9, th), *inner, (0.9, th), (1, -0.02)]
            cr = A(cross)
            a = c[:, 0][:, None] - d[:, 1][:, None] * cr[:, 0] * c[:, 2][:, None] / R[:, None]
            y = c[:, 1][:, None] + d[:, 0][:, None] * cr[:, 0] * c[:, 2][:, None]
            B = onto(f, a, y, z0)
            n = unit(slope(f, B.reshape(-1, 3), 0.01)).reshape(B.shape)
            P = B + n * cr[:, 1][None, :, None]
            if not closed:
                e0, e1 = B[0] - n[0] * 0.03, B[-1] - n[-1] * 0.03
                P = np.concatenate([e0[None], P, e1[None]])
            side = np.gradient(P, axis=0)
            run = np.gradient(P, axis=1)
            N = unit(np.cross(side, run))
            if closed:
                N[0] = N[-1] = unit(N[0] + N[-1])
            nn = np.concatenate([n[:1], n, n[-1:]]) if not closed else n
            if (N[:, 1:-1] * nn[:, 1:-1]).sum() < 0:
                N = -N
            return rings(P, N, False)
        s.S.append(Hard(joint, make, col))

    def spot(s, f, a, y, out=0.0, z0=0.0):
        """A place on a field and the turn that lies flat there."""
        p = onto(f, A([a]), A([y]), z0)
        n = unit(slope(f, p, 0.012))[0]
        return p[0] + n * out, facing(n)

    def dot(s, joint, f, a, y, r, col, flat=0.55, z0=0.0, n=1.0):
        p, R = s.spot(f, a, y, 0, z0)
        s.ball(joint, p, [r, r, r * flat], col, R, n)

    def disc(s, joint, f, a, y, r, th, col, z0=0.0, n=18):
        p, R = s.spot(f, a, y, 0, z0)
        s.spin(joint, [[0, -0.02], [r, -0.02], [r, th * 0.7], [r * 0.86, th], [0, th]], col, p, n, R=R @ rot(PI / 2))

    # ---------- parts of clothes ----------
    def sleeve(s, col, r0=None, elbow=None, wrist=None, cuff=None, cuff_r=1.35, cuff_h=0.11, end=0.03, puff=0.0, dark=0.9, trim=None):
        """A long sleeve that bends: a round elbow on both sides, folds, and a turned-up cuff."""
        o = s.o
        r0, re, rw = r0 or o['at'] * 1.2, elbow or max(o['at'], o['ft']) * 1.16, wrist or o['ft'] * 1.18
        for k, g in SIDES:
            a, e = s.arms[k]
            w = A([e[0], s.wy, e[2]])
            c = col if not isinstance(col, dict) else col[k]
            s.drop('arm' + k, 'Soft')
            top = join(0.07, ell(a + [g * 0.0, -0.005, 0], r0 * A([1.1, 1.08, 1.1])), ell(a + [g * r0 * 0.12, -o['al'] * 0.38, 0.005], [r0 * (1 + puff), o['al'] * 0.42, r0 * (1.02 + puff)]), cone(a, e, r0 * 0.95, re))
            f1 = lambda p, top=top, e=e, a=a, g=g: top(p) - 0.009 * np.sin(p[:, 1] * 44 + (p[:, 0] - e[0]) * g * 22 + p[:, 2] * 9) * step(a[1] - 0.05, a[1] - 0.16, p[:, 1])
            R = r0 * (1.25 + puff) + 0.02
            lo, hi = np.minimum(a, e) - [R, re + 0.02, R], np.maximum(a, e) + [R, r0 * 1.15 + 0.02, R]
            s.soft('arm' + k, f1, lo, hi, c, 210, 38, calm=(e, re * 1.7))
            if o.get('glove'):
                s.S = [q for q in s.S if not (q.joint == 'fore' + k and q.tag == 'limb')]
            y1 = w[1] + end
            low = join(0.05, cone(e, w, re, rw), ell(e + [g * re * 0.12, -o['fl'] * 0.34, -0.01], [re * 1.02, o['fl'] * 0.32, re * 1.05]))
            f2 = lambda p, low=low, y1=y1, w=w, g=g: smax(low(p) - 0.008 * np.sin(p[:, 1] * 50 - (p[:, 0] - w[0]) * g * 26), y1 - p[:, 1], 0.012)
            s.soft('fore' + k, f2, [e[0] - re * 1.4, y1 - 0.02, e[2] - re * 1.4], [e[0] + re * 1.4, e[1] + re + 0.02, e[2] + re * 1.4], c, 190, 34, calm=(e, re * 1.7))
            if cuff:
                q = rw * cuff_r
                # a cuff that opens towards the hand, thick, with a dark inside
                s.spin('fore' + k, [[q * 0.62, 0.03], [q * 0.86, 0.004], [q, 0.0], [q * 1.03, 0.02], [q * 0.93, cuff_h * 0.94], [q * 0.86, cuff_h], [rw * 0.8, cuff_h - 0.004]], cuff, [w[0], y1 - 0.025, w[2]], 18, bevel=0)
                if trim:
                    s.ring('fore' + k, [w[0], y1 - 0.025 + cuff_h * 0.93, w[2]], q * 0.93, 0.014, trim, rot(PI / 2))

    def short(s, col, r0=None, reach=0.62, flare=1.3, roll=True):
        """A short sleeve with a rolled edge that belongs to it."""
        o = s.o
        r0 = r0 or o['at'] * 1.22
        for k, g in SIDES:
            a, e = s.arms[k]
            s.drop('arm' + k, 'Soft', 1)
            y1 = a[1] - o['al'] * reach
            m = a + (e - a) * reach
            f = join(0.07, ell(a, r0 * A([1.08, 1.05, 1.08])), cone(a, m, r0 * 0.98, r0 * flare * 0.92))
            def g_(p, f=f, m=m, y1=y1, g=g):
                b = np.arctan2(p[:, 0] - m[0], p[:, 2] - m[2])
                d = f(p) - 0.009 * np.cos(b * 5 + g) * step(a[1], y1, p[:, 1])
                d = smax(d, y1 - p[:, 1], 0.02)
                if roll:
                    d = smin(d, np.hypot(np.hypot(p[:, 0] - m[0], p[:, 2] - m[2]) - r0 * flare * 0.94, (p[:, 1] - y1 - 0.03 - 0.01 * np.sin(b * 2)) * 0.8) - 0.03, 0.03)
                return d
            R = r0 * flare * 1.25 + 0.03
            s.soft('arm' + k, g_, [a[0] - R, y1 - 0.03, a[2] - R], [a[0] + R, a[1] + r0 * 1.15, a[2] + R], col, 260, 40, under=y1 + 0.03)

    def epaulette(s, col, fringe, r=0.2, lift=0.02, n=11, h=0.1):
        for k, g in SIDES:
            a = s.arms[k][0]
            c, R = a + [g * 0.0, s.o['at'] * 1.18 + lift, 0], rot(0, 0, g * -0.2)
            s.spin('arm' + k, [[r * 0.5, -0.035], [r * 0.94, -0.03], [r, -0.008], [r * 0.95, 0.018], [r * 0.55, 0.045], [0, 0.055]], col, c, 20, (1, 1, 0.92), R, bevel=0)
            def tassels(u, v):
                w = np.cos(u * 2 * PI * n)
                q = r * (0.88 + 0.14 * v) + 0.016 * w * (0.4 + v)
                return np.stack([np.sin(u * 2 * PI) * q, -0.015 - h * v * (0.86 + 0.14 * w), np.cos(u * 2 * PI) * q * 0.92], -1) @ R.T + c
            k_ = lambda P: P.reshape(-1, 3).mean(0)
            s.grid('arm' + k, tassels, n * 3, 2, fringe, True, k_)
            s.spin('arm' + k, [[0, 0], [r * 0.99, 0]], dim(fringe, 0.6), c - [0, h * 0.8, 0], 14, (1, 1, 0.92), R, bevel=0)


def shapes(name, o, joints, S):
    if name not in BOSSES:
        return S
    k = Kit(name, o, joints, S)
    o['tris'] = 8700
    BOSSES[name](k)
    return k.S


def bands(k, joint, f, lo, hi, cuts, want, cells=44, puff=0.0, z=None, gap=0.006, under=None):
    """One field, cut into bands of their own colour: [(from, to, colour), ...] by height (or by z). No smeared borders."""
    total = sum(b - a for a, b, _ in cuts)
    lo, hi = A(lo, float), A(hi, float)
    ax = 1 if z is None else 2
    for a, b, c in cuts:
        m, w = (a + b) / 2, (b - a) / 2
        def g(p, m=m, w=w):
            u = (p[:, ax] - m) / w
            return smax(f(p) - puff * np.sqrt(np.clip(1 - u * u, 0, 1)), np.abs(p[:, ax] - m) - w - gap, 0.012)
        l, h = lo.copy(), hi.copy()
        l[ax], h[ax] = max(lo[ax], a - 0.03), min(hi[ax], b + 0.03)
        k.soft(joint, g, l, h, c, max(60, want * (b - a) / total), cells)


def trunk(k, ys, rs, d, z=0, sh=1.0, hunch=None, join_=0.1):
    """Chest, belly and shoulders."""
    o = k.o
    parts = [turned(ys, rs, d, z)]
    parts.append(ell([0, o['chest'] - 0.2, z - o['w'] * d * 0.45], [o['w'] * 0.8, 0.24, o['w'] * d * 0.62 + (o.get('hunch', 0.05) if hunch is None else hunch)]))
    if sh:
        for g in (1, -1):
            parts.append(cone([g * o['w'] * 0.45, o['chest'] - 0.03, z], [g * (o['sh'] - o['at'] * 0.25), o['chest'] - 0.055, 0.015], o['at'] * 1.15 * sh, o['at'] * 1.12 * sh))
    return join(join_, *parts)


def folds(f, n, amp, y0, y1, seed=0):
    """Pleats that open downwards from y1 to y0."""
    return lambda p: f(p) - amp * np.cos(np.arctan2(p[:, 0], p[:, 2]) * n + 0.8 * np.sin(p[:, 1] * 6 + seed) + seed) * step(y1, y0, p[:, 1])


def tophat(k, base, h, r0, r1, col, band, brim, brim_col=None, tilt=(0, 0), lean=0.0, curl=0.05, dent=0.0, n=34, bh=0.12, z=0.0, stripes=None):
    """A felt hat: a curled brim, a waist and a crown that leans. base: height over the middle of the head."""
    C, brim_col = k.C + [0, base, z], brim_col or col
    R = rot(tilt[0], 0, tilt[1])
    def w(V):
        q = V @ R
        t = np.clip(q[:, 1] / h, 0, 1.3)
        out = q.copy()
        rr = np.hypot(q[:, 0], q[:, 2])
        out[:, 0] += lean * t * t * h
        out[:, 2] -= dent * t ** 3 * 0.25
        out[:, 1] += np.where(q[:, 1] < 0.08, curl * (q[:, 0] / brim) ** 2 * np.clip((rr - r0) / (brim - r0), 0, 1) * 2 - curl * 0.8 * (np.abs(q[:, 2]) / brim) ** 2 * np.clip((rr - r0) / (brim - r0), 0, 1), 0)
        out[:, 1] -= dent * t * np.exp(-((q[:, 0] - 0.08) ** 2 + (q[:, 2] - 0.05) ** 2) / 0.05)
        return out @ R.T + C
    k.spin('head', [[r0 * 0.8, 0.0], [brim * 0.8, -0.012], [brim * 0.98, -0.006], [brim, 0.013], [brim * 0.98, 0.032], [brim * 0.8, 0.028], [r0 * 0.95, 0.034]], brim_col, n=n, warp=w, bevel=0)
    prof = lambda t: r0 + (r1 - r0) * t ** 1.4 - 0.05 * r0 * math.sin(PI * t)
    if stripes:
        m = len(stripes)
        for i, c in enumerate(stripes):
            a, b = i / m, (i + 1) / m
            p = [[prof(a) - 0.01, a * h - 0.004], [prof(a) + 0.016, a * h + 0.012], [prof((a + b) / 2) + 0.024, (a + b) / 2 * h]] + ([[prof(b) + 0.016, b * h - 0.012], [prof(b) - 0.01, b * h + 0.004]] if i < m - 1 else [[prof(1) * 1.0, h - 0.02], [prof(1) * 0.9, h], [prof(1) * 0.5, h + 0.004], [0, h + 0.006]])
            k.spin('head', p, c, n=n - 4, warp=w, bevel=0)
    else:
        k.spin('head', [[r0, 0.0], [prof(0.25), h * 0.25], [prof(0.5), h * 0.5], [prof(0.8), h * 0.8], [prof(1), h * 0.965], [prof(1) * 0.93, h], [prof(1) * 0.5, h + 0.012], [0, h + 0.012]], col, n=n, warp=w, bevel=0.016)
    if band:
        k.spin('head', [[r0 * 0.9, 0.028], [r0 * 1.045, 0.034], [prof(bh / h) * 1.05, bh], [prof(bh / h) * 0.9, bh + 0.008]], band, n=n, warp=w, bevel=0)
    return w


def beard(k, joint, locks, col, tip=None, want=500, blend=0.05, cells=56, lines=0.012):
    """Hair in thick locks that run into each other: each lock is a list of [x, y, z, radius] in heads."""
    P = [[[*k.U(*q[:3]), k.h * q[3]] for q in l] for l in locks]
    fs = [path(fine(l)) for l in P]
    f0 = join(blend, *fs)
    f = lambda p: f0(p) - lines * np.sin(p[:, 0] * 75 + np.sin(p[:, 1] * 14) * 1.6) * 0.7
    Q = A([q for l in P for q in l])
    r = Q[:, 3].max() + 0.03
    lo, hi = Q[:, :3].min(0) - r, Q[:, :3].max(0) + r
    c0, c1 = rgb(col), rgb(tip or dim(col, 0.8))
    k.soft(joint, f, lo, hi, lambda V: c0 + (c1 - c0) * step(hi[1] - 0.08, lo[1] + 0.06, V[:, 1])[:, None], want, cells)


def boots(k, kk, x, col, trim, top, r=0.0):
    """A tall boot instead of a trouser leg: it wrinkles at the ankle and stands open at the top."""
    lt, kn = k.o['lt'], k.joints['shin' + kk][1]
    k.drop('shin' + kk, 'Soft', 1)
    k.soft('shin' + kk, ell(kn, lt * 1.02), A(kn) - lt * 1.1, A(kn) + lt * 1.1, k.o['pants'], 80, 24, 'limb', calm=(kn, lt * 1.6))
    leg = join(0.05, cone([x, 0.13, 0.0], [x, top, 0], 0.11 + r, lt * 1.13 + r), ell([x, 0.12, 0.02], 0.12 + r))
    f = lambda p: smax(leg(p) - 0.008 * np.sin(p[:, 1] * 62 + p[:, 2] * 12) * step(0.30, 0.16, p[:, 1]), p[:, 1] - top + 0.03 * np.sin((p[:, 2]) * 8), 0.012)
    k.soft('shin' + kk, f, [x - 0.24, 0.04, -0.24], [x + 0.24, top + 0.04, 0.24], col, 170, 34)
    if trim:
        k.ring('shin' + kk, [x, top - 0.02, 0], lt * 1.12 + r, 0.022, trim, rot(PI / 2 - 0.12))


# ---------- The Foreman: hard hat, open vest over a big belly, tool belt, a spanner as long as his arm ----------
def foreman(k):
    o, C, h = k.o, k.C, k.h
    k.drop('body', 'Soft', 1)
    f = trunk(k, [0.44, 0.52, 0.66, 0.84, 1.04, 1.22, 1.32, 1.36], [0.40, 0.45, 0.515, 0.54, 0.51, 0.44, 0.32, 0.12], 0.82, 0.02, hunch=0.12)
    shirt = lambda p: f(p) - 0.006 * np.sin(p[:, 1] * 40 + np.abs(p[:, 0]) * 26) * step(0.9, 1.2, p[:, 1])
    k.soft('body', shirt, [-0.7, 0.42, -0.62], [0.7, 1.42, 0.6], '#4c86cf', 330, 42)
    # the vest stands open over the belly
    gap = lambda p: np.where(p[:, 2] > 0, np.abs(p[:, 0]) - (0.10 + 0.13 * step(1.15, 0.7, p[:, 1])), 1)
    holes = lambda p: np.minimum(ell([o['sh'] + 0.05, 1.2, 0.02], [0.17, 0.24, 0.2])(p), ell([-o['sh'] - 0.05, 1.2, 0.02], [0.17, 0.24, 0.2])(p))
    over = lambda p: f(p) - 0.03
    vest = lambda p: smax(smax(smax(over(p), -gap(p), 0.03), -holes(p), 0.03), np.maximum(0.60 + 0.02 * np.cos(np.arctan2(p[:, 0], p[:, 2]) * 3) - p[:, 1], p[:, 1] - 1.34 + 0.9 * np.maximum(0, 0.2 - np.hypot(p[:, 0], p[:, 2]))), 0.025)
    k.soft('body', vest, [-0.62, 0.56, -0.66], [0.62, 1.4, 0.66], '#ff8a1f', 620, 56)
    for g in (1, -1):
        k.strip('body', over, [[g * 0.52, 0.64, 0.045], [g * 0.44, 0.9, 0.045], [g * 0.5, 1.1, 0.043], [g * 0.62, 1.24, 0.04]], 0.014, '#eaff70', 9)
    k.strip('body', over, [[0.46, 0.76, 0.045], [1.6, 0.78, 0.045], [PI, 0.78, 0.045], [2 * PI - 1.6, 0.78, 0.045], [2 * PI - 0.46, 0.76, 0.045]], 0.012, '#eaff70', 26)
    k.strip('body', f, [[0, 1.28, 0.022], [0, 0.95, 0.024], [0, 0.6, 0.022]], 0.008, '#3f74b8', 7)
    for y in (0.72, 0.87, 1.02, 1.16):
        k.dot('body', f, 0.0, y, 0.024, '#f4f8ff', 0.9)
    # belt with a buckle that has given up, and what hangs on it
    belt = join(0.02, f, lambda p: f(p) + 0.0)
    k.strip('body', belt, [[-PI, 0.55, 0.052], [-1.4, 0.555, 0.052], [0, 0.525, 0.052], [1.4, 0.555, 0.052], [PI, 0.55, 0.052]], 0.03, '#7a4a34', 28, True)
    p, R = k.spot(f, 0, 0.525, 0.035)
    k.ring('body', p, 0.062, 0.018, '#ffc31f', R, (1.25, 1, 1))
    k.box('body', p, [0.1, 0.022, 0.03], '#ffe08a', R)
    for g in (1, -1):
        p, R = k.spot(f, g * 0.95, 0.47, 0.06)
        k.box('body', p, [0.21, 0.23, 0.13], '#a0663f', R, 0.04)
        k.box('body', p + R @ A([0, 0.075, 0.02]), [0.225, 0.1, 0.135], '#8a5232', R, 0.035)
        k.ball('body', p + R @ A([0, 0.05, 0.095]), 0.018, '#ffc31f')
    p, R = k.spot(f, 1.0, 0.62, 0.05)
    k.tube('body', [[0, -0.05, 0, 0.026], [0, 0.1, 0, 0.03], [0, 0.17, 0, 0.022]], '#e8432f', at=p, R=R @ rot(0, 0, -0.3))
    k.tube('body', [[0, 0.17, 0, 0.012], [0, 0.29, 0, 0.012]], '#d5dbe6', at=p, R=R @ rot(0, 0, -0.3))
    p, R = k.spot(f, -0.95, 0.60, 0.06)
    k.tube('body', [[0.05, -0.05, 0, 0.022], [0.05, 0.18, 0, 0.022]], '#c98a4b', at=p, R=R @ rot(0, 0, 0.15))
    k.box('body', p + R @ rot(0, 0, 0.15) @ A([0.04, 0.2, 0]), [0.2, 0.075, 0.08], '#8a94a6', R @ rot(0, 0, 0.15), 0.02)
    p, R = k.spot(f, -0.42, 0.50, 0.05)
    k.spin('body', [[0, -0.04], [0.075, -0.04], [0.08, -0.02], [0.08, 0.02], [0.065, 0.04], [0, 0.04]], '#ffd23e', p, 16, R=R @ rot(PI / 2))
    k.spin('body', [[0, 0.035], [0.035, 0.035], [0.03, 0.05], [0, 0.052]], INK, p, 10, R=R @ rot(PI / 2))
    k.short('#4c86cf', 0.175, 0.66, 1.22)
    # hard hat: a dome with three ridges and a peak
    H = C + [0, 0.165, -0.015]
    lift = rot(-0.05, 0, 0.05)
    peak = lambda V: np.stack([V[:, 0], V[:, 1] - 0.10 * np.clip((V[:, 2] - H[2] - 0.3) / 0.3, 0, 1.5) ** 1.5 * (V[:, 1] < H[1] + 0.1), V[:, 2] * 1 + 0.07 * np.clip((V[:, 2] - H[2] - 0.25) / 0.3, 0, 1.5) * (V[:, 1] < H[1] + 0.1)], 1)
    k.spin('head', [[0.44, 0.0], [0.525, -0.012], [0.55, 0.006], [0.535, 0.03], [0.475, 0.055], [0.462, 0.14], [0.435, 0.25], [0.37, 0.36], [0.26, 0.44], [0.13, 0.482], [0, 0.492]], '#ffc62e', H, 32, (1, 1, 1.04), lift, peak, 0.014)
    for x in (-0.15, 0, 0.15):
        pts = []
        for t in np.linspace(-1.05, 1.15, 7):
            r = math.sqrt(1 - (x / 0.47) ** 2)
            pts.append([x * (1 - 0.15 * abs(math.sin(t))), 0.06 + 0.445 * math.cos(t) * r, math.sin(t) * 0.49 * r, 0.036 if x else 0.045])
        k.tube('head', pts, '#f5a81c', 0.8, 5, H, lift)
    k.strip('head', lambda p: ell(H, [0.47, 0.48, 0.49])(p), [[-PI, H[1] + 0.1, 0.03], [0, H[1] + 0.15, 0.03], [PI, H[1] + 0.1, 0.03]], 0.02, '#4a3a4a', 26, True, H[2])
    L, q = H + [0.0, 0.17, 0.50], rot(PI / 2 - 0.12)
    k.spin('head', [[0, -0.07], [0.09, -0.07], [0.125, -0.02], [0.13, 0.05], [0.118, 0.065], [0.1, 0.05]], '#4a4456', L, 20, R=q, bevel=0.012)
    k.spin('head', [[0, 0.03], [0.1, 0.03], [0.095, 0.055], [0.06, 0.075], [0, 0.082]], '#fffbd0', L, 18, R=q)
    # moustache: two fat halves with drooping ends
    beard(k, 'head', [l for g in (1, -1) for l in ([[g * 0.04, -0.27, 1.12, 0.10], [g * 0.3, -0.27, 1.12, 0.16], [g * 0.58, -0.4, 0.98, 0.12], [g * 0.72, -0.62, 0.86, 0.045]], [[g * 0.05, -0.22, 1.14, 0.09], [g * 0.3, -0.17, 1.1, 0.10], [g * 0.52, -0.24, 1.0, 0.07]])], '#8a4a28', '#6a351b', 420, 0.03, 60, 0.008)
    # the spanner
    x, y = k.arms['R'][1][0] - 0.01, k.wy - 0.13
    f1 = path([[x, y, -0.24, 0.042], [x, y, 0.1, 0.04], [x, y, 0.8, 0.05]])
    flat = lambda p: np.abs(p[:, 0] - x) - 0.05
    q = lambda p, r, c: np.hypot(p[:, 1] - c[0], p[:, 2] - c[1]) - r
    def wrench(p):
        d = smin(smin(np.maximum(np.abs(p[:, 1] - y) - 0.05, np.maximum(-0.2 - p[:, 2], p[:, 2] - 0.75)), q(p, 0.175, (y, 0.87)), 0.09), q(p, 0.1, (y, -0.24)), 0.05)
        u, v = (p[:, 1] - y) * math.cos(0.35) - (p[:, 2] - 0.93) * math.sin(0.35), (p[:, 1] - y) * math.sin(0.35) + (p[:, 2] - 0.93) * math.cos(0.35)
        d = smax(d, -np.maximum(np.abs(u) - 0.066, -v - 0.045), 0.015)
        d = smax(d, -q(p, 0.05, (y, -0.24)), 0.012)
        return smax(d, flat(p) - 0.012 * (np.abs(p[:, 2] - 0.3) > 0.4), 0.025)
    k.soft('foreR', wrench, [x - 0.08, y - 0.22, -0.37], [x + 0.08, y + 0.22, 1.08], '#c4ccda', 460, 84, '')
    k.tube('foreR', [[x, y, -0.13, 0.068], [x, y, 0.0, 0.074], [x, y, 0.17, 0.066]], '#e8432f')


# ---------- Tyre King: a tower of tyres, a crown of spark plugs, a royal cape ----------
def tyre(k, joint, c, r, t, w, R, col, lugs=18, wall=None):
    """r: middle of the ring, t: half its thickness, w: half its width."""
    prof = A([(-0.9, 0.7), (-0.1, 1.0), (0.72, 0.92), (1.0, 0.6), (1.0, 0.0), (1.0, -0.6), (0.72, -0.92), (-0.1, -1.0), (-0.9, -0.7)])
    def make(D):
        n = lugs * 2
        a = np.arange(n) / n * 2 * PI
        # lugs: every second step the tread is lower, and both halves are shifted a little
        P = []
        for i, (u, v) in enumerate(np.concatenate([prof, prof[:1]])):
            rr = np.full(n, r + u * t)
            if u >= 0.72:
                rr = rr - np.where(np.arange(n) % 2, 0.34, 0) * t * (1 if u > 0.9 else 0.5)
            b = a + (0.5 * PI / lugs * (0.8 if v < 0 else -0.8 if v > 0 else 0)) * (u > 0.9)
            P.append(np.stack([np.sin(b) * rr, np.full(n, v * w), np.cos(b) * rr], 1))
        P = A(P)
        du, dv = np.roll(P, -1, 1) - np.roll(P, 1, 1), np.gradient(P, axis=0)
        dv[0] = dv[-1] = P[1] - P[-2]
        N = unit(np.cross(du, dv))
        mid = np.stack([np.sin(a) * r, 0 * a, np.cos(a) * r], 1)
        if (N * (P - mid)).sum() < 0:
            N = -N
        return rings(P, N)
    def tread(V):
        q = (V - A(c)) @ R
        rr = np.hypot(q[:, 0], q[:, 2])
        return rgb(col) * (1 - 0.55 * ((np.abs(q[:, 1]) < 0.8 * w) & (rr > r + 0.4 * t) & (rr < r + 0.8 * t)))[:, None] * (1 + 0.35 * (rr > r + 0.9 * t))[:, None]
    k.hard(joint, make, tread, c, R)
    if wall:
        k.hard(joint, lambda D: torus(r + 0.28 * t, 0.02, D), wall, A(c) + R @ A([0, w * 0.985, 0]), R @ rot(PI / 2))


def tyreking(k):
    o, C, h = k.o, k.C, k.h
    k.drop('body', 'Soft', 1)
    f = trunk(k, [0.4, 0.55, 0.8, 1.05, 1.24, 1.34], [0.36, 0.40, 0.42, 0.4, 0.33, 0.14], 0.9, 0)
    k.soft('body', f, [-0.75, 0.38, -0.5], [0.75, 1.42, 0.5], '#a8cf5c', 200, 36)
    for (y, r, t, w), c, a in zip([(0.66, 0.44, 0.15, 0.125), (0.925, 0.485, 0.16, 0.13), (1.185, 0.41, 0.145, 0.12)], ['#fff6e6', '#ffc31f', '#fff6e6'], [(0.04, 0.05), (-0.03, -0.06), (0.05, 0.05)]):
        tyre(k, 'body', [0.01 * a[1] * 20, y, 0.01], r, t, w, rot(a[0], 0, a[1]), '#3a3346', 16, c)
    # hubcap buckle
    p, R = A([0, 0.63, 0.60]), rot(PI / 2 - 0.05)
    k.spin('body', [[0, -0.05], [0.18, -0.05], [0.2, -0.01], [0.195, 0.02], [0.17, 0.03], [0.15, 0.012], [0.09, 0.03], [0.06, 0.055], [0, 0.065]], '#e3e6f0', p, 24, R=R, bevel=0.01)
    for i in range(5):
        k.ball('body', p + R @ A([math.sin(i * 1.257) * 0.115, 0.022, math.cos(i * 1.257) * 0.115]), [0.03, 0.02, 0.03], INK, None, 0.5)
    k.ball('body', p + R @ A([0, 0.055, 0]), [0.05, 0.05, 0.05], '#e8432f')
    # cape: from the shoulders to the shins, with deep folds and a gold hem
    def cape(u, v, out=0.0):
        v = np.clip(v, 0, 1)
        a = (u - 0.5) * 2
        wide = 0.52 + 0.30 * v
        fold = 0.05 * v ** 0.7 * np.cos(a * 13)
        y = 1.36 - 1.02 * v - 0.05 * np.cos(a * 6.5) * v
        z = -0.56 - 0.24 * np.sin(v * 1.7) + 0.36 * np.abs(a) ** 2.6 - fold
        return np.stack([a * wide, y, z - out], -1)
    def two(lo, hi, th):
        def fn(u, v):
            # front, edge and back in one closed strip
            w = (u % 1) * 2
            s_ = np.where(w <= 1, w, 2 - w)
            return cape(s_, lo + (hi - lo) * v, np.where(w <= 1, th, -th) * np.clip(np.minimum(s_, 1 - s_) * 20, 0, 1) ** 0.5)
        return fn
    k.grid('body', two(0, 0.93, 0.018), 44, 7, '#8a2f6a', True)
    k.grid('body', two(0.92, 1.0, 0.032), 44, 1, '#ffc62e', True)
    for kk, g in SIDES:
        tyre(k, 'arm' + kk, [g * 0.63, 1.30, 0.02], 0.165, 0.085, 0.08, rot(0, 0, g * -0.62), '#3a3346', 9)
        k.spin('arm' + kk, [[0, 0], [0.125, 0], [0.13, 0.03], [0.1, 0.05], [0.05, 0.07], [0, 0.075]], '#e3e6f0', [g * 0.655, 1.33, 0.02], 16, R=rot(0, 0, g * -0.62))
        e, w = k.arms[kk][1], k.wy
        k.spin('fore' + kk, [[0.12, 0], [0.175, 0.004], [0.19, 0.05], [0.185, 0.1], [0.165, 0.13], [0.12, 0.13]], '#ffc31f', [e[0], w + 0.03, e[2]], 20)
        for i in range(5):
            b = i * 1.257
            k.ball('fore' + kk, [e[0] + math.sin(b) * 0.185, w + 0.098, e[2] + math.cos(b) * 0.185], 0.026, INK, None, 0.5)
    # crown: a rim that sits askew, plugs of different height
    H, R = C + [0.0, 0.17, -0.02], rot(-0.06, 0, 0.09)
    k.spin('head', [[0.36, 0.0], [0.43, -0.005], [0.445, 0.03], [0.425, 0.06], [0.432, 0.12], [0.455, 0.15], [0.44, 0.18], [0.36, 0.18]], '#ffc62e', H, 32, R=R, bevel=0.012)
    k.soft('head', lambda p: ell(H + [0.02, 0.14, 0], [0.4, 0.22, 0.4])(p) - 0.02 * np.cos(np.arctan2(p[:, 0], p[:, 2] - H[2]) * 7) , H + A([-0.45, -0.05, -0.45]), H + A([0.45, 0.42, 0.45]), '#8a2f6a', 170, 30)
    for i in range(7):
        a = i / 7 * 2 * PI
        s_, c_ = math.sin(a), math.cos(a)
        t = 0.22 if i % 2 else 0.31
        Q = R @ rot(c_ * 0.2, 0, s_ * -0.2)
        p = H + R @ A([s_ * 0.415, 0.13, c_ * 0.415])
        k.spin('head', [[0.05, 0.05], [0.05, t * 0.5], [0.062, t * 0.58], [0.042, t * 0.66], [0.04, t]], '#eef0f7', p, 10, R=Q, bevel=0)
        k.spin('head', [[0.06, 0], [0.088, 0.012], [0.088, 0.058], [0.05, 0.075]], '#8f9ab0', p, 8, R=Q, bevel=0)
        k.spin('head', [[0.04, t - 0.005], [0.05, t + 0.005], [0.036, t + 0.04], [0, t + 0.052]], '#ff8a1f', p, 9, R=Q, bevel=0)
        if c_ > -0.3:
            k.ball('head', H + R @ A([s_ * 0.445, 0.085, c_ * 0.445]), [0.04, 0.04, 0.04], '#4bd5f0' if i % 2 else '#ff5d7e', None, 0.6)
    # a beard in three plaits, tied with washers
    beard(k, 'jaw', [[[g * 0.75, -0.42, 0.55, 0.12], [g * 0.5, -0.78, 0.86, 0.17], [g * 0.18, -1.0, 0.98, 0.16]] for g in (1, -1)] + [[[0, -0.86, 0.98, 0.2], [0.02, -1.2, 1.06, 0.17], [-0.02, -1.5, 1.05, 0.14], [0.05, -1.75, 1.1, 0.05]], [[-0.3, -0.85, 0.94, 0.16], [-0.36, -1.12, 1.0, 0.12], [-0.42, -1.35, 0.98, 0.04]], [[0.3, -0.85, 0.94, 0.16], [0.36, -1.12, 1.0, 0.12], [0.44, -1.35, 0.98, 0.04]]], '#8a3560', '#6a2149', 420, 0.05, 56, 0.01)
    k.ring('jaw', k.U(0.0, -1.42, 1.05), 0.065, 0.02, '#ffc31f', rot(PI / 2))


# ---------- Mister Frost: rolled snow, coal, a battered hat ----------
def frost(k):
    o, C, h = k.o, k.C, k.h
    k.drop('body', 'Soft', 1)
    snow = join(0.14, ell([0, 0.70, 0.02], [0.65, 0.47, 0.60]), ell([0, 1.12, 0.0], [0.51, 0.34, 0.46]), *[ell([g * 0.5, 1.16, 0.02], 0.19) for g in (1, -1)])
    f = lambda p: snow(p) - 0.016 * noise(p, 11, 1) - 0.007 * noise(p, 27, 4)
    c = lambda V: mix('#ffffff', '#cfe4f7', step(0.9, 0.3, V[:, 1])[:, None])
    k.soft('body', f, [-0.74, 0.2, -0.66], [0.74, 1.42, 0.68], c, 760, 50)
    for y, s_ in ((0.62, 1), (0.84, 0.95), (1.03, 0.85)):
        p, R = k.spot(f, -0.03, y, 0.012)
        k.soft('body', lambda q, p=p, s_=s_: ell(p, 0.07 * s_)(q) - 0.012 * noise(q, 38, y), p - 0.1, p + 0.1, '#33304a', 80, 18, '')
    # scarf: two thick turns and a long end with tassels
    r1 = lambda V: np.stack([V[:, 0], V[:, 1] + 0.035 * np.sin(np.arctan2(V[:, 0], V[:, 2]) * 2 + 0.7) , V[:, 2]], 1)
    n_ = lambda p, y, r, t, s_: np.hypot(np.hypot(p[:, 0], (p[:, 2] - 0.06) / 0.94) - r, (p[:, 1] - y - 0.03 * np.sin(np.arctan2(p[:, 0], p[:, 2]) * 2 + s_)) * 0.92) - t - 0.007 * np.cos(np.arctan2(p[:, 0], p[:, 2]) * 11 + p[:, 1] * 40)
    k.soft('body', lambda p: smin(n_(p, 1.30, 0.40, 0.095, 0.7), n_(p, 1.41, 0.37, 0.075, 2.4), 0.02), [-0.56, 1.14, -0.5], [0.56, 1.56, 0.62], '#e8432f', 460, 52)
    on = lambda p: f(p) - 0.012
    ys = np.linspace(1.24, 0.60, 8)
    for i in range(7):
        a0, a1 = 0.50 - 0.012 * i, 0.50 - 0.012 * (i + 1)
        k.strip('body', on, [[a0, ys[i] + 0.004, 0.115 + 0.002 * i], [a1, ys[i + 1] - 0.004, 0.117 + 0.002 * i]], 0.055, '#fff6e6' if i % 2 else '#e8432f', 2)
    for i in range(5):
        p, R = k.spot(on, 0.42 + (i - 2) * 0.085, 0.58, 0.04)
        k.tube('body', [[*p, 0.024], [*(p + [0, -0.06, 0.012]), 0.028], [*(p + [0.004, -0.11, 0.0]), 0.012]], '#fff6e6', 1, 5)
    # ice grows on the shoulders
    for kk, g in SIDES:
        a = k.arms[kk][0]
        spikes = [[(0, 0.06, 0), (0.07, 0.47, -0.02), 0.095], [(0.1, 0.03, 0.06), (0.27, 0.30, 0.12), 0.08], [(0.06, 0.03, -0.09), (0.18, 0.32, -0.2), 0.08], [(-0.07, 0.07, 0.06), (-0.1, 0.27, 0.12), 0.07]]
        if g < 0:
            spikes = [spikes[1], [(0, 0.06, 0), (0.02, 0.36, 0.0), 0.1], spikes[2]]
        q = join(0.025, *[cone(a + A(s_) * [g, 1, 1], a + A(e) * [g, 1, 1], r, 0.006) for s_, e, r in spikes])
        k.soft('arm' + kk, q, a + A([-0.34, -0.06, -0.28]), a + A([0.34, 0.52, 0.28]), lambda V, a=a: mix('#4fb4ee', '#dff6ff', step(a[1] + 0.04, a[1] + 0.42, V[:, 1])[:, None]), 190, 52, '')
        k.drop('arm' + kk, 'Soft', 1)
        e = k.arms[kk][1]
        s1 = join(0.06, ell(a, 0.2), cone(a, e, 0.175, 0.15), ell((a + e) / 2 + [g * 0.02, 0, 0], [0.18, 0.16, 0.18]))
        k.soft('arm' + kk, lambda p, s1=s1: s1(p) - 0.012 * noise(p, 16, 2), a - A([0.27, 0.52, 0.27]), a + A([0.27, 0.25, 0.27]), '#f1f8ff', 190, 34, calm=(e, 0.26))
        k.S = [q for q in k.S if not (q.joint == 'fore' + kk and q.tag == 'limb')]
        s2 = join(0.05, cone(e, [e[0], k.wy, e[2]], 0.138, 0.13), ell(e + [g * 0.015, -0.13, 0], [0.165, 0.12, 0.165]))
        k.soft('fore' + kk, lambda p, s2=s2: s2(p) - 0.01 * noise(p, 16, 5), e - A([0.24, 0.42, 0.24]), e + A([0.24, 0.2, 0.24]), '#f1f8ff', 130, 30, calm=(e, 0.26))
        q = lambda p, e=e: np.hypot(np.hypot(p[:, 0] - e[0], p[:, 2] - e[2]) - 0.135, (p[:, 1] - k.wy - 0.045) * 0.8) - 0.062 - 0.012 * noise(p, 34, 1)
        k.soft('fore' + kk, q, [e[0] - 0.24, k.wy - 0.06, e[2] - 0.24], [e[0] + 0.24, k.wy + 0.15, e[2] + 0.24], '#fff6ea', 190, 34)
        x = g * o['w'] * 0.54
        q = lambda p, x=x: np.hypot(np.hypot(p[:, 0] - x, p[:, 2] + 0.015) - 0.135, (p[:, 1] - 0.285) * 0.85) - 0.055 - 0.012 * noise(p, 34, 3)
        k.soft('shin' + kk, q, [x - 0.23, 0.2, -0.25], [x + 0.23, 0.38, 0.22], '#dcecfb', 150, 32)
    # carrot
    pts = [[*k.U(0, -0.1, 0.9), 0.088], [*k.U(0.02, -0.06, 1.35), 0.075], [*k.U(0.08, -0.1, 1.85), 0.045], [*k.U(0.2, -0.05, 2.25), 0.012]]
    q = path(fine(pts))
    k.soft('head', lambda p, q=q: q(p) - 0.004 * np.sin(p[:, 2] * 90 + p[:, 0] * 8), k.U(-0.3, -0.45, 0.8), k.U(0.45, 0.25, 2.4), lambda V: mix('#ff9a2f', '#f0701a', step(C[2] + 0.5, C[2] + 0.95, V[:, 2])[:, None]), 170, 50, '')
    # icicles for a beard
    for x, l, r in ((-0.42, 0.42, 0.10), (-0.2, 0.62, 0.115), (0.04, 0.8, 0.125), (0.28, 0.55, 0.11), (0.48, 0.36, 0.09)):
        z = 0.98 - 0.5 * x * x
        k.tube('jaw', [[*k.U(x, -0.62, z - 0.12), h * r], [*k.U(x * 1.02, -0.62 - l * 0.45, z), h * r * 0.8], [*k.U(x * 1.0, -0.62 - l, z + 0.02), h * 0.015]], '#8fdcfb')
    w = tophat(k, 0.27, 0.50, 0.40, 0.47, '#35508a', '#4bd5f0', 0.60, tilt=(-0.10, -0.10), lean=0.12, curl=0.07, dent=0.10, bh=0.13)
    # snow on the brim, a sprig, and a feather of frost
    P = lambda *q: w(A([q], float))[0]
    R = rot(-0.10, 0, -0.10)
    q = join(0.05, *[ell(C + R @ A(p) + [0, 0.27, 0], r) for p, r in (((-0.45, 0.075, 0.12), [0.13, 0.05, 0.13]), ((-0.40, 0.08, 0.27), [0.11, 0.055, 0.1]), ((-0.28, 0.06, 0.41), [0.1, 0.045, 0.08]))])
    k.soft('head', q, C + A([-0.68, 0.24, -0.1]), C + A([-0.1, 0.5, 0.6]), '#ffffff', 130, 34, '')
    b = C + R @ A([0.27, 0.10, 0.33]) + [0, 0.27, 0]
    for a_, l in ((0.5, 0.17), (-0.35, 0.18)):
        k.ball('head', b + A([math.sin(a_) * l * 0.6, math.cos(a_) * l * 0.6, 0.02]), [0.045, l * 0.62, 0.02], '#4fa85a', rot(0, 0.5, -a_))
    for x, y in ((0, 0), (0.05, 0.03), (0.0, 0.055)):
        k.ball('head', b + [x - 0.01, y - 0.02, 0.035], 0.032, '#e8432f', None, 0.8)


# ---------- The Ringmaster: tail coat, curled moustache, a hat that cannot stand still ----------
def ringmaster(k):
    o, C, h = k.o, k.C, k.h
    k.drop('body', 'Soft', 1)
    f = trunk(k, [0.60, 0.72, 0.86, 1.02, 1.2, 1.36, 1.44, 1.475], [0.27, 0.315, 0.30, 0.305, 0.365, 0.33, 0.24, 0.11], 0.86, 0, hunch=0.02)
    k.soft('body', f, [-0.6, 0.58, -0.4], [0.6, 1.52, 0.4], '#fff3df', 260, 40)
    over = lambda p: f(p) - 0.032
    # the coat: closed at the breast, cut away in front, two long tails behind
    front = lambda p: np.where(p[:, 2] > -0.02, np.abs(p[:, 0]) - (0.045 + 0.30 * step(1.0, 0.72, p[:, 1]) + 0.12 * step(1.12, 1.38, p[:, 1])), 1)
    coat = lambda p: smax(smax(over(p), -front(p), 0.02), 0.70 - p[:, 1], 0.02)
    k.soft('body', coat, [-0.6, 0.67, -0.46], [0.6, 1.5, 0.46], '#c9264e', 560, 54)
    def tail(g, col, th, inset):
        def fn(u, v):
            w, v = (u % 1) * 2, np.clip(v, 0, 1)
            s_ = np.where(w <= 1, w, 2 - w)
            side = np.where(w <= 1, 1, -1) * np.clip(np.minimum(s_, 1 - s_) * 12, 0, 1) ** 0.5
            a = (s_ - 0.5) * 2 * (1 - inset)
            wide = 0.165 * (1 - 0.72 * v ** 2.2) + 0.012
            y = 0.94 - 0.70 * v * (1 - inset * 0.15) - 0.03 * a * g * v
            x = g * (0.15 + 0.07 * v) + a * wide
            z = -0.255 - 0.16 * np.sin(v * 2.0) - 0.05 * v * v + 0.55 * np.maximum(0, np.abs(x) - 0.10) ** 1.4 - 0.03 * np.cos(a * 4) * v
            return np.stack([x, y, z - side * th - (0.004 if inset else 0)], -1)
        k.grid('body', fn, 18, 7, col, True)
    for g in (1, -1):
        tail(g, '#ffc31f', 0.02, 0.0)
        tail(g, '#b71f45', 0.034, 0.14)
        # lapels and gold edge
        k.strip('body', over, [[g * 0.60, 1.40, 0.03], [g * 0.40, 1.28, 0.075], [g * 0.27, 1.14, 0.062], [g * 0.14, 1.0, 0.02]], 0.022, '#2c1a33', 9)
        k.strip('body', over, [[g * 0.17, 0.99, 0.014], [g * 0.42, 0.89, 0.016], [g * 0.95, 0.77, 0.016], [g * 1.5, 0.73, 0.016]], 0.014, '#ffc31f', 9)
        for y, a in ((0.965, 0.34), (1.07, 0.42)):
            k.dot('body', over, g * a, y, 0.034, '#ffd766', 0.7)
    for y in (0.80, 0.90):
        k.dot('body', f, 0, y, 0.024, '#ffc31f', 0.8)
    # the biggest bow in town
    b = A([0, 1.40, 0.30])
    q = join(0.03, *[join(0.03, cone(b + [g * 0.03, 0, 0], b + [g * 0.20, 0.0, -0.02], 0.03, 0.095)) for g in (1, -1)])
    k.soft('body', lambda p, q=q: smax(q(p) - 0.006 * np.cos((p[:, 1] - b[1]) * 70), np.abs(p[:, 2] - b[2] + np.abs(p[:, 0]) * 0.18) - 0.05, 0.03), b - [0.32, 0.13, 0.12], b + [0.32, 0.13, 0.09], '#ffc31f', 230, 44)
    k.ball('body', b + [0, 0, 0.03], [0.05, 0.055, 0.045], '#f59f1a')
    k.sleeve('#c9264e', 0.125, 0.115, 0.115, '#ffc31f', 1.35, 0.12, 0.05, 0.08)
    k.epaulette('#ffc31f', '#ffe08a', 0.175, -0.005, 9, 0.075)
    for kk, g in SIDES:
        x = g * o['w'] * 0.54
        boots(k, kk, x, '#2c1a33', '#ffc31f', 0.36)
    # moustache: wax and pride
    for g in (1, -1):
        pts = [[g * 0.02, -0.24, 1.12, 0.07], [g * 0.24, -0.33, 1.12, 0.125], [g * 0.55, -0.40, 1.02, 0.09], [g * 0.92, -0.36, 0.90, 0.065], [g * 1.14, -0.14, 0.84, 0.052], [g * 1.02, 0.04, 0.88, 0.044], [g * 0.88, -0.06, 0.93, 0.038]]
        k.tube('head', [[*k.U(*p[:3]), h * p[3]] for p in pts], '#33203c', 1.2, 7)
    k.tube('jaw', [[*k.U(0, -0.74, 0.98), h * 0.10], [*k.U(0.0, -0.95, 1.05), h * 0.08], [*k.U(0.03, -1.15, 1.06), h * 0.02]], '#33203c')
    w = tophat(k, 0.25, 0.80, 0.375, 0.46, '#8a2fd0', None, 0.62, '#2c1a33', (-0.04, 0.05), 0.22, 0.10, 0.0, 34, stripes=['#ffc31f', '#8a2fd0', '#fff6e6', '#8a2fd0', '#fff6e6', '#8a2fd0'])
    p = w(A([[0.0, 0.10, 0.40]]))[0]
    k.star('head', p, 0.14, 0.05, '#ffe27a', rot(-0.05, 0, 0.1))
    p = w(A([[0.33, 0.12, 0.2]]))[0]
    for i, (a, l) in enumerate(((0.35, 0.42), (0.65, 0.34))):  # feathers
        q = p + A([math.sin(a) * l * 0.5, math.cos(a) * l * 0.5, -0.02 * i])
        k.ball('head', q, [0.055, l * 0.55, 0.022], ['#4bd5f0', '#ff5d7e'][i], rot(0.1, 0.5, -a))
    # cane with a star
    x, y = k.arms['R'][1][0], k.wy - 0.12
    k.tube('foreR', [[x, y, -0.25, 0.03], [x, y, 0.3, 0.032], [x, y, 0.82, 0.03]], '#2c1a33')
    k.spin('foreR', [[0.02, 0], [0.045, 0.01], [0.05, 0.05], [0.04, 0.09], [0.0, 0.1]], '#ffc31f', [x, y, 0.76], 12, R=rot(PI / 2))
    k.ball('foreR', [x, y, -0.26], 0.07, '#ffc31f')
    k.star('foreR', [x, y, 0.94], 0.18, 0.07, '#ffe27a')


# ---------- DJ Moan: a wave of hair, star glasses, speakers for shoulders ----------
def dj(k):
    o, C, h = k.o, k.C, k.h
    P, T, Y, N = '#ff5fb0', '#4bf0e0', '#ffe27a', '#120c20'
    k.drop('body', 'Soft', 1)
    f = trunk(k, [0.50, 0.60, 0.76, 0.96, 1.18, 1.34, 1.42], [0.39, 0.44, 0.45, 0.43, 0.42, 0.32, 0.13], 0.84, 0)
    jacket = lambda p: f(p) - 0.012 * np.cos(np.arctan2(p[:, 0], p[:, 2]) * 9 + np.sin(p[:, 1] * 9)) * step(0.85, 0.6, p[:, 1])
    k.soft('body', jacket, [-0.72, 0.46, -0.5], [0.72, 1.5, 0.5], '#33296a', 420, 46)
    # a hood, open at the neck, with cords
    H = lambda p: smax(np.hypot(np.hypot(p[:, 0], (p[:, 2] + 0.02) / 1.05) - 0.27, (p[:, 1] - 1.40 + 0.28 * p[:, 2]) * 0.8) - 0.085, -(p[:, 2] + 0.0) * 0 - 1, 0.01)
    k.soft('body', H, [-0.42, 1.2, -0.44], [0.42, 1.62, 0.42], '#4a3d94', 260, 40)
    k.strip('body', f, [[0, 1.27, 0.02], [0, 1.0, 0.02], [0, 0.6, 0.02]], 0.016, '#d5d3e4', 5)
    for g, c in ((1, T), (-1, P)):
        kk = 'L' if g > 0 else 'R'
        k.strip('body', f, [[g * 0.42, 1.30, 0.03], [g * 0.50, 1.05, 0.04], [g * 0.72, 0.80, 0.045], [g * 1.1, 0.66, 0.045]], 0.02, c, 8)
        k.tube('body', [[g * 0.09, 1.31, 0.33, 0.013], [g * 0.11, 1.18, 0.40, 0.013], [g * 0.10, 1.08, 0.41, 0.02]], '#ffffff', 1, 5)
        # speaker: a soft wooden box with two cones that push out
        Q, c0 = rot(0.06, g * -0.14, g * -0.16), A([g * 0.67, 1.63, -0.12])
        def cab(V, c0=c0, Q=Q):
            q = (V - c0) @ Q
            m = 1 + 0.06 * np.cos(q[:, 1] * 4)
            return (q * np.stack([m, 0 * m + 1, m], 1)) @ Q.T + c0
        k.box('body', c0, [0.50, 0.68, 0.42], '#2b2050', Q, 0.07, cab)
        k.box('body', c0 + Q @ A([0, 0.325, 0]), [0.53, 0.075, 0.45], c, Q, 0.035, cab)
        k.box('body', c0 + Q @ A([0, -0.325, 0]), [0.53, 0.06, 0.45], c, Q, 0.03, cab)
        for y, r in ((-0.105, 0.185), (0.185, 0.105)):
            at = c0 + Q @ A([0, y, 0.21])
            R = Q @ rot(PI / 2)
            k.spin('body', [[r * 0.8, 0], [r, 0.0], [r * 1.03, 0.03], [r * 0.95, 0.048], [r * 0.84, 0.035]], c, at, 22, R=R, bevel=0)
            k.spin('body', [[r * 0.86, 0.036], [r * 0.6, 0.012], [r * 0.38, 0.008]], N, at, 20, R=R, bevel=0)
            k.spin('body', [[r * 0.42, 0.0], [r * 0.36, 0.035], [r * 0.2, 0.06], [0, 0.068]], Y, at, 14, R=R, bevel=0)
        # wristbands and glowing seams
        e, w = k.arms[kk][1], k.wy
        k.spin('fore' + kk, [[0.10, 0], [0.142, 0.004], [0.158, 0.035], [0.142, 0.068], [0.10, 0.07]], c, [e[0], w + 0.02, e[2]], 18, bevel=0)
        k.spin('fore' + kk, [[0.10, 0], [0.145, 0.004], [0.16, 0.03], [0.146, 0.056], [0.10, 0.06]], Y, [e[0], w + 0.10, e[2]], 18, bevel=0)
        x = g * o['w'] * 0.54
        k.spin('shin' + kk, [[0.12, 0.0], [0.185, 0.002], [0.205, 0.035], [0.19, 0.075], [0.13, 0.08]], c, [x, 0.17, 0], 18, bevel=0)
        # headphones
        R = rot(0, 0, -g * PI / 2)
        at = C + [g * 0.415, 0.0, -0.02]
        k.spin('head', [[0.12, -0.02], [0.165, -0.01], [0.185, 0.03], [0.165, 0.075], [0.12, 0.08]], '#3a2f60', at, 20, R=R, bevel=0)
        k.spin('head', [[0.15, 0.06], [0.17, 0.07], [0.165, 0.12], [0.12, 0.15], [0, 0.155]], Y, at, 20, R=R, bevel=0.012)
        k.star('head', at + [g * 0.15, 0, 0], 0.085, 0.022, c, rot(0, g * PI / 2, 0))
        # glasses
        R = rot(-0.05, g * 0.26, g * 0.12)
        at = k.U(g * 0.46, 0.17, 0.93)
        k.star('head', at, 0.215, 0.05, c, R)
        k.star('head', at + R @ A([0, 0, 0.024]), 0.145, 0.045, '#2a1c4a', R)
        k.ball('head', at + R @ A([-0.045, 0.045, 0.082]), [0.026, 0.013, 0.008], '#ffffff', R @ rot(0, 0, 0.6), 0.7)
        k.tube('head', [[*k.U(g * 0.78, 0.18, 0.72), 0.014], [*k.U(g * 1.0, 0.1, 0.1), 0.014]], c, 1, 5)
    k.tube('head', [[*k.U(-0.14, 0.14, 1.03), 0.018], [*k.U(0, 0.19, 1.06), 0.018], [*k.U(0.14, 0.14, 1.03), 0.018]], Y, 1, 5)
    # headband over the hair
    a = np.linspace(-1.5, 1.5, 9)
    k.tube('head', [[*(C + [math.sin(t) * 0.475, math.cos(t) * 0.49, -0.02]), 0.042] for t in a], Y, 1, 7)
    # the wave: locks that rise from the middle and break forwards
    L = []
    for i, (z, top, fz, r) in enumerate(((0.62, 1.40, 1.05, 0.30), (0.25, 1.72, 0.75, 0.36), (-0.2, 1.86, 0.2, 0.38), (-0.62, 1.55, -0.45, 0.33), (-0.88, 1.0, -1.0, 0.27))):
        s_ = (-1) ** i * 0.10
        L.append([[s_, 0.55, z * 0.8, r], [s_ * 0.6, 1.0, z * 0.95 + 0.0, r * 0.98], [-s_, top, (z + fz) / 2, r * 0.72], [-s_ * 1.5, top + 0.1, fz + 0.18, r * 0.42], [-s_, top - 0.12, fz + 0.38, r * 0.14]])
    beard(k, 'head', L[::2], '#ff4fa6', '#ff86c6', 420, 0.05, 52, 0.012)
    beard(k, 'head', L[1::2], '#ff86c6', '#ff4fa6', 340, 0.05, 52, 0.012)
    # the desk
    D0, Q = A([0, 0.70, 0.52]), rot(0.12)
    k.box('body', D0, [0.92, 0.12, 0.46], '#e6e4f2', Q, 0.045)
    k.box('body', D0 + Q @ A([0, -0.07, 0]), [0.84, 0.06, 0.40], '#5a4ca8', Q, 0.03)
    for g, c in ((1, P), (-1, T)):
        at = D0 + Q @ A([g * 0.25, 0.06, 0.0])
        k.spin('body', [[0.19, 0], [0.195, 0.018], [0.18, 0.03], [0.13, 0.027], [0.075, 0.03]], N, at, 24, R=Q, bevel=0)
        k.spin('body', [[0.08, 0.026], [0.074, 0.036], [0.015, 0.036], [0, 0.045]], c, at, 14, R=Q, bevel=0)
        k.tube('body', [[*(D0 + Q @ A([g * 0.44, 0.09, -0.15])), 0.012], [*(D0 + Q @ A([g * 0.42, 0.115, 0.05])), 0.011], [*(D0 + Q @ A([g * 0.34, 0.10, 0.11])), 0.016]], '#ffffff', 1, 5)
        k.tube('body', [[g * 0.44, 0.74, 0.40, 0.024], [g * 0.56, 0.95, 0.30, 0.024], [g * 0.44, 1.30, 0.16, 0.026]], '#5a4ca8', 1, 5)
    for i, (y, c) in enumerate(zip((0.05, -0.06, 0.0), (P, T, '#9be05a'))):
        k.box('body', D0 + Q @ A([(i - 1) * 0.035, 0.07, y]), [0.024, 0.035, 0.05], c, Q, 0.008)
    for i, c in enumerate((P, Y, T, '#9be05a', '#ff8a1f')):
        k.ball('body', D0 + Q @ A([(i - 2) * 0.15, -0.005, 0.232]), [0.032, 0.032, 0.02], c, None, 0.6)
    # a chain with a record on it
    a = np.linspace(-1.5, 1.5, 11)
    ch = [onto(f, A([t]), A([0.955 + 0.33 * (abs(t) / 1.5) ** 1.7]))[0] for t in a * 0.62]
    k.tube('body', [[*(p + unit(p * [1, 0, 1]) * 0.025), 0.027 if i % 2 else 0.034] for i, p in enumerate(ch)], '#ffc31f', 1, 6)
    p, R = k.spot(f, 0, 0.93, 0.05)
    k.spin('body', [[0, -0.02], [0.125, -0.02], [0.13, 0.01], [0.11, 0.025], [0, 0.02]], '#ffc31f', p, 20, R=R @ rot(PI / 2), bevel=0)
    k.star('body', p + R @ A([0, 0, 0.02]), 0.085, 0.03, '#fff6e6', R)
    k.short('#4a3d94', 0.155, 0.72, 1.12)


# ---------- Captain Soggy: open coat over a striped jersey, a beard of weed, a peg leg, an anchor ----------
def captain(k):
    o, C, h = k.o, k.C, k.h
    N, G = '#2f4f8a', '#ffc31f'
    k.drop('body', 'Soft', 1)
    f = trunk(k, [0.46, 0.58, 0.74, 0.92, 1.12, 1.30, 1.40, 1.44], [0.40, 0.46, 0.515, 0.525, 0.48, 0.42, 0.30, 0.12], 0.86, 0.02)
    st, y = [], 0.44
    for i in range(8):
        st.append((y, y + 0.124, '#fff6e6' if i % 2 == 0 else '#e8432f'))
        y += 0.124
    fr = lambda p: smax(f(p), -p[:, 2] - 0.02, 0.02)
    bands(k, 'body', fr, [-0.5, 0.42, -0.05], [0.5, 1.46, 0.64], st, 520, 36, 0.006)
    # the coat: open, wide at the knees, wet folds
    flare = turned([0.26, 0.42, 0.60, 0.80], [0.70, 0.62, 0.54, 0.48], 0.86, 0.0)
    body = join(0.10, lambda p: f(p) - 0.035, flare)
    body = folds(body, 9, 0.032, 0.28, 0.72, 0.6)
    gap = lambda p: np.where(p[:, 2] > -0.05, np.abs(p[:, 0]) - (0.13 + 0.05 * step(1.0, 1.35, p[:, 1]) + 0.20 * step(0.75, 0.3, p[:, 1])), 1)
    hollow = turned([0.10, 0.42, 0.62, 0.70], [0.66, 0.575, 0.47, 0.1], 0.86, 0.0)
    hem = lambda p: 0.29 + 0.03 * np.sin(np.arctan2(p[:, 0], p[:, 2]) * 5 + 1)
    coat = lambda p: smax(smax(smax(body(p), -gap(p), 0.03), -hollow(p), 0.02), hem(p) - p[:, 1], 0.02)
    k.soft('body', coat, [-0.80, 0.24, -0.72], [0.80, 1.5, 0.74], N, 900, 62, under=0.36)
    solid = body
    k.strip('body', solid, [[-2 * PI + 0.62, 0.335, 0.022], [-PI * 1.5, 0.32, 0.022], [-PI, 0.335, 0.022], [-PI / 2, 0.32, 0.022], [-0.62, 0.335, 0.022]], 0.012, G, 34)
    for g in (1, -1):
        k.strip('body', solid, [[g * 0.40, 1.36, 0.05], [g * 0.52, 1.24, 0.085], [g * 0.52, 1.04, 0.075], [g * 0.40, 0.86, 0.035]], 0.024, '#3f66ad', 8)
        for y in (0.80, 0.98, 1.15):
            k.dot('body', lambda p: solid(p) - 0.014, g * (0.66 if y > 0.9 else 0.55), y, 0.042, G, 0.6)
    # belt over it all
    b = join(0.03, lambda p: f(p) - 0.03, body)
    k.strip('body', b, [[-PI, 0.66, 0.05], [-1.4, 0.665, 0.05], [0, 0.63, 0.05], [1.4, 0.665, 0.05], [PI, 0.66, 0.05]], 0.03, '#4a3440', 28, True)
    p, R = k.spot(b, 0, 0.63, 0.045)
    k.ring('body', p, 0.078, 0.022, G, R, (1.2, 1, 1))
    k.tube('body', [[*(p + [-0.09, 0, 0.01]), 0.016], [*(p + [0.04, 0, 0.02]), 0.014]], '#ffe08a', 1, 5)
    # stand-up collar
    def col_(u, v):
        w = (u % 1) * 2
        s_ = np.where(w <= 1, w, 2 - w)
        a = 0.55 + s_ * (2 * PI - 1.1)
        r = 0.27 + 0.10 * np.clip(v, 0, 1) + np.where(w <= 1, 0.018, -0.018)
        return np.stack([np.sin(a) * r, 1.36 + 0.17 * v - 0.03 * np.cos(a), np.cos(a) * r * 0.95 + 0.0], -1)
    k.grid('body', col_, 36, 2, '#3f66ad', True)
    k.sleeve(N, 0.165, 0.155, 0.155, G, 1.3, 0.13, 0.05, 0.06)
    k.epaulette(G, '#ffe08a', 0.21, 0.0, 12, 0.09)
    # hat: a soft white crown that hangs to one side, a band, a shiny peak
    H, R = C + [0, 0.24, -0.03], rot(-0.10, 0, 0.07)
    def sag(V):
        q = (V - H) @ R
        t = np.clip((q[:, 1] - 0.14) / 0.2, 0, 1)
        q = q.copy()
        q[:, 0] += 0.07 * t
        q[:, 1] -= 0.07 * t * (q[:, 0] > 0) * (q[:, 0] / 0.45) - 0.03 * t * (q[:, 2] > 0)
        return q @ R.T + H
    k.spin('head', [[0.36, 0.0], [0.42, 0.0], [0.435, 0.03], [0.435, 0.13], [0.40, 0.15]], N, H, 30, R=R, bevel=0.01)
    k.spin('head', [[0.40, 0.14], [0.50, 0.19], [0.535, 0.245], [0.51, 0.29], [0.40, 0.325], [0.2, 0.34], [0, 0.34]], '#fffaf0', H, 32, R=R, warp=sag, bevel=0)
    k.spin('head', [[0.42, 0.035], [0.45, 0.045], [0.45, 0.075], [0.42, 0.085]], G, H, 30, R=R, bevel=0)
    def peak(u, v):
        w = (u % 1) * 2
        s_ = np.where(w <= 1, w, 2 - w)
        a = (s_ - 0.5) * 2.3
        r = 0.40 + v * 0.26 * np.cos(a * 1.25) ** 0.7
        q = np.stack([np.sin(a) * r, 0.03 - 0.16 * v ** 1.5 * np.cos(a * 1.2) + np.where(w <= 1, 0.014, -0.014), np.cos(a) * r], -1)
        return q @ R.T + H
    k.grid('head', peak, 30, 4, '#2a2038', True)
    at = H + R @ A([0, 0.10, 0.44])
    k.ring('head', at + R @ A([0, 0.075, 0]), 0.032, 0.013, G, R)
    k.tube('head', [[*(at + R @ A([0, 0.05, 0.005])), 0.015], [*(at + R @ A([0, -0.055, 0.015])), 0.015]], G, 1, 5)
    k.tube('head', [[*(at + R @ A([-0.07, -0.015, 0.0])), 0.008], [*(at + R @ A([0, -0.065, 0.015])), 0.017], [*(at + R @ A([0.07, -0.015, 0.0])), 0.008]], G, 1, 5)
    # the gull that lives there
    B = H + R @ A([0.10, 0.33, -0.02])
    gull = join(0.05, ell(B + [0, 0.13, -0.02], [0.13, 0.12, 0.19], rot(0.25)), cone(B + [0, 0.18, 0.08], B + [0.0, 0.33, 0.15], 0.075, 0.07), ell(B + [0, 0.35, 0.16], 0.088), cone(B + [0, 0.15, -0.15], B + [0, 0.17, -0.31], 0.06, 0.02))
    k.soft('head', gull, B - [0.2, 0.06, 0.38], B + [0.2, 0.5, 0.32], '#ffffff', 330, 50, '')
    for g in (1, -1):
        k.ball('head', B + [g * 0.115, 0.145, -0.06], [0.03, 0.075, 0.16], '#9fb0c4', rot(0.3, g * -0.12, 0), 0.9)
        k.ball('head', B + [g * 0.068, 0.375, 0.21], [0.018, 0.022, 0.018], INK, None, 0.6)
        k.tube('head', [[*(B + [g * 0.045, 0.05, 0.0]), 0.012], [*(B + [g * 0.05, -0.02, 0.02]), 0.018]], '#ff8a1f', 1, 5)
    k.tube('head', [[*(B + [0, 0.345, 0.22]), 0.032], [*(B + [0, 0.335, 0.31]), 0.024], [*(B + [0, 0.305, 0.36]), 0.010]], '#ff9a2f', 1, 6)
    # weed for a beard
    L = lambda x, y, z, l, b, r=0.15: [[x, y, z, r], [x * 1.12 + b * 0.5, y - l * 0.38, z + 0.07, r * 1.02], [x * 1.18 - b * 0.4, y - l * 0.72, z + 0.02, r * 0.8], [x * 1.25 + b, y - l, z + 0.09, r * 0.16]]
    beard(k, 'jaw', [L(0, -0.80, 0.92, 1.15, 0.12, 0.19), L(-0.42, -0.70, 0.78, 0.95, -0.12, 0.16), L(0.42, -0.70, 0.78, 0.92, 0.14, 0.16), L(-0.80, -0.38, 0.42, 0.72, -0.05), L(0.80, -0.38, 0.42, 0.75, 0.05)], '#4f9f55', '#7cc65f', 520, 0.05, 60, 0.012)
    beard(k, 'jaw', [L(-0.2, -0.84, 0.98, 0.75, -0.10, 0.12), L(0.24, -0.84, 0.98, 0.70, 0.10, 0.12), L(-0.64, -0.58, 0.66, 0.6, -0.08, 0.11), L(0.64, -0.58, 0.66, 0.62, 0.08, 0.11)], '#357a48', '#5fae5a', 300, 0.04, 56, 0.01)
    k.star('jaw', k.U(0.34, -1.12, 1.16), 0.085, 0.035, '#ff8a5c', rot(0.0, 0.25, 0.3))
    for x, y, z, r in ((0.95, 0.35, 0.36, 0.05), (0.9, 0.17, 0.5, 0.036)):  # barnacles
        n = unit(A([x, y * 0.4, z]))
        k.spin('head', [[r, -0.01], [r * 0.75, r * 0.7], [r * 0.45, r * 0.75], [r * 0.3, r * 0.4], [0, r * 0.35]], '#e8e2d0', k.U(x, y, z), 9, R=facing(n) @ rot(PI / 2), bevel=0)
    # peg leg on his right side
    x = -o['w'] * 0.54
    k.drop('shinR')
    kn = k.joints['shinR'][1]
    k.soft('shinR', ell(kn, o['lt'] * 1.0), A(kn) - 0.18, A(kn) + 0.18, o['pants'], 90, 26, 'limb', calm=(kn, 0.25))
    k.spin('shinR', [[0.06, 0.0], [0.082, 0.012], [0.085, 0.05], [0.066, 0.065], [0.07, 0.16], [0.095, 0.21], [0.15, 0.23], [0.172, 0.25], [0.175, 0.30], [0.15, 0.315]], '#a8703c', [x, 0, 0], 16, bevel=0.008)
    k.spin('shinR', [[0.0, 0.0], [0.086, 0.0], [0.092, 0.02], [0.09, 0.05], [0.06, 0.055]], '#5a4a4a', [x, 0, 0], 14, bevel=0)
    k.ring('shinR', [x, 0.275, 0], 0.172, 0.018, '#5a4a4a', rot(PI / 2))
    # the anchor
    x, y = k.arms['R'][1][0], k.wy - 0.13
    arc = [[x, y + math.sin(t) * 0.33, 0.62 + math.cos(t) * 0.30, 0.052 + 0.022 * math.cos(t)] for t in np.linspace(-1.35, 1.35, 9)]
    q = join(0.05, path([[x, y, -0.18, 0.046], [x, y, 0.4, 0.05], [x, y, 0.92, 0.066]]), path(arc), path([[x, y - 0.21, -0.08, 0.036], [x, y + 0.21, -0.08, 0.036]]), ell([x, y - 0.21, -0.08], 0.055), ell([x, y + 0.21, -0.08], 0.055))
    for g in (1, -1):
        c = A([x, y + g * 0.315, 0.665])
        q = join(0.025, q, ell(c, [0.028, 0.062, 0.12], rot(g * -0.35)), ell(c + [0, g * 0.0, 0.0], [0.09, 0.03, 0.08], rot(g * -0.35)))
    k.soft('foreR', q, [x - 0.14, y - 0.45, -0.26], [x + 0.14, y + 0.45, 1.02], '#93a3bb', 640, 76, '')
    k.ring('foreR', [x, y, -0.26], 0.085, 0.024, '#c4ccda', rot(0, PI / 2))
    k.tube('foreR', [[x + math.sin(t) * 0.062, y + math.cos(t) * 0.062, 0.12 + t * 0.017, 0.022] for t in np.linspace(0, 13, 24)], '#e0b46c', 1, 5)


# ---------- Madame Honeywax: a beehive that drips, big glasses, a coat with a sting ----------
def queen(k):
    o, C, h = k.o, k.C, k.h
    Y, B, G = '#ffc62e', '#3a2a3a', '#ffe27a'
    k.drop('body', 'Soft', 1)
    # a waist, and a skirt like a hive
    f = trunk(k, [0.36, 0.44, 0.56, 0.70, 0.84, 0.95, 1.06, 1.20, 1.32, 1.38], [0.36, 0.47, 0.50, 0.45, 0.35, 0.275, 0.29, 0.345, 0.27, 0.11], 0.90, 0, hunch=0.0)
    cuts = [(0.33, 0.47, Y), (0.47, 0.60, B), (0.60, 0.73, Y), (0.73, 0.85, B), (0.85, 1.0, Y)]
    bands(k, 'body', f, [-0.56, 0.33, -0.55], [0.56, 1.05, 0.55], cuts, 820, 46, 0.035)
    k.soft('body', lambda p: np.maximum(f(p), 0.98 - p[:, 1]), [-0.6, 0.96, -0.45], [0.6, 1.44, 0.45], Y, 230, 40)
    k.strip('body', f, [[-PI, 0.985, 0.035], [0, 0.97, 0.035], [PI, 0.985, 0.035]], 0.03, B, 24, True)
    p, R = k.spot(f, 0, 0.97, 0.035)
    k.spin('body', [[0.03, 0], [0.075, 0.0], [0.07, 0.02], [0.03, 0.04], [0, 0.045]], '#ff8a1f', p, 6, R=R @ rot(PI / 2), bevel=0)
    for g in (1, -1):
        k.strip('body', f, [[g * 0.02, 1.02, 0.02], [g * 0.30, 1.12, 0.03], [g * 0.55, 1.24, 0.035]], 0.014, B, 6)
    # fur collar
    ring = lambda p: np.hypot(np.hypot(p[:, 0], (p[:, 2] - 0.02) / 0.98) - 0.255, (p[:, 1] - 1.34 + 0.18 * p[:, 2]) * 0.9) - 0.095
    fur = lambda p: ring(p) - 0.022 * np.cos(np.arctan2(p[:, 0], p[:, 2]) * 11) * np.cos(p[:, 1] * 26 + p[:, 0] * 4)
    k.soft('body', fur, [-0.44, 1.16, -0.42], [0.44, 1.54, 0.46], '#fff3df', 420, 50)
    # the sting, in bands along z
    tail = join(0.05, ell([0, 0.66, -0.50], [0.33, 0.31, 0.30]), ell([0, 0.62, -0.78], [0.25, 0.235, 0.28], rot(-0.1)))
    bands(k, 'body', tail, [-0.40, 0.30, -1.1], [0.40, 1.0, -0.3], [(-1.08, -0.90, B), (-0.90, -0.74, Y), (-0.74, -0.58, B), (-0.58, -0.40, Y)], 440, 34, 0.02, z=1)
    k.tube('body', [[0, 0.60, -1.0, 0.075], [0, 0.585, -1.16, 0.045], [0, 0.61, -1.33, 0.006]], '#5a4258', 1.4, 8)
    # wings with a rim and veins
    for g in (1, -1):
        for (x, y), L, W, tilt, c in (((0.12, 1.20), 0.86, 0.27, 0.72, '#cfeffa'), ((0.13, 1.08), 0.62, 0.21, -0.05, '#e9f9ff')):
            R = rot(0, g * 0.30, g * (tilt - PI / 2) * 1.0)
            base = A([g * x, y, -0.34])
            out = lambda t, side: A([side * W * math.sin(PI * min(1, t ** 0.72)) ** 0.8, t * L, 0])
            def wing(u, v, R=R, base=base, L=L, W=W):
                w = (u % 1) * 2
                s_ = np.where(w <= 1, w, 2 - w) * 2 - 1
                v = np.clip(v, 0, 1)
                q = np.stack([s_ * W * np.sin(PI * v ** 0.72) ** 0.8 * (1 + 0.12 * s_), v * L, np.where(w <= 1, 1, -1) * 0.014 * (1 - np.abs(s_)) ** 0.5 + 0.10 * np.sin(v * PI) - 0.05 * s_ * s_], -1)
                return q @ R.T + base
            k.grid('body', wing, 14, 8, c, True)
            rim = []
            for t, s_ in [(q, 1) for q in np.linspace(0.02, 0.97, 7)] + [(q, -1) for q in np.linspace(0.97, 0.02, 7)]:
                q = A([s_ * W * math.sin(PI * t ** 0.72) ** 0.8 * (1 + 0.12 * s_), t * L, 0.10 * math.sin(t * PI) - 0.05])
                rim.append([*(R @ q + base), 0.017])
            k.tube('body', rim, '#8fcbe8', 1, 4)
            k.tube('body', [[*(R @ A([0, t * L, 0.10 * math.sin(t * PI) + 0.004]) + base), 0.014 * (1.2 - t)] for t in (0.05, 0.4, 0.8)], '#8fcbe8', 1, 4)
    k.sleeve(Y, 0.135, 0.105, 0.10, None, puff=0.12)
    for kk, g in SIDES:  # long gloves with a fluffy edge
        e, w = k.arms[kk][1], k.wy
        k.S = [q for q in k.S if not (q.joint == 'fore' + kk and q.tag == 'big' and q.want == 190)]
        q = lambda p, e=e: np.hypot(np.hypot(p[:, 0] - e[0], p[:, 2] - e[2]) - 0.105, p[:, 1] - e[1] + 0.12) - 0.055 - 0.014 * noise(p, 40, 2)
        k.soft('fore' + kk, q, [e[0] - 0.2, e[1] - 0.24, e[2] - 0.2], [e[0] + 0.2, e[1] + 0.0, e[2] + 0.2], '#fff3df', 200, 36)
        k.soft('fore' + kk, cone(e, e - [0, 0.12, 0], 0.115, 0.10), e - [0.14, 0.25, 0.14], e + [0.14, 0.13, 0.14], Y, 80, 24, calm=(e, 0.2))
        k.ball('head', k.U(g * 1.03, -0.36, 0.0), 0.058, G, None, 0.9)
        k.ball('head', k.U(g * 1.03, -0.62, 0.02), [0.04, 0.07, 0.04], '#ff8a1f', None, 0.9)
        # glasses: round, thick, with a wing at the corner
        R = rot(-0.02, g * 0.30, 0)
        at = k.U(g * 0.45, 0.13, 0.95)
        k.spin('head', [[0.13, -0.02], [0.185, -0.015], [0.205, 0.015], [0.185, 0.042], [0.15, 0.03]], '#ff5fb0', at, 22, R=R @ rot(PI / 2), bevel=0)
        k.spin('head', [[0.16, 0.022], [0.12, 0.045], [0.06, 0.058], [0, 0.062]], '#33283c', at, 18, R=R @ rot(PI / 2), bevel=0)
        k.ball('head', at + R @ A([-0.05, 0.06, 0.055]), [0.045, 0.02, 0.012], '#ffffff', R @ rot(0, 0, 0.7), 0.8)
        k.tube('head', [[*(at + R @ A([g * 0.14, 0.12, 0.01])), 0.035], [*(at + R @ A([g * 0.22, 0.20, -0.01])), 0.026], [*(at + R @ A([g * 0.27, 0.29, -0.02])), 0.008]], '#ff5fb0', 1, 6)
        k.tube('head', [[*k.U(g * 0.85, 0.16, 0.66), 0.018], [*k.U(g * 1.0, 0.1, 0.05), 0.016]], '#ff5fb0', 1, 5)
        # feelers
        pts = [k.U(g * 0.30, 0.95, 0.72), k.U(g * 0.42, 1.35, 1.0), k.U(g * 0.72, 1.62, 1.12), k.U(g * 0.95, 1.55, 1.2)]
        k.tube('head', [[*p, 0.02] for p in pts], B, 1, 5)
        k.ball('head', pts[-1], 0.072, '#ff8a1f')
    k.tube('head', [[*k.U(-0.13, 0.16, 1.05), 0.022], [*k.U(0, 0.21, 1.08), 0.022], [*k.U(0.13, 0.16, 1.05), 0.022]], '#ff5fb0', 1, 6)
    # hair: one long roll, wound up to a tip
    hc = C + [0, 0.12, -0.08]
    R = rot(-0.06, 0, -0.05)
    prof = [(0.0, 0.44), (0.18, 0.50), (0.40, 0.46), (0.62, 0.36), (0.82, 0.23), (0.98, 0.09), (1.08, 0.02)]
    rad = lambda y: np.interp(y, [a for a, _ in prof], [b for _, b in prof])
    pitch = 0.205
    def hive(p):
        q = (p - hc) @ R
        a = np.arctan2(q[:, 0], q[:, 2])
        y = q[:, 1]
        base = (np.hypot(q[:, 0], q[:, 2]) - rad(np.clip(y, 0, 1.08))) * 0.86
        u = (y / pitch - a / (2 * PI)) % 1.0
        coil = 0.055 * np.sqrt(np.clip(1 - (2 * u - 1) ** 2, 0, 1)) - 0.012 * (np.abs(np.sin(a * 11 + y * 14)) > 2)
        return smax(smax(base - coil, y - 1.10, 0.05), -0.06 - y + 0.42 * np.clip(q[:, 2] / 0.5, -1, 1), 0.05)
    k.soft('head', hive, hc + A([-0.62, -0.5, -0.62]), hc + A([0.62, 1.16, 0.62]), lambda V: mix('#e08f28', '#ffc85a', step(0.0, 1.0, ((V - hc) @ R)[:, 1])[:, None]), 950, 66)
    # honey runs down over it
    dome = lambda p: hive(p) - 0.0
    for a, y0, y1, w_ in ((0.35, 0.60, 0.20, 0.05), (-0.55, 0.62, 0.36, 0.045), (-0.1, 0.66, 0.42, 0.05), (1.1, 0.60, 0.30, 0.045), (-1.3, 0.6, 0.22, 0.05)):
        y0, y1 = hc[1] + y0, hc[1] + y1
        k.strip('head', dome, [[a, y0, w_ * 0.9], [a, (y0 + y1) / 2, w_ * 0.62], [a, y1 + 0.03, w_ * 0.95], [a, y1 - 0.03, w_ * 0.5]], 0.028, '#ff9f1c', 6, z0=hc[2])
    T = hc + R @ A([0, 0.90, 0])
    def crown(u, v):
        a = u * 2 * PI
        y = np.where(v > 0.5, 0.07 + 0.15 * (0.5 + 0.5 * np.cos(a * 5)) ** 1.3, 0.0 + v * 0.1)
        r = 0.215 + 0.045 * v
        return np.stack([np.sin(a) * r, y, np.cos(a) * r], -1) @ R.T + T
    k.grid('head', crown, 40, 2, G, True, lambda P: P.reshape(-1, 3).mean(0))
    k.grid('head', lambda u, v: crown(u, v) + ((T - crown(u, v)) * [1, 0, 1]) * 0.09, 40, 2, dim(G, 0.85), True, lambda P: P.reshape(-1, 3).mean(0) + (P - P.reshape(-1, 3).mean(0)) * 2)
    for i in range(5):
        a = i * 2 * PI / 5
        k.ball('head', T + R @ A([math.sin(a) * 0.262, 0.225, math.cos(a) * 0.262]), 0.032, '#ff5fb0' if i % 2 else '#4bd5f0', None, 0.7)
    # lips
    lp = lambda g: path(fine([[*k.U(-0.36, -0.52, 1.02), 0.02], [*k.U(-0.12, -0.56 + 0.10 * g, 1.14), 0.048], [*k.U(0.0, -0.58 + 0.07 * g, 1.16), 0.04], [*k.U(0.12, -0.56 + 0.10 * g, 1.14), 0.048], [*k.U(0.36, -0.52, 1.02), 0.02]]))
    k.S = [q for q in k.S if not (q.joint == 'jaw' and type(q) is Hard)]
    k.soft('jaw', join(0.012, lp(-1), lp(-0.4)), k.U(-0.6, -0.95, 0.7), k.U(0.6, -0.3, 1.4), '#ff3f7f', 170, 44, '')


# ---------- Professor Sparks: burnt hair, one huge lens, a coil on the back ----------
def professor(k):
    o, C, h = k.o, k.C, k.h
    W = '#f4f6ff'
    k.drop('body', 'Soft', 1)
    f = trunk(k, [0.56, 0.68, 0.84, 1.04, 1.24, 1.38, 1.45, 1.48], [0.29, 0.325, 0.33, 0.325, 0.335, 0.30, 0.21, 0.10], 0.88, 0.02, hunch=0.12)
    k.soft('body', f, [-0.6, 0.54, -0.5], [0.6, 1.54, 0.45], '#8fd6c4', 220, 40)
    flare = turned([0.24, 0.42, 0.62, 0.86], [0.58, 0.49, 0.41, 0.34], 0.90, 0.0)
    body = folds(join(0.10, lambda p: f(p) - 0.03, flare), 8, 0.028, 0.26, 0.8, 1.2)
    gap = lambda p: np.where(p[:, 2] > -0.05, np.abs(p[:, 0] - 0.0) - (0.012 + 0.13 * step(1.10, 1.42, p[:, 1]) + 0.13 * step(0.62, 0.26, p[:, 1])), 1)
    hollow = turned([0.10, 0.42, 0.64, 0.74], [0.53, 0.445, 0.33, 0.08], 0.90, 0.0)
    a_ = lambda p: np.arctan2(p[:, 0], p[:, 2])
    hem = lambda p: 0.27 + 0.035 * np.maximum(0, np.sin(a_(p) * 6 + 1)) + 0.02 * np.sin(a_(p) * 13)  # a little burnt off
    coat = lambda p: smax(smax(smax(body(p), -gap(p), 0.02), -hollow(p), 0.02), hem(p) - p[:, 1], 0.015)
    k.soft('body', coat, [-0.68, 0.22, -0.64], [0.68, 1.56, 0.62], lambda V: mix(W, '#c3cbe4', step(0.42, 0.26, V[:, 1])[:, None]), 950, 62, under=0.34)
    for g in (1, -1):
        k.strip('body', body, [[g * 0.95, 1.43, 0.03], [g * 0.55, 1.36, 0.07], [g * 0.33, 1.20, 0.065], [g * 0.08, 1.03, 0.018]], 0.026, '#ffffff', 9)
    for y in (0.62, 0.78, 0.94):
        k.dot('body', body, -0.13, y, 0.032, '#6b7894', 0.5)
    # tie, pocket, pens, burns
    k.strip('body', f, [[0, 1.42, 0.05], [0, 1.37, 0.035], [0.0, 1.22, 0.06], [0, 1.05, 0.075]], 0.03, '#2fb5d8', 7)
    for g, y in ((0.75, 0.72), (-0.75, 0.72)):
        k.strip('body', body, [[g, y + 0.085, 0.10], [g, y, 0.10], [g, y - 0.085, 0.092]], 0.02, '#dfe5f6', 4)
    k.strip('body', body, [[0.72, 1.16, 0.065], [0.72, 1.04, 0.06]], 0.016, '#dfe5f6', 3)
    for i, c in enumerate(('#e8432f', '#2f8fd6', '#ffc31f')):
        p, R = k.spot(body, 0.66 + i * 0.09, 1.16, 0.02)
        k.tube('body', [[*(p + [0, -0.02, 0]), 0.013], [*(p + [0, 0.07 - 0.02 * i, 0]), 0.013]], c, 1, 5)
    for a, y, r in ((-0.9, 1.0, 0.055), (0.42, 0.52, 0.07), (-0.55, 0.45, 0.05), (1.9, 0.6, 0.08), (2.7, 0.7, 0.06)):
        k.disc('body', body, a, y, r, 0.008, '#7a6a6a', n=9)
        k.disc('body', body, a, y, r * 0.6, 0.012, '#3a2f38', n=8)
    k.sleeve(W, 0.13, 0.115, 0.115, None, end=0.16)
    for kk, g in SIDES:
        k.drop('fore' + kk, 'Soft', 1)  # the rubber glove is made again, with a wide mouth
        e, w = k.arms[kk][1], k.wy
        n = o['hand']
        z = e[2]
        palm = join(n * 0.3, cone([e[0], w + 0.20, z], [e[0], w, z], 0.105, 0.075), ell([e[0], w - n * 0.4, z], [n * 0.52, n * 0.75, n * 0.8]))
        fs = [path([[e[0] + g * n * 0.05, w - n * 0.7, z + q * n * 0.5, n * 0.27], [e[0] + g * n * 0.12, w - n * 1.25, z + q * n * 0.66, n * 0.26], [e[0] - g * n * 0.2, w - n * 1.8, z + q * n * 0.66 + n * 0.06, n * 0.23]]) for q in (-1, 0, 1)]
        th = path([[e[0], w - n * 0.2, z + n * 0.45, n * 0.27], [e[0] - g * n * 0.12, w - n * 0.55, z + n * 1.02, n * 0.25], [e[0] - g * n * 0.3, w - n * 1.05, z + n * 1.2, n * 0.22]])
        q = join(n * 0.16, palm, join(n * 0.05, *fs), th)
        k.soft('fore' + kk, q, [e[0] - 0.2, w - 0.38, z - 0.2], [e[0] + 0.2, w + 0.2, z + 0.27], '#ff5f3d', 330, 50)
        k.spin('fore' + kk, [[0.085, 0.10], [0.115, 0.12], [0.15, 0.20], [0.168, 0.235], [0.16, 0.255], [0.12, 0.245]], '#ff5f3d', [e[0], w, z], 18, bevel=0)
        k.ring('fore' + kk, [e[0], w + 0.235, z], 0.163, 0.018, '#ffc31f', rot(PI / 2))
    # the lens
    k.strip('head', ell(C, h * A([1.0, 0.97, 1.02])), [[-PI, C[1] + 0.10, 0.045], [0, C[1] + 0.05, 0.045], [PI, C[1] + 0.10, 0.045]], 0.026, '#6b4a34', 28, True, C[2])
    at, R = k.U(0.40, 0.14, 0.86), rot(-0.02, 0.26, 0)
    Q = R @ rot(PI / 2)
    k.spin('head', [[0.20, -0.06], [0.225, -0.05], [0.235, 0.06], [0.262, 0.075], [0.268, 0.11], [0.245, 0.13], [0.215, 0.115]], '#c98a3a', at, 26, R=Q, bevel=0.01)
    k.spin('head', [[0.23, 0.085], [0.17, 0.112], [0.09, 0.13], [0, 0.136]], '#fffbe4', at, 22, R=Q, bevel=0)
    e = at + R @ A([-0.03, -0.01, 0.0])
    for r, y, c in ((0.115, 0.128, '#2f8fd6'), (0.062, 0.142, INK)):
        k.spin('head', [[r, y - 0.03], [r * 0.96, y + 0.004], [r * 0.5, y + 0.012], [0, y + 0.014]], c, e, 16, R=Q, bevel=0)
    k.ball('head', e + R @ A([-0.04, 0.05, 0.152]), [0.026, 0.026, 0.012], '#ffffff', R, 0.7)
    for i in range(6):
        a = i * PI / 3 + 0.3
        k.ball('head', at + R @ A([math.sin(a) * 0.245, math.cos(a) * 0.245, 0.118]), [0.018, 0.018, 0.014], '#ffe08a', R, 0.5)
    at, R = k.U(-0.46, 0.12, 0.90), rot(-0.02, -0.34, 0)
    Q = R @ rot(PI / 2)
    k.spin('head', [[0.11, -0.05], [0.135, -0.04], [0.14, 0.045], [0.155, 0.06], [0.145, 0.085], [0.12, 0.075]], '#8a94a6', at, 20, R=Q, bevel=0.008)
    k.spin('head', [[0.13, 0.055], [0.08, 0.075], [0, 0.082]], '#46d39a', at, 16, R=Q, bevel=0)
    k.ball('head', at + R @ A([-0.035, 0.04, 0.075]), [0.03, 0.016, 0.01], '#ffffff', R @ rot(0, 0, 0.7), 0.7)
    # hair: struck by lightning, and thin on top
    L = []
    for i in range(13):
        a = -2.25 + i * 4.5 / 12 + PI
        s_, c_ = math.sin(a), math.cos(a)
        up = 0.55 + 0.35 * math.cos((a - PI) * 0.9) + (0.22 if i % 2 else 0)
        l = 0.62 + (0.22 if i % 2 else 0.0)
        L.append([[s_ * 0.72, 0.42, c_ * 0.72 - 0.05, 0.22], [s_ * (0.95 + l * 0.35), 0.45 + up * 0.55, c_ * (0.95 + l * 0.35) - 0.05, 0.17], [s_ * (1.0 + l * 0.75) + (0.12 if i % 3 else -0.12), 0.45 + up * 1.15, c_ * (1.0 + l * 0.75) - 0.05, 0.02]])
    L += [[[0.05, 0.78, 0.35, 0.10], [-0.02, 1.2, 0.5, 0.08], [0.14, 1.55, 0.42, 0.015]], [[-0.15, 0.80, 0.2, 0.09], [-0.28, 1.15, 0.3, 0.07], [-0.2, 1.4, 0.2, 0.015]]]
    beard(k, 'head', L, '#dfe6fb', '#ffffff', 900, 0.05, 74, 0.008)
    for g in (1, -1):
        beard(k, 'head', [[[g * 0.05, -0.27, 1.13, 0.09], [g * 0.28, -0.30, 1.10, 0.12], [g * 0.55, -0.24, 0.98, 0.09], [g * 0.82, -0.02, 0.92, 0.015]]], '#ffffff', '#e4eafc', 150, 0.03, 44, 0.006)
    # coil on the back
    B, R = A([0, 1.02, -0.50]), rot(-0.10)
    k.spin('body', [[0, -0.22], [0.25, -0.22], [0.285, -0.19], [0.285, 0.10], [0.25, 0.14], [0.13, 0.16], [0.12, 0.2]], '#5a6b8c', B, 22, R=R, bevel=0.02)
    for y in (-0.13, 0.06):
        k.ring('body', B + R @ A([0, y, 0]), 0.285, 0.022, '#ffc31f', R @ rot(PI / 2))
    k.spin('body', [[0.09, 0.14], [0.085, 0.80]], '#d9dfee', B, 12, R=R, bevel=0)
    k.tube('body', [[*(B + R @ A([math.sin(t) * (0.20 - 0.0045 * t), 0.20 + t * 0.0155, math.cos(t) * (0.20 - 0.0045 * t)])), 0.034] for t in np.linspace(0, 8 * PI, 41)], '#ff9a3d', 0.8, 5)
    T = B + R @ A([0, 0.98, 0])
    k.spin('body', [[0.09, -0.17], [0.16, -0.16], [0.17, -0.13], [0.08, -0.11]], '#ffc31f', T, 16, R=R, bevel=0)
    k.ball('body', T, 0.225, '#9fefff', None, 1.1)
    for i in range(5):
        a = i * 2 * PI / 5 + 0.3
        d, v = A([math.sin(a), 0, 0]) + A([0, math.cos(a), 0]), A([math.cos(a), -math.sin(a), 0])
        q = [T + d * 0.20, T + d * 0.29 + v * 0.05, T + d * 0.33 - v * 0.035, T + d * 0.47 + v * 0.015]
        k.S.append(Hard('body', lambda D, q=q: zigzag(q, (0.028, 0.04, 0.034, 0.004)), '#fff27a'))
    k.tube('body', [[0.22, 0.86, -0.42, 0.03], [0.40, 0.72, -0.30, 0.03], [0.40, 0.86, -0.05, 0.028], [0.33, 1.0, 0.12, 0.026]], '#33283c', 1, 6)


def zigzag(q, r):
    """A flash of lightning: flat sides and sharp corners."""
    P, N, T = [], [], []
    q = A(q, float)
    d = unit(q[-1] - q[0])
    s = A([d[1], -d[0], 0])
    z = A([0, 0, 1.0])
    P = A([[p + s * w, p + z * w * 0.7, p - s * w, p - z * w * 0.7] for p, w in zip(q, r)])
    N = A([[s, z, -s, -z]] * len(q))
    return rings(P, N)


BOSSES = dict(foreman=foreman, tyreking=tyreking, frost=frost, ringmaster=ringmaster, dj=dj, captain=captain, queen=queen, professor=professor)
