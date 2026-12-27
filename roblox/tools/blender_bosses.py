# The bosses' own clothes, hats and tools. tools/blender_people.py makes the body (head, hands, legs, shoes) and calls shapes().
# Clothes are cut from the same soft field as the body under them, so they fit; straps, sashes and buttons are laid on that field.
# Everything is in metres, y up, looking at +z. Angles around the body: 0 is the front, + is the boss's left.
import math
import numpy as np
from blender_people import (A, INK, BONE, Soft, Hard, rgb, dim, mix, step, unit, ell, cone, path, turned, smin, smax, join, cut, slope, matrix,
                            ball, torus, tube, boxy, star, rings, soften, turn_profile, own, fine, smooth)
from blender_crowd import pit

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

    def grid(s, joint, fn, nu, nv, col, closed=False, core=None, tag='', rows=False):
        """A skin fn(u, v) with u and v from 0 to 1. closed: u goes around. rows: always exactly nv rows, for shapes with corners along v."""
        def f(D):
            a, b = max(3, int(round(nu * D))), nv if rows else max(1, int(round(nv * D)))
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


# ---------- worn out: rips, seams, rust and frayed edges ----------
def rip(a0, y0, wa, hh, seed=0, z0=0.0):
    """A hole with points all around, at an angle and a height; half as wide as wa (radians) and half as high as hh."""
    def hole(p):
        a = (np.arctan2(p[:, 0], p[:, 2] - z0) - a0 + PI) % (2 * PI) - PI
        q, v = a / wa, (p[:, 1] - y0) / hh
        return (np.hypot(q, v) - 1 - 0.32 * zig(np.arctan2(v, q) * 6 + seed)) * hh * 0.8
    return hole


def open_up(k, joint, f, holes, lo, hi, depth=0.045, ribs=True, want=420, cells=56, skin=None):
    """Tears holes in a field and puts what is under it in there: ribs, or skin. Gives the torn field."""
    c = rgb(skin or dim(k.o['skin'], 0.8))
    deep = mix(dim(k.o['skin'], 0.36), '#2b1f3a', 0.4)
    def rib(p):
        return crease((p[:, 1] - np.abs(p[:, 0]) * 0.3 + 0.1 * np.clip(p[:, 2], 0, 1)) * 2 * PI / 0.10)
    inner = (lambda p: f(p) + depth - 0.034 * rib(p)) if ribs else (lambda p: f(p) + depth * 0.5)
    near = lambda p: np.min([h(p) for h in holes], 0)
    k.soft(joint, lambda p: np.maximum(inner(p), near(p) - 0.03), lo, hi, (lambda V: rgb(deep) + (mix(BONE, '#c9b98a', 0.3) - rgb(deep)) * step(0.3, 0.75, rib(V))[:, None]) if ribs else (lambda V: c * (0.7 + 0.3 * step(0, -0.05, near(V)))[:, None]), want, cells, '')
    g = f
    for h in holes:
        g = pit(g, h, lambda p: f(p) + depth, 0.0)
    return g


def frayed(col, holes, most=0.55):
    """Cloth is dark where it is torn."""
    def f(V):
        c = np.array(np.broadcast_to(col(V) if callable(col) else rgb(col), (len(V), 3)))
        for h in holes:
            c = c * (1 - most * (1 - step(0.0, 0.035, h(V))))[:, None]
        return c
    return f


def stitch(k, joint, f, a, b, n, w=0.045, col=INK, z0=0.0, r=0.012):
    """Big stitches along a line on a field, from (angle, height) to (angle, height)."""
    a, b = A(a, float), A(b, float)
    d = unit((b - a) * [0.4, 1])
    for i in range(n):
        m = a + (b - a) * (i + 0.5) / n
        pts = []
        for t, out in ((-1, -0.004), (0, r * 1.3), (1, -0.004)):
            q = onto(f, A([m[0] - d[1] * t * w / 0.45 * (1 + 0.3 * (i % 2))]), A([m[1] + d[0] * t * w + t * 0.008 * (-1) ** i]), z0)
            pts.append([*(q[0] + unit(slope(f, q, 0.012))[0] * out), r])
        wire(k, joint, pts, col)


def rags(k, col, r0, elbow, wrist, end=0.05, cut_=None, hole=None, flare=1.3):
    """A sleeve with hard creases and a torn end. hole: 'L' or 'R', an elbow that is worn through. cut_: {side: how far up it is torn off}"""
    o = k.o
    for kk, g in SIDES:
        a, e = k.arms[kk]
        w = A([e[0], k.wy, e[2]])
        k.drop('arm' + kk, 'Soft')
        top = join(0.05, ell(a + [0, -0.005, 0], r0 * A([1.08, 1.02, 1.08])), cone(a, e, r0 * 1.0, elbow))
        bump = lambda p, e=e, g=g: 0.020 * (crease(p[:, 1] * 58 + (p[:, 0] - e[0]) * g * 26 + p[:, 2] * 10) - 0.35)
        f1 = lambda p, top=top, e=e, a=a, bump=bump: top(p) - bump(p) * step(a[1] + 0.06, a[1] - 0.08, p[:, 1]) * step(e[1] - 0.02, e[1] + 0.07, p[:, 1])
        R = r0 * 1.3 + 0.03
        k.soft('arm' + kk, f1, np.minimum(a, e) - [R, elbow + 0.02, R], np.maximum(a, e) + [R, r0 * 1.15 + 0.02, R], col, 240, 44, calm=(e, elbow * 1.5))
        if o.get('glove'):
            k.S = [q for q in k.S if not (q.joint == 'fore' + kk and q.tag == 'limb')]
        y1 = w[1] + end + (cut_ or {}).get(kk, 0)
        k.hand(kk, y1 + 0.12)
        low = cone(e, w, elbow * 0.97, wrist * flare)
        def f2(p, low=low, y1=y1, w=w, g=g, bump=bump, e=e):
            b = np.arctan2(p[:, 0] - w[0], p[:, 2] - w[2])
            d = low(p) - bump(p) * step(e[1] + 0.02, e[1] - 0.08, p[:, 1])
            return smax(d, (y1 + 0.045 + 0.05 * zig(b * 5 + g) * (0.7 + 0.3 * np.sin(b * 2)) - p[:, 1]) * 0.7, 0.006)
        R = max(elbow, wrist * flare) * 1.35
        k.soft('fore' + kk, f2, [e[0] - R, y1 - 0.03, e[2] - R], [e[0] + R, e[1] + elbow + 0.02, e[2] + R], frayed(col, [lambda p, y1=y1: p[:, 1] - y1 - 0.07], 0.35), 260, 46, calm=(e, elbow * 1.5), under=y1 + 0.04)
        if hole == kk:  # the point of an elbow, out of the cloth
            k.tube('fore' + kk, [[*(e + [g * elbow * 0.5, -0.02, -elbow * 0.55]), elbow * 0.36], [*(e + [g * elbow * 0.75, 0.01, -elbow * 1.05]), elbow * 0.24]], BONE, 1, 6)


def gash(k, joint, p, R, w, h, inside, edge, bones=0):
    """A tear that is only laid on: dark inside, with a frayed edge that stands up. bones: ribs in it."""
    def fn(u, v):
        a = u * 2 * PI
        r_ = np.interp(v, [0, 0.5, 1], [0.0, 0.80, 1.0]) * (1 + 0.22 * zig(a * 6) * np.clip(v * 2, 0, 1))
        return np.stack([np.sin(a) * r_ * w, np.cos(a) * r_ * h, np.interp(v, [0, 0.5, 1], [0.012, 0.012, 0.026])], -1) @ R.T + p
    k.grid(joint, fn, 24, 2, rows=True, core=lambda P: P.reshape(-1, 3).mean(0) - R[:, 2], closed=True, col=lambda V: mix(inside, edge, step(0.88, 1.0, np.hypot(*(((V - p) @ R)[:, :2] / [w, h]).T))[:, None]))
    for i in range(bones):
        y = (i - (bones - 1) / 2) * 1.2 * h / max(bones, 1)
        wire(k, joint, [[*(p + R @ A([x * w * 0.75, y - abs(x) * h * 0.15, 0.014])), 0.028 * (1.1 - 0.4 * abs(x))] for x in (-1, 0, 1)], mix(BONE, '#c9b98a', 0.3), 4)


def aged(k, old, seed, dirt=0.3, grey=0.13, keep=()):
    """Everything new gets less bright, with dirt in patches. keep: colours that stay (eyes, lights)."""
    for q in k.S:
        if id(q) in old or (isinstance(q.col, str) and q.col in keep):
            continue
        c = q.col
        def f(V, c=c):
            b = np.array(np.broadcast_to(c(V) if callable(c) else rgb(c), (len(V), 3)))
            b = b + (b.mean(1, keepdims=True) - b) * grey
            t = step(0.2, 0.75, np.sin(V[:, 0] * 9 + seed) * np.sin(V[:, 1] * 8 + seed * 2) * np.sin(V[:, 2] * 9 + 1) + 0.25 * np.sin(V[:, 0] * 31 + V[:, 1] * 27))
            return b * 0.95 * (1 - dirt * t)[:, None] + A([4, 2, 0]) * t[:, None]
        q.col = f


def rusty(col, seed=0, much=1.0):
    """Paint with rust that runs down."""
    def f(V):
        c = np.array(np.broadcast_to(col(V) if callable(col) else rgb(col), (len(V), 3)))
        n = np.sin(V[:, 0] * 23 + seed) * np.sin(V[:, 2] * 19 + seed) + 0.5 * np.sin(V[:, 0] * 51 + seed * 3) + 0.45 * np.sin(V[:, 1] * 9 + V[:, 0] * 5 + seed)
        t = step(0.55, 1.0, n)[:, None] * much
        u = step(0.85, 1.25, n)[:, None] * much
        return (c + (rgb('#a2582c') - c) * t * 0.85) * (1 - 0.45 * u)
    return f


def shell(k, joint, rows, n, col, torn=0.0, teeth=9, c=(0, 0, 0), R=None, d=1.0, seed=0, notch=0.0):
    """A ring of horn, hair or cloth from rows of [radius, height]. The last but one row is the lower edge, in points."""
    q = A(rows, float)
    m = len(q) - 1
    def fn(u, v):
        a, t = u * 2 * PI, np.clip(v, 0, 1) * m
        rr, y = np.interp(t, np.arange(m + 1), q[:, 0]), np.interp(t, np.arange(m + 1), q[:, 1])
        w = np.clip(1 - np.abs(t - m + 1), 0, 1)
        z = zig(a * teeth + seed) * (0.6 + 0.4 * np.sin(a * 2 + seed))
        rr = rr * (1 + notch * w * z)
        return np.stack([np.sin(a) * rr, y - torn * w * z, np.cos(a) * rr * d], -1) @ (np.eye(3) if R is None else R).T + A(c, float)
    k.grid(joint, fn, n, m, col, True, lambda P: P.reshape(-1, 3).mean(0), rows=True)


def battered(k, new, spots):
    """Dents in shapes made from numbers: pushes points towards an axis. spots: [[x, y, z, radius, dx, dy, dz], ...]"""
    for q in new:
        def make(D, f=q.make):
            V, N, T = f(D)
            def w(P):
                P = A(P, float).copy()
                for x, y, z, r_, *m in spots:
                    P = P + np.exp(-((P - [x, y, z]) ** 2).sum(1) / (r_ * r_))[:, None] * A(m)
                return P
            return (*warped(w, V, N), T)
        q.make = make


def wire(k, joint, pts, col, n=3):
    """A thin tube with few sides and no lids: [x, y, z, radius] and so on. The same at every detail."""
    q = A(pts, float)
    def make(D):
        p, d = q[:, :3], unit(np.gradient(q[:, :3], axis=0))
        up = A([0, 0, 1.0]) if abs(unit(q[-1, :3] - q[0, :3])[2]) < 0.8 else A([0, 1.0, 0])
        x = unit(np.cross(d, up))
        y = np.cross(d, x)
        a = np.arange(n) * 2 * PI / n + 0.3
        N = x[:, None] * np.cos(a)[None, :, None] + y[:, None] * np.sin(a)[None, :, None]
        return rings(p[:, None] + N * q[:, 3][:, None, None], N)
    k.S.append(Hard(joint, make, col))


def spike(k, joint, at, to, r, col=BONE, n=5):
    at, to = A(at, float), A(to, float)
    wire(k, joint, [[*at, r], [*(at + (to - at) * 0.5 + [0, 0.02, 0]), r * 0.62], [*to, r * 0.05]], col, n)


def plank(k, joint, x, y, z, col, cut0=0.0, cut1=0.0, seed=0):
    """An upright board from (x0, x1), (y0, y1), (z0, z1), with ends that may be broken in points."""
    def make(D):
        V, N, T = [], [], []
        wide = 0 if x[1] - x[0] > z[1] - z[0] else 2
        o_ = 2 - wide
        w, t = (x, z) if wide == 0 else (z, x)
        m = 5 if cut0 or cut1 else 1
        u = np.linspace(w[0], w[1], m + 1)
        j = lambda c, e: c * A([0.2, 1, 0.1, 0.75, 0, 0.9])[(np.arange(m + 1) * (1 + e) + seed) % 6]
        lo, hi = y[0] + (j(cut0, 0) if cut0 else 0 * u), y[1] - (j(cut1, 1) if cut1 else 0 * u)
        P = lambda a, b, c: np.stack([a, b, c] if wide == 0 else [c, b, a], -1)
        def sheet(p, q, n):
            i = len(V) and sum(len(v) for v in V)
            V.append(np.concatenate([p, q])), N.append(np.tile(A(n, float), (2 * len(p), 1)))
            for r_ in range(len(p) - 1):
                for tri in ((r_, r_ + 1, len(p) + r_), (r_ + 1, len(p) + r_ + 1, len(p) + r_)):
                    a, b, c = (np.concatenate([p, q])[h] for h in tri)
                    T.append(A(tri if np.dot(np.cross(b - a, c - a), n) > 0 else tri[::-1]) + i)
        e = np.eye(3)
        for q, g in zip(t, (-1, 1)):
            sheet(P(u, lo, 0 * u + q), P(u, hi, 0 * u + q), e[o_] * g)
        for yy, g in ((lo, -1), (hi, 1)):
            sheet(P(u, yy, 0 * u + t[0]), P(u, yy, 0 * u + t[1]), e[1] * g)
        for i, g in ((0, -1), (-1, 1)):
            r_ = A([t[0], t[1]])
            sheet(P(0 * r_ + u[i], 0 * r_ + lo[i], r_), P(0 * r_ + u[i], 0 * r_ + hi[i], r_), e[wide] * g)
        return np.concatenate(V), np.concatenate(N), np.stack(T)
    k.S.append(Hard(joint, make, col))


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
    old = {id(q) for q in k.S}
    k.drop('body', 'Soft', 1)
    # a waist like a wasp, and hard plates that lie over each other, with broken edges
    f = trunk(k, [0.36, 0.44, 0.56, 0.70, 0.84, 0.95, 1.06, 1.20, 1.32, 1.38], [0.30, 0.47, 0.545, 0.50, 0.37, 0.205, 0.245, 0.375, 0.29, 0.11], 0.90, 0, hunch=0.09)
    cuts = [(0.33, 0.47, Y), (0.47, 0.60, B), (0.60, 0.73, Y), (0.73, 0.85, B), (0.85, 1.0, Y)]
    under = turned([0.30, 0.44, 0.62, 0.84, 0.97], [0.38, 0.45, 0.46, 0.32, 0.19], 0.90, 0.0)
    k.soft('body', under, [-0.6, 0.28, -0.6], [0.6, 1.0, 0.6], '#2a2030', 170, 34)
    for n, (y0, y1, c) in enumerate(cuts):
        lo, hi = (float(np.interp(y, [0.33, 0.47, 0.60, 0.73, 0.85, 1.0], [0.60, 0.58, 0.545, 0.48, 0.38, 0.205])) for y in (y0, y1))
        shell(k, 'body', [[hi * 0.95, y1 + 0.02], [hi * 0.55 + lo * 0.5, y1 * 0.6 + y0 * 0.4], [lo + 0.055, y0 - 0.02], [lo * 0.8, y0 + 0.05]], 42, lambda V, c=c, y0=y0, y1=y1: rgb(c) * (0.6 + 0.4 * step(y0 - 0.06, y1 - 0.03, V[:, 1]))[:, None], 0.055, 7, d=0.9, seed=n * 2.1, notch=0.05)
    holes = [rip(0.75, 1.13, 0.62, 0.13, 1), rip(-2.5, 1.18, 0.4, 0.12, 2)]
    chest = open_up(k, 'body', f, holes, [-0.6, 0.96, -0.5], [0.6, 1.4, 0.5], 0.04, want=360)
    k.soft('body', lambda p: smax(np.maximum(chest(p), 0.92 - p[:, 1]) - 0.014 * (crease(np.arctan2(p[:, 0], p[:, 2]) * 9 + p[:, 1] * 9) - 0.4) * step(1.3, 1.1, p[:, 1]), -9 + 0 * p[:, 0], 0.01), [-0.6, 0.9, -0.5], [0.6, 1.44, 0.5], frayed(Y, holes), 420, 56)
    stitch(k, 'body', f, (-0.62, 1.06), (-0.5, 1.26), 4, 0.05)
    k.strip('body', f, [[-PI, 0.975, 0.04], [0, 0.95, 0.04], [PI, 0.975, 0.04]], 0.03, B, 24, True)
    p, R = k.spot(f, 0, 0.97, 0.035)
    k.spin('body', [[0.03, 0], [0.075, 0.0], [0.07, 0.02], [0.03, 0.04], [0, 0.045]], '#ff8a1f', p, 6, R=R @ rot(PI / 2), bevel=0)
    for g in (1, -1):
        k.strip('body', f, [[g * 0.02, 1.02, 0.02], [g * 0.30, 1.12, 0.03], [g * 0.55, 1.24, 0.035]], 0.014, B, 6)
    # fur collar
    tufts = []
    for i in range(17):  # matted, in points that hang and stand
        a = i * 2 * PI / 17
        d, L = A([math.sin(a), 0, math.cos(a)]), 0.17 + 0.07 * (i * 7 % 3)
        q = A([0, 1.35 - 0.07 * math.cos(a), 0.02])
        tufts.append(path([[*(q + d * 0.20), 0.075], [*(q + d * 0.31 + [0, -0.02, 0]), 0.055], [*(q + d * (0.29 + L) + [0, -0.13 if i % 2 else 0.05, 0]), 0.005]]))
    k.soft('body', join(0.02, *tufts), [-0.62, 1.05, -0.6], [0.62, 1.58, 0.68], lambda V: mix('#8f7f70', '#f3e6cf', step(1.18, 1.36, V[:, 1])[:, None]), 520, 60)
    rags(k, Y, 0.125, 0.10, 0.10, 0.08, None, 'R', 1.15)
    for g in (1, -1):  # horn on the shoulders
        T = k.arms['L' if g > 0 else 'R'][0]
        j = 'armL' if g > 0 else 'armR'
        k.soft(j, lambda p, T=T, g=g: smax(ell(T + [g * 0.02, 0.03, 0], [0.205, 0.15, 0.20], rot(0, 0, g * -0.35))(p) - 0.012 * crease(np.arctan2(p[:, 2] - T[2], (p[:, 0] - T[0]) * g) * 6), (T[1] - 0.02 + 0.045 * zig(np.arctan2(p[:, 0] - T[0], p[:, 2]) * 6) - p[:, 1]) * 0.7, 0.008), T - A([0.27, 0.12, 0.26]), T + A([0.27, 0.24, 0.26]), B, 230, 44)
        spike(k, j, T + [g * 0.10, 0.13, 0.0], T + [g * 0.30, 0.34, -0.05], 0.05, '#ffb52e'), spike(k, j, T + [g * 0.02, 0.15, -0.09], T + [g * 0.12, 0.31, -0.24], 0.036, '#ffb52e')
    # the sting, in bands along z
    tail = join(0.05, ell([0, 0.66, -0.50], [0.33, 0.31, 0.30]), ell([0, 0.62, -0.78], [0.25, 0.235, 0.28], rot(-0.1)))
    bands(k, 'body', tail, [-0.40, 0.30, -1.1], [0.40, 1.0, -0.3], [(-1.08, -0.90, B), (-0.90, -0.74, Y), (-0.74, -0.58, B), (-0.58, -0.40, Y)], 440, 34, 0.02, z=1)
    k.tube('body', [[0, 0.60, -0.98, 0.10], [0, 0.57, -1.20, 0.06], [0, 0.66, -1.48, 0.005]], '#5a4258', 1.4, 8)
    for i, z in enumerate((-0.62, -0.78, -0.92)):
        for g in (1, -1):
            spike(k, 'body', [g * 0.16, 0.66 + 0.10, z], [g * (0.34 - i * 0.04), 0.98 - i * 0.05, z - 0.10], 0.034, B)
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
                v = v * (1 - 0.30 * np.clip(zig(s_ * 7.5 + L * 9), 0, 1) * np.clip(v * 2 - 0.7, 0, 1))  # in tatters
                q = np.stack([s_ * W * np.sin(PI * v ** 0.72) ** 0.8 * (1 + 0.12 * s_), v * L, np.where(w <= 1, 1, -1) * 0.014 * (1 - np.abs(s_)) ** 0.5 + 0.10 * np.sin(v * PI) - 0.05 * s_ * s_], -1)
                return q @ R.T + base
            k.grid('body', wing, 26, 8, lambda V, c=c, y=y: rgb(c) * (0.72 + 0.28 * np.sin(V[:, 0] * 14) * np.sin(V[:, 1] * 13))[:, None], True)
            for u_, t0, t1, w_, z_ in ((0.5 if g > 0 else 0.0, 0.03, 0.93, 0.026, 0), (0.25, 0.03, 0.85, 0.017, 0.006), (0.12, 0.25, 0.8, 0.011, 0.004), (0.38, 0.25, 0.8, 0.011, 0.004)):
                q = [wing(A([[u_]]), A([[t]]))[0, 0] for t in np.linspace(t0, t1, 6)]
                wire(k, 'body', [[*(p_ - R[:, 2] * z_), w_ * (1.15 - i * 0.17)] for i, p_ in enumerate(q)], '#4f6f86')
    for kk, g in SIDES:  # long gloves with a fluffy edge
        e, w = k.arms[kk][1], k.wy
        k.S = [q for q in k.S if not (q.joint == 'fore' + kk and q.tag == 'big' and q.want == 260)]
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
    prof = [(0.0, 0.44), (0.18, 0.50), (0.40, 0.47), (0.62, 0.38), (0.82, 0.27), (0.98, 0.15), (1.08, 0.06)]
    rad = lambda y: np.interp(y, [a for a, _ in prof], [b for _, b in prof])
    hy = [0.02, 0.21, 0.40, 0.58, 0.74, 0.88, 1.02]
    def hive(p):
        q = (p - hc) @ R
        base = (np.hypot(q[:, 0], q[:, 2]) - rad(np.clip(q[:, 1], 0, 1.08)) + 0.045) * 0.86
        return smax(smax(base, q[:, 1] - 1.0, 0.03), -0.06 - q[:, 1] + 0.42 * np.clip(q[:, 2] / 0.5, -1, 1), 0.05)
    dark = '#5c3418'
    k.soft('head', hive, hc + A([-0.62, -0.5, -0.62]), hc + A([0.62, 1.1, 0.62]), dark, 300, 44, calm=(hc, 3.0))
    old_n = len(k.S)
    for i, (y0, y1) in enumerate(zip(hy, hy[1:])):  # paper combs in layers, with a broken lower edge
        r0, r1 = rad(y0), rad(y1)
        shell(k, 'head', [[r1 - 0.035, y1 + 0.03], [(r0 + r1) / 2 + 0.045, (y0 + y1) / 2 + 0.035], [r0 + 0.055, y0 + 0.0], [r0 - 0.05, y0 + 0.025]], 34, lambda V, i=i, y0=y0, y1=y1: mix('#a86a28', '#ffcb62', step(y0 - 0.02, y1 - 0.02, ((V - hc) @ R)[:, 1])[:, None]), 0.038 if i else 0.02, 6, hc + R @ A([0.018 * (-1) ** i, 0, 0]), R, seed=i * 1.7, notch=0.03)
    k.spin('head', [[rad(1.02) - 0.03, 0.0], [0.045, 0.07], [0, 0.11]], '#e0a040', hc + R @ A([0, 1.04, 0]), 12, R=R, bevel=0)
    for q in k.S[old_n:]:
        q.calm = (hc, 3.0)
    for a, y in ((0.55, 0.50), (-0.60, 0.67), (2.3, 0.5), (-2.4, 0.32), (0.1, 0.80), (3.0, 0.68)):  # holes that somebody lives in
        n = R @ A([math.sin(a), 0.12, math.cos(a)])
        q = hc + R @ A([math.sin(a) * (rad(y) + 0.028), y, math.cos(a) * (rad(y) + 0.028)])
        k.spin('head', [[0.066, 0.0], [0.05, 0.026], [0.036, 0.022], [0.026, 0.004], [0, 0.004]], lambda V, q=q, n=n: mix('#22131c', '#c98a35', step(0.032, 0.044, np.linalg.norm((V - q) - ((V - q) @ n)[:, None] * n, axis=1))[:, None]), q, 6, R=facing(n) @ rot(PI / 2), bevel=0)
    dome = lambda p: hive(p) - 0.085
    for a, y0, y1, w_ in ((0.25, 0.62, 0.20, 0.05), (-0.35, 0.50, 0.16, 0.045), (1.15, 0.60, 0.30, 0.045), (-1.3, 0.6, 0.22, 0.05)):
        y0, y1 = hc[1] + y0, hc[1] + y1
        k.strip('head', dome, [[a, y0, w_ * 0.5], [a, (y0 + y1) / 2, w_ * 0.62], [a, y1 + 0.03, w_ * 0.95], [a, y1 - 0.05, w_ * 0.2]], 0.028, '#ff9f1c', 6, z0=hc[2])
    T = hc + R @ A([0, 0.90, 0])
    def crown(u, v):
        a = u * 2 * PI
        y = v * (0.09 + (0.27 + 0.10 * np.sin(a * 1.5 + 1)) * np.clip(zig(a * 5 + PI), 0, 1))
        r = 0.215 + 0.045 * v
        return np.stack([np.sin(a) * r, y, np.cos(a) * r], -1) @ R.T + T
    k.grid('head', crown, 60, 1, '#ffd23a', True, lambda P: P.reshape(-1, 3).mean(0))
    k.grid('head', lambda u, v: crown(u, v) + ((T - crown(u, v)) * [1, 0, 1]) * 0.09, 60, 1, '#a8782a', True, lambda P: P.reshape(-1, 3).mean(0) + (P - P.reshape(-1, 3).mean(0)) * 2)
    # lips
    lp = lambda g: path(fine([[*k.U(-0.36, -0.52, 1.02), 0.02], [*k.U(-0.12, -0.56 + 0.10 * g, 1.14), 0.048], [*k.U(0.0, -0.58 + 0.07 * g, 1.16), 0.04], [*k.U(0.12, -0.56 + 0.10 * g, 1.14), 0.048], [*k.U(0.36, -0.52, 1.02), 0.02]]))
    k.S = [q for q in k.S if not (q.joint == 'jaw' and type(q) is Hard)]
    k.soft('jaw', join(0.012, lp(-1), lp(-0.4)), k.U(-0.6, -0.95, 0.7), k.U(0.6, -0.3, 1.4), '#ff3f7f', 170, 44, '')
    aged(k, old, 1, 0.28, 0.12)


# ---------- Professor Sparks: burnt hair, one huge lens, a coil on the back ----------
def professor(k):
    o, C, h = k.o, k.C, k.h
    W = '#f4f6ff'
    old = {id(q) for q in k.S}
    k.drop('body', 'Soft', 1)
    f = trunk(k, [0.56, 0.68, 0.84, 1.04, 1.24, 1.38, 1.45, 1.48], [0.27, 0.29, 0.27, 0.30, 0.37, 0.33, 0.21, 0.10], 0.86, 0.02, hunch=0.20)
    vest = open_up(k, 'body', f, [rip(-0.26, 1.02, 0.30, 0.12, 3)], [-0.4, 0.8, 0.0], [0.4, 1.3, 0.5], 0.05, want=200)
    k.soft('body', vest, [-0.6, 0.54, -0.6], [0.6, 1.54, 0.45], '#8fd6c4', 260, 48)
    flare = turned([0.24, 0.42, 0.62, 0.86], [0.58, 0.49, 0.41, 0.34], 0.90, 0.0)
    body = join(0.10, lambda p: f(p) - 0.03, flare)
    body = (lambda b: lambda p: b(p) - 0.040 * (crease(np.arctan2(p[:, 0], p[:, 2]) * 9 + 1.4 * np.sin(p[:, 1] * 6)) - 0.3) * step(0.95, 0.35, p[:, 1]))(body)
    gap = lambda p: np.where(p[:, 2] > -0.05, np.abs(p[:, 0] - 0.0) - (0.012 + 0.13 * step(1.10, 1.42, p[:, 1]) + 0.13 * step(0.62, 0.26, p[:, 1])), 1)
    coat = lambda p: smax(smax(f(p) - 0.03, -gap(p), 0.02), 0.70 - p[:, 1], 0.015)
    holes = [rip(1.15, 0.98, 0.42, 0.17, 1), rip(-2.55, 1.12, 0.40, 0.16, 2), rip(-1.25, 1.18, 0.24, 0.08, 4)]
    torn_ = open_up(k, 'body', lambda p: f(p) - 0.03, holes, [-0.6, 0.72, -0.66], [0.6, 1.36, 0.5], 0.05, want=460)
    k.soft('body', lambda p: smax(smax(torn_(p) - 0.016 * (crease((p[:, 1] + np.abs(p[:, 0]) * 0.8) * 46) - 0.35) * step(1.36, 1.2, p[:, 1]), -gap(p), 0.012), 0.70 - p[:, 1], 0.015), [-0.68, 0.66, -0.7], [0.68, 1.56, 0.62], frayed(W, holes, 0.75), 640, 60)
    stitch(k, 'body', lambda p: f(p) - 0.03, (-0.62, 0.84), (-0.95, 1.08), 5, 0.05)
    low = lambda a: 0.27 + 0.13 * np.clip(zig(a * 6 + 1), -0.4, 1) + 0.07 * np.clip(np.sin(a * 2 + 1), 0, 1)  # a little burnt off
    open_ = lambda y: 0.05 + 0.33 * step(0.72, 0.26, y)
    skirt(k, 'body', body, open_, 0.74, low, 0.018, lambda V: mix(W, '#4a3f48', step(0.52, 0.26, V[:, 1])[:, None]), 60, 6)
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
    rags(k, W, 0.135, 0.108, 0.115, 0.17, None, 'L', 1.25)
    for kk, g in SIDES:
        k.drop('fore' + kk, 'Soft', 1)  # the rubber glove is made again, with a wide mouth
        e, w = k.arms[kk][1], k.wy
        n = o['hand']
        z = e[2]
        palm = join(n * 0.3, cone([e[0], w + 0.20, z], [e[0], w, z], 0.105, 0.075), ell([e[0], w - n * 0.4, z], [n * 0.52, n * 0.75, n * 0.8]))
        fs = [path([[e[0] + g * n * 0.05, w - n * 0.7, z + q * n * 0.5, n * 0.21], [e[0] + g * n * 0.12, w - n * 1.25, z + q * n * 0.66, n * 0.235], [e[0] - g * n * 0.05, w - n * 1.75, z + q * n * 0.72 + n * 0.04, n * 0.17], [e[0] - g * n * 0.35, w - n * 2.25, z + q * n * 0.72 + n * 0.14, n * 0.05]]) for q in (-1, 0, 1)]
        th = path([[e[0], w - n * 0.2, z + n * 0.45, n * 0.27], [e[0] - g * n * 0.12, w - n * 0.55, z + n * 1.02, n * 0.25], [e[0] - g * n * 0.3, w - n * 1.05, z + n * 1.2, n * 0.22]])
        q = join(n * 0.16, palm, join(n * 0.05, *fs), th)
        k.soft('fore' + kk, q, [e[0] - 0.2, w - 0.46, z - 0.22], [e[0] + 0.2, w + 0.2, z + 0.29], lambda V, w=w: mix('#ff5f3d', '#3a2028', step(w - 0.1, w - 0.38, V[:, 1])[:, None]), 380, 58)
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
    for q in ([(0.20, 0.10), (0.11, 0.05), (0.10, -0.05), (0.02, -0.09), (0.03, -0.19)], [(0.11, 0.05), (0.03, 0.12), (0.04, 0.2)]):  # cracked glass
        k.tube('head', [[*(at + R @ A([x, y, 0.143 - 0.9 * (x * x + y * y)])), 0.007] for x, y in q], INK, 1, 4)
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
    B, R = A([0, 1.06, -0.58]), rot(-0.10, 0, -0.16)
    k.spin('body', [[0, -0.22], [0.25, -0.22], [0.285, -0.19], [0.285, 0.10], [0.25, 0.14], [0.13, 0.16], [0.12, 0.2]], rusty('#5a6b8c', 1), B, 11, R=R, bevel=0.02)
    for y in (-0.13, 0.06):
        k.ring('body', B + R @ A([0, y, 0]), 0.285, 0.022, '#ffc31f', R @ rot(PI / 2))
    k.spin('body', [[0.09, 0.14], [0.085, 0.80]], '#d9dfee', B, 12, R=R, bevel=0)
    k.tube('body', [[*(B + R @ A([math.sin(t) * (0.20 - 0.0045 * t), 0.20 + t * 0.0155, math.cos(t) * (0.20 - 0.0045 * t)])), 0.034] for t in np.linspace(0, 8 * PI, 41)], '#ff9a3d', 0.8, 5)
    T = B + R @ A([0, 0.98, 0])
    k.spin('body', [[0.09, -0.17], [0.16, -0.16], [0.17, -0.13], [0.08, -0.11]], '#ffc31f', T, 16, R=R, bevel=0)
    k.ball('body', T, 0.225, '#9fefff', None, 1.1)
    for x, y in ((-0.15, 0.1), (0.13, -0.12)):  # riveted patches
        k.box('body', B + R @ A([x, y - 0.05, -0.275]), [0.17, 0.15, 0.03], rusty('#8a94a6', 5), R @ rot(0, -x * 1.6, 0.2 * x), 0.006)
    for i in range(5):
        a = i * 2 * PI / 5 + 0.3
        d, v = A([math.sin(a), 0, 0]) + A([0, math.cos(a), 0]), A([math.cos(a), -math.sin(a), 0])
        q = [T + d * 0.20, T + d * 0.34 + v * 0.07, T + d * 0.39 - v * 0.06, T + d * 0.62 + v * 0.03]
        k.S.append(Hard('body', lambda D, q=q: zigzag(q, (0.034, 0.05, 0.042, 0.004)), '#fff27a'))
    k.tube('body', [[0.22, 0.86, -0.42, 0.03], [0.40, 0.72, -0.30, 0.03], [0.40, 0.86, -0.05, 0.028], [0.33, 1.0, 0.12, 0.026]], '#33283c', 1, 6)
    aged(k, old, 2, 0.26, 0.08, ('#9fefff', '#fff27a', '#fffbe4', '#2f8fd6', INK))


# ---------- Grandpa Gong: he lives in a grandfather clock ----------
def gong(k):
    o, C, h = k.o, k.C, k.h
    W, D, G = '#96582f', '#6b3a20', '#ffc62e'
    old = {id(q) for q in k.S}
    k.drop('body', 'Soft', 1)
    # the case: broad at the foot and the shoulders, a waist between, round edges
    def case(p):
        y = p[:, 1]
        s_ = 1 + 0.07 * np.cos((y - 0.5) * 5.6)
        q = p / np.stack([s_, 0 * y + 1, 0.5 + 0.5 * s_], 1)
        return rbox([0, 1.0, 0], [0.96, 1.16, 0.68], 0.10)(q) - 0.0035 * np.sin(p[:, 0] * 34 + 1.6 * np.sin(y * 6))
    # the case is nailed together from boards, and has burst open at the side and behind: there are wheels in it
    k.box('body', [0, 1.0, 0], [0.70, 1.06, 0.42], '#1f1626', None, 0)
    k.box('body', [0, 0.68, 0], [0.84, 0.40, 0.55], '#1f1626', None, 0)
    wood = lambda V: mix('#c07a42', '#6a3c22', np.clip(0.55 * step(0.85, 0.5, V[:, 1]) + 0.25 * np.sin(V[:, 1] * 6 + V[:, 0] * 31 + V[:, 2] * 27), 0, 0.8)[:, None])
    plank(k, 'body', (-0.49, 0.49), (0.5, 1.52), (0.27, 0.335), wood)
    for i in range(5):
        x, z = -0.49 + i * 0.196, 0.018 * (-1) ** i
        y = [((0.5, 1.52),), ((1.20, 1.52), (0.5, 0.74)), ((1.28, 1.52), (0.5, 0.86)), ((0.5, 1.52),), ((0.5, 1.52),)][i]
        for j, (a, b) in enumerate(y):
            two = len(y) == 2
            plank(k, 'body', (x + 0.006, x + 0.188), (a, b), (-0.345 + z, -0.285 + z), wood, 0.17 if two and j == 0 else 0, 0.17 if two and j else 0, i + j)
    for g in (1, -1):
        for i in range(3):
            z, x = -0.29 + i * 0.19, g * (0.475 + 0.016 * (i % 2))
            y = ((0.5, 1.52),)
            if (g, i) in ((1, 1), (1, 2)):
                y = ((1.24 - 0.08 * i, 1.52), (0.5, 0.72 + 0.03 * i))
            if (g, i) == (-1, 0):
                y = ((0.98, 1.52), (0.5, 0.66))
            for j, (a, b) in enumerate(y):
                two = len(y) == 2
                plank(k, 'body', (x - 0.03, x + 0.03), (a, b), (z + 0.005, z + 0.183), wood, 0.17 if two and j == 0 else 0, 0.17 if two and j else 0, i + j + g)
    def wheel(at, rr, n, R, col='#c9962e'):  # a toothed wheel
        def fn(u, v):
            a = u * 2 * PI
            t = np.interp(v, [0, 0.34, 0.67, 1], [0.0, 1, 1, 0.0])
            q = rr * (1 + 0.16 * np.clip(zig(a * n) * 2, -1, 1) * (t > 0.5)) * t
            return np.stack([np.sin(a) * q, np.cos(a) * q, np.interp(v, [0, 0.34, 0.67, 1], [0.035, 0.03, -0.03, -0.035])], -1) @ R.T + A(at, float)
        k.grid('body', fn, n * 4, 3, rusty(col, n), True)
    wheel([0.43, 1.02, 0.06], 0.155, 8, rot(0, PI / 2 - 0.1)), wheel([0.45, 0.82, -0.05], 0.095, 6, rot(0, PI / 2 + 0.15), '#8a94a6')
    wheel([-0.14, 1.06, -0.28], 0.165, 8, rot(0.08)), wheel([-0.02, 0.86, -0.30], 0.095, 6, rot(-0.1), '#8a94a6')
    wire(k, 'body', [[*(A([0.47, 0.98, 0.06]) + [0.045 * t, 0.06 * math.sin(t * 5), 0.06 * math.cos(t * 5)]), 0.012] for t in np.linspace(0, 5, 18)], '#8a94a6')
    for x, y, z, X, Y, Z in ((0.49, 0.80, 0.16, 0.63, 0.93, 0.19), (0.49, 1.20, -0.02, 0.60, 1.08, -0.04), (-0.2, 0.74, -0.32, -0.17, 0.89, -0.47)):
        wire(k, 'body', [[x, y, z, 0.030], [X, Y, Z, 0.003]], '#c98a4b', 4)
    k.soft('body', join(0.03, rbox([0, 0.455, 0], [1.18, 0.13, 0.88], 0.02), rbox([0, 0.53, 0], [1.06, 0.07, 0.77], 0.012)), [-0.64, 0.36, -0.48], [0.64, 0.6, 0.48], D, 200, 44)
    k.soft('body', join(0.03, rbox([0, 1.575, 0], [1.20, 0.10, 0.84], 0.015), rbox([0, 1.51, 0], [1.06, 0.06, 0.76], 0.012)), [-0.64, 1.46, -0.46], [0.64, 1.66, 0.46], D, 200, 44)
    # a scarf hides where the neck goes in
    k.soft('body', lambda p: np.hypot(np.hypot(p[:, 0], (p[:, 2] - 0.08) / 0.95) - 0.24, (p[:, 1] - 1.63 - 0.02 * np.sin(np.arctan2(p[:, 0], p[:, 2]) * 3)) * 0.85) - 0.075 - 0.030 * (crease(np.arctan2(p[:, 0], p[:, 2]) * 9 + p[:, 1] * 30) - 0.3), [-0.4, 1.48, -0.3], [0.4, 1.8, 0.46], '#e8432f', 240, 44)
    k.box('body', [0, 0.80, 0.345], [0.52, 0.54, 0.05], '#251a30', None, 0.02)
    def shawl(u, v):  # its end, torn, over the back
        w = (u % 1) * 2
        s_ = np.where(w <= 1, w, 2 - w)
        y = 1.62 - v * (0.52 + 0.10 * zig(s_ * 18))
        return np.stack([0.32 + (s_ - 0.5) * (0.24 + 0.05 * v) + 0.03 * np.sin(v * 6), y, -0.30 - 0.20 * np.clip(v * 3, 0, 1) + 0.03 * np.sin(s_ * 12) - np.where(w <= 1, 1, -1) * 0.012], -1)
    k.grid('body', shawl, 26, 5, lambda V: mix('#e8432f', '#7a2028', step(1.35, 1.12, V[:, 1])[:, None]), True)
    fr = join(0.015, *[rbox(c, z, 0.024) for c, z in (([-0.275, 0.80, 0.375], [0.06, 0.60, 0.07]), ([0.275, 0.80, 0.375], [0.06, 0.60, 0.07]), ([0, 0.52, 0.375], [0.60, 0.06, 0.07]))])
    k.soft('body', fr, [-0.34, 0.46, 0.3], [0.34, 1.13, 0.44], G, 230, 50, '')
    k.spin('body', [[0.05, 0.0], [0.085, 0.01], [0.085, 0.05], [0.05, 0.08], [0.062, 0.24], [0.05, 0.42], [0.06, 0.62], [0.048, 0.78], [0.085, 0.82], [0.085, 0.86], [0.05, 0.88]], '#b8733c', [0.43, 0.60, 0.36], 8, bevel=0)
    # the other column has snapped
    k.spin('body', [[0.05, 0.0], [0.085, 0.01], [0.085, 0.05], [0.05, 0.08], [0.062, 0.24], [0.052, 0.33], [0.012, 0.40], [0, 0.36]], '#b8733c', [-0.43, 0.60, 0.36], 8, bevel=0)
    k.spin('body', [[0, 0.50], [0.015, 0.49], [0.055, 0.58], [0.048, 0.78], [0.085, 0.82], [0.085, 0.86], [0.05, 0.88]], '#b8733c', [-0.43, 0.60, 0.36], 8, R=rot(0, 0, 0.0), bevel=0)
    for q in ((0.43, 1.2, 0.36), (-0.43, 1.4, 0.36)):  # tin straps
        k.box('body', A(q) + [0, 0.12, -0.0], [0.17, 0.055, 0.16], rusty('#8a94a6', 3), rot(0, 0, 0.1), 0)
    # the face of the clock
    F, Q = A([0, 1.28, 0.36]), rot(PI / 2)
    k.spin('body', [[0.30, 0.0], [0.375, 0.0], [0.395, 0.04], [0.375, 0.085], [0.33, 0.10], [0.30, 0.075]], rusty(G, 7, 0.8), F, 28, R=Q, bevel=0)
    k.spin('body', [[0.315, 0.06], [0.2, 0.082], [0, 0.088]], lambda V: mix('#fff6e0', '#c9b48a', step(0.2, 0.33, np.hypot(V[:, 0], V[:, 1] - F[1]))[:, None]), F, 24, R=Q, bevel=0)
    for i in range(12):
        a = i * PI / 6
        big = i % 3 == 0
        k.ball('body', F + A([math.sin(a) * 0.262, math.cos(a) * 0.262, 0.072]), [0.018, 0.04, 0.014] if big else [0.013, 0.022, 0.012], INK, rot(0, 0, -a), 0.5)
    for q in ([(-0.30, 0.10), (-0.17, 0.05), (-0.12, 0.12), (-0.02, 0.09)], [(-0.17, 0.05), (-0.13, -0.06), (-0.20, -0.17)], [(-0.13, -0.06), (-0.03, -0.10), (0.02, -0.26)]):  # a crack
        wire(k, 'body', [[*(F + A([x, y, 0.098 - 0.14 * (x * x + y * y)])), 0.009] for x, y in q], INK)
    k.soft('body', join(0.012, cone(F + [0, 0, 0.10], F + [0.12, 0.09, 0.10], 0.014, 0.011), ell(F + [0.10, 0.075, 0.10], [0.032, 0.032, 0.012])), F + [-0.03, -0.03, 0.07], F + [0.16, 0.13, 0.13], INK, 60, 34, '')
    B = F + [0, 0, 0.145]
    k.soft('bigHand', join(0.012, cone(B, B + [0, 0.23, 0], 0.017, 0.010), cone(B, B - [0, 0.07, 0], 0.016, 0.022), ell(B + [0, 0.15, 0], [0.035, 0.035, 0.014])), B - [0.05, 0.11, 0.04], B + [0.05, 0.26, 0.04], '#e8432f', 90, 44, '')
    k.ball('bigHand', B + [0, 0, 0.01], [0.038, 0.038, 0.025], G)
    k.tube('pend', [[0, 1.02, 0.40, 0.018], [0, 0.70, 0.40, 0.018]], '#ffe08a', 1, 6)
    k.spin('pend', [[0, -0.02], [0.115, -0.02], [0.13, 0.0], [0.115, 0.028], [0.06, 0.04], [0, 0.044]], G, [0, 0.665, 0.405], 22, R=Q, bevel=0)
    k.ball('pend', [0, 0.665, 0.44], [0.045, 0.045, 0.022], '#fff0b0')
    # night shirt sleeves, and a bell on each shoulder
    rags(k, '#7f9fd8', 0.165, 0.135, 0.15, 0.06, {'L': 0.10}, 'L', 1.3)
    shoulders = len(k.S)
    for kk, g in SIDES:
        a, R = k.arms[kk][0], rot(0, 0, g * -0.10)
        T = a + [g * 0.0, 0.115, 0]
        k.spin('arm' + kk, [[0.21, 0.0], [0.285, -0.03], [0.295, 0.0], [0.25, 0.06], [0.215, 0.15], [0.185, 0.23], [0.10, 0.29], [0, 0.30]], rusty('#e8b02e', 2 + g), T, 18, R=R, bevel=0)
        k.spin('arm' + kk, [[0.05, 0.28], [0.045, 0.33], [0.075, 0.36], [0.02, 0.44], [0, 0.56]], '#8a94a6', T, 6, R=R, bevel=0)
        k.ring('arm' + kk, T + R @ A([0, 0.10, 0]), 0.238, 0.016, '#8a5a2a', R @ rot(PI / 2)) if False else k.spin('arm' + kk, [[0.225, 0.07], [0.252, 0.08], [0.245, 0.11], [0.215, 0.12]], '#8a5a2a', T, 18, R=R, bevel=0)
    for g in (1, -1):
        T = k.arms['L' if g > 0 else 'R'][0]
        battered(k, [q for q in k.S[shoulders:] if q.joint == ('armL' if g > 0 else 'armR')], [[T[0] + g * 0.17, T[1] + 0.27, 0.13, 0.11, -g * 0.07, -0.05, -0.05], [T[0] + g * 0.22, T[1] + 0.2, -0.15, 0.09, -g * 0.06, -0.02, 0.05]])
    # moustache like two brooms, whiskers
    for g in (1, -1):
        beard(k, 'head', [[[g * 0.04, -0.26, 1.14, 0.10], [g * 0.30, -0.32, 1.12, 0.17], [g * 0.66, -0.30, 1.0, 0.13], [g * 1.0, -0.12, 0.94, 0.09], [g * 1.22, 0.16, 0.92, 0.02]], [[g * 0.06, -0.34, 1.10, 0.09], [g * 0.34, -0.50, 1.06, 0.11], [g * 0.62, -0.60, 0.95, 0.025]]], '#ffffff', '#dfe2f4', 260, 0.04, 54, 0.008)
        beard(k, 'head', [[[g * 0.93, 0.25, 0.1, 0.14], [g * 1.02, -0.10, 0.18, 0.18], [g * 0.98, -0.48, 0.3, 0.12], [g * 0.95, -0.72, 0.34, 0.02]]], '#f4f2ff', '#dfe2f4', 130, 0.04, 36, 0.01)
    # a night cap that has fallen asleep
    H = C + [0, 0.20, -0.05]
    cap = path(fine([[*(H + [0, -0.02, 0]), 0.44], [*(H + [0.02, 0.30, -0.02]), 0.35], [*(H + [0.12, 0.60, -0.05]), 0.235], [*(H + [0.32, 0.78, -0.02]), 0.15], [*(H + [0.52, 0.70, 0.05]), 0.095], [*(H + [0.60, 0.50, 0.10]), 0.055]]))
    wrinkle = lambda p: smax(cap(p) - 0.040 * (crease((p[:, 1] * 0.9 + p[:, 0] * 0.6 + 0.10 * np.sin(np.arctan2(p[:, 0] - H[0], p[:, 2] - H[2]) * 2)) * 30) - 0.35), H[1] + 0.02 - p[:, 1] - 0.0, 0.02)
    sp = A(fine([[*(H + [0, -0.02, 0]), 0.44], [*(H + [0.02, 0.30, -0.02]), 0.36], [*(H + [0.10, 0.62, -0.06]), 0.25], [*(H + [0.32, 0.84, -0.03]), 0.165], [*(H + [0.56, 0.74, 0.05]), 0.10], [*(H + [0.63, 0.46, 0.10]), 0.05]]))
    s_ = np.linspace(0, 1, len(sp))
    def crumple(u, v):
        t = np.clip(v, 0, 1)
        q = np.stack([np.interp(t, s_, sp[:, i]) for i in range(4)], -1)
        d = np.stack([np.interp(np.clip(t + 0.02, 0, 1), s_, sp[:, i]) - np.interp(np.clip(t - 0.02, 0, 1), s_, sp[:, i]) for i in range(3)], -1)
        d = d / np.linalg.norm(d, axis=-1, keepdims=True)
        z = A([0, 0, 1.0]) - d * d[..., 2:]
        z = z / np.linalg.norm(z, axis=-1, keepdims=True)
        x, a = np.cross(z, d), u * 2 * PI
        rr = q[..., 3] * (1 + 0.13 * zig(t * 2 * PI * 5 + 1.2 * np.sin(a + t * 5)) * step(0.05, 0.2, t) + 0.04 * np.sin(a * 5 + t * 9))
        return q[..., :3] + (x * np.sin(a)[..., None] + z * np.cos(a)[..., None]) * rr[..., None]
    k.grid('head', crumple, 24, 20, lambda V: mix('#2c5590', '#6fb0e4', np.clip(0.75 * step(H[1], H[1] + 0.6, V[:, 1]) + 0.3 * np.sin(V[:, 1] * 38 + V[:, 0] * 20), 0, 1)[:, None]), True, lambda P: P.mean(1, keepdims=True))
    wrinkle = lambda p: cap(p) - 0.03
    k.strip('head', wrinkle, [[-0.55, H[1] + 0.40, 0.085], [-0.25, H[1] + 0.42, 0.085]], 0.016, '#c9823a', 3, z0=H[2])  # a patch
    stitch(k, 'head', lambda p: wrinkle(p) - 0.012, (-0.60, H[1] + 0.33), (-0.60, H[1] + 0.49), 3, 0.035, z0=H[2])
    stitch(k, 'head', lambda p: wrinkle(p) - 0.012, (-0.20, H[1] + 0.34), (-0.20, H[1] + 0.50), 3, 0.035, z0=H[2])
    k.soft('head', lambda p: np.hypot(np.hypot(p[:, 0] - H[0], p[:, 2] - H[2]) - 0.44, (p[:, 1] - H[1] - 0.05 - 0.10 * (H[2] - p[:, 2])) * 0.9) - 0.070 - 0.042 * (crease(np.arctan2(p[:, 0] - H[0], p[:, 2] - H[2]) * 13 + p[:, 1] * 16) - 0.3), H - A([0.58, 0.14, 0.58]), H + A([0.58, 0.24, 0.58]), lambda V: mix('#9a9088', '#fff6e6', step(H[1] - 0.05, H[1] + 0.12, V[:, 1])[:, None]), 460, 56)
    k.soft('head', lambda p: ell(H + [0.60, 0.42, 0.11], 0.12)(p) - 0.012 * noise(p, 46, 1), H + A([0.44, 0.27, -0.05]), H + A([0.76, 0.58, 0.28]), G, 130, 26, '')
    for a, y in ((0.12, 0.30), (-1.6, 0.35), (2.4, 0.3), (0.05, 0.55)):
        p, R = k.spot(wrinkle, a, H[1] + y, 0.0, H[2])
        k.star('head', p, 0.06, 0.02, '#ffe27a', R)
    # the beater of the gong
    x, y = k.arms['R'][1][0], k.wy - 0.12
    k.tube('foreR', [[x, y, -0.22, 0.05], [x, y, 0.1, 0.04], [x, y, 0.72, 0.048]], '#c98a4b', 1.2, 8)
    k.spin('foreR', [[0, -0.25], [0.17, -0.25], [0.225, -0.21], [0.215, -0.09], [0.205, 0.0], [0.215, 0.09], [0.225, 0.21], [0.17, 0.25], [0, 0.25]], rusty('#d8432f', 4), [x, y, 0.72], 14, bevel=0)
    for i in range(7):  # nails right through it
        a = i * 2 * PI / 7
        spike(k, 'foreR', [x + math.sin(a) * 0.19, y + 0.02 * (-1) ** i, 0.72 + math.cos(a) * 0.19], [x + math.sin(a) * 0.36, y + 0.05 * (-1) ** i, 0.72 + math.cos(a) * 0.36], 0.035, '#aab4c4')
    for g in (1, -1):
        k.spin('foreR', [[0.19, -0.035], [0.24, -0.02], [0.24, 0.02], [0.19, 0.035]], rusty('#c9962e', 1), [x, y + g * 0.15, 0.72], 14, bevel=0)
    aged(k, old, 3, 0.3, 0.12, (INK,))


# ---------- Auntie Purl: a jumper that got out of hand ----------
def purl(k):
    o, C, h = k.o, k.C, k.h
    K = ['#c93f8a', '#ff8a4c', '#ffd23e', '#3fb6c0', '#7a5ad0']
    old = {id(q) for q in k.S}
    k.drop('body', 'Soft', 1)
    f = trunk(k, [0.34, 0.42, 0.58, 0.78, 0.98, 1.16, 1.32, 1.40], [0.48, 0.60, 0.66, 0.61, 0.57, 0.56, 0.42, 0.14], 0.90, 0.02, hunch=0.18)
    # knitting in ribs, unravelled below, with holes in it
    edges = [0.36, 0.50, 0.65, 0.80, 0.95, 1.09, 1.22, 1.40]
    k.soft('body', lambda p: f(p) + 0.05, [-0.7, 0.34, -0.7], [0.7, 1.46, 0.7], K[2], 260, 36)
    for i, (y0, y1) in enumerate(zip(edges, edges[1:])):  # every stripe is a roll of its own, with ribs
        def rib(u, v, y0=y0, y1=y1, i=i):
            a, t = u * 2 * PI, np.clip(v, 0, 1)
            y = y1 + 0.012 + (y0 - 0.02 - y1) * np.interp(t, [0, 0.33, 0.67, 1], [0, 0.35, 1, 0.80])
            y = y + (0.012 * np.sin(a * 3 + i) - (0.085 if i == 0 else 0.022) * zig(a * 7 + i * 2) * (t > 0.5) * (t < 0.9))
            P = onto(f, a, y)
            out = np.interp(t, [0, 0.33, 0.67, 1], [-0.01, 0.045, 0.04, -0.04]) + 0.020 * np.cos(a * 12)
            return P + np.stack([np.sin(a), 0 * a, np.cos(a)], -1) * out[..., None]
        k.grid('body', rib, 48, 3, rows=True, closed=True, col=lambda V, i=i, y0=y0, y1=y1: rgb(K[(i + 4) % 5]) * (0.6 + 0.4 * step(y0 - 0.03, y0 + 0.07, V[:, 1]))[:, None], core=lambda P: P.reshape(-1, 3).mean(0))
    for a, y, w_, hh, n in ((0.50, 0.74, 0.17, 0.16, 2), (-1.0, 1.0, 0.15, 0.13, 2), (2.6, 0.95, 0.20, 0.18, 3)):
        p, R = k.spot(f, a, y, 0.055)
        gash(k, 'body', p, R, w_, hh, mix(dim(o['skin'], 0.4), '#2b1f3a', 0.4), '#5a2a4a', n)
    for i, a in enumerate((0.15, 0.7, 1.4, -0.5, -1.15, 2.2, 2.9, -2.5)):  # loose ends
        q = onto(f, A([a]), A([0.40]))[0]
        n = A([math.sin(a), 0, math.cos(a)])
        L = 0.16 + 0.05 * (i * 5 % 4)
        wire(k, 'body', [[*(q + n * (0.02 + 0.03 * math.sin(t * 9 + i)) - [0.03 * math.sin(t * 7 + i), L * t, 0]), 0.017 * (1.1 - 0.6 * t)] for t in (0, 0.25, 0.5, 0.75, 1)], K[(i + 3) % 5])
    for a, y in ((0.12, 0.58), (-0.16, 1.02)):  # odd buttons
        k.dot('body', lambda p: f(p) - 0.055, a, y, 0.062, '#fff0d0', 0.6, 0.02, 0.4)
    stitch(k, 'body', lambda p: f(p) - 0.05, (-0.75, 0.55), (-0.45, 0.78), 5, 0.055)
    # a roll of scarf round the neck; the end hangs down behind and swings
    for y, r_, t, c, s_ in ((1.40, 0.33, 0.11, '#3fb6c0', 0.5), (1.54, 0.30, 0.09, '#fff6e6', 2.2)):
        def roll(u, v, y=y, r_=r_, t=t, s_=s_):
            a, b = u * 2 * PI, v * 2 * PI
            q = t * (1 + 0.26 * zig(a * 10 + b + s_))
            rr = r_ + q * np.cos(b)
            return np.stack([np.sin(a) * rr, y + 0.02 * np.sin(a * 2 + s_) + q * np.sin(b), 0.09 + np.cos(a) * rr * 0.97], -1)
        def core(P, r_=r_, y=y):
            q = (P - [0, y, 0.09]) * [1, 0, 1]
            return q / np.maximum(np.linalg.norm(q, axis=-1, keepdims=True), 1e-6) * r_ + [0, y, 0.09]
        k.grid('body', roll, 40, 6, c, True, core)
    def tail(a, b, th):
        def fn(u, v):
            w = (u % 1) * 2
            s_ = np.where(w <= 1, w, 2 - w)
            t = a + (b - a) * v
            x = 0.24 + (s_ - 0.5) * (0.30 + 0.05 * t) + 0.03 * np.sin(t * 5)
            return np.stack([x + 0.03 * np.sin(t * 19) * (s_ - 0.5) * 2, 1.42 - 1.05 * t, -0.42 - 0.48 * np.sin(np.minimum(t * 1.8, 1.4)) + 0.05 * np.sin(t * 7) - np.where(w <= 1, th, -th) * np.clip(np.minimum(s_, 1 - s_) * 10, 0, 1) ** 0.5], -1)
        return fn
    for i in range(6):
        k.grid('scarf', tail(i / 6, (i + 1) / 6, 0.05), 12, 2, '#fff6e6' if i % 2 else '#3fb6c0', True)
    e = tail(0, 1, 0)
    for i in range(5):
        p = e(A([[0.06 + i * 0.095]]), A([[1.0]]))[0, 0]
        wire(k, 'scarf', [[*(p + [0, 0.03, 0]), 0.034], [*(p + [0.01 * (i - 2), -0.07, -0.01]), 0.026], [*(p + [0.018 * (i - 2), -0.16 - 0.09 * (i % 2), 0.02]), 0.003]], '#3fb6c0', 4)
    for kk, g in SIDES:
        a, e = k.arms[kk]
        k.drop('arm' + kk, 'Soft')
        puff = join(0.08, ell(a + [g * 0.02, 0.0, 0], [0.255, 0.235, 0.255]), cone(a, e, 0.17, 0.165))
        k.soft('arm' + kk, lambda p, puff=puff, a=a: puff(p) - 0.050 * (crease(np.arctan2(p[:, 0] - a[0], p[:, 2] - a[2]) * 9 + p[:, 1] * 7) - 0.35) * step(e[1], e[1] + 0.1, p[:, 1]), a - A([0.31, 0.54, 0.31]), a + A([0.31, 0.27, 0.31]), lambda V, a=a: mix('#a8452a', '#ff8a4c', step(-0.30, -0.02, V[:, 1] - a[1])[:, None]), 380, 46, calm=(e, 0.28))
        w = A([e[0], k.wy, e[2]])
        arm = join(0.04, cone(e, w, 0.16, 0.15), ell(e, 0.165))
        for i, (y0, y1) in enumerate(((0.10, 0.19), (0.0, 0.10))):
            y0, y1 = e[1] - 0.29 + y0 + 0.02, e[1] - 0.29 + y1 + 0.02
            k.soft('fore' + kk, (lambda p, arm=arm, y0=y0, y1=y1: smax(arm(p) - 0.022 * np.sqrt(np.clip(1 - ((p[:, 1] - (y0 + y1) / 2) / ((y1 - y0) / 2)) ** 2, 0, 1)), np.abs(p[:, 1] - (y0 + y1) / 2) - (y1 - y0) / 2 - 0.006, 0.012)), [e[0] - 0.23, y0 - 0.03, e[2] - 0.23], [e[0] + 0.23, y1 + 0.03, e[2] + 0.23], K[(3 - i) % 5], 130, 30)
        k.soft('fore' + kk, lambda p, arm=arm, e=e: smax(arm(p), e[1] - 0.10 - p[:, 1], 0.01), e - A([0.23, 0.14, 0.23]), e + A([0.23, 0.2, 0.23]), '#ff8a4c', 110, 28, calm=(e, 0.28))
        k.hand(kk, e[1] - 0.22)
        # needles
        x, y, c = e[0] + g * 0.0, k.wy - 0.13, '#4bd5f0' if g > 0 else '#ffd23e'
        k.tube('fore' + kk, [[x, y, -0.18, 0.050], [x, y, 0.95, 0.046], [x, y, 1.02, 0.056], [x, y, 1.42, 0.003]], c, 1.0, 7)
        k.ball('fore' + kk, [x, y, -0.20], 0.105, '#e8432f', None, 0.8)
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
    # hair in matted locks that stand out, with loops of wool in it
    locks = []
    for g in (1, -1):
        locks += [[[g * 0.55, 0.72, 0.45, 0.26], [g * 0.85, 0.95, 0.42, 0.17], [g * 1.25, 1.02, 0.38, 0.01]], [[g * 0.80, 0.45, 0.30, 0.27], [g * 1.15, 0.50, 0.28, 0.18], [g * 1.60, 0.72, 0.18, 0.01]], [[g * 0.90, 0.12, 0.05, 0.26], [g * 1.25, 0.02, 0.10, 0.19], [g * 1.72, 0.18, 0.12, 0.01]], [[g * 0.88, -0.2, -0.12, 0.24], [g * 1.15, -0.45, -0.05, 0.16], [g * 1.45, -0.62, 0.10, 0.01]], [[g * 0.7, 0.3, -0.6, 0.36], [g * 1.1, 0.35, -0.95, 0.20], [g * 1.4, 0.55, -1.2, 0.01]], [[g * 0.45, -0.25, -0.8, 0.34], [g * 0.65, -0.6, -1.0, 0.18], [g * 0.8, -0.95, -1.05, 0.01]], [[g * 0.24, 0.86, 0.62, 0.21], [g * 0.36, 0.72, 0.98, 0.10], [g * 0.52, 0.52, 1.12, 0.01]]]
    beard(k, 'head', locks, '#f08a4a', '#8a3a1c', 900, 0.03, 64, 0.016)
    for g in (1, -1):
        k.ball('head', k.U(g * 0.62, -0.26, 0.72), h * A([0.21, 0.18, 0.12]), '#ff9fb8', rot(0, g * 0.6))
        k.ball('head', k.U(g * 1.08, -0.72, 0.0), 0.055, '#ffd23e')
        at, R = k.U(g * 0.40, -0.07, 1.10), rot(0.25, g * 0.22, 0)
        wire(k, 'head', [[*(at + R @ A([math.sin(t) * 0.135, -math.cos(t) * 0.095, 0])), 0.018] for t in np.linspace(-1.7, 1.7, 8)], '#ffd23e', 4)
        wire(k, 'head', [[*(at + R @ A([-0.135, 0.01, 0])), 0.018], [*(at + R @ A([0.135, 0.01 - 0.04 * (g > 0), 0])), 0.018]], '#ffd23e', 4)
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
        R = rot(*a)
        wire(k, 'wool', [[*(B + R @ A([math.cos(q) * (0.395 + 0.02 * math.sin(q * 3)), math.sin(q) * (0.395 + 0.02 * math.sin(q * 3)), 0])), 0.028] for q in np.linspace(0, 2 * PI, 15)], '#b49cff' if t else '#9a7cf4')
    for i, d in enumerate(((0.5, 0.85, 0.3), (-0.35, 0.8, 0.5), (0.1, 0.7, -0.75), (-0.9, 0.35, -0.3), (0.95, 0.15, 0.25), (0.15, 0.35, 0.95))):  # pins stuck in it
        d = unit(A(d, float))
        wire(k, 'wool', [[*(B + d * 0.36), 0.014], [*(B + d * (0.60 + 0.05 * (i % 2))), 0.014]], '#c4ccd8')
        k.ball('wool', B + d * (0.62 + 0.05 * (i % 2)), 0.042, K[i % 5], None, 0.5)
    for i, (a, L) in enumerate(((0.9, 0.55), (2.5, 0.75), (3.6, 0.7), (5.2, 0.5))):  # thread comes off
        n = A([math.sin(a), 0, math.cos(a)])
        wire(k, 'wool', [[*(B + n * (0.36 + 0.10 * math.sin(t * 3.1)) + [0.05 * math.sin(t * 8 + i), 0.02 - 0.12 * t - L * t * t, 0]), 0.022 * (1.1 - 0.5 * t)] for t in np.linspace(0, 1, 7)], '#9a7cf4')
    k.tube('wool', [[*(B + [0.30, -0.22, 0.12]), 0.024], [*(B + [0.43, -0.36, 0.16]), 0.024], [*(B + [0.40, -0.56, 0.20]), 0.022], [*(B + [0.50, -0.70, 0.18]), 0.02]], '#9a7cf4', 1, 5)
    for g, c in ((1, '#ffb52e'), (-1, '#4bd5f0')):
        d = A([g * math.sin(0.95), math.cos(0.95), 0.06])
        k.tube('wool', [[*(B - d * 0.78), 0.004], [*(B - d * 0.48), 0.036], [*(B + d * 0.70), 0.036]], c, 1.0, 6)
        k.ball('wool', B + d * 0.74, 0.088, '#e8432f', None, 0.8)
    aged(k, old, 5, 0.28, 0.12, (INK,))


# ---------- Duchess Suds: a washing machine in a wig of foam ----------
def suds(k):
    o, C, h = k.o, k.C, k.h
    old = {id(q) for q in k.S}
    k.drop('body', 'Soft', 1)
    def tub(p):
        y = p[:, 1]
        s_ = 1 + 0.045 * np.cos((y - 0.9) * 3.0)
        d = rbox([0, 0.94, 0], [1.10, 1.04, 0.80], 0.045)(p / np.stack([s_, 0 * y + 1, s_], 1))
        for x, yy, z, r_, t in ((-0.52, 1.05, 0.30, 0.16, 0.10), (0.55, 0.60, 0.05, 0.17, 0.11), (0.30, 1.10, -0.40, 0.18, 0.09), (-0.30, 0.62, -0.40, 0.16, 0.08), (-0.54, 0.55, 0.36, 0.13, 0.08)):  # kicked in
            d = d + t * np.exp(-((p - [x, yy, z]) ** 2).sum(1) / (r_ * r_))
        return d + 0.018 * np.exp(-((p[:, 0] - 0.40) ** 2 + (y - 0.62) ** 2) / 0.006) * (p[:, 2] > 0)
    w_ = lambda V: mix('#ffffff', '#d3dff2', step(0.8, 0.42, V[:, 1])[:, None])
    # rusted through at two places: there is something in the machine
    def eaten(c, rr, seed):
        def hole(p):
            v = (p - A(c)) / A(rr)
            return (np.linalg.norm(v, axis=1) - 1 - 0.25 * zig(np.arctan2(v[:, 1], v[:, 2] + v[:, 0]) * 7 + seed)) * min(rr) * 0.7
        return hole
    holes = [eaten([0.56, 0.98, -0.08], [0.16, 0.21, 0.20], 1), eaten([-0.12, 0.98, -0.42], [0.24, 0.24, 0.16], 2)]
    shell_ = open_up(k, 'body', tub, holes, [-0.6, 0.6, -0.5], [0.62, 1.25, 0.2], 0.07, want=380)
    def paint(V):  # rust comes from the holes, the edges and below, and runs down
        near = np.min([h_(V) for h_ in holes], 0)
        run = 0.10 * np.sin(V[:, 0] * 31) * np.sin(V[:, 2] * 27 + 1) + 0.06 * np.sin(V[:, 0] * 63 + V[:, 2] * 50)
        t = np.maximum(step(0.09, 0.0, near + run * 0.4), step(0.72, 0.50, V[:, 1] + run * 1.6))
        t = np.maximum(t, 0.9 * step(0.62, 0.85, np.sin(V[:, 0] * 11 + 2) * np.sin(V[:, 2] * 9 + 1) + 0.5 * np.sin(V[:, 1] * 7 + V[:, 0] * 4)))
        c = w_(V)
        return c + (mix('#7a3c22', '#c26a30', (0.5 + 0.5 * np.sin(V[:, 1] * 29 + V[:, 0] * 23))[:, None]) - c) * t[:, None]
    k.soft('body', lambda p: smax(shell_(p), p[:, 1] - 1.255, 0.006), [-0.64, 0.38, -0.5], [0.64, 1.3, 0.5], paint, 900, 62)
    k.soft('body', lambda p: smax(tub(p) - 0.018, 1.245 - p[:, 1], 0.008), [-0.66, 1.2, -0.52], [0.66, 1.52, 0.52], rusty('#6fb8ec', 6), 330, 52)
    # frills under the machine
    shell(k, 'body', [[0.48, 0.48], [0.60, 0.38], [0.70, 0.28], [0.56, 0.32]], 52, lambda V: mix('#7a2f58', '#ff9ac8', step(0.20, 0.44, V[:, 1])[:, None]), 0.07, 9, d=0.80, seed=1, notch=0.06)
    shell(k, 'body', [[0.46, 0.44], [0.58, 0.18], [0.50, 0.22]], 34, '#6a4a8a', 0.09, 6, d=0.80, seed=3, notch=0.05)
    # door
    Z, Q = A([0, 0.88, 0.40]), rot(PI / 2)
    k.spin('body', [[0.31, 0.0], [0.42, 0.0], [0.44, 0.04], [0.40, 0.085], [0.325, 0.06]], rusty('#8fa2c2', 5), Z, 28, R=Q, bevel=0)
    k.spin('body', [[0.30, 0.05], [0.335, 0.075], [0.325, 0.10], [0.29, 0.10], [0.275, 0.05]], rusty('#ffc62e', 1), Z, 26, R=Q, bevel=0)
    k.spin('body', [[0.33, 0.02], [0.2, 0.012], [0, 0.008]], '#2b4478', Z, 28, R=Q, bevel=0)
    for i in range(10):  # the machine has got teeth
        a = i * 2 * PI / 10 + 0.15
        u = A([math.sin(a), math.cos(a), 0])
        spike(k, 'body', Z + u * 0.315 + [0, 0, 0.09], Z + u * (0.17 + 0.03 * (i % 3)) + [0, 0, 0.17], 0.052, '#efe3c0', 4)
    for q in ([(-0.44, 0.52), (-0.36, 0.40), (-0.42, 0.30)], [(0.42, 0.52), (0.36, 0.44), (0.44, 0.36)]):
        wire(k, 'body', [[x, 0.55 + y - 0.0, 0.405, 0.010] for x, y in q], INK)
    k.soft('body', join(0.02, rbox([0.415, 0.88, 0.485], [0.075, 0.20, 0.06], 0.028), rbox([0.41, 0.88, 0.45], [0.05, 0.10, 0.08], 0.02)), [0.36, 0.76, 0.38], [0.47, 1.0, 0.54], '#ffc62e', 90, 28, '')
    # what goes round inside: water and socks
    wave = lambda p: smax(ell([0, 0.88, 0.40], [0.285, 0.285, 0.075])(p), p[:, 1] - 0.86 - 0.03 * np.sin(p[:, 0] * 17), 0.012)
    k.soft('drum', wave, [-0.3, 0.58, 0.32], [0.3, 0.93, 0.5], lambda V: mix('#3f8fd8', '#8fdcff', step(0.7, 0.9, V[:, 1])[:, None]), 190, 40, '')
    for a, c in ((0.4, '#ff5d7e'), (2.5, '#9be05a'), (4.6, '#ffd23e')):
        u, v = A([math.sin(a), math.cos(a), 0]), A([math.cos(a), -math.sin(a), 0])
        q = [Z + u * 0.06 + [0, 0, 0.075], Z + u * 0.17 + [0, 0, 0.085], Z + u * 0.21 + v * 0.05 + [0, 0, 0.085], Z + u * 0.20 + v * 0.13 + [0, 0, 0.08]]
        k.tube('drum', [[*q[0], 0.044], [*q[1], 0.046], [*q[2], 0.050], [*q[3], 0.036]], c, 1.1, 7)
        k.ball('drum', q[0] - u * 0.005, [0.052, 0.022, 0.052], '#ffffff', rot(0, 0, -a), 0.8)
    for i in range(4):
        r = 0.03 + 0.012 * (i % 3)
        k.ball('drum', Z + [math.sin(i * 1.6 + 0.3) * 0.22, math.cos(i * 1.6 + 0.3) * 0.22, 0.07], [r, r, r * 0.6], '#ffffff', None, 0.5)
    # knobs and a display
    for x, c in ((-0.40, '#e8432f'), (-0.20, '#ffc62e')):
        at = A([x, 1.375, 0.415])
        if x == -0.20:  # this knob is gone; the wires hang out
            k.disc('body', tub, math.atan2(x, 0.415), 1.375, 0.075, 0.03, '#2b1f3a', n=8)
            for i, w_c in enumerate(('#ff5d5d', '#ffd23e', '#4bd5f0')):
                wire(k, 'body', [[x + 0.02 * (i - 1), 1.375, 0.42, 0.014], [x + 0.05 * (i - 1), 1.38, 0.53, 0.014], [x + 0.08 * (i - 1), 1.27 - 0.03 * i, 0.56, 0.014], [x + 0.10 * (i - 1), 1.19 - 0.05 * (i % 2), 0.53, 0.012]], w_c)
            continue
        k.spin('body', [[0.07, 0.0], [0.082, 0.01], [0.078, 0.05], [0.06, 0.068], [0, 0.07]], c, at, 16, R=Q, bevel=0)
        k.ball('body', at + [0.012, 0.028, 0.068], [0.012, 0.035, 0.012], '#ffffff', rot(0, 0, -0.4), 0.7)
    k.box('body', [0.23, 1.375, 0.425], [0.44, 0.125, 0.05], '#263a6a', None, 0.025)
    for i in range(4):
        k.box('body', [0.09 + i * 0.092, 1.375, 0.455], [0.06, 0.065 if i % 2 else 0.045, 0.02], '#8fffb0', None, 0.008)
    k.tube('body', [[-0.40, 0.62, -0.40, 0.045], [-0.58, 0.66, -0.50, 0.045], [-0.66, 0.90, -0.46, 0.045], [-0.56, 1.10, -0.44, 0.045], [-0.38, 1.12, -0.36, 0.045]], '#6f7c94', 1.0, 6)
    k.tube('body', [[0.34, 1.22, -0.38, 0.055], [0.38, 1.36, -0.56, 0.055], [0.30, 1.12, -0.70, 0.055], [0.36, 0.72, -0.62, 0.05], [0.26, 0.42, -0.72, 0.062]], '#6f7c94', 1.0, 6)  # a hose that has come off
    # a ruff of foam round the neck
    ruff = lambda p: np.hypot(np.hypot(p[:, 0], (p[:, 2] - 0.10) / 0.9) - 0.33, (p[:, 1] - 1.50 + 0.12 * p[:, 2]) * 0.95) - 0.10 - 0.075 * (crease(np.arctan2(p[:, 0], p[:, 2]) * 11 + p[:, 1] * 12) - 0.35)
    k.soft('body', ruff, [-0.54, 1.34, -0.42], [0.54, 1.68, 0.60], lambda V: mix('#d5e8fb', '#ffffff', step(1.40, 1.55, V[:, 1])[:, None]), 520, 54)
    rags(k, lambda V: mix('#9aa6c0', '#ffffff', step(0.9, 1.3, V[:, 1])[:, None]), 0.19, 0.14, 0.13, 0.14, None, 'L', 1.4)
    for kk, g in SIDES:
        e, w = k.arms[kk][1], k.wy
        shell(k, 'fore' + kk, [[0.12, 0.27], [0.21, 0.21], [0.13, 0.20]], 26, '#ff9ac8', 0.045, 7, [e[0], w, e[2]], seed=g, notch=0.08)
        k.ball('head', k.U(g * 1.03, -0.42, 0.0), 0.035, '#ffffff')
        k.ball('head', k.U(g * 1.03, -0.62, 0.02), 0.062, '#8fe9ff')
        k.ball('head', k.U(g * 0.62, -0.26, 0.72), h * A([0.21, 0.18, 0.12]), '#ff9fc8', rot(0, g * 0.6))
    # the wig: one tower of foam with curls at the sides
    L = [[0, 0.5, 0, 0.32], [-0.27, 0.4, 0.05, 0.23], [0.27, 0.42, 0.05, 0.22], [-0.42, 0.16, -0.05, 0.2], [0.42, 0.18, -0.05, 0.19], [-0.45, -0.1, -0.08, 0.16], [0.45, -0.08, -0.08, 0.15], [0.05, 0.42, -0.28, 0.27], [-0.14, 0.74, -0.04, 0.24], [0.15, 0.78, -0.02, 0.21], [0, 0.98, -0.05, 0.19], [0.06, 1.17, -0.04, 0.12], [-0.28, 0.6, 0.02, 0.15], [0.32, 0.62, 0.02, 0.14], [0.09, 1.29, -0.02, 0.06], [-0.40, -0.32, -0.06, 0.12], [0.42, -0.30, -0.06, 0.12], [0.30, 0.1, -0.30, 0.18], [-0.30, 0.1, -0.30, 0.18], [0, 0.05, -0.38, 0.2]]
    foam = join(0.035, *[ell(C + A(q[:3]), q[3]) for q in L])
    top = join(0.02, foam, *[path([[*(C + A(q[:3])), q[3]], [*(C + A(q[4:7])), q[7]], [*(C + A(q[8:11])), 0.004]]) for q in (  # foam that has set in points and drips
        (0.05, 1.12, -0.04, 0.13, 0.18, 1.38, -0.06, 0.075, 0.38, 1.50, -0.10), (0.28, 0.72, 0.0, 0.17, 0.48, 0.92, -0.02, 0.09, 0.66, 1.12, -0.05), (-0.28, 0.66, 0.0, 0.17, -0.50, 0.80, -0.02, 0.09, -0.72, 0.98, -0.05),
        (0.44, 0.10, -0.05, 0.17, 0.66, 0.16, -0.05, 0.09, 0.84, 0.32, -0.05), (-0.45, 0.06, -0.05, 0.17, -0.66, 0.10, -0.05, 0.09, -0.86, 0.26, -0.05), (0.44, -0.30, -0.06, 0.13, 0.55, -0.46, -0.02, 0.07, 0.60, -0.68, 0.0), (-0.42, -0.32, -0.06, 0.13, -0.54, -0.48, -0.02, 0.07, -0.60, -0.70, 0.0),
        (0.0, 0.10, -0.38, 0.20, 0.03, -0.18, -0.52, 0.11, 0.06, -0.48, -0.56), (0.25, 0.30, -0.36, 0.17, 0.36, 0.36, -0.58, 0.08, 0.44, 0.50, -0.74), (-0.22, 0.62, -0.26, 0.16, -0.34, 0.72, -0.46, 0.08, -0.40, 0.90, -0.60))])
    foam = lambda p: top(p) - 0.012 * np.sin(p[:, 1] * 40 + 3 * np.sin(p[:, 0] * 7))
    k.soft('foam', foam, C + A([-0.9, -0.74, -0.8]), C + A([0.9, 1.56, 0.44]), lambda V: mix('#8fbbe0', '#ffffff', np.clip(1 + foam_shade(foam, V), 0, 1)[:, None]), 1350, 74)
    for x, y, z, r in ((-0.36, 0.62, 0.20, 0.05), (0.22, 0.98, 0.14, 0.045), (0.46, 0.38, 0.16, 0.05), (-0.16, 1.0, 0.16, 0.035), (0.5, 0.02, 0.10, 0.04)):
        k.ball('foam', C + A([x, y, z]), r, '#a8ecff', None, 0.6)
    # a tiara of clothes pegs
    for i in range(-2, 3):
        R = rot(-0.12, i * 0.28, i * -0.16)
        at = C + [i * 0.125, 0.45 - abs(i) * 0.035, 0.335 - abs(i) * 0.045]
        for q in (-1, 1):
            k.box('foam', at + R @ A([q * 0.021, 0, 0]), [0.034, 0.30 - abs(i) * 0.03 - 0.10 * (i == 1) * (q > 0), 0.05], '#b87a3c', R @ rot(0, 0, q * -0.07), 0)
        k.box('foam', at + R @ A([0, 0.02, 0.0]), [0.085, 0.03, 0.062], '#8a94a6', R, 0)
        k.ball('foam', at + R @ A([0, 0.175 - abs(i) * 0.012, 0]), 0.036, ('#ff5d7e', '#4bd5f0', '#ffd23e')[(i + 2) % 3], None, 0.5)
    aged(k, old, 6, 0.22, 0.08, (INK,))


def foam_shade(f, V):
    """Hollows between the bubbles are a little blue."""
    return -np.clip(1 - np.linalg.norm(slope(f, V, 0.03), axis=1), 0, 0.25) * 4


# ---------- Mayor Mould: the biggest belly, the most medals ----------
def mayor(k):
    o, C, h = k.o, k.C, k.h
    V_, G = '#5f2a62', '#ffc31f'
    old = {id(q) for q in k.S}
    k.drop('body', 'Soft', 1)
    f = trunk(k, [0.40, 0.50, 0.66, 0.86, 1.06, 1.28, 1.44, 1.50], [0.44, 0.60, 0.69, 0.66, 0.62, 0.64, 0.46, 0.15], 0.88, 0.03, hunch=0.16)
    fr = lambda p: smax(f(p), -p[:, 2] - 0.02, 0.02)
    tears_ = [rip(0.20, 0.60, 0.26, 0.12, 2)]
    shirt = open_up(k, 'body', f, tears_, [-0.3, 0.42, 0.3], [0.45, 0.8, 0.8], 0.03, False, 90, 40)
    fr = lambda p: smax(shirt(p) - 0.022 * (crease((p[:, 1] + np.abs(p[:, 0]) * 0.5) * 38) - 0.35), -p[:, 2] - 0.02, 0.02)
    k.soft('body', fr, [-0.75, 0.38, -0.06], [0.75, 1.55, 0.78], frayed(lambda V: mix('#a89a88', '#fff6e6', step(0.45, 0.85, V[:, 1])[:, None]), tears_), 420, 50)
    coat_ = lambda p: f(p) - 0.035
    edge = lambda y: 0.17 + 0.20 * step(1.15, 0.75, y) + 0.16 * step(0.80, 0.50, y)
    gap = lambda p: np.where(p[:, 2] > -0.05, np.abs(p[:, 0]) - edge(p[:, 1]), 1)
    holes = [rip(1.12, 0.98, 0.26, 0.15, 1), rip(-1.25, 0.80, 0.30, 0.14, 2), rip(2.5, 1.12, 0.34, 0.17, 5)]
    torn_ = open_up(k, 'body', coat_, holes, [-0.86, 0.6, -0.8], [0.86, 1.34, 0.8], 0.05, want=380)
    k.soft('body', lambda p: smax(smax(torn_(p) - 0.022 * (crease((p[:, 1] + np.abs(p[:, 0]) * 0.7) * 36) - 0.35) * step(1.42, 1.25, p[:, 1]), -gap(p), 0.015), 0.50 - p[:, 1], 0.02), [-0.9, 0.46, -0.86], [0.9, 1.6, 0.86], frayed(V_, holes, 0.6), 900, 64)
    stitch(k, 'body', coat_, (-2.35, 0.72), (-2.75, 1.22), 6, 0.06, '#e9dfc4')
    flare = turned([0.22, 0.40, 0.60, 0.80], [0.80, 0.72, 0.66, 0.60], 0.90, 0.0)
    full0 = join(0.10, lambda p: f(p) - 0.055, flare)
    full = lambda p: full0(p) - 0.05 * (crease(np.arctan2(p[:, 0], p[:, 2]) * 9 + 1.2 * np.sin(p[:, 1] * 6)) - 0.3) * step(0.75, 0.3, p[:, 1])
    low = lambda a: 0.24 + 0.12 * np.clip(zig(a * 7 + 1), -0.5, 1) * (0.7 + 0.3 * np.sin(a * 3))
    open_ = lambda y: 0.75 + 0.35 * step(0.58, 0.28, y)
    skirt(k, 'body', full, open_, 0.66, low, 0.022, lambda V: mix(V_, '#2a1830', step(0.50, 0.22, V[:, 1])[:, None]), 42, 3)
    for g in (1, -1):
        # lapels, gold on the edges, buttons that hold on for dear life
        k.strip('body', coat_, [[g * 0.46, 1.44, 0.05], [g * 0.50, 1.30, 0.095], [g * 0.44, 1.12, 0.09], [g * 0.44, 0.94, 0.035]], 0.026, '#8a4a90', 8)
        k.strip('body', coat_, [[g * 0.45, 0.93, 0.016], [g * 0.60, 0.75, 0.016], [g * 0.85, 0.53, 0.016]], 0.016, G, 7)
    for y in (0.60, 0.76, 0.92):
        k.dot('body', f, 0.0, y, 0.045, G, 0.7, 0.03)
    k.strip('body', f, [[-0.40, 1.0, 0.008], [0, 0.985, 0.008], [0.40, 1.0, 0.008]], 0.008, '#d9cbb4', 5)
    # sash from shoulder to hip, with a rosette
    sash = lambda p: f(p) - 0.052
    k.strip('body', sash, [[-0.75, 1.40, 0.075], [-0.38, 1.22, 0.085], [0.02, 1.0, 0.09], [0.45, 0.78, 0.085], [0.80, 0.62, 0.075]], 0.020, '#d8432f', 14)
    for q in (1, -1):
        k.strip('body', lambda p: f(p) - 0.074, [[-0.75, 1.40 + q * 0.055, 0.010], [-0.38, 1.22 + q * 0.06, 0.010], [0.02, 1.0 + q * 0.068, 0.010], [0.45, 0.78 + q * 0.066, 0.010], [0.85, 0.60 + q * 0.06, 0.010]], 0.010, '#ffe08a', 12)
    p, R = k.spot(sash, 0.72, 0.655, 0.03)
    Q = R @ rot(PI / 2)
    for a, L, c in ((0.28, 0.42, '#d8432f'), (-0.22, 0.34, '#b8342a'), (0.02, 0.27, '#ffe27a')):  # ends in shreds
        def end(u, v, a=a, L=L):
            w = (u % 1) * 2
            s_ = np.where(w <= 1, w, 2 - w)
            q = np.stack([(s_ - 0.5) * (0.10 + 0.05 * v), -v * (L + 0.07 * zig(s_ * 12.6)), np.where(w <= 1, 1, -1) * 0.009 + 0.03 * np.sin(v * 7 + a * 9)], -1)
            return q @ (R @ rot(0, 0, a)).T + p
        k.grid('body', end, 14, 4, c, True)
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
            k.spin('body', [[0.058, -0.015], [0.066, 0.01], [0.045, 0.026], [0, 0.03]], G, q + n * 0.028, 9, R=facing(n) @ rot(PI / 2), bevel=0)
        else:
            k.ball('body', q + n * 0.028, 0.030, '#ffe08a', None, 0.5)
    p, R = k.spot(sash, 0, 0.94, 0.035)
    k.spin('body', [[0, -0.02], [0.115, -0.02], [0.135, 0.005], [0.115, 0.03], [0.09, 0.02], [0, 0.026]], G, p, 24, R=R @ rot(PI / 2), bevel=0)
    k.star('body', p + R @ A([0, 0, 0.022]), 0.085, 0.028, '#fffbe4', R)
    # a ruff in curls, like a judge, crushed and grey
    ruff = lambda p: np.hypot(np.hypot(p[:, 0], (p[:, 2] - 0.09) / 0.92) - 0.355, (p[:, 1] - 1.52 + 0.16 * p[:, 2]) * 1.25) - 0.085 - 0.085 * (crease(np.arctan2(p[:, 0], p[:, 2]) * 13 + p[:, 1] * 9) - 0.35)
    k.soft('body', ruff, [-0.54, 1.34, -0.42], [0.54, 1.72, 0.60], lambda V: mix('#8f8478', '#fff8ea', step(1.40, 1.58, V[:, 1])[:, None]), 480, 58)
    rags(k, V_, 0.205, 0.175, 0.185, 0.05, {'L': 0.06}, 'R', 1.25)
    for kk, g in SIDES:
        T = k.arms[kk][0] + [0, 0.235, 0]
        R = rot(0, 0, g * -0.2)
        k.spin('arm' + kk, [[0.29, -0.03], [0.30, 0.0], [0.16, 0.055], [0, 0.065]], rusty('#e0a62a', 3, 0.7), T, 14, R=R, bevel=0)
        shell(k, 'arm' + kk, [[0.27, -0.01], [0.315, -0.10], [0.24, -0.08]], 48, lambda V, T=T: mix('#6f4a1c', '#d9b04a', step(-0.17, -0.05, V[:, 1] - T[1])[:, None]), 0.09, 8, T, R)
    for kk, g in SIDES:
        T = k.arms[kk][0] + [0, 0.23, 0]
        for x, z in ((0.17, 0.10), (0.20, -0.08), (0.03, -0.17), (0.02, 0.19)):
            spike(k, 'arm' + kk, T + [g * x, 0, z], T + [g * x * 1.7, 0.17, z * 1.7], 0.042, '#f0c040')
    # wig, moustache, eyeglass
    for g in (1, -1):
        rolls = [cone(k.U(g * 0.88, y, -0.10 - 0.08 * i), k.U(g * 1.06, y - 0.02, 0.06 - 0.08 * i), h * r, h * r) for i, (y, r) in enumerate(((0.18, 0.22), (-0.14, 0.23), (-0.46, 0.21)))]
        q = join(0.02, *rolls)
        k.soft('head', q, k.U(min(g * 0.6, g * 1.35), -0.75, -0.6), k.U(max(g * 0.6, g * 1.35), 0.45, 0.4), '#f4f2ff', 220, 40)
        beard(k, 'head', [[[g * 0.04, -0.26, 1.14, 0.12], [g * 0.30, -0.30, 1.13, 0.18], [g * 0.62, -0.42, 1.0, 0.14], [g * 0.90, -0.40, 0.88, 0.09], [g * 1.06, -0.18, 0.84, 0.02]]], '#ffffff', '#e2deef', 200, 0.04, 50, 0.007)
    at, R = k.U(0.40, 0.13, 1.06), rot(0, 0.2, 0)
    k.ring('head', at, 0.150, 0.020, G, R)
    for q in ([(-0.12, 0.08), (-0.03, 0.04), (0.0, -0.05), (0.09, -0.11)], [(-0.03, 0.04), (0.05, 0.13)]):
        wire(k, 'head', [[*(at + R @ A([x, y, 0.004])), 0.007] for x, y in q], '#e8f4ff')
    k.tube('head', [[*(at + R @ A([0.14, -0.06, 0])), 0.010], [*k.U(0.86, -0.35, 0.86), 0.010], [*k.U(0.80, -0.78, 0.80), 0.010], [*k.U(0.62, -1.02, 0.86), 0.010]], G, 1, 4)
    n0 = len(k.S)
    w = tophat(k, 0.36, 0.78, 0.405, 0.52, lambda V: np.where((V[:, 1:2] > C[1] + 0.8) & (np.linalg.norm(V - top_, axis=1) < 0.40)[:, None], rgb('#2a1830'), mix('#a87420', '#f2b92c', step(0.3, 0.75, (V[:, 1] - C[1]))[:, None])), V_, 0.68, '#c9942a', (-0.07, -0.06), -0.16, 0.10, 0.06, 26, 0.15)
    top_ = w(A([[0, 0.79, 0]]))[0]
    H = C + [0, 0.36, 0]
    battered(k, k.S[n0:], [[H[0] + 0.33, H[1] + 0.46, 0.38, 0.20, -0.10, -0.02, -0.12], [H[0] - 0.50, H[1] + 0.34, 0.10, 0.17, 0.12, 0, 0], [H[0] + 0.1, H[1] + 0.45, -0.42, 0.2, 0, 0, 0.14], [H[0] + 0.68, H[1], 0.28, 0.17, -0.14, 0.02, -0.05], [H[0] - 0.52, H[1], -0.42, 0.15, 0.10, 0.10, 0.08]])
    # the lid has come loose and bites
    lid_ = rot(-1.12, 0, -0.16)
    T = w(A([[0, 0.79, -0.50]]))[0]
    shell(k, 'head', [[0, 0.05], [0.44, 0.045], [0.52, 0.01], [0.44, -0.02], [0, -0.02]], 28, lambda V: mix('#8a5a1c', '#e0a62a', step(-0.01, 0.03, ((V - T) @ lid_)[:, 1])[:, None]), 0.0, 7, T + lid_ @ A([0, 0.0, 0.50]), lid_, notch=0.12)
    for m in (1.0, 0.95):  # torn felt stands up along the edge like teeth
        k.grid('head', lambda u, v, m=m: w((np.stack([np.sin(u * 2 * PI) * 0.51 * m, 0.75 + v * (0.10 + (0.15 + 0.05 * np.sin(u * 13)) * np.clip(zig(u * 2 * PI * 8), 0, 1)), np.cos(u * 2 * PI) * 0.51 * m], -1)).reshape(-1, 3)).reshape(*np.shape(u), 3), 48, 1, '#f2b92c' if m == 1 else '#7a4a1c', True, (lambda P: P.reshape(-1, 3).mean(0)) if m == 1 else (lambda P: P.reshape(-1, 3).mean(0) + (P - P.reshape(-1, 3).mean(0)) * 2))
    for y, a in ((0.30, -0.42), (0.38, -0.40), (0.46, -0.42), (0.54, -0.39)):  # sewn up
        q = w(A([[math.sin(a + t) * 0.445, y + t * 0.1, math.cos(a + t) * 0.445] for t in (-0.10, 0, 0.10)]))
        wire(k, 'head', [[*q[0], 0.014], [*(q[1] + [0, 0, 0.018]), 0.015], [*q[2], 0.014]], INK)
    q = w(A([[0.0, 0.095, 0.44]]))[0]
    k.spin('head', [[0.0, 0.0], [0.075, 0.0], [0.08, 0.02], [0.05, 0.05], [0, 0.056]], '#e8432f', q, 12, R=rot(PI / 2 - 0.1), bevel=0)
    # the seal of the town
    x, y = k.arms['R'][1][0], k.wy - 0.14
    k.spin('foreR', [[0, -0.14], [0.08, -0.12], [0.125, -0.06], [0.115, 0.01], [0.07, 0.06], [0.062, 0.18], [0.075, 0.34], [0.13, 0.44], [0.24, 0.49], [0.25, 0.50]], '#a8703c', [x, y, 0], 20, R=rot(PI / 2), bevel=0)
    k.spin('foreR', [[0.0, 0.48], [0.32, 0.48], [0.35, 0.51], [0.35, 0.60], [0.33, 0.63], [0, 0.63]], '#8a5630', [x, y, 0], 18, R=rot(PI / 2), bevel=0)
    for i in range(9):  # iron teeth round the seal
        a = i * 2 * PI / 9
        spike(k, 'foreR', [x + math.sin(a) * 0.32, y + math.cos(a) * 0.32, 0.55], [x + math.sin(a) * 0.49, y + math.cos(a) * 0.49, 0.60], 0.055, '#8a94a6')
    k.spin('foreR', [[0.30, 0.62], [0.345, 0.625], [0.355, 0.65], [0.335, 0.685], [0.29, 0.69], [0.28, 0.665], [0, 0.665]], rusty('#e8432f', 2, 0.6), [x, y, 0], 26, R=rot(PI / 2), bevel=0)
    k.star('foreR', [x, y, 0.655], 0.21, 0.04, '#fff6e6')
    aged(k, old, 4, 0.28, 0.10, (INK,))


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
    **{n: dict(most=8150) for n in ('mayor', 'gong', 'purl', 'suds')}, queen=dict(most=7800, least=0.68), professor=dict(most=7850, least=0.62),
    foreman=dict(most=8150, least=0.45, lean=0.13, headSize=0.82, arm=1.08, nose='hook'),
    tyreking=dict(most=7450, least=0.45, lean=0.12, headSize=0.84, arm=1.1, leg=1.18, nose='hole'),
    frost=dict(most=8150, least=0.45, lean=0.13, headSize=0.86, arm=1.1, glow='#8fe8ff', pupil='#2f6fd6'),
    ringmaster=dict(most=8150, least=0.45, lean=0.07, headSize=0.8, leg=1.2, arm=1.14, gaunt=1.0, nose='hook'),
    dj=dict(most=8150, least=0.45, lean=0.12, headSize=0.84, arm=1.12, leg=1.18, gaunt=0.9, nose='hole'),
    captain=dict(most=8150, least=0.45, lean=0.13, headSize=0.83, arm=1.1, nose='hook'))
BOSSES = dict(foreman=foreman, tyreking=tyreking, frost=frost, ringmaster=ringmaster, dj=dj, captain=captain, queen=queen, professor=professor,
              gong=gong, purl=purl, suds=suds, mayor=mayor)
