# Old Slobber: what lives under the street. Half toad, half swamp, all mouth. It wears its own drain like a shell and a traffic cone like a crown.
from figure import *
from figs._f import *

SKIN, CREAM, SLIME, IRON, RUST, CONE, TONGUE, WEB = '#8f5cf0', '#ffe39a', '#b4f522', '#56607e', '#d9753a', '#ff7a1a', '#ff5c9a', '#ff9a6a'


def drip(f, joint, at, long, r=0.03, col=SLIME):
    """A string of slime with a drop at its end."""
    x, y, z = at
    f.hard(joint, lambda D: pipe([[x, y + 0.03, z, r * 1.2], [x, y - long * 0.45, z, r * 0.45], [x, y - long * 0.8, z, r], [x, y - long, z, r * 0.6]], 5), paint(col, ('#eaff9a', low(y - long, y - long * 0.6))))


def make():
    f = cheap(Fig('slobber', 8150, seed=9), 6)
    f.bones(hip=0.52, knee=0.28, legx=0.46, chest=1.02, neck=(1.08, 0.05), armx=0.88, elbow=0.66, armz=0.22, jaw=(1.16, 0.12), elbowx=0.95)
    f.joint('tongue', 'jaw', [0, 1.05, 0.72])
    wart = lambda c, spots: paint(c, *[('#c7f04a', near(s[:3], s[3] * 1.5, 0.5)) for s in spots])
    # ---- a sack of a body
    spots = [[0.62, 1.2, -0.02, 0.1], [-0.7, 1.12, -0.12, 0.12], [0.84, 0.8, -0.2, 0.09], [-0.82, 0.68, -0.05, 0.09], [0.72, 0.55, 0.2, 0.08]]
    raw = join(0.14, ell([0, 0.82, -0.08], [0.82, 0.5, 0.6]), ell([0, 0.62, 0.22], [0.64, 0.36, 0.42]), *[ell([g * 0.8, 1.02, 0.16], [0.24, 0.26, 0.26]) for g in (1, -1)], ell([0, 1.12, -0.24], [0.58, 0.3, 0.42]))
    raw = lumps(raw, spots)
    fold = lambda p: crease(p[:, 1] * 38 + np.abs(p[:, 0]) * 7) * step(0.25, 0.45, p[:, 2]) * (1 - step(0.4, 0.62, np.abs(p[:, 0])))
    body = lambda p: above(raw, 0.24, 0.05)(p) + 0.02 * fold(p)
    belly = lambda V: step(0.12, 0.32, V[:, 2] - np.abs(V[:, 0]) * 0.35) * (1 - step(0.9, 1.05, V[:, 1]))
    f.soft('body', body, wart(paint(skinned(SKIN, 3), (rgb(SKIN) * 0.55, low(0.3, 0.6)), (CREAM, belly), ('#d99a5a', lambda V: 0.7 * belly(V) * step(0.6, 0.95, fold(V)))), spots), 900)
    # ---- the drain on its back: slime comes up between the bars
    M, O = spin(-0.86, 0, 0), A([0, 1.16, -0.42])  # its own y looks up and back
    on = lambda x, y, z: O + M @ A([x, y, z], float)
    dome = ell(on(0, -0.07, 0), [0.6, 0.27, 0.58], M)
    f.soft('body', lambda p: dome(p) - 0.03 * np.sin(p[:, 0] * 13 + 1) * np.sin(p[:, 1] * 12) * np.sin(p[:, 2] * 11 + 2), paint(SLIME, ('#5fae1a', blots(2, 9, 0.8)), ('#efff9a', high(1.45, 1.7))), 260)
    f.ring('body', on(0, 0.02, 0), 0.6, 0.075, paint(IRON, ('#7f8bab', high(1.2, 1.6)), (RUST, blots(3, 8, 0.8))), rx=-0.86)
    for x in (-0.4, -0.2, 0.0, 0.2, 0.4):  # bent bars
        e = math.sqrt(0.58 ** 2 - x * x)
        P = [[*on(x * (1 + 0.1 * (1 - abs(s))), 0.03 + 0.19 * (1 - s * s) * (1 - abs(x)), e * s), 0.048] for s in (-1, -0.5, 0, 0.5, 1)]
        f.hard('body', lambda D, P=P: pipe(P, 5), paint(IRON, (RUST, blots(5 + x * 4, 9, 0.9)), ('#8793b5', high(1.4, 1.7))))
    P = [[*on(0.58 * s, 0.05 + 0.19 * (1 - s * s), 0.0), 0.05] for s in (-1, -0.5, 0, 0.5, 1)]
    f.hard('body', lambda D, P=P: pipe(P, 5), paint(IRON, ('#8793b5', high(1.4, 1.7))))
    for i in range(6):  # bolts
        a = i / 6 * 2 * math.pi + 0.5
        f.ball('body', on(0.6 * math.sin(a), 0.085, 0.6 * math.cos(a)), 0.05, '#ffc83d', (1, 0.8, 1))
    # pipes that broke off with it
    def tap(pts, r, c, d, drips):
        f.hard('body', lambda D: pipe([[*p, r] for p in pts], 8), paint(c, (rgb(c) * 0.7, blots(3, 9))))
        d = unit(A(d, float))
        R = spin(math.asin(np.clip(d[2], -1, 1)), 0, 0) if abs(d[0]) < 0.01 else spin(0, 0, -math.atan2(d[0], d[1])) @ spin(math.asin(np.clip(d[2], -1, 1)), 0, 0)
        def rim(D):
            V, N, T = B.lathe([[r * 0.98, -0.06], [r * 1.38, -0.05], [r * 1.38, 0.05], [r * 0.95, 0.055], [r * 0.85, 0.04], [r * 0.55, r * 0.75], [0, r * 0.95]], D * 0.75, None)[:3]
            return V @ R.T + A(pts[-1]) + d * 0.03, N @ R.T, T
        end = A(pts[-1]) + d * 0.03
        f.hard('body', rim, paint(mix(c, '#ffffff', 0.18), (SLIME, lambda V: 1 - step(r * 1.0, r * 1.12, np.linalg.norm(V - end, axis=1)))))
        for v, L in drips:
            drip(f, 'body', end + A(v), L, 0.035)
    tap([on(0.42, 0.0, -0.2), on(0.52, 0.32, -0.14), [0.72, 1.72, -0.5], [0.86, 1.86, -0.34]], 0.105, RUST, [0.55, 0.35, 0.75], [([0.04, -0.12, 0.05], 0.22)])
    tap([on(-0.36, 0.0, -0.28), on(-0.42, 0.4, -0.3), [-0.5, 1.88, -0.62], [-0.52, 2.06, -0.62]], 0.125, '#2fa9b8', [-0.1, 1, 0.1], [([-0.17, -0.02, 0.06], 0.3), ([0.08, -0.02, 0.17], 0.2)])
    tap([on(0.0, 0.0, 0.3), on(0.02, 0.24, 0.42), [0.05, 0.98, -1.12]], 0.095, IRON, [0.03, -0.25, -1], [([0, -0.1, -0.05], 0.24)])
    # ---- legs like tree stumps, feet like flippers
    for k, g in KIDS:
        x = g * 0.46
        up = join(0.05, cone([x, 0.54, -0.02], [x, 0.28, 0.0], 0.27, 0.2), ell([x + g * 0.08, 0.46, 0.06], [0.26, 0.2, 0.28]))
        f.soft('leg' + k, up, wart(skinned(SKIN, 2 + g), [[x + g * 0.3, 0.52, 0.16, 0.06]]), 220, tag='limb')
        sh = join(0.05, cone([x, 0.28, 0], [x + g * 0.02, 0.1, 0.0], 0.185, 0.16))
        f.soft('shin' + k, webbed(f, 'shin' + k, sh, [x + g * 0.02, 0.09, 0.05], [g * 0.3, 0, 1], [1, 0, -g * 0.3], 0.46, 0.75, 3, 0.062, low_=0.035, drop=-0.045), foot_paint(x), 520, res=0.015, tag='limb')
    # ---- arms and hands
    for k, g in KIDS:
        (x, y, z), (ex, ey, _) = f.at('arm' + k), f.at('fore' + k)
        f.soft('arm' + k, join(0.05, cone([x, y, z], [ex, ey, z], 0.2, 0.15), ell([x + g * 0.05, y - 0.04, z], [0.23, 0.24, 0.24])), wart(skinned(SKIN, 6 + g), [[x + g * 0.24, y + 0.06, z + 0.08, 0.07]]), 230, tag='limb', calm=([ex, ey, z], 0.27))
        fore = join(0.05, cone([ex, ey, z], [ex + g * 0.02, 0.44, z + 0.02], 0.155, 0.13), ell([ex + g * 0.04, ey - 0.08, z], [0.18, 0.16, 0.19]))
        d = unit(A([g * 0.62, 0, 0.78]))  # the hands spread out so that you see the webs from above when it reaches for you
        f.soft('fore' + k, webbed(f, 'fore' + k, fore, [ex + g * 0.02, 0.41, z + 0.03], [0, -1, 0], d, 0.36, 0.9, 4, 0.05, low_=0.04), hand_paint(z), 700, res=0.015, tag='limb', calm=([ex, ey, z], 0.27))
        f.ring('fore' + k, [ex + g * 0.01, 0.5, z + 0.01], 0.155, 0.04, SLIME if g > 0 else IRON)
        if g > 0:
            drip(f, 'fore' + k, [ex + 0.13, 0.45, z + 0.1], 0.2)
    # ---- the head: mostly a mouth
    curve = lambda x: 1.2 - 0.05 * np.cos(np.clip(np.abs(x) / 0.8, 0, 1) * math.pi) + 0.12 * (np.abs(x) / 0.8) ** 4  # corners up: it is happy to see you
    hs = [[0.62, 1.5, 0.52, 0.075], [-0.56, 1.52, 0.4, 0.09], [0.76, 1.4, 0.3, 0.07], [-0.78, 1.36, 0.42, 0.065], [0.2, 1.5, 0.86, 0.05], [-0.3, 1.44, 0.9, 0.055]]
    skull = join(0.12, ell([0, 1.28, 0.36], [0.88, 0.37, 0.64]), *[ell([g * 0.42, 1.58, 0.56], [0.25, 0.24, 0.24]) for g in (1, -1)], ell([0, 1.42, 0.78], [0.3, 0.14, 0.2]))
    lip = path([[*(0.86 * math.sin(a), curve(0.86 * math.sin(a)) + 0.045, 0.36 + 0.63 * math.cos(a)), 0.06] for a in np.linspace(-1.6, 1.6, 13)])
    skull = join(0.05, lumps(skull, hs), lip)
    eyes = [(A([0.42, 1.62, 0.68]), 0.205), (A([-0.42, 1.61, 0.68]), 0.165)]
    head = lambda p: smax(skull(p), curve(p[:, 0]) - p[:, 1], 0.02)
    gum = ell([0, 1.16, 0.3], [0.76, 0.2, 0.58])
    head = cut(head, gum, 0.02)
    for c, r in eyes:
        head = cut(head, ell(c + [0, 0.0, 0.05], [r * 1.1, r * 1.0, r * 1.1]), 0.02)
    for g in (1, -1):
        head = cut(head, ell([g * 0.08, 1.46, 0.97], [0.035, 0.03, 0.06]), 0.02)
    dark = mix(SKIN, '#2b1040', 0.62)
    f.soft('head', head, wart(paint(skinned(SKIN, 5), (np.clip(rgb(SKIN) * 1.15 + 35, 0, 255), lambda V: 0.8 * (1 - step(0.0, 0.07, lip(V)))), *[(dark, lambda V, c=c, r=r: 1 - step(r * 1.05, r * 1.35, np.linalg.norm(V - c, axis=1))) for c, r in eyes],
                                        ('#4a1240', inside(lambda p: gum(p) - 0.012, 0.02)), (dark, near([0.08, 1.46, 0.97], 0.07)), (dark, near([-0.08, 1.46, 0.97], 0.07))), hs), 1300, res=0.018)
    for i, (c, r) in enumerate(eyes):
        s = 1 if i == 0 else -1
        look = unit(A([-0.2 * s, 0.12, 1.0]))
        f.hard('head', lambda D, c=c, r=r: move(B.ball(r, D), c), paint('#ffe92e', ('#ff9a1f', lambda V, c=c, r=r, look=look: 1 - step(0.45, 0.8, ((V - c) / r) @ look))))
        # the pupil is a slit that lies on its side
        u, v = unit(np.cross([0, 1, 0], look)), A([0, 1.0, 0])
        ring = [unit(look + u * a + v * b) * r * 1.03 + c for a, b in ((-0.68, 0.06), (-0.34, 0.3), (0.34, 0.3), (0.68, 0.06), (0.34, -0.17), (-0.34, -0.17))]
        f.hard('head', lambda D, c=c, r=r, look=look, ring=ring: B.face(A([c + look * r * 1.05, *ring]), A([look] * 7), A([(0, a + 1, (a + 1) % 6 + 1) for a in range(6)])[:, ::-1]), INK)
        f.hard('head', lambda D, c=c, r=r, look=look, s=s: (lambda m: m)(B.ball(r * 0.17, 0.6)) and move(B.ball(r * 0.17, 0.6), c + unit(look + [0.32, 0.38, 0]) * r * 0.98), '#ffffff')
        lid = lambda p, c=c, r=r, s=s: np.maximum(np.maximum(ell(c, r * 1.17)(p), -ell(c, r * 1.0)(p)), (c[1] + r * 0.56 + (p[:, 0] - c[0]) * s * 0.55 - p[:, 1]) * 0.85 + np.clip(p[:, 2] - c[2], 0, 1) * 0.1)
        f.soft('head', lid, paint(skinned(SKIN, 8), (rgb(SKIN) * 0.72, lambda V, c=c, r=r, s=s: 1 - step(0.02, 0.08, V[:, 1] - (c[1] + r * 0.56 + (V[:, 0] - c[0]) * s * 0.55)))), 130, res=0.014)
    for i, a in enumerate(np.linspace(-1.15, 1.15, 11)):  # needles above
        x, z = 0.8 * math.sin(a), 0.36 + 0.585 * math.cos(a)
        L = [0.12, 0.2, 0.1, 0.16, 0.11, 0.09, 0.13, 0.1, 0.19, 0.11, 0.15][i]
        y = float(curve(x)) + 0.03
        f.spike('head', [x, y, z], [x * 0.99, y - L, z + 0.01], 0.038 if L < 0.15 else 0.052, paint(BONE, ('#e0b05a', high(y - 0.06, y))))
    for a, L in ((-0.95, 0.3), (-0.42, 0.2), (0.62, 0.34), (1.25, 0.2)):
        drip(f, 'head', [0.875 * math.sin(a), float(curve(0.87 * math.sin(a))) + 0.02, 0.37 + 0.65 * math.cos(a)], L, 0.034)
    # ---- the jaw and the throat under it
    js = [[0.6, 1.02, 0.62, 0.07], [-0.66, 1.0, 0.5, 0.08]]
    pouch = ell([0, 0.86, 0.5], [0.58, 0.32, 0.42])
    chin = join(0.12, ell([0, 1.06, 0.34], [0.85, 0.27, 0.62]), pouch)
    under = path([[*(0.86 * math.sin(a), curve(0.86 * math.sin(a)) - 0.19, 0.35 + 0.63 * math.cos(a)), 0.06] for a in np.linspace(-1.45, 1.45, 13)])
    chin = join(0.05, lumps(chin, js), under)
    crinkle = lambda p: crease(p[:, 1] * 42 + (p[:, 0] ** 2) * 24) * (1 - step(0.98, 1.06, p[:, 1])) * (1 - step(0.42, 0.62, np.abs(p[:, 0])))
    basin = ell([0, 1.13, 0.32], [0.75, 0.19, 0.57])
    jaw = cut(lambda p: smax(chin(p) + 0.022 * crinkle(p), p[:, 1] - curve(p[:, 0]) + 0.145, 0.02), basin, 0.02)
    jaw = (lambda j: lambda p: smax(j(p), -0.02 - p[:, 2], 0.03))(jaw)
    cream = lambda V: (1 - step(0.98, 1.08, V[:, 1])) * (1 - step(0.5, 0.68, np.abs(V[:, 0]))) * step(0.3, 0.5, V[:, 2])
    f.soft('jaw', jaw, wart(paint(skinned(SKIN, 7), (np.clip(rgb(SKIN) * 1.15 + 35, 0, 255), lambda V: 0.8 * (1 - step(0.0, 0.07, under(V)))), (CREAM, cream), ('#e0a05a', lambda V: 0.75 * cream(V) * step(0.55, 0.95, crinkle(V))), ('#7a1f4a', inside(lambda p: basin(p) - 0.012, 0.02))), js), 900, res=0.018)
    for x, L, r in ((-0.62, 0.26, 0.07), (-0.36, 0.11, 0.045), (0.36, 0.12, 0.045), (0.6, 0.2, 0.065), (0.74, 0.1, 0.045)):
        a = math.asin(x / 0.84)
        y, z = float(curve(x)) - 0.19, 0.35 + 0.58 * math.cos(a)
        f.spike('jaw', [x, y, z], [x * 1.0, y + L + 0.03, z + 0.03], r, paint(BONE, ('#e0b05a', low(y + 0.03, y + 0.09))))
    for a, L in ((-0.62, 0.24), (0.95, 0.3)):
        drip(f, 'jaw', [0.9 * math.sin(a), float(curve(0.87 * math.sin(a))) - 0.2, 0.37 + 0.67 * math.cos(a)], L, 0.034)
    # ---- the tongue, rolled up at the end
    P = [[0, 1.0, 0.5, 0.05], [0, 1.05, 0.8, 0.055], [0, 1.08, 1.02, 0.055], [0, 0.99, 1.12, 0.055], [0, 0.78, 1.14, 0.055], [0, 0.6, 1.17, 0.053]]
    c0 = A([0.6, 1.31])  # y, z of the middle of the roll
    P += [[0, c0[0] - 0.14 * (1 - i * 0.075) * math.sin(i * 0.8), c0[1] - 0.14 * (1 - i * 0.075) * math.cos(i * 0.8), 0.05 - i * 0.002] for i in range(1, 10)]
    f.hard('tongue', lambda D: pipe(P, 8, (3.6, 1, 1)), paint(TONGUE, ('#c92f6e', lambda V: 0.9 * (1 - step(0.02, 0.06, np.abs(V[:, 0])))), (np.clip(rgb(TONGUE) * 1.1 + 25, 0, 255), near([0, 1.1, 1.05], 0.2))))
    for x, y, z, r in ((0.09, 0.93, 1.19, 0.035), (-0.1, 0.8, 1.2, 0.04), (0.07, 1.13, 0.95, 0.032)):
        f.ball('tongue', [x, y, z], r, SLIME, (1, 1, 0.5) if y < 1.1 else (1, 0.5, 1))
    drip(f, 'tongue', [0.1, 0.5, 1.3], 0.24, 0.035)
    # ---- the hat
    T = spin(-0.3, 0.2, -0.2)
    H = A([-0.03, 1.62, 0.3])
    hat = lambda v: H + T @ A(v, float)
    f.box('head', hat([0, 0.0, 0]), [0.46, 0.06, 0.46], '#e85f0c', rx=-0.3, ry=0.2, rz=-0.2)
    up = lambda V: ((V - H) @ T)[:, 1]
    for y0, y1, r0, r1, c in ((0.02, 0.15, 0.17, 0.142, CONE), (0.15, 0.28, 0.144, 0.112, '#fff8ea'), (0.28, 0.39, 0.113, 0.086, CONE), (0.39, 0.48, 0.087, 0.064, '#fff8ea'), (0.48, 0.6, 0.065, 0.04, CONE)):
        n = 10
        a = np.arange(n) / n * 2 * math.pi
        o = np.stack([np.cos(a), 0 * a, np.sin(a)], 1)
        def band(D, y0=y0, y1=y1, r0=r0, r1=r1):
            rows = [o * r0 + [0, y0, 0], o * r1 + [0, y1, 0]] + ([o * 0.0 + [0, y1 + 0.01, 0]] if y1 > 0.59 else [])
            nn = [o + [0, 0.22, 0], o + [0, 0.22, 0]] + ([o * 0 + [0, 1, 0]] if y1 > 0.59 else [])
            V, N, F = B.rings(A(rows), A(nn))
            return V @ T.T + H, N @ T.T, F
        f.hard('head', band, c)
    f.soft('head', join(0.03, ell(hat([0.05, 0.56, 0.02]), [0.075, 0.05, 0.075]), path([[*hat([0.06, 0.55, 0.04]), 0.04], [*hat([0.1, 0.4, 0.08]), 0.035], [*hat([0.12, 0.26, 0.09]), 0.045]])), SLIME, 90, res=0.014)
    return f


def webbed(f, joint, limb, at, way, side, long, wide, n, r, low_=0.0, drop=0.0):
    """A hand or a foot: n fingers with round tips from `at`, spread over `wide` radians to both sides, and skin between them. Remembers its tips for the paint."""
    at, way, side = A(at, float), unit(A(way, float)), unit(A(side, float))
    F, tips = [], []
    for i in range(n):
        a = wide * (2 * i / (n - 1) - 1)
        d = way * math.cos(a) + side * math.sin(a)
        L = long * (1 - 0.1 * abs(a))
        b, c = at + d * L * 0.6 + [0, drop * 0.4, 0], at + d * L + [0, drop, 0]
        c[1] = max(c[1], r * 1.1 + low_ * 0.6)
        tips.append(c)
        F.append(join(0.01, path([[*at, r * 1.2], [*b, r * 0.9], [*c, r * 0.8]]), ell(c, r * 1.3)))
    up = np.cross(way, side)
    def web(p):
        q = p - at - A([0, drop * 0.6, 0])
        u, v, w = q @ way, q @ side, q @ up
        a, d = np.arctan2(v, u), np.hypot(u, v)
        edge = long * (0.93 - 0.14 * np.abs(np.sin((a / wide + 1) / 2 * (n - 1) * math.pi)))
        return np.maximum(np.maximum(np.abs(w) - 0.02, d - edge), (np.abs(a) - wide) * d)
    palm = ell(at + way * long * 0.22, r * 1.9)
    out = join(0.03, limb, palm, *F)
    full = lambda p: np.minimum(out(p), web(p))
    f.web = getattr(f, 'web', {})
    WEBS[joint] = (tips, web, out, r)
    return above(full, 0.006 if low_ < 0.04 else 0.034)


WEBS = {}


def foot_paint(x):
    return _webpaint('shinL' if x > 0 else 'shinR')


def hand_paint(z):
    return _webpaint(None)


def _webpaint(joint):
    def col(V):
        tips, web, out, r = WEBS[joint or ('foreL' if V[:, 0].mean() > 0 else 'foreR')]
        c = skinned(SKIN, 4)(V)
        w = step(0.0, 0.01, out(V))[:, None]
        c = c + (rgb(WEB) - c) * w
        t = np.max([1 - step(r * 1.2, r * 1.7, np.linalg.norm(V - p, axis=1)) for p in tips], 0)[:, None]
        return c + (rgb('#c7f04a') - c) * t
    return col
