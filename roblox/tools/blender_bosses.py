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


# ---------- worn things ----------
def zig(x):
    """A zigzag from -1 to 1, once every 2 pi: torn edges have points, not waves."""
    return 2 * np.abs(2 * (x / (2 * PI) - np.floor(x / (2 * PI) + 0.5))) - 1


def crease(x):
    """A fold with a sharp ridge and a wide valley, 0 to 1."""
    return 1 - np.abs(np.sin(x / 2))


def round_(p, z0=0.0):
    return np.arctan2(p[:, 0], p[:, 2] - z0)


def creased(f, amp=0.02, seed=0, y0=-9, y1=9, k=52, slant=0.7):
    """Sharp folds across a body, between two heights."""
    return lambda p: f(p) - amp * (crease((p[:, 1] + np.abs(p[:, 0]) * slant + 0.03 * np.sin(p[:, 2] * 9 + seed)) * k + seed) - 0.3) * step(y0, y0 + 0.08, p[:, 1]) * (1 - step(y1 - 0.08, y1, p[:, 1]))


def hung(f, amp=0.03, n=8, seed=0, y0=0.0, y1=1.0):
    """Sharp folds that hang down and open below."""
    return lambda p: f(p) - amp * (crease(round_(p) * n + 1.6 * np.sin(p[:, 1] * 6 + seed)) - 0.35) * step(y1, y0, p[:, 1])


def ragged(y, amp=0.05, n=7, seed=0):
    """How far a place is below a torn lower edge at height y: use it with smax."""
    return lambda p: (y + amp * zig(round_(p) * n + seed) * (0.6 + 0.4 * np.sin(round_(p) * 2 + seed)) - p[:, 1]) * 0.7


def dented(f, spots):
    """Dents in tin and felt: [[x, y, z, radius, depth], ...]."""
    q = A(spots, float)
    return lambda p: f(p) + sum(d * np.exp(-((p - [x, y, z]) ** 2).sum(1) / (r * r)) for x, y, z, r, d in q)


def worn(col, stain, amount=0.6, seed=0, k=14):
    """A colour with stains, rust or moss in patches."""
    return lambda V: rgb(col) + (rgb(stain) - rgb(col)) * (amount * step(0.1, 0.55, noise(V, k, seed)))[:, None]


def tears(k, joint, f, spots, lo, hi, skin=None, bones=True, th=0.03, want=420, cells=56, seed=0):
    """Holes in cloth with ribs under them. spots: [[angle, height, half width in radians, half height], ...]. Gives the cloth with its holes, and
    adds what is under it. Also gives a function that darkens a colour around the holes."""
    skin = skin or k.o['skin']
    deep = mix(dim(skin, 0.42), '#2b1f3a', 0.35)
    rib = lambda p: crease((p[:, 1] - np.abs(p[:, 0]) * 0.32 + 0.1 * np.clip(p[:, 2], 0, 1)) * 2 * PI / 0.1) * (1 if bones else 0)
    inner = lambda p: f(p) + th + 0.014 - 0.03 * rib(p)
    def hole(p):
        d = np.full(len(p), 9.0)
        for i, (a0, y, wa, hh) in enumerate(spots):
            u, v = ((round_(p) - a0 + PI) % (2 * PI) - PI) / wa, (p[:, 1] - y) / hh
            d = np.minimum(d, (np.hypot(u, v) - 1 - 0.3 * zig(np.arctan2(v, u) * 6 + seed + i)) * hh * 0.8)
        return d
    near = lambda p: np.maximum(inner(p), hole(p) - 0.05)  # only where it can be seen
    k.soft(joint, near, lo, hi, lambda V: deep + (mix(BONE, skin, 0.2) - deep) * step(0.3, 0.75, rib(V))[:, None] if bones else np.tile(rgb(skin) * 0.85, (len(V), 1)), want, cells, '')
    dark = lambda V: (1 - 0.55 * (1 - step(0.0, 0.035, hole(V))))[:, None]
    return (lambda p: smax(f(p), -np.maximum(hole(p), -(inner(p) + 0.014)), 0.006)), dark


def seam(k, joint, f, pts, col=INK, n=5, long=0.045, r=0.009, z0=0.0):
    """Stitches along a line of [angle, height] on a field."""
    p = A(pts, float)
    t = np.linspace(0, len(p) - 1, n)
    q = np.stack([np.interp(t, np.arange(len(p)), p[:, i]) for i in (0, 1)], 1)
    P = onto(f, q[:, 0], q[:, 1], z0)
    N = unit(slope(f, P, 0.012))
    run = unit(np.gradient(P, axis=0))
    for i in range(n):
        s_ = unit(np.cross(N[i], run[i])) * long
        k.tube(joint, [[*(P[i] - s_ - N[i] * 0.004), r], [*(P[i] + N[i] * r * 1.4), r * 1.2], [*(P[i] + s_ - N[i] * 0.004), r]], col, 1, 4)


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
            mid = (P + P[:, ::-1]) / 2 if core is None and closed else P.reshape(-1, 3).mean(0) if core is None else core(P)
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
    def sleeve(s, col, r0=None, elbow=None, wrist=None, cuff=None, cuff_r=1.35, cuff_h=0.11, end=0.03, puff=0.0, dark=0.9, trim=None, torn=0.0):
        """A long sleeve that bends: a round elbow on both sides, folds, and a turned-up cuff. torn: how deep the lower edge is torn; also makes the folds sharp."""
        o = s.o
        r0, re, rw = r0 or o['at'] * 1.2, elbow or max(o['at'], o['ft']) * 1.16, wrist or o['ft'] * 1.18
        for k, g in SIDES:
            a, e = s.arms[k]
            w = A([e[0], s.wy, e[2]])
            c = col if not isinstance(col, dict) else col[k]
            s.drop('arm' + k, 'Soft')
            top = join(0.07, ell(a + [g * 0.0, -0.005, 0], r0 * A([1.1, 1.08, 1.1])), ell(a + [g * r0 * 0.12, -o['al'] * 0.38, 0.005], [r0 * (1 + puff), o['al'] * 0.42, r0 * (1.02 + puff)]), cone(a, e, r0 * 0.95, re))
            f1 = lambda p, top=top, e=e, a=a, g=g: top(p) - 0.009 * np.sin(p[:, 1] * 44 + (p[:, 0] - e[0]) * g * 22 + p[:, 2] * 9) * step(a[1] - 0.05, a[1] - 0.12, p[:, 1]) * step(e[1] + 0.02, e[1] + 0.1, p[:, 1])
            if torn:
                f1 = creased(top, 0.024, g, a[1] - o['al'] * 1.1, a[1] + 0.02, 58, 0.5 * g)
            R = r0 * (1.25 + puff) + 0.02
            lo, hi = np.minimum(a, e) - [R, re + 0.02, R], np.maximum(a, e) + [R, r0 * 1.15 + 0.02, R]
            s.soft('arm' + k, f1, lo, hi, c, 210, 38, calm=(e, re * 1.7))
            if o.get('glove'):
                s.S = [q for q in s.S if not (q.joint == 'fore' + k and q.tag == 'limb')]
            y1 = w[1] + end
            s.hand(k, y1 + 0.05)
            low = join(0.05, cone(e, w, re * 0.94, rw), ell(e + [g * re * 0.12, -o['fl'] * 0.34, -0.01], [re * 0.98, o['fl'] * 0.32, re * 1.0]))
            f2 = lambda p, low=low, y1=y1, w=w, g=g: smax(low(p) - 0.008 * np.sin(p[:, 1] * 50 - (p[:, 0] - w[0]) * g * 26) * step(w[1] + o['fl'] * 0.75, w[1] + o['fl'] * 0.45, p[:, 1]), y1 - p[:, 1], 0.012)
            if torn:
                f2 = lambda p, q=creased(low, 0.024, g + 2, w[1], e[1], 62, 0.6 * g), y1=y1, w=w, g=g: smax(q(p), (y1 + torn * (0.6 + 0.8 * zig(np.arctan2(p[:, 0] - w[0], p[:, 2] - w[2]) * 6 + g)) - p[:, 1]) * 0.7, 0.006)
            s.soft('fore' + k, f2, [e[0] - re * 1.4, y1 - 0.02, e[2] - re * 1.4], [e[0] + re * 1.4, e[1] + re + 0.02, e[2] + re * 1.4], c, 190, 34, calm=(e, re * 1.7))
            if cuff:
                q = rw * cuff_r
                # a cuff that opens towards the hand, thick, with a dark inside
                s.spin('fore' + k, [[q * 0.62, 0.03], [q * 0.86, 0.004], [q, 0.0], [q * 1.03, 0.02], [q * 0.93, cuff_h * 0.94], [q * 0.86, cuff_h], [rw * 0.8, cuff_h - 0.004]], cuff, [w[0], y1 - 0.025, w[2]], 18, bevel=0)
                if trim:
                    s.ring('fore' + k, [w[0], y1 - 0.025 + cuff_h * 0.93, w[2]], q * 0.93, 0.014, trim, rot(PI / 2))

    def hand(s, k, top):
        """The bare arm inside a sleeve would come through: keep only what is below top."""
        e, w, n = s.arms[k][1], s.wy, s.o['hand']
        for i, q in enumerate(s.S):
            if q.joint == 'fore' + k and q.tag == 'limb':
                s.S[i] = Soft('fore' + k, lambda p, f=q.f: smax(f(p), p[:, 1] - top, 0.01), [e[0] - n * 1.1, w - n * 2.9, e[2] - n * 1.25], [e[0] + n * 1.1, top + 0.02, e[2] + n * 1.5], q.col, 420, 62)

    def short(s, col, r0=None, reach=0.62, flare=1.3, roll=True, torn=0.0):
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
                if torn:
                    d = f(p) - 0.026 * (crease(b * 6 + p[:, 1] * 24 + g) - 0.3) * step(a[1] + 0.05, y1, p[:, 1])
                    return smax(d, (y1 + torn * (0.5 + 0.8 * zig(b * 6 + g * 2)) - p[:, 1]) * 0.7, 0.006)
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
    o['tris'] = o.get('most', 8600)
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
        out[:, 1] += np.where(V[:, 1] < 0.08, curl * (q[:, 0] / brim) ** 2 * np.clip((rr - r0) / (brim - r0), 0, 1) * 2 - curl * 0.8 * (np.abs(q[:, 2]) / brim) ** 2 * np.clip((rr - r0) / (brim - r0), 0, 1), 0)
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


def skirt(k, joint, f, gap, y1, y0, th, col, nu=44, nv=5, tag=''):
    """The lower half of a coat: a sheet with two sides, open in front by gap(y) radians, down to y0(angle)."""
    def fn(u, v):
        w, v = (u % 1) * 2, np.clip(v, 0, 1)
        s_ = np.where(w <= 1, w, 2 - w)
        a0 = PI + (s_ - 0.5) * 2 * (PI - 0.3)
        y = y1 + (y0(a0) - y1) * v
        g = gap(y)
        a = PI + (s_ - 0.5) * 2 * (PI - g)
        P = onto(f, a, y)
        n = np.stack([np.sin(a), 0 * a, np.cos(a)], -1)
        return P + n * (np.where(w <= 1, th, -th) * np.clip(np.minimum(s_, 1 - s_) * 30, 0, 1) ** 0.5)[..., None]
    k.grid(joint, fn, nu * 2, nv, col, True, None, tag)


def rbox(c, size, r, turn=None):
    """A box with round edges, as a field."""
    c, h = A(c, float), A(size, float) / 2 - r
    def f(p):
        q = p - c
        q = np.abs(q if turn is None else q @ turn) - h
        return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(1), 0) - r
    return f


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
    shirt = creased(f, 0.014, 1, 0.6, 1.3, 40)
    lo, hi = [-0.7, 0.42, -0.62], [0.7, 1.42, 0.6]
    shirt, dark = tears(k, 'body', shirt, [[0.62, 0.92, 0.27, 0.17], [-2.5, 1.02, 0.26, 0.15]], lo, hi, want=460)
    k.soft('body', shirt, lo, hi, lambda V: worn('#41719f', '#2f4a63', 0.7, 2)(V) * dark(V), 460, 60)
    # the vest stands open over the belly
    gap = lambda p: np.where(p[:, 2] > 0, np.abs(p[:, 0]) - (0.10 + 0.13 * step(1.15, 0.7, p[:, 1])), 1)
    holes = lambda p: np.minimum(ell([o['sh'] + 0.05, 1.2, 0.02], [0.17, 0.24, 0.2])(p), ell([-o['sh'] - 0.05, 1.2, 0.02], [0.17, 0.24, 0.2])(p))
    over = lambda p: f(p) - 0.045
    vest = lambda p: smax(smax(smax(over(p), -gap(p), 0.03), -holes(p), 0.03), np.maximum((0.63 + 0.05 * zig(np.arctan2(p[:, 0], p[:, 2]) * 8 + 1) - p[:, 1]) * 0.8, p[:, 1] - 1.34 + 0.9 * np.maximum(0, 0.2 - np.hypot(p[:, 0], p[:, 2]))), 0.025)
    def bite(p):  # bigger holes than the ones in the shirt, so you see orange, blue and bone
        u, v = ((round_(p) + PI) % (2 * PI) - PI), p[:, 1]
        a, b = np.hypot((u - 0.64) / 0.36, (v - 0.93) / 0.22), np.hypot(((u + 2.5) / 0.38), (v - 1.02) / 0.21)
        w = np.minimum(a, b) - 1 - 0.22 * zig(np.arctan2(v - 0.95, np.where(a < b, u - 0.66, u + 2.5)) * 5)
        return w * 0.17
    vest = (lambda q: lambda p: smax(q(p), -bite(p), 0.008))(creased(vest, 0.012, 4, 0.62, 1.3, 40))
    k.soft('body', vest, [-0.62, 0.56, -0.66], [0.62, 1.4, 0.66], worn('#e2791f', '#a0552a', 0.5, 3, 9), 900, 66)
    lit = worn('#d9e860', '#7f8a3a', 0.8, 5, 18)
    k.strip('body', over, [[-0.50, 0.68, 0.045], [-0.42, 0.9, 0.045], [-0.5, 1.1, 0.043], [-0.62, 1.26, 0.04]], 0.028, lit, 9)
    k.strip('body', over, [[0.52, 1.16, 0.02], [0.56, 1.2, 0.043], [0.62, 1.27, 0.04]], 0.028, lit, 4)  # what is left of the other one
    k.strip('body', over, [[1.2, 0.76, 0.02], [1.9, 0.78, 0.03], [PI, 0.78, 0.03], [2 * PI - 1.6, 0.78, 0.03], [2 * PI - 0.48, 0.75, 0.035]], 0.024, lit, 22)
    seam(k, 'body', lambda p: over(p) - 0.01, [[-0.95, 0.95], [-1.15, 1.18]], n=5)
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
    k.short(worn('#41719f', '#2f4a63', 0.7, 2), 0.175, 0.70, 1.16, torn=0.045)
    # a crust of old concrete on one shoulder, with the iron still in it
    a = k.arms['L'][0] + A([0.03, 0.10, -0.02])
    block = lambda p: smax(rbox(a, [0.40, 0.26, 0.40], 0.02, rot(0.15, 0.4, -0.35))(p), rbox(a, [0.36, 0.30, 0.44], 0.02, rot(-0.2, 0.9, -0.1))(p), 0.02) - 0.02 * noise(p, 22, 3)
    k.soft('armL', block, a - 0.34, a + 0.34, worn('#8d8c90', '#5c5a66', 0.8, 1, 17), 260, 40, '')
    rust = worn('#8a4a2a', '#4f3430', 0.9, 2, 30)
    for q in ([[0.02, 0.0, 0], [0.07, 0.30, -0.03], [0.16, 0.46, -0.04]], [[0.10, 0, 0.09], [0.24, 0.20, 0.13], [0.36, 0.24, 0.13]], [[-0.02, 0, -0.10], [0.03, 0.24, -0.20], [-0.03, 0.36, -0.27]]):
        k.tube('armL', [[*(a + A(v)), 0.024] for v in q], rust, 1, 5)
    # hard hat: a dome with three ridges and a peak
    H = C + [0, 0.225, -0.05]
    lift = rot(-0.17, 0, 0.10)
    dint = A([[0.30, 0.30, 0.30, 0.15, 0.085], [-0.34, 0.22, 0.16, 0.12, 0.06], [0.05, 0.46, -0.16, 0.16, 0.08]]) + [*H, 0, 0]
    def bash(V):  # it has met a wall or two
        V = peak(V)
        for x, y, z, r, d in dint:
            V = V - unit(V - H) * (d * np.exp(-((V - [x, y, z]) ** 2).sum(1) / (r * r)))[:, None]
        return V
    tin = worn('#e6ab1f', '#8a5a26', 0.75, 6, 12)
    peak = lambda V: np.stack([V[:, 0], V[:, 1] - 0.10 * np.clip((V[:, 2] - H[2] - 0.3) / 0.3, 0, 1.5) ** 1.5 * (V[:, 1] < H[1] + 0.1), V[:, 2] * 1 + 0.07 * np.clip((V[:, 2] - H[2] - 0.25) / 0.3, 0, 1.5) * (V[:, 1] < H[1] + 0.1)], 1)
    k.spin('head', [[0.44, 0.0], [0.525, -0.012], [0.55, 0.006], [0.535, 0.03], [0.475, 0.055], [0.462, 0.14], [0.435, 0.25], [0.37, 0.36], [0.26, 0.44], [0.13, 0.482], [0, 0.492]], tin, H, 36, (1, 1, 1.04), lift, bash, 0.012)
    for x in (-0.15, 0, 0.15):
        pts = []
        for t in np.linspace(-1.05, 1.15, 7):
            r = math.sqrt(1 - (x / 0.47) ** 2)
            pts.append([x * (1 - 0.15 * abs(math.sin(t))), 0.06 + 0.445 * math.cos(t) * r, math.sin(t) * 0.49 * r, 0.036 if x else 0.045])
        k.tube('head', pts, dim('#e09a1a', 0.9), 0.8, 5, H, lift, warp=bash)
    k.spin('head', [[0.44, 0.085], [0.492, 0.09], [0.484, 0.155], [0.43, 0.16]], '#4a3a4a', H, 36, (1, 1, 1.04), lift, bash, 0)
    k.tube('head', [[*(H + [-0.20, 0.30, 0.10]), 0.022], [*(H + [-0.36, 0.58, 0.14]), 0.022], [*(H + [-0.45, 0.64, 0.15]), 0.018]], rust, 1, 5)  # a bent nail, right through
    k.ball('head', H + [-0.46, 0.645, 0.15], [0.045, 0.022, 0.045], rust, rot(0, 0, 1.0), 0.8)
    L, q = H + [0.0, 0.24, 0.47], rot(PI / 2 - 0.25)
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
    old = lambda p: smax(wrench(p), -np.min([np.hypot(p[:, 1] - y - a_, p[:, 2] - b_) - 0.028 for a_, b_ in ((0.055, 0.42), (-0.05, 0.58), (0.19, 0.84), (-0.17, 0.95))], 0), 0.004)
    k.soft('foreR', old, [x - 0.08, y - 0.22, -0.37], [x + 0.08, y + 0.22, 1.08], worn('#aab1bd', '#8a4a2a', 0.85, 2, 19), 440, 84, '')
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
    k.soft('body', creased(f, 0.02, 0, 1.1, 1.5, 60), [-0.75, 0.38, -0.5], [0.75, 1.42, 0.5], worn(o['skin'], dim(o['skin'], 0.6), 0.8, 1), 220, 40)
    for (y, r, t, w), c, a in zip([(0.66, 0.44, 0.15, 0.125), (0.925, 0.485, 0.16, 0.13), (1.185, 0.41, 0.145, 0.12)], ['#b8b09c', '#c9962a', '#b8b09c'], [(0.04, 0.05), (-0.03, -0.06), (0.05, 0.05)]):
        tyre(k, 'body', [0.01 * a[1] * 20, y, 0.01], r, t, w, rot(a[0], 0, a[1]), '#3a3346', 12, c)
    # one tyre has burst: steel wires stick out, and a chain holds the rest together
    wire = worn('#9aa0ad', '#8a4a2a', 0.9, 2, 40)
    for i, (a, y, l) in enumerate(((0.75, 0.96, 0.17), (0.83, 0.90, 0.22), (0.92, 0.98, 0.15), (0.98, 0.88, 0.19), (-0.95, 0.72, 0.2), (-1.05, 0.66, 0.16))):
        q, u = A([math.sin(a) * 0.63, y, math.cos(a) * 0.63]), A([math.sin(a + 0.3 * math.sin(i * 2.0)), 0.4 * math.sin(i * 1.9), math.cos(a + 0.3 * math.sin(i * 2.0))])
        k.tube('body', [[*(q - u * 0.05), 0.013], [*(q + u * l + [0, 0.05 * (-1) ** i, 0]), 0.004]], wire, 1, 4)
    n = 11
    for i in range(n):
        t = i / (n - 1)
        a, y = -1.05 + 1.9 * t, 1.27 - 0.48 * t - 0.05 * math.sin(PI * t)
        q = A([math.sin(a) * (0.55 + 0.13 * math.sin(PI * t)), y, math.cos(a) * (0.57 + 0.12 * math.sin(PI * t))])
        R = facing([math.sin(a), 0, math.cos(a)]) @ rot(0, 0, -0.45)
        if i % 2:
            k.ring('body', q, 0.04, 0.017, wire, R, (1.5, 0.9, 1))
        else:
            k.tube('body', [[*(q - R @ A([0.05, 0, 0])), 0.021], [*(q + R @ A([0.05, 0, 0])), 0.021]], wire, 1, 5)
    # hubcap buckle
    p, R = A([0, 0.63, 0.60]), rot(PI / 2 - 0.05)
    k.spin('body', [[0, -0.05], [0.18, -0.05], [0.2, -0.01], [0.195, 0.02], [0.17, 0.03], [0.15, 0.012], [0.09, 0.03], [0.06, 0.055], [0, 0.065]], worn('#c2c5cd', '#8a4a2a', 0.8, 4, 20), p, 32, R=R, bevel=0, warp=lambda V: V - A([0, 0, 1]) * (0.05 * np.exp(-((V - p - [0.13, 0.1, 0]) ** 2).sum(1) / 0.008))[:, None])
    for i in range(5):
        k.ball('body', p + R @ A([math.sin(i * 1.257) * 0.115, 0.022, math.cos(i * 1.257) * 0.115]), [0.03, 0.02, 0.03], INK, None, 0.5)
    k.ball('body', p + R @ A([0, 0.055, 0]), [0.05, 0.05, 0.05], '#e8432f')
    # cape: from the shoulders to the shins, with deep folds and a gold hem
    def cape(u, v, out=0.0):
        v = np.clip(v, 0, 1)
        a = (u - 0.5) * 2
        wide = 0.56 + 0.36 * v
        fold = 0.11 * v ** 0.7 * (crease(a * 13) - 0.4)
        y = 1.36 - 1.02 * v - 0.05 * np.cos(a * 6.5) * v + 0.17 * v ** 3 * (0.5 + 0.5 * zig(a * 13 + 1)) * (0.6 + 0.4 * np.sin(a * 7 + 2))
        z = -0.56 - 0.24 * np.sin(v * 1.7) + 0.36 * np.abs(a) ** 2.6 - fold
        return np.stack([a * wide, y, z - out], -1)
    def two(lo, hi, th):
        def fn(u, v):
            # front, edge and back in one closed strip
            w = (u % 1) * 2
            s_ = np.where(w <= 1, w, 2 - w)
            return cape(s_, lo + (hi - lo) * v, np.where(w <= 1, th, -th) * np.clip(np.minimum(s_, 1 - s_) * 20, 0, 1) ** 0.5)
        return fn
    k.grid('body', two(0, 0.95, 0.018), 38, 4, worn('#6f2a58', '#3a1f3c', 0.8, 2, 8), True)
    k.grid('body', two(0.94, 1.0, 0.03), 38, 1, worn('#c9962a', '#6a4a2a', 0.8, 4), True)
    for kk, g in SIDES:
        tyre(k, 'arm' + kk, [g * 0.63, 1.30, 0.02], 0.165, 0.085, 0.08, rot(0, 0, g * -0.62), '#3a3346', 8)
        k.spin('arm' + kk, [[0, 0], [0.125, 0], [0.13, 0.03], [0.1, 0.05], [0.05, 0.07], [0, 0.075]], worn('#c2c5cd', '#8a4a2a', 0.8, 4, 20), [g * 0.655, 1.33, 0.02], 18, R=rot(0, 0, g * -0.62), bevel=0)
        T_ = rot(0, 0, g * -0.62)
        for i in range(6):  # nails driven through from inside
            b = i / 6 * 2 * PI + 0.2
            u, l = T_ @ A([math.sin(b), 0.25, math.cos(b)]), 0.2 if i % 2 else 0.14
            q = A([g * 0.63, 1.30, 0.02]) + u * 0.22
            k.tube('arm' + kk, [[*q, 0.034], [*(q + u * l * 0.5), 0.022], [*(q + u * l), 0.003]], wire, 1, 4)
        e, w = k.arms[kk][1], k.wy
        k.spin('fore' + kk, [[0.12, 0], [0.175, 0.004], [0.19, 0.05], [0.185, 0.1], [0.165, 0.13], [0.12, 0.13]], worn('#c9962a', '#6a4a2a', 0.7, 3, 25), [e[0], w + 0.03, e[2]], 24, bevel=0)
        for i in range(5):
            b = i * 1.257
            k.ball('fore' + kk, [e[0] + math.sin(b) * 0.185, w + 0.098, e[2] + math.cos(b) * 0.185], 0.026, INK, None, 0.5)
    # crown: a rim that sits askew, plugs of different height
    H, R = C + [0.0, 0.17, -0.02], rot(-0.06, 0, 0.09)
    k.spin('head', [[0.36, 0.0], [0.43, -0.005], [0.445, 0.03], [0.425, 0.06], [0.432, 0.12], [0.455, 0.15], [0.44, 0.18], [0.36, 0.18]], worn('#dba52a', '#7a4a26', 0.75, 5, 16), H, 32, R=R, bevel=0.012)
    k.soft('head', lambda p: ell(H + [0.02, 0.14, 0], [0.4, 0.22, 0.4])(p) - 0.02 * np.cos(np.arctan2(p[:, 0], p[:, 2] - H[2]) * 7) , H + A([-0.45, -0.05, -0.45]), H + A([0.45, 0.42, 0.45]), '#8a2f6a', 170, 30)
    for i in range(7):
        a = i / 7 * 2 * PI
        s_, c_ = math.sin(a), math.cos(a)
        t = 0.22 if i % 2 else 0.31
        Q = R @ rot(c_ * 0.2, 0, s_ * -0.2)
        p = H + R @ A([s_ * 0.415, 0.13, c_ * 0.415])
        k.spin('head', [[0.05, 0.05], [0.05, t * 0.5], [0.062, t * 0.58], [0.042, t * 0.66], [0.04, t]], '#eef0f7', p, 10, R=Q, bevel=0)
        k.spin('head', [[0.06, 0], [0.09, 0.02], [0.05, 0.075]], '#8f9ab0', p, 8, R=Q, bevel=0)
        k.spin('head', [[0.04, t - 0.005], [0.05, t + 0.005], [0.036, t + 0.04], [0, t + 0.052]], '#ff8a1f', p, 9, R=Q, bevel=0)
        b = a + PI / 7  # sharp points of tin between the plugs, some bent
        u = R @ A([math.sin(b), 0, math.cos(b)])
        l = 0.27 + 0.07 * math.sin(i * 2.6)
        q = H + u * 0.435 + R @ A([0, 0.12, 0])
        k.tube('head', [[*q, 0.06], [*(q + u * 0.045 + [0, l * 0.55, 0]), 0.04], [*(q + u * (0.11 if i % 3 else -0.05) + [0, l, 0]), 0.004]], worn('#dba52a', '#7a4a26', 0.75, 5, 16), 1, 5)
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
    # packed snow with hard edges, cracked open: there are ribs of something in there
    f = lambda p: snow(p) - 0.03 * (np.abs(noise(p, 8, 1)) * 1.6 - 0.35) - 0.008 * noise(p, 27, 4)
    lo, hi = [-0.76, 0.2, -0.68], [0.76, 1.44, 0.70]
    snow_, dark = tears(k, 'body', f, [[-0.62, 1.02, 0.34, 0.20], [2.5, 0.9, 0.36, 0.22]], lo, hi, '#7fb4dc', th=0.055, want=420)
    crack = lambda p: np.minimum(np.abs(round_(p) + 0.62 + 0.16 * zig(p[:, 1] * 34)) + 9 * (p[:, 1] > 0.9), np.abs(round_(p) - 0.95 - 0.2 * zig(p[:, 1] * 26 + 1)) + 9 * (np.abs(p[:, 1] - 0.72) > 0.2)) * 0.5
    split = lambda p: snow_(p) + 0.035 * (1 - step(0.0, 0.03, crack(p)))
    c = lambda V: (mix('#f4f9ff', '#a9c8e6', step(0.95, 0.25, V[:, 1])[:, None]) + (rgb('#5f86b4') - rgb('#f4f9ff')) * (0.6 * (1 - step(0.0, 0.035, crack(V))))[:, None]) * dark(V)
    k.soft('body', split, lo, hi, c, 1050, 66)
    for y, s_ in ((0.62, 1), (0.84, 0.95), (1.03, 0.85)):
        p, R = k.spot(f, -0.03, y, 0.012)
        k.soft('body', lambda q, p=p, s_=s_: ell(p, 0.07 * s_)(q) - 0.012 * noise(q, 38, y), p - 0.1, p + 0.1, '#33304a', 80, 18, '')
    # a ridge of ice all the way down the back
    for x, y, z, l, r, t in ((0, 1.30, -0.36, 0.44, 0.105, 0.45), (0.14, 1.12, -0.44, 0.34, 0.09, 0.8), (-0.13, 1.06, -0.46, 0.38, 0.095, 0.75), (0.02, 0.86, -0.56, 0.32, 0.09, 1.05), (0.24, 1.33, -0.28, 0.3, 0.08, 0.35), (-0.25, 1.30, -0.28, 0.26, 0.08, 0.4)):
        q, u = A([x, y, z]), A([x * 1.6, math.cos(t), -math.sin(t)])
        k.hard('body', lambda D, l=l, r=r: turn_profile([(r, -0.05, 1, 0.1), (r * 0.82, l * 0.5, 1, 0.15), (0.001, l, 1, 0.3)], 5), lambda V, q=q, l=l: mix('#4fa4de', '#dff6ff', step(0.0, l, np.linalg.norm(V - q, axis=1))[:, None]), q, facing(u, (1, 0.1, 0)) @ rot(PI / 2))
    # scarf: two thick turns and a long end with tassels
    r1 = lambda V: np.stack([V[:, 0], V[:, 1] + 0.035 * np.sin(np.arctan2(V[:, 0], V[:, 2]) * 2 + 0.7) , V[:, 2]], 1)
    n_ = lambda p, y, r, t, s_: np.hypot(np.hypot(p[:, 0], (p[:, 2] - 0.06) / 0.94) - r, (p[:, 1] - y - 0.03 * np.sin(np.arctan2(p[:, 0], p[:, 2]) * 2 + s_)) * 0.92) - t - 0.007 * np.cos(np.arctan2(p[:, 0], p[:, 2]) * 11 + p[:, 1] * 40)
    k.soft('body', lambda p: smin(n_(p, 1.30, 0.40, 0.095, 0.7), n_(p, 1.41, 0.37, 0.075, 2.4), 0.02), [-0.56, 1.14, -0.5], [0.56, 1.56, 0.62], worn('#b93a30', '#6f2430', 0.8, 2), 460, 52)
    on = lambda p: f(p) - 0.012
    ys = np.linspace(1.24, 0.60, 8)
    for i in range(7):
        a0, a1 = 0.50 - 0.012 * i, 0.50 - 0.012 * (i + 1)
        k.strip('body', on, [[a0, ys[i] + 0.004, 0.115 + 0.002 * i], [a1, ys[i + 1] - 0.004, 0.117 + 0.002 * i]], 0.055, '#d8d2c4' if i % 2 else worn('#b93a30', '#6f2430', 0.8, 2), 2)
    for i in range(5):
        p, R = k.spot(on, 0.42 + (i - 2) * 0.085, 0.58, 0.04)
        l = (0.17, 0.08, 0.21, 0.13, 0.05)[i]
        k.tube('body', [[*p, 0.026], [*(p + [0.01 * (i - 2), -l, 0.01]), 0.006]], '#c8c0b0', 1, 4)
    # ice grows on the shoulders
    for kk, g in SIDES:
        a = k.arms[kk][0]
        spikes = [[(0, 0.06, 0), (0.12, 0.62, -0.05), 0.115], [(0.1, 0.03, 0.06), (0.40, 0.36, 0.14), 0.095], [(0.06, 0.03, -0.09), (0.18, 0.32, -0.2), 0.08], [(-0.07, 0.07, 0.06), (-0.1, 0.27, 0.12), 0.07]]
        if g < 0:
            spikes = [spikes[1], [(0, 0.06, 0), (0.05, 0.50, 0.0), 0.11], spikes[2]]
        q = join(0.025, *[cone(a + A(s_) * [g, 1, 1], a + A(e) * [g, 1, 1], r, 0.006) for s_, e, r in spikes])
        k.soft('arm' + kk, q, a + A([-0.46, -0.06, -0.3]), a + A([0.46, 0.68, 0.3]), lambda V, a=a: mix('#4fb4ee', '#dff6ff', step(a[1] + 0.04, a[1] + 0.42, V[:, 1])[:, None]), 190, 52, '')
        k.drop('arm' + kk, 'Soft', 1)
        e = k.arms[kk][1]
        s1 = join(0.06, ell(a, 0.2), cone(a, e, 0.175, 0.15), ell((a + e) / 2 + [g * 0.02, 0, 0], [0.18, 0.16, 0.18]))
        k.soft('arm' + kk, lambda p, s1=s1: s1(p) - 0.03 * (np.abs(noise(p, 11, 2)) * 1.5 - 0.3), a - A([0.27, 0.52, 0.27]), a + A([0.27, 0.25, 0.27]), '#f1f8ff', 190, 34, calm=(e, 0.26))
        k.S = [q for q in k.S if not (q.joint == 'fore' + kk and q.tag == 'limb')]
        s2 = join(0.05, cone(e, [e[0], k.wy, e[2]], 0.138, 0.13), ell(e + [g * 0.015, -0.13, 0], [0.165, 0.12, 0.165]))
        k.soft('fore' + kk, lambda p, s2=s2: s2(p) - 0.026 * (np.abs(noise(p, 11, 5)) * 1.5 - 0.3), e - A([0.24, 0.42, 0.24]), e + A([0.24, 0.2, 0.24]), '#f1f8ff', 130, 30, calm=(e, 0.26))
        q = lambda p, e=e: np.hypot(np.hypot(p[:, 0] - e[0], p[:, 2] - e[2]) - 0.135, (p[:, 1] - k.wy - 0.045) * 0.8) - 0.062 - 0.012 * noise(p, 34, 1)
        k.soft('fore' + kk, q, [e[0] - 0.24, k.wy - 0.06, e[2] - 0.24], [e[0] + 0.24, k.wy + 0.15, e[2] + 0.24], '#cfc8bb', 190, 34)
        x = g * o['w'] * 0.54
        q = lambda p, x=x: np.hypot(np.hypot(p[:, 0] - x, p[:, 2] + 0.015) - 0.135, (p[:, 1] - 0.285) * 0.85) - 0.055 - 0.012 * noise(p, 34, 3)
        k.soft('shin' + kk, q, [x - 0.23, 0.2, -0.25], [x + 0.23, 0.38, 0.22], '#dcecfb', 150, 32)
    # carrot
    pts = [[*k.U(0, -0.1, 0.9), 0.088], [*k.U(0.02, -0.06, 1.35), 0.075], [*k.U(0.08, -0.1, 1.85), 0.045], [*k.U(0.2, -0.05, 2.25), 0.012]]
    q = path(fine(pts))
    k.soft('head', lambda p, q=q: q(p) + 0.012 * crease(p[:, 2] * 60 + 2 * np.sin(p[:, 0] * 30)) ** 4 - 0.008 * noise(p, 26, 2), k.U(-0.3, -0.45, 0.8), k.U(0.45, 0.25, 2.4), lambda V: mix('#d9802c', '#9a4a1c', step(C[2] + 0.5, C[2] + 0.95, V[:, 2])[:, None]), 170, 50, '')
    # icicles for a beard
    for x, l, r in ((-0.42, 0.42, 0.10), (-0.2, 0.62, 0.115), (0.04, 0.8, 0.125), (0.28, 0.55, 0.11), (0.48, 0.36, 0.09)):
        z = 0.98 - 0.5 * x * x
        k.tube('jaw', [[*k.U(x, -0.62, z - 0.12), h * r], [*k.U(x * 1.02, -0.62 - l * 0.45, z), h * r * 0.8], [*k.U(x * 1.0, -0.62 - l, z + 0.02), h * 0.015]], '#8fdcfb')
    w = tophat(k, 0.33, 0.56, 0.40, 0.45, worn('#2f4472', '#1f2a4a', 0.8, 3, 9), '#4aa9c4', 0.60, tilt=(-0.16, -0.12), lean=0.30, curl=0.11, dent=0.22, bh=0.13)
    # snow on the brim, a sprig, and a feather of frost
    P = lambda *q: w(A([q], float))[0]
    R = rot(-0.16, 0, -0.12)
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
    k.soft('body', lambda p, f=creased(f, 0.013, 2, 0.75, 1.2, 60): smax(f(p), 0.755 - 0.05 * step(0.16, 0.0, np.abs(p[:, 0])) - p[:, 1], 0.02), [-0.6, 0.66, -0.4], [0.6, 1.52, 0.4], worn('#d9b880', '#8a6a4a', 0.7, 2), 260, 44)
    over = lambda p: f(p) - 0.032
    # the coat: closed at the breast, cut away in front, two long tails behind
    front = lambda p: np.where(p[:, 2] > -0.02, np.abs(p[:, 0]) - (0.045 + 0.30 * step(1.0, 0.72, p[:, 1]) + 0.12 * step(1.12, 1.38, p[:, 1])), 1)
    red = worn('#ad2445', '#5f1a35', 0.75, 4, 11)
    lo, hi = [-0.6, 0.62, -0.46], [0.6, 1.5, 0.46]
    sewn, dark = tears(k, 'body', creased(over, 0.016, 3, 0.8, 1.36, 50), [[-1.0, 1.04, 0.42, 0.15], [2.4, 1.10, 0.38, 0.13]], lo, hi, want=430)
    coat = lambda p: smax(smax(sewn(p), -front(p), 0.02), ragged(0.70, 0.05, 9, 1)(p), 0.006)
    k.soft('body', coat, lo, hi, lambda V: red(V) * dark(V), 760, 64)
    seam(k, 'body', over, [[0.75, 1.12], [1.25, 0.94]], n=5)
    # a collar like a row of knives
    def collar(u, v):
        w = (u % 1) * 2
        s_ = np.where(w <= 1, w, 2 - w)
        a, v = 0.62 + s_ * (2 * PI - 1.24), np.clip(v, 0, 1)
        t = 0.5 + 0.5 * zig(a * 9 + PI)
        r = 0.23 + (0.16 + 0.07 * t) * v + np.where(w <= 1, 0.014, -0.014) * (1 - 0.8 * v)
        return np.stack([np.sin(a) * r, 1.39 + (0.12 + 0.15 * t) * v - 0.05 * np.cos(a), np.cos(a) * r * 0.95 - 0.02], -1)
    k.grid('body', collar, 54, 1, '#3a2140', True)
    def tail(g, col, th, inset):
        def fn(u, v):
            w, v = (u % 1) * 2, np.clip(v, 0, 1)
            s_ = np.where(w <= 1, w, 2 - w)
            side = np.where(w <= 1, 1, -1) * np.clip(np.minimum(s_, 1 - s_) * 12, 0, 1) ** 0.5
            a = (s_ - 0.5) * 2 * (1 - inset)
            wide = 0.175 * (1 - 0.45 * v ** 2.2) + 0.012
            y = 0.94 - 0.66 * v * (1 - inset * 0.15) - 0.03 * a * g * v - 0.10 * v ** 3 * zig(a * 9 + g)
            x = g * (0.15 + 0.07 * v) + a * wide
            z = -0.255 - 0.16 * np.sin(v * 2.0) - 0.05 * v * v + 0.55 * np.maximum(0, np.abs(x) - 0.10) ** 1.4 - 0.07 * (crease(a * 9) - 0.4) * v
            return np.stack([x, y, z - side * th - (0.004 if inset else 0)], -1)
        k.grid('body', fn, 18, 7, col, True)
    for g in (1, -1):
        tail(g, '#b98a26', 0.02, 0.0)
        tail(g, red, 0.034, 0.14)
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
    k.sleeve(red, 0.13, 0.115, 0.12, None, end=0.06, puff=0.10, torn=0.055)
    k.epaulette(worn('#c9962a', '#6a4a2a', 0.7, 3), '#c9ad62', 0.185, 0.01, 9, 0.13)
    for kk, g in SIDES:
        x = g * o['w'] * 0.54
        boots(k, kk, x, '#2c1a33', '#ffc31f', 0.36)
    # moustache: wax and pride
    for g in (1, -1):
        pts = [[g * 0.02, -0.24, 1.12, 0.07], [g * 0.24, -0.33, 1.12, 0.125], [g * 0.55, -0.40, 1.02, 0.09], [g * 0.92, -0.36, 0.90, 0.065], [g * 1.14, -0.14, 0.84, 0.052], [g * 1.02, 0.04, 0.88, 0.044], [g * 0.88, -0.06, 0.93, 0.038]]
        k.tube('head', [[*k.U(*p[:3]), h * p[3]] for p in pts], '#33203c', 1.2, 7)
    k.tube('jaw', [[*k.U(0, -0.74, 0.98), h * 0.10], [*k.U(0.0, -0.95, 1.05), h * 0.08], [*k.U(0.03, -1.15, 1.06), h * 0.02]], '#33203c')
    w = tophat(k, 0.31, 0.95, 0.375, 0.43, '#8a2fd0', None, 0.64, '#2c1a33', (-0.13, 0.08), 0.42, 0.16, 0.16, 32, stripes=['#c9962a', worn('#6a2a9c', '#3a1f5c', 0.7, 2), worn('#d8d0bf', '#8f8a80', 0.7, 3), worn('#6a2a9c', '#3a1f5c', 0.7, 2), worn('#d8d0bf', '#8f8a80', 0.7, 3), worn('#6a2a9c', '#3a1f5c', 0.7, 2)])
    for i in range(5):  # sewn together again, badly
        q = w(A([[-0.10 + 0.012 * i, 0.30 + 0.11 * i, 0.36 + 0.012 * i], [-0.22 + 0.012 * i, 0.33 + 0.11 * i, 0.335 + 0.012 * i]]))
        k.tube('head', [[*q[0], 0.012], [*(q.mean(0) + [0, 0, 0.03]), 0.014], [*q[1], 0.012]], INK, 1, 4)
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
    lo, hi, night = [-0.72, 0.46, -0.5], [0.72, 1.5, 0.5], worn('#33296a', '#1d1738', 0.8, 2, 10)
    jacket, dark = tears(k, 'body', creased(f, 0.018, 2, 0.55, 1.3, 46), [[-0.85, 1.08, 0.36, 0.15], [2.5, 1.0, 0.42, 0.18]], lo, hi, want=440)
    jacket = (lambda q: lambda p: smax(q(p), ragged(0.60, 0.055, 9, 2)(p), 0.006))(jacket)
    k.soft('body', jacket, lo, hi, lambda V: night(V) * dark(V), 640, 62)
    seam(k, 'body', f, [[0.95, 1.18], [1.2, 0.96]], '#d5d3e4', 5)
    # a hood, open at the neck, with cords
    H = lambda p: smax(np.hypot(np.hypot(p[:, 0], (p[:, 2] + 0.02) / 1.05) - 0.27, (p[:, 1] - 1.40 + 0.28 * p[:, 2]) * 0.8) - 0.085, -(p[:, 2] + 0.0) * 0 - 1, 0.01)
    k.soft('body', H, [-0.42, 1.2, -0.44], [0.42, 1.62, 0.42], worn('#4a3d94', '#2a2258', 0.8, 5), 260, 40)
    k.strip('body', f, [[0, 1.27, 0.02], [0, 1.0, 0.02], [0, 0.6, 0.02]], 0.016, '#d5d3e4', 5)
    for g, c in ((1, T), (-1, P)):
        kk = 'L' if g > 0 else 'R'
        k.strip('body', f, [[g * 0.42, 1.30, 0.03], [g * 0.46, 1.05, 0.04], [g * 0.5, 0.86, 0.045], [g * 0.52, 0.72, 0.045]], 0.02, c, 8)
        k.tube('body', [[g * 0.09, 1.31, 0.33, 0.013], [g * 0.11, 1.18, 0.40, 0.013], [g * 0.10, 1.08, 0.41, 0.02]], '#ffffff', 1, 5)
        # speaker: a soft wooden box with two cones that push out
        Q, c0 = rot(-0.05 if g > 0 else 0.12, g * -0.14, -0.30 if g > 0 else 0.13), A([g * 0.74, 1.66, -0.14])
        cab = rbox(c0, [0.50, 0.70, 0.42], 0.02, Q)
        n = unit(A([g, 1.0, 0.75]))  # one corner has been knocked off
        cab = (lambda q, n, c0: lambda p: smax(q(p), (p - c0) @ (Q @ n) - 0.41 - 0.03 * noise(p, 18, 3), 0.004))(cab, n, c0)
        k.soft('body', lambda p, cab=cab: cab(p) + 0.014 * crease(p[:, 0] * 30 + 2.0 * np.sin(p[:, 1] * 9)) ** 6, c0 - [0.4, 0.46, 0.34], c0 + [0.4, 0.46, 0.34], worn('#4a3560', '#241a38', 0.8, 1, 12), 260, 44)
        for y in (0.315, -0.315):
            at = c0 + Q @ A([0, y, 0])
            k.soft('body', rbox(at, [0.55, 0.07, 0.47], 0.012, Q) if y < 0 else rbox(at - Q @ A([g * 0.13, 0, 0]), [0.27, 0.07, 0.47], 0.012, Q), at - [0.4, 0.16, 0.34], at + [0.4, 0.16, 0.34], worn(c, dim(c, 0.45), 0.8, 3, 12), 90, 40)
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
        at = at_ = C + [g * 0.415, 0.0, -0.02]
        k.spin('head', [[0.12, -0.02], [0.165, -0.01], [0.185, 0.03], [0.165, 0.075], [0.12, 0.08]], '#3a2f60', at, 20, R=R, bevel=0)
        k.spin('head', [[0.15, 0.06], [0.17, 0.07], [0.165, 0.12], [0.12, 0.15], [0, 0.155]], Y, at, 20, R=R, bevel=0.012)
        k.star('head', at + [g * 0.15, 0, 0], 0.085, 0.022, c, rot(0, g * PI / 2, 0))
        # glasses
        R = R_ = rot(-0.05, g * 0.26, g * 0.12)
        at = k.U(g * 0.46, 0.17, 0.93)
        k.star('head', at, 0.215, 0.05, c, R)
        k.star('head', at + R @ A([0, 0, 0.024]), 0.145, 0.045, '#2a1c4a', R)
        k.ball('head', at + R @ A([-0.045, 0.045, 0.082]), [0.026, 0.013, 0.008], '#ffffff', R @ rot(0, 0, 0.6), 0.7)
        k.tube('head', [[*k.U(g * 0.78, 0.18, 0.72), 0.014], [*k.U(g * 1.0, 0.1, 0.1), 0.014]], c, 1, 5)
        # torn wires and springs out of the broken corner
        for i, (dx, dz, l) in enumerate(((0.10, 0.10, 0.34), (0.17, 0.0, 0.26), (0.05, 0.16, 0.2))):
            q = c0 + Q @ A([g * dx, 0.24, dz])
            k.tube('body', [[*q, 0.014], [*(q + [g * 0.05, l * 0.5, 0.05]), 0.013], [*(q + [g * (0.16 + 0.05 * i), l * 0.9, 0.10]), 0.013], [*(q + [g * (0.24 + 0.05 * i), l * 0.65, 0.12]), 0.011]], (P, T, Y)[i], 1, 4)
        # spikes on the headphones
        for i in range(5):
            b = -0.6 + i * 0.55
            q = at_ + [g * 0.05, math.cos(b) * 0.16, -math.sin(b) * 0.16]
            k.tube('head', [[*q, 0.034], [*(q + [g * 0.03, math.cos(b) * 0.16, -math.sin(b) * 0.16]), 0.003]], '#b9bccb', 1, 4)
    # one glass is cracked
    k.tube('head', [[*(k.U(-0.46, 0.17, 0.93) + R_ @ A(v)), 0.008] for v in ([-0.09, 0.08, 0.075], [-0.02, 0.03, 0.08], [-0.03, -0.03, 0.08], [0.06, -0.09, 0.075])], '#cfd6ee', 1, 4)
    k.tube('head', [[*k.U(-0.14, 0.14, 1.03), 0.018], [*k.U(0, 0.19, 1.06), 0.018], [*k.U(0.14, 0.14, 1.03), 0.018]], Y, 1, 5)
    # headband over the hair
    a = np.linspace(-1.5, 1.5, 9)
    k.tube('head', [[*(C + [math.sin(t) * 0.455, math.cos(t) * 0.445, -0.02]), 0.042] for t in a], Y, 1, 7)
    # the wave: locks that rise from the middle and break forwards
    L = [[[0, 0.70, 0.62, 0.27], [0.04, 1.05, 0.78, 0.28], [0.0, 1.38, 1.02, 0.22], [-0.10, 1.40, 1.32, 0.15], [-0.14, 1.20, 1.46, 0.05]],
         [[0, 0.80, 0.20, 0.33], [-0.05, 1.25, 0.28, 0.35], [-0.02, 1.68, 0.48, 0.28], [0.08, 1.80, 0.82, 0.18], [0.12, 1.62, 1.02, 0.06]],
         [[0, 0.80, -0.28, 0.34], [0.06, 1.28, -0.32, 0.36], [0.04, 1.74, -0.20, 0.29], [-0.04, 1.94, 0.10, 0.18], [-0.08, 1.88, 0.38, 0.05]],
         [[0, 0.52, -0.70, 0.31], [-0.04, 0.92, -0.86, 0.32], [0.0, 1.30, -0.90, 0.25], [0.05, 1.54, -0.72, 0.15], [0.06, 1.58, -0.48, 0.04]],
         [[0, 0.05, -0.92, 0.25], [0.02, 0.35, -1.10, 0.25], [0.0, 0.66, -1.22, 0.17], [0.0, 0.88, -1.20, 0.05]]]
    # each lock ends in points, and the tips are sharp
    L = [[[x, y * 1.02, z, r * (1.0, 0.9, 0.72, 0.42, 0.10)[i]] for i, (x, y, z, r) in enumerate(l)] for l in L]
    L += [[[0.10 * g, 0.75 - 0.3 * i, 0.3 - 0.5 * i, 0.22], [0.24 * g, 1.25 - 0.25 * i, 0.28 - 0.62 * i, 0.17], [0.42 * g, 1.72 - 0.3 * i + 0.1 * g, 0.42 - 0.8 * i, 0.015]] for g in (1, -1) for i in range(3)]
    beard(k, 'head', L, '#e87ab8', '#d42a86', 1000, 0.022, 78, 0.022)
    # the desk
    D0, Q = A([0, 0.70, 0.52]), rot(0.12)
    k.box('body', D0, [0.92, 0.12, 0.46], worn('#b9b6cc', '#5f5878', 0.9, 4, 12), Q, 0.012)
    k.box('body', D0 + Q @ A([0, -0.07, 0]), [0.84, 0.06, 0.40], '#3a2f60', Q, 0.012)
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
    k.short(worn('#4a3d94', '#2a2258', 0.8, 5), 0.155, 0.76, 1.12, torn=0.05)


# ---------- Captain Soggy: open coat over a striped jersey, a beard of weed, a peg leg, an anchor ----------
def captain(k):
    o, C, h = k.o, k.C, k.h
    N, G = worn('#2c4676', '#2f5a4c', 0.8, 5, 9), worn('#c9962a', '#4f8a72', 0.7, 3, 26)
    k.drop('body', 'Soft', 1)
    f = trunk(k, [0.46, 0.58, 0.74, 0.92, 1.12, 1.30, 1.40, 1.44], [0.40, 0.46, 0.515, 0.525, 0.48, 0.42, 0.30, 0.12], 0.86, 0.02)
    st, y = [], 0.44
    for i in range(8):
        st.append((y, y + 0.124, worn('#cfc6b0', '#7f8a6a', 0.8, 2) if i % 2 == 0 else worn('#a83a30', '#5f2a30', 0.8, 3)))
        y += 0.124
    fr = lambda p: smax(f(p), -p[:, 2] - 0.02, 0.02)
    bands(k, 'body', fr, [-0.5, 0.42, -0.05], [0.5, 1.46, 0.64], st, 520, 36, 0.006)
    # the coat: open, wide at the knees, wet folds
    flare = turned([0.26, 0.42, 0.60, 0.80], [0.70, 0.62, 0.54, 0.48], 0.86, 0.0)
    gap = lambda p: np.where(p[:, 2] > -0.05, np.abs(p[:, 0]) - (0.15 + 0.05 * step(1.0, 1.35, p[:, 1])), 1)
    coat = lambda p: smax(smax(f(p) - 0.035, -gap(p), 0.02), 0.62 - p[:, 1], 0.02)
    lo, hi = [-0.80, 0.58, -0.60], [0.80, 1.5, 0.64]
    coat, dark = tears(k, 'body', creased(coat, 0.018, 1, 0.6, 1.36, 44), [[-0.95, 0.98, 0.32, 0.17], [2.6, 1.05, 0.36, 0.17]], lo, hi, want=460)
    k.soft('body', coat, lo, hi, lambda V: N(V) * dark(V), 760, 66)
    full = hung(join(0.10, lambda p: f(p) - 0.03, flare), 0.05, 13, 0.6, 0.28, 0.66)
    open_ = lambda y: 0.40 + 0.35 * step(0.66, 0.3, y)
    low = lambda a: 0.33 + (0.075 * zig(a * 9 + 1) + 0.04 * np.sin(a * 3 + 1))
    skirt(k, 'body', full, open_, 0.67, low, 0.022, N)
    solid = lambda p: f(p) - 0.035
    for g in (1, -1):
        k.strip('body', solid, [[g * 0.40, 1.36, 0.05], [g * 0.52, 1.24, 0.085], [g * 0.52, 1.04, 0.075], [g * 0.42, 0.86, 0.035]], 0.024, '#3f66ad', 8)
        for y in (0.78, 0.95, 1.12):
            k.dot('body', lambda p: solid(p) - 0.018, g * (0.66 if y > 0.9 else 0.55), y, 0.042, G, 0.6)
    # belt over it all
    b = lambda p: f(p) - 0.042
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
    k.sleeve(N, 0.17, 0.15, 0.16, None, end=0.06, puff=0.13, torn=0.06)
    k.epaulette(G, '#b99a4a', 0.21, 0.0, 10, 0.13)
    # coral has grown out of one shoulder
    a = k.arms['L'][0] + A([0.06, 0.16, -0.10])
    red = lambda V: mix('#8f3a48', '#e88a6a', step(0.05, 0.42, V[:, 1] - a[1])[:, None])
    for q in ([[0, 0, 0, 0.065], [0.05, 0.2, -0.03, 0.05], [0.02, 0.38, -0.06, 0.034], [0.07, 0.54, -0.05, 0.012]], [[0.05, 0.18, -0.03, 0.045], [0.17, 0.28, 0.0, 0.034], [0.20, 0.44, 0.02, 0.010]], [[0.02, 0.36, -0.06, 0.032], [-0.08, 0.45, -0.08, 0.024], [-0.09, 0.56, -0.1, 0.008]],
              [[0.10, 0, 0.06, 0.055], [0.22, 0.12, 0.12, 0.04], [0.25, 0.29, 0.14, 0.012]], [[-0.04, 0, -0.10, 0.05], [-0.05, 0.16, -0.21, 0.036], [0.0, 0.32, -0.25, 0.010]], [[0.22, 0.12, 0.12, 0.034], [0.33, 0.16, 0.10, 0.024], [0.38, 0.27, 0.12, 0.008]]):
        k.tube('armL', [[*(a + A(v[:3])), v[3]] for v in q], red, 1, 5)
    # barnacles in clumps on the coat, and a net caught on it
    for i, (t, y, r) in enumerate(((0.95, 1.22, 0.06), (1.12, 1.14, 0.045), (0.98, 1.08, 0.036), (-2.0, 0.84, 0.06), (-2.18, 0.94, 0.045), (-1.45, 0.74, 0.05), (3.0, 1.26, 0.06), (2.85, 1.16, 0.04))):
        p, R = k.spot(solid, t, y, 0.0)
        k.spin('body', [[r * 1.1, -0.01], [r * 0.8, r * 0.8], [r * 0.5, r * 0.85], [r * 0.3, r * 0.4], [0, r * 0.35]], '#b9b29c', p, 7, R=R @ rot(PI / 2), bevel=0)
    # hat: a soft white crown that hangs to one side, a band, a shiny peak
    H, R = C + [0, 0.24, -0.04], rot(-0.17, 0, 0.13)
    def sag(V):
        q = (V - H) @ R
        t = np.clip((q[:, 1] - 0.14) / 0.2, 0, 1)
        q = q.copy()
        q[:, 0] += 0.10 * t
        q[:, 1] += 0.045 * t * (crease(np.arctan2(q[:, 0], q[:, 2]) * 11 + 1) - 0.5) * np.clip(np.hypot(q[:, 0], q[:, 2]) / 0.4, 0, 1)
        q[:, 1] -= 0.07 * t * (q[:, 0] > 0) * (q[:, 0] / 0.45) - 0.03 * t * (q[:, 2] > 0)
        return q @ R.T + H
    k.spin('head', [[0.36, 0.0], [0.42, 0.0], [0.435, 0.03], [0.435, 0.13], [0.40, 0.15]], N, H, 30, R=R, bevel=0.01)
    k.spin('head', [[0.40, 0.14], [0.50, 0.19], [0.535, 0.245], [0.51, 0.29], [0.40, 0.325], [0.2, 0.34], [0, 0.34]], worn('#cfc9b4', '#6f8468', 0.8, 2, 10), H, 32, R=R, warp=sag, bevel=0)
    k.spin('head', [[0.42, 0.035], [0.45, 0.045], [0.45, 0.075], [0.42, 0.085]], G, H, 30, R=R, bevel=0)
    def peak(u, v):
        w = (u % 1) * 2
        s_ = np.where(w <= 1, w, 2 - w)
        a = (s_ - 0.5) * 2.3
        v = np.clip(v, 0, 1)
        r = 0.40 + v * (0.27 + 0.05 * zig(a * 9)) * np.clip(np.cos(a * 1.25), 0, 1) ** 0.7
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
    beard(k, 'jaw', [L(0, -0.80, 0.92, 1.15, 0.12, 0.19), L(-0.42, -0.70, 0.78, 0.95, -0.12, 0.16), L(0.42, -0.70, 0.78, 0.92, 0.14, 0.16), L(-0.80, -0.38, 0.42, 0.95, -0.10), L(0.80, -0.38, 0.42, 0.75, 0.05)], '#3f7f4c', '#7fae4f', 560, 0.03, 66, 0.024)
    beard(k, 'jaw', [L(-0.2, -0.84, 0.98, 0.75, -0.10, 0.12), L(0.24, -0.84, 0.98, 0.70, 0.10, 0.12), L(-0.64, -0.58, 0.66, 0.6, -0.08, 0.11), L(0.64, -0.58, 0.66, 0.62, 0.08, 0.11)], '#27583c', '#4f9450', 320, 0.025, 60, 0.02)
    k.star('jaw', k.U(0.34, -1.12, 1.16), 0.085, 0.035, '#ff8a5c', rot(0.0, 0.25, 0.3))
    for x, y, z, r in ((0.95, 0.35, 0.36, 0.05), (0.9, 0.17, 0.5, 0.036)):  # barnacles
        n = unit(A([x, y * 0.4, z]))
        k.spin('head', [[r, -0.01], [r * 0.75, r * 0.7], [r * 0.45, r * 0.75], [r * 0.3, r * 0.4], [0, r * 0.35]], '#e8e2d0', k.U(x, y, z), 9, R=facing(n) @ rot(PI / 2), bevel=0)
    # peg leg on his right side
    x = -o['w'] * 0.54
    k.drop('shinR')
    kn = k.joints['shinR'][1]
    k.soft('shinR', ell(kn, o['lt'] * 1.0), A(kn) - 0.18, A(kn) + 0.18, o['pants'], 90, 26, 'limb', calm=(kn, 0.25))
    k.spin('shinR', [[0.06, 0.0], [0.082, 0.012], [0.085, 0.05], [0.066, 0.065], [0.07, 0.16], [0.095, 0.21], [0.15, 0.23], [0.172, 0.25], [0.175, 0.30], [0.15, 0.315]], worn('#7f5a38', '#46402f', 0.9, 2, 22), [x, 0, 0], 12, bevel=0.006)
    for i in range(5):  # splinters
        b = i * 1.26 + 0.3
        q = A([x + math.sin(b) * 0.155, 0.28, math.cos(b) * 0.155])
        k.tube('shinR', [[*q, 0.032], [*(q + [math.sin(b) * 0.05, 0.11 + 0.05 * (i % 2), math.cos(b) * 0.05]), 0.003]], '#94704a', 1, 4)
    k.spin('shinR', [[0.0, 0.0], [0.086, 0.0], [0.092, 0.02], [0.09, 0.05], [0.06, 0.055]], '#5a4a4a', [x, 0, 0], 14, bevel=0)
    k.ring('shinR', [x, 0.275, 0], 0.172, 0.018, '#5a4a4a', rot(PI / 2))
    # the anchor
    x, y = k.arms['R'][1][0], k.wy - 0.13
    arc = [[x, y + math.sin(t) * 0.33, 0.62 + math.cos(t) * 0.30, 0.052 + 0.022 * math.cos(t)] for t in np.linspace(-1.35, 1.35, 9)]
    q = join(0.05, path([[x, y, -0.18, 0.046], [x, y, 0.4, 0.05], [x, y, 0.92, 0.066]]), path(arc), path([[x, y - 0.21, -0.08, 0.036], [x, y + 0.21, -0.08, 0.036]]), ell([x, y - 0.21, -0.08], 0.055), ell([x, y + 0.21, -0.08], 0.055))
    for g in (1, -1):
        c = A([x, y + g * 0.315, 0.665])
        q = join(0.025, q, cone(c + [0, 0, 0.02], c + [0, g * 0.07, -0.20], 0.10, 0.014), ell(c, [0.13, 0.04, 0.11], rot(g * -0.35)))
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
    k.soft('head', hive, hc + A([-0.62, -0.5, -0.62]), hc + A([0.62, 1.16, 0.62]), lambda V: mix('#f0a035', '#ffd070', step(0.0, 1.0, ((V - hc) @ R)[:, 1])[:, None]), 1050, 66, calm=(hc, 3.0))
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
    coat = lambda p: smax(smax(f(p) - 0.03, -gap(p), 0.02), 0.70 - p[:, 1], 0.015)
    k.soft('body', coat, [-0.68, 0.66, -0.64], [0.68, 1.56, 0.62], W, 480, 50)
    low = lambda a: 0.26 + 0.045 * np.maximum(0, np.sin(a * 6 + 1)) + 0.02 * np.sin(a * 13)  # a little burnt off
    open_ = lambda y: 0.05 + 0.33 * step(0.72, 0.26, y)
    skirt(k, 'body', body, open_, 0.74, low, 0.018, lambda V: mix(W, '#aeb8d6', step(0.40, 0.27, V[:, 1])[:, None]), 46, 6)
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


# ---------- Grandpa Gong: he lives in a grandfather clock ----------
def gong(k):
    o, C, h = k.o, k.C, k.h
    W, D, G = '#96582f', '#6b3a20', '#ffc62e'
    k.drop('body', 'Soft', 1)
    # the case: broad at the foot and the shoulders, a waist between, round edges
    def case(p):
        y = p[:, 1]
        s_ = 1 + 0.07 * np.cos((y - 0.5) * 5.6)
        q = p / np.stack([s_, 0 * y + 1, 0.5 + 0.5 * s_], 1)
        return rbox([0, 1.0, 0], [0.96, 1.16, 0.68], 0.10)(q) - 0.0035 * np.sin(p[:, 0] * 34 + 1.6 * np.sin(y * 6))
    k.soft('body', case, [-0.6, 0.38, -0.45], [0.6, 1.62, 0.45], W, 520, 44)
    k.soft('body', join(0.03, rbox([0, 0.455, 0], [1.14, 0.13, 0.84], 0.05), rbox([0, 0.53, 0], [1.05, 0.07, 0.76], 0.03)), [-0.62, 0.36, -0.46], [0.62, 0.6, 0.46], D, 230, 44)
    k.soft('body', join(0.03, rbox([0, 1.575, 0], [1.10, 0.10, 0.80], 0.045), rbox([0, 1.51, 0], [1.02, 0.06, 0.74], 0.03)), [-0.6, 1.46, -0.44], [0.6, 1.66, 0.44], D, 230, 44)
    # a scarf hides where the neck goes in
    k.soft('body', lambda p: np.hypot(np.hypot(p[:, 0], (p[:, 2] - 0.08) / 0.95) - 0.24, (p[:, 1] - 1.63 - 0.02 * np.sin(np.arctan2(p[:, 0], p[:, 2]) * 3)) * 0.85) - 0.085 - 0.007 * np.cos(np.arctan2(p[:, 0], p[:, 2]) * 13 + p[:, 1] * 40), [-0.4, 1.48, -0.3], [0.4, 1.8, 0.46], '#e8432f', 240, 44)
    k.box('body', [0, 0.80, 0.345], [0.52, 0.54, 0.05], '#251a30', None, 0.02)
    fr = join(0.015, *[rbox(c, z, 0.024) for c, z in (([-0.275, 0.80, 0.375], [0.06, 0.60, 0.07]), ([0.275, 0.80, 0.375], [0.06, 0.60, 0.07]), ([0, 0.52, 0.375], [0.60, 0.06, 0.07]))])
    k.soft('body', fr, [-0.34, 0.46, 0.3], [0.34, 1.13, 0.44], G, 230, 50, '')
    for g in (1, -1):
        k.spin('body', [[0.05, 0.0], [0.085, 0.01], [0.085, 0.05], [0.05, 0.08], [0.062, 0.24], [0.05, 0.42], [0.06, 0.62], [0.048, 0.78], [0.085, 0.82], [0.085, 0.86], [0.05, 0.88]], '#b8733c', [g * 0.43, 0.60, 0.36], 12, bevel=0)
    # the face of the clock
    F, Q = A([0, 1.28, 0.36]), rot(PI / 2)
    k.spin('body', [[0.30, 0.0], [0.375, 0.0], [0.395, 0.04], [0.375, 0.085], [0.33, 0.10], [0.30, 0.075]], G, F, 36, R=Q, bevel=0)
    k.spin('body', [[0.315, 0.06], [0.2, 0.082], [0, 0.088]], '#fffaf0', F, 32, R=Q, bevel=0)
    for i in range(12):
        a = i * PI / 6
        big = i % 3 == 0
        k.ball('body', F + A([math.sin(a) * 0.262, math.cos(a) * 0.262, 0.072]), [0.018, 0.04, 0.014] if big else [0.013, 0.022, 0.012], INK, rot(0, 0, -a), 0.6)
    k.soft('body', join(0.012, cone(F + [0, 0, 0.10], F + [0.12, 0.09, 0.10], 0.014, 0.011), ell(F + [0.10, 0.075, 0.10], [0.032, 0.032, 0.012])), F + [-0.03, -0.03, 0.07], F + [0.16, 0.13, 0.13], INK, 60, 34, '')
    B = F + [0, 0, 0.145]
    k.soft('bigHand', join(0.012, cone(B, B + [0, 0.23, 0], 0.017, 0.010), cone(B, B - [0, 0.07, 0], 0.016, 0.022), ell(B + [0, 0.15, 0], [0.035, 0.035, 0.014])), B - [0.05, 0.11, 0.04], B + [0.05, 0.26, 0.04], '#e8432f', 90, 44, '')
    k.ball('bigHand', B + [0, 0, 0.01], [0.038, 0.038, 0.025], G)
    k.tube('pend', [[0, 1.02, 0.40, 0.018], [0, 0.70, 0.40, 0.018]], '#ffe08a', 1, 6)
    k.spin('pend', [[0, -0.02], [0.115, -0.02], [0.13, 0.0], [0.115, 0.028], [0.06, 0.04], [0, 0.044]], G, [0, 0.665, 0.405], 22, R=Q, bevel=0)
    k.ball('pend', [0, 0.665, 0.44], [0.045, 0.045, 0.022], '#fff0b0')
    # night shirt sleeves, and a bell on each shoulder
    k.sleeve('#7f9fd8', 0.16, 0.145, 0.15, '#fff6e6', 1.25, 0.10, 0.05, 0.08)
    for kk, g in SIDES:
        a, R = k.arms[kk][0], rot(0, 0, g * -0.10)
        T = a + [g * 0.0, 0.115, 0]
        k.spin('arm' + kk, [[0.19, 0.0], [0.245, 0.0], [0.255, 0.02], [0.225, 0.06], [0.195, 0.14], [0.165, 0.21], [0.09, 0.26], [0, 0.27]], G, T, 24, R=R, bevel=0)
        k.spin('arm' + kk, [[0.03, 0.25], [0.035, 0.29], [0.058, 0.32], [0.045, 0.36], [0, 0.375]], '#e09a1f', T, 12, R=R, bevel=0)
        k.ring('arm' + kk, T + R @ A([0, 0.10, 0]), 0.212, 0.014, '#ffe08a', R @ rot(PI / 2))
    # moustache like two brooms, whiskers
    for g in (1, -1):
        beard(k, 'head', [[[g * 0.04, -0.26, 1.14, 0.10], [g * 0.30, -0.32, 1.12, 0.17], [g * 0.66, -0.30, 1.0, 0.13], [g * 1.0, -0.12, 0.94, 0.09], [g * 1.22, 0.16, 0.92, 0.02]], [[g * 0.06, -0.34, 1.10, 0.09], [g * 0.34, -0.50, 1.06, 0.11], [g * 0.62, -0.60, 0.95, 0.025]]], '#ffffff', '#dfe2f4', 260, 0.04, 54, 0.008)
        beard(k, 'head', [[[g * 0.93, 0.25, 0.1, 0.14], [g * 1.02, -0.10, 0.18, 0.18], [g * 0.98, -0.48, 0.3, 0.12], [g * 0.95, -0.72, 0.34, 0.02]]], '#f4f2ff', '#dfe2f4', 130, 0.04, 36, 0.01)
    # a night cap that has fallen asleep
    H = C + [0, 0.20, -0.05]
    cap = path(fine([[*(H + [0, -0.02, 0]), 0.44], [*(H + [0.02, 0.30, -0.02]), 0.35], [*(H + [0.12, 0.60, -0.05]), 0.235], [*(H + [0.32, 0.78, -0.02]), 0.15], [*(H + [0.52, 0.70, 0.05]), 0.095], [*(H + [0.60, 0.50, 0.10]), 0.055]]))
    wrinkle = lambda p: smax(cap(p) - 0.010 * np.sin((p[:, 1] * 0.8 + p[:, 0] * 0.6) * 34), H[1] + 0.02 - p[:, 1] - 0.0, 0.02)
    k.soft('head', wrinkle, H + A([-0.5, -0.02, -0.5]), H + A([0.72, 1.0, 0.46]), lambda V: mix('#3f7fc0', '#6fb0e4', step(H[1], H[1] + 0.8, V[:, 1])[:, None]), 560, 54)
    k.soft('head', lambda p: np.hypot(np.hypot(p[:, 0] - H[0], p[:, 2] - H[2]) - 0.44, (p[:, 1] - H[1] - 0.05 - 0.10 * (H[2] - p[:, 2])) * 0.9) - 0.078 - 0.012 * noise(p, 30, 2), H - A([0.58, 0.14, 0.58]), H + A([0.58, 0.24, 0.58]), '#fff6e6', 420, 56)
    k.soft('head', lambda p: ell(H + [0.60, 0.42, 0.11], 0.12)(p) - 0.012 * noise(p, 46, 1), H + A([0.44, 0.27, -0.05]), H + A([0.76, 0.58, 0.28]), G, 130, 26, '')
    for a, y in ((-0.45, 0.30), (0.35, 0.34), (-1.6, 0.35), (2.4, 0.3), (0.05, 0.52)):
        p, R = k.spot(wrinkle, a, H[1] + y, 0.0, H[2])
        k.star('head', p, 0.06, 0.02, '#ffe27a', R)
    # the beater of the gong
    x, y = k.arms['R'][1][0], k.wy - 0.12
    k.tube('foreR', [[x, y, -0.22, 0.05], [x, y, 0.1, 0.04], [x, y, 0.72, 0.048]], '#c98a4b', 1.2, 8)
    k.spin('foreR', [[0, -0.20], [0.13, -0.20], [0.175, -0.17], [0.195, -0.08], [0.20, 0.0], [0.195, 0.08], [0.175, 0.17], [0.13, 0.20], [0, 0.20]], '#e8432f', [x, y, 0.72], 24, bevel=0)
    for g in (1, -1):
        k.spin('foreR', [[0.19, -0.035], [0.212, -0.02], [0.212, 0.02], [0.19, 0.035]], G, [x, y + g * 0.125, 0.72], 24, bevel=0)


# ---------- Auntie Purl: a jumper that got out of hand ----------
def purl(k):
    o, C, h = k.o, k.C, k.h
    K = ['#c93f8a', '#ff8a4c', '#ffd23e', '#3fb6c0', '#7a5ad0']
    k.drop('body', 'Soft', 1)
    f = trunk(k, [0.34, 0.42, 0.58, 0.78, 0.98, 1.16, 1.32, 1.40], [0.42, 0.53, 0.625, 0.66, 0.61, 0.52, 0.38, 0.14], 0.92, 0.02, hunch=0.05)
    knit = lambda p: f(p) - 0.010 * np.cos(np.arctan2(p[:, 0], p[:, 2]) * 22)
    edges = [0.36, 0.50, 0.65, 0.80, 0.95, 1.09, 1.22, 1.44]
    bands(k, 'body', knit, [-0.75, 0.34, -0.72], [0.75, 1.48, 0.74], [(a, b, K[(i + 4) % 5]) for i, (a, b) in enumerate(zip(edges, edges[1:]))], 1250, 50, 0.032)
    # bobbles
    for y, n, off in ((0.575, 9, 0), (0.875, 9, 0.35)):
        for i in range(n):
            a = (i / n) * 2 * PI + off
            k.dot('body', lambda p: f(p) - 0.028, a, y + (0.025 if i % 2 else -0.025), 0.058, '#fff6e6', 0.8, 0.02, 0.62)
    # a roll of scarf round the neck; the end hangs down behind and swings
    def roll(y, r, t, c, s_):
        g = lambda p: np.hypot(np.hypot(p[:, 0], (p[:, 2] - 0.09) / 0.97) - r, (p[:, 1] - y - 0.02 * np.sin(np.arctan2(p[:, 0], p[:, 2]) * 2 + s_)) * 0.9) - t - 0.008 * np.cos(np.arctan2(p[:, 0], p[:, 2]) * 17 + p[:, 1] * 45)
        k.soft('body', g, [-r - t - 0.04, y - t - 0.05, -r - t + 0.03], [r + t + 0.04, y + t + 0.05, r + t + 0.14], c, 270, 48)
    roll(1.40, 0.31, 0.105, '#3fb6c0', 0.5), roll(1.53, 0.285, 0.085, '#fff6e6', 2.2)
    def tail(a, b, th):
        def fn(u, v):
            w = (u % 1) * 2
            s_ = np.where(w <= 1, w, 2 - w)
            t = a + (b - a) * v
            x = 0.24 + (s_ - 0.5) * (0.30 + 0.05 * t) + 0.03 * np.sin(t * 5)
            return np.stack([x, 1.42 - 1.05 * t, -0.42 - 0.48 * np.sin(np.minimum(t * 1.8, 1.4)) + 0.05 * np.sin(t * 7) - np.where(w <= 1, th, -th) * np.clip(np.minimum(s_, 1 - s_) * 10, 0, 1) ** 0.5], -1)
        return fn
    for i in range(6):
        k.grid('scarf', tail(i / 6, (i + 1) / 6, 0.05), 12, 2, '#fff6e6' if i % 2 else '#3fb6c0', True)
    e = tail(0, 1, 0)
    for i in range(5):
        p = e(A([[0.06 + i * 0.095]]), A([[1.0]]))[0, 0]
        k.tube('scarf', [[*(p + [0, 0.02, 0]), 0.026], [*(p + [0, -0.05, -0.01]), 0.03], [*(p + [0.005, -0.12, 0]), 0.012]], '#3fb6c0', 1, 5)
    for kk, g in SIDES:
        a, e = k.arms[kk]
        k.drop('arm' + kk, 'Soft')
        puff = join(0.08, ell(a + [g * 0.02, 0.0, 0], [0.255, 0.235, 0.255]), cone(a, e, 0.17, 0.165))
        k.soft('arm' + kk, lambda p, puff=puff, a=a: puff(p) - 0.013 * np.cos(np.arctan2(p[:, 0] - a[0], p[:, 2] - a[2]) * 9) * step(e[1], e[1] + 0.1, p[:, 1]), a - A([0.31, 0.54, 0.31]), a + A([0.31, 0.27, 0.31]), '#ff8a4c', 360, 40, calm=(e, 0.28))
        w = A([e[0], k.wy, e[2]])
        arm = join(0.04, cone(e, w, 0.16, 0.15), ell(e, 0.165))
        for i, (y0, y1) in enumerate(((0.10, 0.19), (0.0, 0.10))):
            y0, y1 = e[1] - 0.29 + y0 + 0.02, e[1] - 0.29 + y1 + 0.02
            k.soft('fore' + kk, (lambda p, arm=arm, y0=y0, y1=y1: smax(arm(p) - 0.022 * np.sqrt(np.clip(1 - ((p[:, 1] - (y0 + y1) / 2) / ((y1 - y0) / 2)) ** 2, 0, 1)), np.abs(p[:, 1] - (y0 + y1) / 2) - (y1 - y0) / 2 - 0.006, 0.012)), [e[0] - 0.23, y0 - 0.03, e[2] - 0.23], [e[0] + 0.23, y1 + 0.03, e[2] + 0.23], K[(3 - i) % 5], 130, 30)
        k.soft('fore' + kk, lambda p, arm=arm, e=e: smax(arm(p), e[1] - 0.10 - p[:, 1], 0.01), e - A([0.23, 0.14, 0.23]), e + A([0.23, 0.2, 0.23]), '#ff8a4c', 110, 28, calm=(e, 0.28))
        k.hand(kk, e[1] - 0.22)
        # needles
        x, y, c = e[0] + g * 0.0, k.wy - 0.13, '#4bd5f0' if g > 0 else '#ffd23e'
        k.tube('fore' + kk, [[x, y, -0.18, 0.040], [x, y, 0.5, 0.040], [x, y, 0.95, 0.036], [x, y, 1.16, 0.006]], c, 1.3, 8)
        k.ball('fore' + kk, [x, y, -0.20], 0.095, '#e8432f')
    # work in progress on the left needle
    x, y = k.arms['L'][1][0], k.wy - 0.13
    for i in range(4):
        def patch(u, v, i=i):
            w = (u % 1) * 2
            s_ = np.where(w <= 1, w, 2 - w)
            yy = y + 0.02 - (i + v) * 0.075
            return np.stack([x + np.where(w <= 1, 1, -1) * 0.028 * np.clip(np.minimum(s_, 1 - s_) * 10, 0, 1) ** 0.5 + 0.02 * np.sin(s_ * 9 + i), yy, 0.36 + s_ * 0.44 + 0.012 * np.sin(yy * 60)], -1)
        k.grid('foreL', patch, 14, 1, K[i], True)
    # curls, cheeks, half glasses, earrings
    cur = [[g * x, y, z, r] for g in (1, -1) for x, y, z, r in ((0.78, 0.58, 0.45, 0.25), (0.98, 0.25, 0.15, 0.24), (1.0, -0.12, -0.05, 0.21), (0.42, 0.82, 0.55, 0.25), (0.92, -0.42, -0.2, 0.18))] + [[0, 0.9, 0.52, 0.24]]
    curls = join(0.035, *[ell(k.U(x, y, z), h * r) for x, y, z, r in cur])
    k.soft('head', lambda p: curls(p) - 0.007 * np.sin(p[:, 0] * 60 + p[:, 1] * 46), k.U(-1.35, -0.75, -0.6), k.U(1.35, 1.3, 1.0), lambda V: mix('#d9602f', '#ff9a5c', step(C[1] - 0.2, C[1] + 0.45, V[:, 1])[:, None]), 620, 56)
    for g in (1, -1):
        k.ball('head', k.U(g * 0.62, -0.26, 0.72), h * A([0.21, 0.18, 0.12]), '#ff9fb8', rot(0, g * 0.6))
        k.ball('head', k.U(g * 1.08, -0.72, 0.0), 0.055, '#ffd23e')
        at, R = k.U(g * 0.40, -0.07, 1.10), rot(0.25, g * 0.22, 0)
        k.tube('head', [[*(at + R @ A([math.sin(t) * 0.125, -math.cos(t) * 0.085, 0])), 0.015] for t in np.linspace(-1.7, 1.7, 9)] , '#ffd23e', 1, 5)
        k.tube('head', [[*(at + R @ A([-0.125, 0.01, 0])), 0.015], [*(at + R @ A([0.125, 0.01, 0])), 0.015]], '#ffd23e', 1, 5)
    # the ball of wool
    B = C + [0, 0.70, -0.10]
    ax = [unit(A(v, float)) for v in ((1, 0.25, 0.1), (0.2, 1, 0.5), (-0.4, 0.3, 1))]
    def wool(p):
        q = p - B
        r = np.linalg.norm(q, axis=1)
        u = q / np.maximum(r, 1e-6)[:, None]
        z = np.stack([u @ a for a in ax], 1)
        i = np.argmin(np.abs(z), 1)  # each patch is wound its own way
        t = z[np.arange(len(p)), i]
        return r - 0.375 - 0.016 * np.cos(t * 26)
    k.soft('wool', wool, B - 0.42, B + 0.42, lambda V: mix('#4f35a0', '#9a7cf4', step(0.355, 0.392, np.linalg.norm(V - B, axis=1))[:, None]), 820, 60)
    for a, t in (((0.5, 0.2, 0.3), 0), ((-0.7, 0.9, 0.2), 1), ((1.3, -0.4, 0.8), 2)):
        k.ring('wool', B, 0.385, 0.026, '#b49cff' if t else '#9a7cf4', rot(*a))
    k.tube('wool', [[*(B + [0.30, -0.22, 0.12]), 0.024], [*(B + [0.43, -0.36, 0.16]), 0.024], [*(B + [0.40, -0.56, 0.20]), 0.022], [*(B + [0.50, -0.70, 0.18]), 0.02]], '#9a7cf4', 1, 5)
    for g, c in ((1, '#ffb52e'), (-1, '#4bd5f0')):
        d = A([g * math.sin(0.95), math.cos(0.95), 0.06])
        k.tube('wool', [[*(B - d * 0.62), 0.008], [*(B - d * 0.48), 0.030], [*(B + d * 0.62), 0.030]], c, 1.2, 7)
        k.ball('wool', B + d * 0.66, 0.080, '#e8432f')


# ---------- Duchess Suds: a washing machine in a wig of foam ----------
def suds(k):
    o, C, h = k.o, k.C, k.h
    k.drop('body', 'Soft', 1)
    def tub(p):
        y = p[:, 1]
        s_ = 1 + 0.045 * np.cos((y - 0.9) * 3.0)
        d = rbox([0, 0.94, 0], [1.08, 1.04, 0.78], 0.13)(p / np.stack([s_, 0 * y + 1, s_], 1))
        return d + 0.018 * np.exp(-((p[:, 0] - 0.40) ** 2 + (y - 0.62) ** 2) / 0.006) * (p[:, 2] > 0)
    w_ = lambda V: mix('#ffffff', '#d3dff2', step(0.8, 0.42, V[:, 1])[:, None])
    k.soft('body', lambda p: smax(tub(p), p[:, 1] - 1.255, 0.015), [-0.64, 0.38, -0.5], [0.64, 1.3, 0.5], w_, 560, 48)
    k.soft('body', lambda p: smax(tub(p) - 0.018, 1.245 - p[:, 1], 0.02), [-0.66, 1.2, -0.52], [0.66, 1.52, 0.52], '#6fb8ec', 330, 48)
    # frills under the machine
    def frill(y1, y0, r1, r0, col, n, ph):
        def fn(u, v):
            a = u * 2 * PI
            r = r1 + (r0 - r1) * np.clip(v, 0, 1) ** 1.3 + 0.035 * v * np.cos(a * n + ph)
            return np.stack([np.sin(a) * r, y1 + (y0 - y1) * v + 0.012 * v * np.cos(a * n + ph + 1), np.cos(a) * r * 0.80], -1)
        k.grid('body', fn, n * 4, 3, col, True, lambda P: P.reshape(-1, 3).mean(0))
        k.grid('body', lambda u, v: fn(u, v) * [0.92, 1, 0.92], n * 4, 1, dim(col, 0.6), True, lambda P: P.reshape(-1, 3).mean(0) + (P - P.reshape(-1, 3).mean(0)) * 2)
    frill(0.47, 0.24, 0.50, 0.63, '#ff9ac8', 13, 0)
    # door
    Z, Q = A([0, 0.88, 0.40]), rot(PI / 2)
    k.spin('body', [[0.31, 0.0], [0.41, 0.0], [0.43, 0.035], [0.405, 0.075], [0.355, 0.085], [0.325, 0.06]], '#8fa2c2', Z, 36, R=Q, bevel=0)
    k.spin('body', [[0.30, 0.05], [0.335, 0.075], [0.325, 0.10], [0.29, 0.10], [0.275, 0.05]], '#ffc62e', Z, 34, R=Q, bevel=0)
    k.spin('body', [[0.33, 0.02], [0.2, 0.012], [0, 0.008]], '#2b4478', Z, 28, R=Q, bevel=0)
    k.soft('body', join(0.02, rbox([0.415, 0.88, 0.485], [0.075, 0.20, 0.06], 0.028), rbox([0.41, 0.88, 0.45], [0.05, 0.10, 0.08], 0.02)), [0.36, 0.76, 0.38], [0.47, 1.0, 0.54], '#ffc62e', 90, 28, '')
    # what goes round inside: water and socks
    wave = lambda p: smax(ell([0, 0.88, 0.40], [0.285, 0.285, 0.075])(p), p[:, 1] - 0.86 - 0.03 * np.sin(p[:, 0] * 17), 0.012)
    k.soft('drum', wave, [-0.3, 0.58, 0.32], [0.3, 0.93, 0.5], lambda V: mix('#3f8fd8', '#8fdcff', step(0.7, 0.9, V[:, 1])[:, None]), 190, 40, '')
    for a, c in ((0.4, '#ff5d7e'), (2.5, '#9be05a'), (4.6, '#ffd23e')):
        u, v = A([math.sin(a), math.cos(a), 0]), A([math.cos(a), -math.sin(a), 0])
        q = [Z + u * 0.06 + [0, 0, 0.075], Z + u * 0.17 + [0, 0, 0.085], Z + u * 0.21 + v * 0.05 + [0, 0, 0.085], Z + u * 0.20 + v * 0.13 + [0, 0, 0.08]]
        k.tube('drum', [[*q[0], 0.044], [*q[1], 0.046], [*q[2], 0.050], [*q[3], 0.036]], c, 1.1, 7)
        k.ball('drum', q[0] - u * 0.005, [0.052, 0.022, 0.052], '#ffffff', rot(0, 0, -a), 0.8)
    bub = [(math.sin(i * 0.9 + 0.3) * 0.235, math.cos(i * 0.9 + 0.3) * 0.235, 0.03 + 0.012 * (i % 3)) for i in range(7)]
    for x, y, r in bub:
        k.ball('drum', Z + [x, y, 0.07], [r, r, r * 0.6], '#ffffff', None, 0.7)
    # knobs and a display
    for x, c in ((-0.40, '#e8432f'), (-0.20, '#ffc62e')):
        at = A([x, 1.375, 0.415])
        k.spin('body', [[0.07, 0.0], [0.082, 0.01], [0.078, 0.05], [0.06, 0.068], [0, 0.07]], c, at, 16, R=Q, bevel=0)
        k.ball('body', at + [0.012, 0.028, 0.068], [0.012, 0.035, 0.012], '#ffffff', rot(0, 0, -0.4), 0.7)
    k.box('body', [0.23, 1.375, 0.425], [0.44, 0.125, 0.05], '#263a6a', None, 0.025)
    for i in range(4):
        k.box('body', [0.09 + i * 0.092, 1.375, 0.455], [0.06, 0.065 if i % 2 else 0.045, 0.02], '#8fffb0', None, 0.008)
    k.tube('body', [[-0.40, 0.62, -0.40, 0.045], [-0.58, 0.66, -0.50, 0.045], [-0.66, 0.90, -0.46, 0.045], [-0.56, 1.10, -0.44, 0.045], [-0.38, 1.12, -0.36, 0.045]], '#8a9ab8', 1.1, 7)
    # a ruff of foam round the neck
    ruff = lambda p: np.hypot(np.hypot(p[:, 0], (p[:, 2] - 0.10) / 0.9) - 0.33, (p[:, 1] - 1.50 + 0.12 * p[:, 2]) * 0.95) - 0.105 - 0.030 * np.cos(np.arctan2(p[:, 0], p[:, 2]) * 11) * np.cos((p[:, 1] - 1.5) * 9)
    k.soft('body', ruff, [-0.54, 1.34, -0.42], [0.54, 1.68, 0.60], lambda V: mix('#d5e8fb', '#ffffff', step(1.40, 1.55, V[:, 1])[:, None]), 520, 54)
    k.sleeve('#ffffff', 0.19, 0.145, 0.13, None, end=0.12, puff=0.10)
    for kk, g in SIDES:
        e, w = k.arms[kk][1], k.wy
        k.ring('fore' + kk, [e[0], w + 0.235, e[2]], 0.158, 0.030, '#ff9ac8', rot(PI / 2))
        k.ball('head', k.U(g * 1.03, -0.42, 0.0), 0.035, '#ffffff')
        k.ball('head', k.U(g * 1.03, -0.62, 0.02), 0.062, '#8fe9ff')
        k.ball('head', k.U(g * 0.62, -0.26, 0.72), h * A([0.21, 0.18, 0.12]), '#ff9fc8', rot(0, g * 0.6))
    # the wig: one tower of foam with curls at the sides
    L = [[0, 0.5, 0, 0.32], [-0.27, 0.4, 0.05, 0.23], [0.27, 0.42, 0.05, 0.22], [-0.42, 0.16, -0.05, 0.2], [0.42, 0.18, -0.05, 0.19], [-0.45, -0.1, -0.08, 0.16], [0.45, -0.08, -0.08, 0.15], [0.05, 0.42, -0.28, 0.27], [-0.14, 0.74, -0.04, 0.24], [0.15, 0.78, -0.02, 0.21], [0, 0.98, -0.05, 0.19], [0.06, 1.17, -0.04, 0.12], [-0.28, 0.6, 0.02, 0.15], [0.32, 0.62, 0.02, 0.14], [0.09, 1.29, -0.02, 0.06], [-0.40, -0.32, -0.06, 0.12], [0.42, -0.30, -0.06, 0.12], [0.30, 0.1, -0.30, 0.18], [-0.30, 0.1, -0.30, 0.18], [0, 0.05, -0.38, 0.2]]
    foam = join(0.035, *[ell(C + A(q[:3]), q[3]) for q in L])
    k.soft('foam', foam, C + A([-0.68, -0.48, -0.62]), C + A([0.68, 1.40, 0.44]), lambda V: mix('#bfe0f8', '#ffffff', np.clip(1 + foam_shade(foam, V), 0, 1)[:, None]), 1350, 74)
    for x, y, z, r in ((-0.36, 0.62, 0.20, 0.05), (0.22, 0.98, 0.14, 0.045), (0.46, 0.38, 0.16, 0.05), (-0.16, 1.0, 0.16, 0.035), (0.5, 0.02, 0.10, 0.04)):
        k.ball('foam', C + A([x, y, z]), r, '#a8ecff')
        k.ball('foam', C + A([x - r * 0.4, y + r * 0.4, z + r * 0.8]), r * 0.28, '#ffffff', None, 0.7)
    # a tiara of clothes pegs
    for i in range(-2, 3):
        R = rot(-0.12, i * 0.28, i * -0.16)
        at = C + [i * 0.125, 0.45 - abs(i) * 0.035, 0.335 - abs(i) * 0.045]
        for q in (-1, 1):
            k.box('foam', at + R @ A([q * 0.021, 0, 0]), [0.034, 0.25 - abs(i) * 0.025, 0.05], '#e0a35c', R @ rot(0, 0, q * -0.07), 0.012)
        k.ring('foam', at + R @ A([0, 0.02, 0.012]), 0.030, 0.010, '#8a94a6', R)
        k.ball('foam', at + R @ A([0, 0.155 - abs(i) * 0.012, 0]), 0.036, ('#ff5d7e', '#4bd5f0', '#ffd23e')[(i + 2) % 3])


def foam_shade(f, V):
    """Hollows between the bubbles are a little blue."""
    return -np.clip(1 - np.linalg.norm(slope(f, V, 0.03), axis=1), 0, 0.25) * 4


# ---------- Mayor Mould: the biggest belly, the most medals ----------
def mayor(k):
    o, C, h = k.o, k.C, k.h
    V_, G = '#5f2a62', '#ffc31f'
    k.drop('body', 'Soft', 1)
    f = trunk(k, [0.40, 0.50, 0.66, 0.86, 1.06, 1.28, 1.44, 1.50], [0.46, 0.58, 0.68, 0.715, 0.67, 0.56, 0.40, 0.15], 0.90, 0.03, hunch=0.05)
    fr = lambda p: smax(f(p), -p[:, 2] - 0.02, 0.02)
    k.soft('body', fr, [-0.75, 0.38, -0.06], [0.75, 1.55, 0.78], '#fff6e6', 420, 46)
    coat_ = lambda p: f(p) - 0.035
    edge = lambda y: 0.17 + 0.20 * step(1.15, 0.75, y) + 0.16 * step(0.80, 0.50, y)
    gap = lambda p: np.where(p[:, 2] > -0.05, np.abs(p[:, 0]) - edge(p[:, 1]), 1)
    k.soft('body', lambda p: smax(smax(coat_(p), -gap(p), 0.025), 0.50 - p[:, 1], 0.02), [-0.86, 0.46, -0.76], [0.86, 1.6, 0.82], V_, 620, 56)
    flare = turned([0.22, 0.40, 0.60, 0.80], [0.80, 0.72, 0.66, 0.60], 0.90, 0.0)
    full = folds(join(0.10, lambda p: f(p) - 0.02, flare), 8, 0.03, 0.26, 0.6, 0.4)
    low = lambda a: 0.27 + 0.02 * np.sin(a * 4)
    open_ = lambda y: 0.75 + 0.35 * step(0.58, 0.28, y)
    skirt(k, 'body', full, open_, 0.60, low, 0.024, V_, 38, 5)
    skirt(k, 'body', full, open_, 0.31, low, 0.034, G, 38, 1)
    for g in (1, -1):
        # lapels, gold on the edges, buttons that hold on for dear life
        k.strip('body', coat_, [[g * 0.46, 1.44, 0.05], [g * 0.50, 1.30, 0.095], [g * 0.44, 1.12, 0.09], [g * 0.44, 0.94, 0.035]], 0.026, '#8a4a90', 8)
        k.strip('body', coat_, [[g * 0.45, 0.93, 0.016], [g * 0.60, 0.75, 0.016], [g * 0.85, 0.53, 0.016]], 0.016, G, 7)
    for y in (0.60, 0.76, 0.92):
        k.dot('body', f, 0.0, y, 0.045, G, 0.7, 0.03)
    k.strip('body', f, [[-0.40, 1.0, 0.008], [0, 0.985, 0.008], [0.40, 1.0, 0.008]], 0.008, '#d9cbb4', 5)
    # sash from shoulder to hip, with a rosette
    sash = lambda p: f(p) - 0.052
    k.strip('body', sash, [[-0.75, 1.40, 0.075], [-0.38, 1.22, 0.085], [0.02, 1.0, 0.09], [0.45, 0.78, 0.085], [0.85, 0.60, 0.08], [1.25, 0.52, 0.075]], 0.022, '#e8432f', 16)
    for q in (1, -1):
        k.strip('body', lambda p: f(p) - 0.074, [[-0.75, 1.40 + q * 0.055, 0.010], [-0.38, 1.22 + q * 0.06, 0.010], [0.02, 1.0 + q * 0.068, 0.010], [0.45, 0.78 + q * 0.066, 0.010], [0.85, 0.60 + q * 0.06, 0.010]], 0.010, '#ffe08a', 12)
    p, R = k.spot(sash, 0.72, 0.655, 0.03)
    Q = R @ rot(PI / 2)
    for i, a in enumerate((0.35, -0.35)):
        k.box('body', p + R @ A([math.sin(a) * 0.12, -0.15, 0.0]), [0.085, 0.20, 0.02], '#ffe27a', R @ rot(0, 0, a), 0.008)
    def rose(u, v):
        a = u * 2 * PI
        r = 0.06 + 0.10 * v
        return (np.stack([np.sin(a) * r, np.cos(a) * r, 0.05 - 0.03 * v + 0.018 * v * np.cos(a * 10)], -1)) @ R.T + p
    k.grid('body', rose, 36, 1, '#ffc31f', True, lambda P: P.reshape(-1, 3).mean(0) - R[:, 2] * 0.5)
    k.spin('body', [[0.095, 0.0], [0.092, 0.055], [0.07, 0.066], [0, 0.07]], '#fff6e6', p, 16, R=Q, bevel=0)
    k.star('body', p + R @ A([0, 0, 0.066]), 0.062, 0.022, '#e8432f', R)
    # chain of office
    a = np.linspace(-1, 1, 13)
    ch = [onto(sash, A([t * 0.80]), A([1.02 + 0.36 * abs(t) ** 1.8]))[0] for t in a]
    for i, q in enumerate(ch):
        n = unit(slope(f, q[None], 0.012))[0]
        if i % 2 == 0:
            k.spin('body', [[0.058, -0.015], [0.066, 0.01], [0.045, 0.026], [0, 0.03]], G, q + n * 0.028, 12, R=facing(n) @ rot(PI / 2), bevel=0)
        else:
            k.ball('body', q + n * 0.028, 0.030, '#ffe08a', None, 0.7)
    p, R = k.spot(sash, 0, 0.94, 0.035)
    k.spin('body', [[0, -0.02], [0.115, -0.02], [0.135, 0.005], [0.115, 0.03], [0.09, 0.02], [0, 0.026]], G, p, 24, R=R @ rot(PI / 2), bevel=0)
    k.star('body', p + R @ A([0, 0, 0.022]), 0.085, 0.028, '#fffbe4', R)
    # a ruff in curls, like a judge
    ruff = lambda p: np.hypot(np.hypot(p[:, 0], (p[:, 2] - 0.09) / 0.92) - 0.345, (p[:, 1] - 1.53 + 0.16 * p[:, 2]) * 0.95) - 0.10 - 0.032 * np.cos(np.arctan2(p[:, 0], p[:, 2]) * 12) * np.cos((p[:, 1] - 1.53) * 9)
    k.soft('body', ruff, [-0.54, 1.34, -0.42], [0.54, 1.72, 0.60], lambda V: mix('#ded5c6', '#ffffff', step(1.42, 1.58, V[:, 1])[:, None]), 460, 54)
    k.sleeve(V_, 0.21, 0.185, 0.185, G, 1.2, 0.12, 0.05, 0.06)
    k.epaulette(G, '#ffe08a', 0.255, 0.0, 13, 0.11)
    # wig, moustache, eyeglass
    for g in (1, -1):
        rolls = [cone(k.U(g * 0.88, y, -0.10 - 0.08 * i), k.U(g * 1.06, y - 0.02, 0.06 - 0.08 * i), h * r, h * r) for i, (y, r) in enumerate(((0.18, 0.22), (-0.14, 0.23), (-0.46, 0.21)))]
        q = join(0.02, *rolls)
        k.soft('head', q, k.U(min(g * 0.6, g * 1.35), -0.75, -0.6), k.U(max(g * 0.6, g * 1.35), 0.45, 0.4), '#f4f2ff', 220, 40)
        beard(k, 'head', [[[g * 0.04, -0.26, 1.14, 0.12], [g * 0.30, -0.30, 1.13, 0.18], [g * 0.62, -0.42, 1.0, 0.14], [g * 0.90, -0.40, 0.88, 0.09], [g * 1.06, -0.18, 0.84, 0.02]]], '#ffffff', '#e2deef', 200, 0.04, 50, 0.007)
    at, R = k.U(0.40, 0.13, 1.06), rot(0, 0.2, 0)
    k.ring('head', at, 0.150, 0.020, G, R)
    k.tube('head', [[*(at + R @ A([0.14, -0.06, 0])), 0.010], [*k.U(0.86, -0.35, 0.86), 0.010], [*k.U(0.80, -0.78, 0.80), 0.010], [*k.U(0.62, -1.02, 0.86), 0.010]], G, 1, 4)
    w = tophat(k, 0.26, 0.68, 0.405, 0.50, '#ffc62e', V_, 0.66, '#d9a42e', (-0.07, -0.04), -0.08, 0.08, 0.05, 36, 0.15)
    q = w(A([[0.0, 0.095, 0.44]]))[0]
    k.spin('head', [[0.0, 0.0], [0.075, 0.0], [0.08, 0.02], [0.05, 0.05], [0, 0.056]], '#e8432f', q, 12, R=rot(PI / 2 - 0.1), bevel=0)
    # the seal of the town
    x, y = k.arms['R'][1][0], k.wy - 0.14
    k.spin('foreR', [[0, -0.14], [0.08, -0.12], [0.125, -0.06], [0.115, 0.01], [0.07, 0.06], [0.062, 0.18], [0.075, 0.34], [0.13, 0.44], [0.24, 0.49], [0.25, 0.50]], '#a8703c', [x, y, 0], 20, R=rot(PI / 2), bevel=0)
    k.spin('foreR', [[0.0, 0.48], [0.32, 0.48], [0.35, 0.51], [0.35, 0.60], [0.33, 0.63], [0, 0.63]], '#8a5630', [x, y, 0], 30, R=rot(PI / 2), bevel=0.014)
    k.spin('foreR', [[0.30, 0.62], [0.345, 0.625], [0.355, 0.65], [0.335, 0.685], [0.29, 0.69], [0.28, 0.665], [0, 0.665]], '#e8432f', [x, y, 0], 30, R=rot(PI / 2), bevel=0)
    k.star('foreR', [x, y, 0.655], 0.21, 0.04, '#fff6e6')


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


# Other numbers for the body: see tune() in blender_crowd.py and build() in blender_people.py
TUNE = dict(
    foreman=dict(most=8150, least=0.45, lean=0.13, headSize=0.82, arm=1.08, nose='hook'),
    tyreking=dict(most=7450, least=0.45, lean=0.12, headSize=0.84, arm=1.1, leg=1.18, nose='hole'),
    frost=dict(most=8150, least=0.45, lean=0.13, headSize=0.86, arm=1.1, glow='#8fe8ff', pupil='#2f6fd6'),
    ringmaster=dict(most=8150, least=0.45, lean=0.07, headSize=0.8, leg=1.2, arm=1.14, gaunt=1.0, nose='hook'),
    dj=dict(most=8150, least=0.45, lean=0.12, headSize=0.84, arm=1.12, leg=1.18, gaunt=0.9, nose='hole'),
    captain=dict(most=8150, least=0.45, lean=0.13, headSize=0.83, arm=1.1, nose='hook'))
BOSSES = dict(foreman=foreman, tyreking=tyreking, frost=frost, ringmaster=ringmaster, dj=dj, captain=captain, queen=queen, professor=professor,
              gong=gong, purl=purl, suds=suds, mayor=mayor)
