"""The trailer, made from the game's own models, animation, music and sounds.
python3 tools/trailer.py draw    draws every frame that is not there yet (WORK=folder, stops after STOP seconds and can be started again)
python3 tools/trailer.py join    puts the words and the sound on it and writes store/trailer_tall.mp4 (or trailer.mp4)
WIDE=1: 16:9 instead of 9:16. K=0.3: small and rough. EVERY=4: every 4th frame only. SHOTS=chase,tyres: only these. SHEET=1 with join: one picture with many frames.
24 frames a second. The boss song has 144 beats a minute: one beat is 10 frames, and every cut and every hit is on one.
Everything is in the game's directions: x right, y up, z towards the camera. This is staged, not gameplay, and the trailer says so."""
import json, math, os, random, subprocess, sys, time
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import store_art as A
from store_art import C, Matrix, V3, rad, root, turn
import bpy
WIDE, K = os.environ.get('WIDE') == '1', float(os.environ.get('K', 1))
EVERY, STOP = int(os.environ.get('EVERY', 1)), float(os.environ.get('STOP', 1e9))
NAME = 'trailer' if WIDE else 'trailer_tall'
WORK = os.environ.get('WORK', '/tmp/trailer')
SIZE = (1920, 1080) if WIDE else (1080, 1920)
RAW = tuple(int(x * 0.5 * K) for x in SIZE)  # drawn at half the size, then made bigger
FPS, SPP, BEAT = 24, int(os.environ.get('SPP', 4)), 10
T, S3 = Matrix.Translation, lambda s: Matrix.Scale(s, 4)
ease = lambda u: (lambda v: v * v * (3 - 2 * v))(min(1, max(0, u)))
mix = lambda a, b, u: a + (b - a) * u
mixv = lambda a, b, u: tuple(mix(p, q, u) for p, q in zip(a, b))


class Show(A.Stage):
    """A stage that is drawn again for every frame: put() takes the same objects out of a box, so Cycles keeps them in memory"""
    def __init__(s, *a, **k):
        s.box, s.used, s.live, s.skip = {}, {}, False, None
        super().__init__(SIZE[0], SIZE[1], *a, **k)

    def put(s, mesh, m, mat, shadow=True):
        if not s.live:
            return super().put(mesh, m, mat, shadow)
        key = (mesh.name, mat.name, shadow)
        n = s.used[key] = s.used.get(key, 0) + 1
        have = s.box.setdefault(key, [])
        if len(have) < n:
            have.append(super().put(mesh, m, mat, shadow))
        else:
            have[n - 1].matrix_world = C @ m
        return have[n - 1]

    def add(s, name, at=(0, 0, 0), *a, **k):
        if s.skip and not s.live and s.skip(name, at):
            return
        return super().add(name, at, *a, **k)

    def begin(s):
        s.live, s.used = True, {}

    def end(s):
        for key, have in s.box.items():
            for o in have[s.used.get(key, 0):]:
                o.matrix_world = T(V3((0, 0, -60))) @ S3(0.001)

    def sun(s, x=0, y=24, z=-210, size=72, col='ffe08a', halo='ffb45e'):  # one disc with a soft edge (the one in store_art is 14 discs, slow to draw)
        m = bpy.data.materials.new('sun')
        m.use_nodes = True
        t, L = m.node_tree, m.node_tree.links
        N = lambda k: t.nodes.new('ShaderNode' + k)
        tc, ln, ramp, em, see, mx = N('TexCoord'), N('VectorMath'), N('ValToRGB'), N('Emission'), N('BsdfTransparent'), N('MixShader')
        ln.operation = 'LENGTH'
        L.new(tc.outputs['Object'], ln.inputs[0]), L.new(ln.outputs['Value'], ramp.inputs[0])
        e = ramp.color_ramp.elements
        e[0].position, e[0].color, e[1].position, e[1].color = 0.25, (*A.hx(col), 1), 0.262, (*A.hx(halo), 0.75)
        q = e.new(0.5)
        q.color = (*A.hx(halo), 0)
        L.new(ramp.outputs[0], em.inputs[0]), L.new(ramp.outputs[1], mx.inputs[0]), L.new(see.outputs[0], mx.inputs[1]), L.new(em.outputs[0], mx.inputs[2])
        L.new(mx.outputs[0], t.nodes['Material Output'].inputs[0])
        bpy.ops.mesh.primitive_circle_add(vertices=64, radius=0.5, fill_type='NGON')
        o = bpy.context.object
        o.data.materials.append(m)
        o.matrix_world = C @ T(V3((x, y, z))) @ Matrix.Diagonal((size * 2, size * 2, 1, 1))
        o.visible_diffuse = o.visible_glossy = o.visible_shadow = False

    def ring(s, at, r, col, thick=0.25, glow=2.5, fill=None):  # thick is a share here, so one mesh does for all sizes
        key = ('ring', thick)
        if key not in s.meshes:
            bpy.ops.mesh.primitive_torus_add(major_radius=1, minor_radius=thick / 4, major_segments=64, minor_segments=8)
            o = bpy.context.object
            s.meshes[key] = o.data
            bpy.data.objects.remove(o)
        s.put(s.meshes[key], T(V3(at)) @ Matrix.Rotation(rad(90), 4, 'X') @ Matrix.Diagonal((r, r, 1, 1)), s.mat(col, glow=glow), False)
        if fill:
            s.shape('rod', T(V3(at)), (r * 2, 0.05, r * 2), col, clear=fill, glow=0.6)

    # ---------- things that move. age: frames since it began ----------
    def bang(s, at, age, size=1, seed=1, cols=('fff6c8', 'ffc62e', 'ff7a2e'), smoke='ffd9c0', bits=12, star=16, slow=1):
        if age < 0 or age > 26 * slow:
            return
        rng, at, t, age = random.Random(seed), V3(at), age / FPS, age / slow
        way = lambda: V3((rng.gauss(0, 1), rng.gauss(0.35, 1), rng.gauss(0, 1))).normalized()
        big = math.sin(min(1, (age + 2.5) / 9) * math.pi)
        for k, c, g in ((2.5, cols[2], 1.8), (1.8, cols[1], 2.4), (1.1, cols[0], 4)):
            for i in range(star):
                d, q = way(), rng.uniform(0.8, 1.25)
                if big > 0.03:
                    s.cone(at, at + d * size * k * q * big, c, 0.26 * size * big, g)
        grow, gone = 1 - math.exp(-age / 3), 1 - ease((age - 9) / 15)
        for i in range((12 if size < 3 else 34) if smoke else 0):  # a big bang has more smoke, not bigger balls
            d, r = way(), rng.uniform(0.8, 1.5) * min(size, 1.7) * (0.4 + 0.6 * grow) * gone
            if age > 1 and r > 0.03:
                s.shape('ball', T(at + d * size * rng.uniform(0.9, 2.2) * grow + V3((0, t * 1.5, 0))), (r, r, r), smoke, rough=1, glow=0.3)
        for i in range(bits):
            d, v, w = way(), rng.uniform(9, 17) * size ** 0.5, [rng.uniform(-900, 900) for _ in range(3)]
            p, c = at + d * v * t + V3((0, 6 * t - 21 * t * t, 0)), rng.choice(cols[1:] + ('6a5c86',))
            if p.y > -0.3:
                s.shape('box', T(p) @ turn(*(x * t for x in w)) @ S3(size ** 0.5), (0.34,) * 3, c, bevel=0.05, glow=0.9)

    def cone(s, a, b, col, r, glow):
        a, b = V3(a), V3(b)
        q = (b - a).to_track_quat('Y', 'Z').to_matrix().to_4x4()
        s.shape('tip', T((a + b) / 2) @ q, (r * 2, (b - a).length, r * 2), col, glow=glow)

    def wave(s, at, age, far=9, cols=('fff0c8', 'ffb45a'), len=12):  # a ring that runs over the street
        for i, c in enumerate(cols):
            u = (age - i * 2) / len
            if 0 <= u < 1:
                s.ring((at[0], 0.1, at[2]), 1 + far * (1 - (1 - u) ** 2), c, 0.16 if u < 0.6 else 0.08, 2.4)

    def dust(s, at, age, size=1, seed=3, col='f2dfd2'):
        rng = random.Random(seed)
        for i in range(13):
            a, r = rng.uniform(0, 6.28), rng.uniform(0.45, 0.95) * size * math.sin(min(1, max(0, (age + 2) / 17)) * math.pi)
            far = size * (1.2 + 3.2 * (1 - math.exp(-age / 4))) * rng.uniform(0.7, 1.2)
            if age >= 0 and r > 0.05:
                s.shape('ball', T(V3((at[0] + math.cos(a) * far, 0.3 * size + age * 0.03, at[2] + math.sin(a) * far))), (r * 1.3, r, r * 1.3), col, rough=1, glow=0.35)

    def shot(s, a, b, age, col='fff0a0'):  # a nail on its way from a to b in 4 frames
        if 0 <= age < 4:
            p, d = V3(a).lerp(V3(b), (age + 0.5) / 4), (V3(b) - V3(a)).normalized()
            s.streak(p - d * 1.3, p + d * 1.3, col, 0.15, 5)
        if 0 <= age < 2:
            s.bang(a, 2 + age, 0.3, 2, smoke=None, bits=0, star=7)

    def fly(s, kind, at, age, v, spin, size=1, pose=None):  # blown into the air
        t = age / FPS
        p = V3(at) + V3(v) * t + V3((0, -19 * t * t, 0))
        if p.y > -6:
            s.add(kind, base=T(p + V3((0, 2.5, 0))) @ turn(*(x * t for x in spin)) @ T(V3((0, -2.5, 0))) @ S3(size), pose=pose or A.FLY)


# ---------- the player ----------
HERO = dict(vest='ffb52e')
MATES = (dict(skin='8a5536', shirt='22a7a0', sleeve='22a7a0', legs='463a72', hair='2a1a22', hat='hatpropeller', long=True, belt=False),
    dict(skin='ffd9b8', shirt='8a5be0', sleeve='ffd23e', legs='3a3350', hair='e8813a', hat='hatbananas', long=True, belt=False),
    dict(skin='c98a5e', shirt='ff6f5a', sleeve='fff4e2', legs='2f7a52', hair='3a2420', hat='hatcone', belt=False))
def run(ph, k=1, lean=14, arms=True):
    """One moment of running. ph: two steps are one round (2 pi). k: 1 runs, 0.4 walks. Limbs hang down at 0, minus is forwards"""
    sn, cs = math.sin(ph), math.cos(ph)
    P = {'body': (lean * k + 2 * math.cos(2 * ph), 9 * k * sn, 2.5 * k * cs), 'head': (-lean * k * 0.8 - 2.5 * math.cos(2 * ph - 0.6), -7 * k * sn, 0),
        'legL': (-12 * k - 52 * k * sn, 0, 0), 'legR': (-12 * k + 52 * k * sn, 0, 0), 'shinL': (10 * k + 80 * k * max(0, cs) ** 1.3, 0, 0), 'shinR': (10 * k + 80 * k * max(0, -cs) ** 1.3, 0, 0)}
    if arms:
        P.update(armL=(8 * k + 58 * k * sn, 0, 8), foreL=(-22 - 62 * k, 0, 0), armR=(8 * k - 58 * k * sn, 0, -8), foreR=(-22 - 62 * k, 0, 0))
    return P, 0.42 * k * abs(sn)
STEP = math.pi / 5  # running: two steps for every beat
def kid(s, at, ry, ph, k=1, size=1.05, look=None, lean=14, up=None, gun=None, pose=None, y=0, **who):
    """up: that arm holds the nail gun to the sky. gun: the right arm aims straight ahead, 0 to 1: how hard it kicks"""
    P, bob = run(ph, k, lean)
    item = {}
    if up:
        P['arm' + up], P['fore' + up], item = (-158 + 8 * math.sin(2 * ph), -14 if up == 'R' else 14, 0), (-12, 0, 0), {up: ('nail', 0.9)}
    if gun is not None:
        kick = gun
        P['armR'], P['foreR'], item = (-92 - P['body'][0] - 16 * kick, -P['body'][1], 0), (-4 * kick, 0, 0), {'R': ('nail', 1.05)}
    for j, v in (pose or {}).items():
        P[j] = v
    if look:
        P['head'] = tuple(a + b for a, b in zip(P['head'], look))
    return s.kid((at[0], bob * size + y, at[2]), ry, size, P, item=item, **who)


# ---------- the cast: played by the game's own Animate.luau ----------
MOB = ['cook', 'runner2', 'gran', 'courier', 'walker2', 'mutt', 'gobbler', 'walker3', 'nurse', 'spitter', 'runner3', 'lid', 'walker4', 'coach']
def way(points):  # where somebody is in each frame, and where the nose points
    out = []
    for i, (x, z) in enumerate(points):
        a, b = points[max(0, i - 1)], points[min(len(points) - 1, i + 1)]
        out.append([x, z, math.atan2(b[0] - a[0], b[1] - a[1]) if (a != b) else (out[-1][2] if out else 0)])
    return out
still = lambda n, x, z, ry=0: [[x, z, rad(ry)]] * n
def ahead(n, x, z, v, sway=0, seed=0):  # towards the camera, v studs a second
    return way([(x + sway * math.sin(i / 11 + seed), z + v * i / FPS) for i in range(n)])
def play(name, cast):
    for i, a in enumerate(cast):
        a.update(fps=FPS, size=a.get('size', 1), id=a.get('id', i * 3 + 1))
    a, b = f'{WORK}/{name}.in.json', f'{WORK}/{name}.out.json'
    json.dump(cast, open(a, 'w'))
    subprocess.run(['lune', 'run', 'tools/trailer', a, b], cwd=HERE + '/..', check=True)
    got = json.load(open(b))
    for a in cast:
        g = got[a['key']]
        g['kind'], g['size'], g['at'] = a['kind'], a['size'], [T(-V3(p)) for p in g['at']]
    return got
def act(s, g, f, base=None):  # one of them, as it is in frame f
    row = g['f'][min(f, len(g['f']) - 1)]
    if row:
        for (me, *_), at, c in zip(s.load(g['kind']), g['at'], row):
            m = Matrix(((*c[3:6], c[0]), (*c[6:9], c[1]), (*c[9:12], c[2]), (0, 0, 0, 1))) @ S3(g['size']) @ at
            s.put(me, base @ m if base else m, s.mat())
def spot(g, a, f):
    return a['path'][min(f, len(a['path']) - 1)]


DUSK = dict(sky=A.DUSK, haze='ff8a66', far=(40, 140), much=0.7, rim='ffb04a', rimkey=8, fill='7d78cc')
NIGHT = dict(sky=((0, 'ff8f6b'), (0.4, 'ff7f6b'), (0.62, 'b53a92'), (1, '24165e')), haze='c2507f', far=(45, 130), much=0.55, rim='ffa05a', rimkey=9, fill='8078d0', fillkey=0.85)
DAY = dict(sky=((0, 'ffd98f'), (0.4, 'ffd98f'), (0.64, '7fd0f4'), (1, '2f6fdc')), haze='ffd29a', far=(45, 150), much=0.65, rim='ffd070', rimkey=8, fill='94a8e8', fillkey=0.95)
ROAD = 17 if WIDE else 12.5  # half of it. Narrow for the tall picture, so that the shops are in it
def dusk(skip=None):
    s = Show(**DUSK)
    s.skip = skip
    s.street(cross=2, wide=ROAD), s.sun(0, 26, size=72)
    return s
def night():
    s = Show(**NIGHT)
    s.street(road='463a72', deep=4, wide=ROAD + 1, cross=3), s.sun(0, 40, size=100, col='ffb06a', halo='ff6f7a')
    return s
def day():
    s = Show(**DAY)
    s.street(road='6a5c86', leaf='ff9fc8', cross=6, wide=ROAD), s.sun(0, 26, size=72, col='fff2b8', halo='ffe08a')
    return s
def shake(f, *hits, k=1):
    x = y = 0
    for h in hits:
        if f >= h:
            q = 0.55 * k * math.exp(-(f - h) / 3.5)
            x, y = x + q * math.sin((f - h) * 2.4), y + q * math.cos((f - h) * 2.9)
    return x, y


# ---------- the shots. Each returns its stage and a function that draws frame f and says where the camera is: from, to, angle, roll ----------
def stroll(n):  # a quiet evening, and somebody comes round the corner
    s, cast = dusk(lambda name, at: name in ('tree', 'lamp') and at[0] < 0 and -30 < at[2] < -20), []
    for i in range(11):
        r, x1, z0, v = 7, (-3.8, 0.4, 4.4, -1.8)[i % 4], -26 + (i % 3) * 1.6, 15
        pts = []
        for f in range(n):
            d = v * f / FPS - 7 - i * 1.9
            if d < 0:
                pts.append((x1 - r + d, z0))
            elif d < r * 1.57:
                pts.append((x1 - r + r * math.sin(d / r), z0 + r - r * math.cos(d / r)))
            else:
                pts.append((x1, z0 + r + d - r * 1.57))
        cast.append(dict(key=f'm{i}', kind=MOB[i], path=way(pts), size=1.1))
    dog = dict(key='dog', kind='dog', path=ahead(n, 1.9, 1.6, 3.4), size=0.95)
    G = play('stroll', cast + [dog])
    def draw(f):
        for a in cast:
            act(s, G[a['key']], f)
        act(s, G['dog'], f)
        ph = f * math.pi / 12
        s.kid((-1.0, run(ph, 0.42)[1], 0.6 + 3.3 * f / FPS), 3, 1.05, {**run(ph, 0.42, 4)[0], 'armR': (4 - 14 * math.sin(ph), 0, -9), 'foreR': (-5, 0, 0), 'head': (-4, 10 * math.sin(f / 9), 6 * math.sin(ph))}, item={'R': ('nail', 0.9)}, **HERO)
        u = f / n
        return (mix(1.6, 0.6, u), mix(8.2, 7.6, u), mix(20.5, 22, u)), (0.2, mix(4.2, 4.4, u), -2), 45, 0
    return s, draw

def uhoh(n):  # the face, and who stands behind it
    s, cast = dusk(), []
    for i in range(10):
        cast.append(dict(key=f'm{i}', kind=('gran', 'cook', 'runner2', 'courier', 'nurse', 'walker2', 'mutt', 'gobbler', 'walker3', 'runner3')[i], path=ahead(n, (-3.4, 3.2, -6.2, 6, 0, -2, 2.4, -5, 5, 0)[i], (-9, -8.5, -11, -11, -13, -17, -17, -19, -19, -22)[i], 6), size=1.15))
    G = play('uhoh', cast + [dict(key='dog', kind='dog', path=still(n, 2.0, 6.9, -12), size=0.9, glad=0)])
    def draw(f):
        for k in G:
            act(s, G[k], f)
        back = ease(f / 5) - ease((f - 11) / 4)
        up = math.sin(min(1, max(0, (f - 15) / 7)) * math.pi)
        a = ease((f - 14) / 3)
        arm = mix(5, -168, a) + 9 * math.sin(f * 2.1) * a
        s.kid((-0.8, up * 0.9, 6.6), 4, 1.05, {'body': (-6 * a, -34 * back, 0), 'head': (-4 * a, -74 * back + 4 * math.sin(f * 2.6) * a, 0), 'armL': (arm, 0, 10 + 8 * a), 'foreL': (-10 * a, 0, 0), 'armR': (arm, 0, -10 - 8 * a), 'foreR': (-10 * a, 0, 0),
            'legL': (-26 * up, 0, 3 + 12 * up), 'legR': (16 * up, 0, -3 - 12 * up)}, mood='oh' if f > 12 else 'brave', **HERO)
        u = f / n
        return (0.2, 5.6, mix(21.5, 18.2, ease(u))), (0.1, mix(5.0, 5.3, u), 4), 41, mix(-2, 4, u)
    return s, draw

def chase(n):  # run!
    s, cast, v = dusk(), [], 27
    for i in range(15):
        x = (i % 5 - 2) * 3.1 + (i // 5 % 2) * 1.3 - 0.6
        cast.append(dict(key=f'm{i}', kind=(['runner2', 'mutt', 'courier', 'runner3', 'coach'] + MOB)[i], path=ahead(n, x, -46 - (i // 5) * 5 - (i * 7 % 3) * 1.2 + abs(x) * 0.3, v, 0.5, i), size=1.12))
    G = play('chase', cast + [dict(key='dog', kind='dog', path=ahead(n, 2.2, -34, v, 0.3, 1), size=0.95)])
    def draw(f):
        for k in G:
            act(s, G[k], f)
        z = -35 + v * f / FPS
        kid(s, (-0.3 + 0.4 * math.sin(f / 7), 0, z), 0, f * STEP, lean=18, up='R', look=(0, (28 if 14 < f < 26 else 0) * math.sin((f - 14) / 12 * math.pi), 0), mood='oh' if f < 26 else 'brave', **HERO)
        for i in range(3):  # dust from the shoes
            s.dust((-0.3, 0, z - 2 - i * 2.2), 5 + i * 4, 0.45, f // 4 + i)
        u = f / n
        return (mix(2.4, -2.0, ease(u)), 3.0 + 0.12 * math.sin(f * 1.3), z + mix(17, 14, u)), (0.3, 4.9, z - 6), 50, mix(-5, 5, ease(u))
    return s, draw

def shoot(n):  # over the shoulder
    s, cast = dusk(), []
    hits = {0: 3, 1: 8, 2: 13, 3: 18, 4: 23, 5: 28, 6: 33}
    where = [(3.2, -9), (-2.8, -12), (0.6, -10), (4.6, -13), (-4.4, -12), (1.6, -13), (-1.4, -14)]
    for i in range(20):
        x, z = where[i] if i < 7 else ((i * 5 % 9 - 4) * 1.9, -20 - (i - 7) * 1.5)
        cast.append(dict(key=f'm{i}', kind=(['runner2', 'cook', 'courier', 'gran', 'walker2', 'nurse', 'runner3'] + MOB)[i], path=ahead(n, x, z, 7.5), size=1.12))
        if i in (1, 3, 5):
            cast[-1]['fall'] = [hits[i] + 4, i % 4]
    G = play('shoot', cast + [dict(key='dog', kind='dog', path=way([(-3.2 + 0.03 * i, 4.5 - 0.1 * i) for i in range(n)]), size=0.95, glad=0)])
    def draw(f):
        x = -1.5 + 2.0 * ease(f / n)
        aim = min(6, max(0, (f - 1) // 5))
        goal = [spot(G, cast[i], f) for i in range(7)]
        g = goal[aim]
        ry = math.degrees(math.atan2(g[0] - x, g[1] - 5))
        kick = max([0] + [1 - (f - h) / 4 for h in hits.values() if 0 <= f - h < 4])
        J = kid(s, (x, 0, 5), ry, f * STEP, 0.75, gun=kick, lean=8, **HERO)
        nose = (J['handR'] @ V3((0, -2.2, 0)))
        for i, a in enumerate(cast):
            age = f - hits.get(i, 99) - 4
            if age >= 0 and i in (0, 2, 4, 6):
                p = spot(G, a, hits[i] + 4)
                s.fly(a['kind'], (p[0], 0.5, p[1]), age, ((-1) ** (i // 2) * -5, 15, -9), (-420, 90, 300 * (-1) ** (i // 2)), 1.12)
            else:
                act(s, G[a['key']], f)
            if i in hits:
                p = spot(G, a, min(f, hits[i] + 4))
                s.shot(nose, (p[0], 3.6, p[1]), f - hits[i])
                s.bang((p[0], 3.4, p[1] + 0.8), age, 0.8, i + 2, bits=9)
        act(s, G['dog'], f)
        u, (dx, dy) = f / n, shake(f, *(h + 4 for h in hits.values()), k=0.3)
        return (mix(2.6, 5.2, u) + dx, 7.8 + dy, 20.5), (mix(-0.9, -0.5, u) + dx, 4.6 + dy, -5), 46, mix(3, -3, u)
    return s, draw

def tyres(n):  # the street hits back. One tyre for every beat
    s, cast, v = dusk(), [], 15
    z0 = -24
    X = lambda f: 2.3 * math.sin(f / 9.2 + 0.4)
    Z = lambda f: z0 + v * f / FPS
    hits = [(10, -3.2, 3), (20, 2.8, 1), (30, -3.6, 3.5), (40, 3.5, 0), (50, -2.4, 2.5), (60, 3.2, 3.5)]
    hits = [(h, x, Z(h) - dz) for h, x, dz in hits]
    for i in range(12):
        x = (i % 4 - 1.5) * 3.6 + (i // 4 % 2) * 1.5
        cast.append(dict(key=f'm{i}', kind=MOB[::-1][i], path=ahead(n, x, z0 - 13 - (i // 4) * 5 - i % 3, v, 0.5, i), size=1.12))
    G = play('tyres', cast + [dict(key='dog', kind='dog', path=way([(X(i - 7) + 1.6, Z(i) + 1.6) for i in range(n)]), size=0.95)])
    def draw(f):
        for k in G:
            act(s, G[k], f)
        lean = -11 * math.cos(f / 9.2 + 0.4)
        kid(s, (X(f), 0, Z(f)), 16 * math.cos(f / 9.2 + 0.4), f * STEP, lean=20, mood='oh', look=(-4, 0, lean), **HERO)
        for i, (h, x, z) in enumerate(hits):
            age, side = f - h, 1 if x > 0 else -1
            if -16 <= age < 2:
                s.ring((x, 0.1, z), 3.1 * ease((age + 16) / 5), 'ff3030', 0.22, 3, 0.4)
            if -9 <= age < 0:
                y = 0.7 * age * age
                s.add('tyre', base=T(V3((x, y + 2.2, z))) @ turn(12, 90 * side, 20 + age * 9) @ T(V3((0, -2.3, 0))) @ S3(1.15))
                for q in (-1, 0, 1):
                    s.streak((x + q, y + 4.5, z), (x + q, y + 9 - abs(q) * 2, z), 'ffe9c8', 0.09, 1.2)
            if age >= 0:  # bounces, rolls on and falls over
                hop = abs(math.sin(age / 8 * math.pi)) * 2.2 * math.exp(-age / 7)
                flat = 1 - 0.3 * math.exp(-age / 1.3)
                s.add('tyre', base=T(V3((x + side * age * 0.06, hop, z))) @ turn(0, 90 * side, 0) @ turn(-82 * ease((age - 10) / 16), 0, 0) @ turn(0, 0, 0) @ Matrix.Diagonal((1, flat, 1, 1)) @ S3(1.15))
                s.bang((x, 0.4, z + 1), age, 0.75, h, smoke=None, bits=12)
                s.dust((x, 0, z), age, 1.1, h)
                s.wave((x, 0, z), age, 6)
        z, (dx, dy) = Z(f), shake(f, *(h[0] for h in hits), k=1.1)
        u = f / n
        return (mix(-3.5, 3.5, ease(u)) + dx, mix(5.4, 4.2, u) + dy, z + 17), (0.2 * X(f) + dx * 0.5, 5.3 + dy * 0.5, z - 5), 50, mix(4, -5, ease(u))
    return s, draw

def small(s, f, x, z, ry=180, **k):  # the player in front of somebody very big, seen from the back
    return kid(s, (x, 0, z), ry, f * STEP, 0.9, size=0.85, gun=k.pop('gun', 0), lean=10, **k, **HERO)

def king(n):  # bowls
    s = night()
    boss = dict(key='b', kind='tyreking', path=way([(0.2, -9 + 0.06 * i) for i in range(n)]), size=1.75, acts=[[-8, 'tyres', 0.7]])
    boss['path'] = [[x, z, 0.1] for x, z, _ in boss['path']]
    G = play('king', [boss])
    def draw(f):
        act(s, G['b'], f)
        small(s, f, mix(-1.4, 1.3, ease(f / 14)), 6.5)
        for i, (h, x, v) in enumerate(((9, -4.3, 24), (12, 4.6, 25), (17, -4.0, 24))):
            age = f - h
            if age >= 0:
                z = -5 + v * age / FPS
                s.add('tyre', base=T(V3((x, 2.3 + abs(math.sin(age / 6)) * 0.8, z))) @ turn(0, 0, 0) @ turn(math.degrees((z + 5) / 2.3), 0, 0) @ turn(0, 90, 0) @ T(V3((0, -2.3, 0))) @ S3(1.1))
                s.dust((x, 0, z - 2), 6, 0.6, f // 3)
        u, (dx, dy) = f / n, shake(f, 10, k=0.8)
        return (mix(-4, -1, u) + dx, 5.6 + dy, mix(22.5, 20.5, u)), (0.2 + dx, 6.3 + dy, -6), 46, mix(7, 3, u)
    return s, draw

def toad(n):  # a belly flop. Lands on the second beat
    s, land = night(), 20
    boss = dict(key='b', kind='slobber', path=still(n, 0, -7, -3), size=1.8, acts=[[land - 41, 'flop', 1.7]])
    mob = [dict(key=f'm{i}', kind=('gran', 'cook', 'runner2', 'courier')[i], path=still(n, (-5.4, 5.6, -6.6, 6.8)[i], (-3, -4, -11, -12)[i], 0), size=1.1) for i in range(4)]
    G = play('toad', [boss] + mob)
    def draw(f):
        act(s, G['b'], f)
        for i, a in enumerate(mob):
            if f < land:
                act(s, G[a['key']], f)
            else:
                p = a['path'][0]
                s.fly(a['kind'], (p[0], 0, p[1]), f - land, (5 * (1 if p[0] > 0 else -1), 14, 7), (300, 120, -240 * (1 if p[0] > 0 else -1)), 1.1)
        hop = max(0, math.sin(min(1, max(0, (f - land) / 10)) * math.pi)) * 2.2
        kid(s, (mix(-0.5, 2.7, ease(f / 16)), 0, 6.5), 180, f * STEP, 0.9 if f < land else 0.5, size=0.85, y=hop, gun=0, lean=10 if f < land else -12, **HERO)
        for k in (0, 3, 6):
            s.wave((0, 0, -6), f - land - k, 15, ('b8ff5a', 'fff0c8'), 12)
        s.dust((0, 0, -5), f - land, 1.7, 5)
        for i in range(14):  # slime
            rng, t = random.Random(i), (f - land) / FPS
            p = V3((rng.uniform(-9, 9) * t, 2 + rng.uniform(10, 19) * t - 21 * t * t, -3 + rng.uniform(4, 15) * t))
            if t > 0 and p.y > 0:
                r = rng.uniform(0.35, 0.9)
                s.shape('ball', T(p), (r, r, r), '9be83a', rough=0.15)
        u, (dx, dy) = f / n, shake(f, land, k=2.2)
        return (mix(3.5, 1.5, u) + dx, 5.2 + dy, 23), (dx, mix(9.5, 6.4, ease((f - 12) / 9)) + dy, -6), mix(54, 46, ease((f - 12) / 9)), mix(-6, -2, u)
    return s, draw

def party(n):  # everybody has to dance
    s = night()
    boss = dict(key='b', kind='dj', path=still(n, 0, -8, 0), size=1.8, acts=[[-22, 'scratch', 0.9]])
    mob = [dict(key=f'm{i}', kind=MOB[i], id=i * 4 + 1, path=still(n, (-4.6, 4.6, -6.5, 6.5, -2.6, 2.6)[i], (-3, -3, -9, -9, -15, -15)[i], 0), size=1.05, dance=True) for i in range(6)]
    G = play('party', [boss] + mob)
    floor = ('ff4fa8', '36d8ff', 'ffd23e', '8a5bff', '5dff8a')
    def draw(f):
        for k in G:
            act(s, G[k], f)
        small(s, f, mix(-1.6, 2.2, ease(f / n)), 6.8)
        b = f // BEAT
        for i in range(5):
            for j in range(6):
                lit = (i + j * 2 + b) % 3 == 0
                s.shape('box', T(V3(((i - 2) * 4.1, 0.02, 4 - j * 4.1))), (3.9, 0.12, 3.9), floor[(i * 2 + j + b) % 5] if lit else '3a2f66', bevel=0, **({'glow': 1.1} if lit else {}))
        for k in range(-1, 4):
            s.wave((0, 0, -7), f - k * BEAT, 17, ('ff6fd0', '6ff0ff'), 14)
        for i in range(9):  # notes of colour in the air
            rng = random.Random(i)
            y = (rng.uniform(0, 12) + f * 0.22) % 13 + 3
            s.shape('ball', T(V3((rng.uniform(-7, 7) + math.sin(f / 6 + i), y, rng.uniform(-14, -3)))), (0.6,) * 3, floor[i % 5], glow=1.6)
        a = mix(-0.28, 0.3, f / n)
        return (math.sin(a) * 28, 9.0 + 0.25 * math.cos(f / BEAT * 2 * math.pi), -7 + math.cos(a) * 28), (0, 5.9, -6), 46, mix(-4, 4, f / n)
    return s, draw

def mates(s, f, z, gap=1.0, up=True):
    for i, (x, dz, who) in enumerate(((-1.45, 0, HERO), (1.45, 0.2, MATES[0]), (-3.5, -3.6, MATES[1]), (3.5, -3.8, MATES[2]))):
        kid(s, (x * gap + 0.15 * math.sin(f / 6 + i), 0, z + dz), 0, f * STEP + (i % 2) * math.pi, up=('R' if i % 2 == 0 else 'L') if up and i != 2 else None, **who)
def friends(n):  # together
    s, cast, v, z0 = day(), [], 20, -42
    for i in range(12):
        x = (i % 4 - 1.5) * 3.9 + (i // 4 % 2) * 1.8
        cast.append(dict(key=f'm{i}', kind=MOB[i], path=ahead(n, x, z0 - 15 - (i // 4) * 5, v, 0.4, i), size=1.12))
    pets = [dict(key=k, kind=k, path=ahead(n, x, z0 + dz, v, 0.25, x), size=z) for k, x, dz, z in (('dog', -2.6, 2.6, 0.95), ('cat', 2.6, 2.8, 1.0), ('duck', 0, 3.4, 0.95))]
    G = play('friends', cast + pets + [dict(key='big', kind='mayor', path=ahead(n, 0, z0 - 30, v), size=2.3)])
    def draw(f):
        for k in G:
            act(s, G[k], f)
        z, u = z0 + v * f / FPS, f / n
        mates(s, f, z)
        a = mix(-0.22, 0.14, ease(u))
        return (math.sin(a) * 21, mix(3.4, 6.8, ease(u)), z + math.cos(a) * mix(19.5, 22.5, u)), (0, 5.2, z - 4), 50, mix(-4, 2, u)
    return s, draw

def finale(n, boom=30):  # everything goes up
    s, cast = day(), []
    for i in range(18):
        cast.append(dict(key=f'm{i}', kind=MOB[i % 14], path=ahead(n, (i * 5 % 9 - 4) * 1.75, -15 - i * 1.1, 6), size=1.15))
    big = dict(key='big', kind='mayor', path=ahead(n, 0, -33, 5), size=2.3)
    G = play('finale', cast + [big])
    rockets = [(i * 3, x, tx, tz) for i, (x, tx, tz) in enumerate(((-3.2, -4, -19), (3.4, 4, -21), (-1, 1, -17), (1.2, -1, -24), (0, 0, -20)))]
    def draw(f):
        rng = random.Random(4)
        for a in cast + [big]:
            p, q = spot(G, a, boom), [rng.uniform(-1, 1) for _ in range(6)]
            if f < boom:
                act(s, G[a['key']], f)
            elif a is big:
                s.fly('mayor', (p[0], 0, p[1]), f - boom, (3, 24, -6), (-160, 40, 90), 2.3)
            else:
                s.fly(a['kind'], (p[0], 0, p[1]), f - boom, (p[0] * 1.6 + q[0] * 4, 21 + q[1] * 7, 9 + q[2] * 10), (q[3] * 500, q[4] * 200, q[5] * 500), 1.15)
        for i, (x, z, who) in enumerate(((-1.5, 3, HERO), (1.5, 3.2, MATES[0]), (-4.2, 1.2, MATES[1]), (4.2, 1.4, MATES[2]))):
            hop = max(0, math.sin(min(1, max(0, (f - boom) / 12)) * math.pi)) * 1.6
            aim = (-98 - 10 * max(0, math.cos((f - i * 3) / 6 * math.pi * 2)), 0, 0) if f < boom else (-172, 0, -6)
            s.kid((x, hop, z), 180 - x * 3, 1.05, {'legL': (-14, 0, 10), 'legR': (14, 0, -10), 'body': (4 if f < boom else -8, 0, 0), 'armR': aim, 'armL': (-40, 0, 25) if f < boom else (-172, 0, 6), 'foreL': (-30 if f < boom else 0, 0, 0)}, item={'R': ('nail', 1.0)}, **who)
        for i, (h, x, tx, tz) in enumerate(rockets):
            u = (f - h) / (boom - h)
            if 0 <= u < 1:
                P = lambda u: V3((mix(x, tx, u), 5 + 13 * math.sin(u * math.pi) * (1 - 0.35 * u) - 2 * u, mix(3.5, tz, u)))
                p, d = P(u), (P(u + 0.02) - P(u - 0.02)).normalized()
                s.add('rocket', base=T(p) @ d.to_track_quat('Y', 'Z').to_matrix().to_4x4() @ T(V3((0, -1, 0))) @ S3(1.1))
                for k in range(1, 7):
                    if u - k * 0.035 > 0:
                        r = 1.0 - k * 0.12
                        s.shape('ball', T(P(u - k * 0.035)), (r, r, r), ('fff6c8', 'ffd84a', 'ffb52e', 'ff8a3d', 'ff6f5a', 'c86a8a')[k - 1], glow=1.1)
        for i in range(-1, 4):
            h = i * 5 + 8
            g = spot(G, cast[abs(i)], h)
            s.shot((-1.5 + 1.5 * i, 4, 2.5), (g[0], 3.5, g[1]), f - h)
            s.bang((g[0], 3.5, g[1] + 1), f - h - 4, 0.7, i + 9)
        s.bang((0, 6, -19), f - boom, 4.6, 7, ('ffffff', 'ffb52e', 'ff5a2e'), 'ffe0c4', bits=34, star=26, slow=2)
        s.bang((-6, 3, -17), f - boom - 2, 2.4, 8, bits=14, slow=1.6), s.bang((6, 3, -18), f - boom - 4, 2.4, 9, bits=14, slow=1.6)
        s.wave((0, 0, -18), f - boom, 34, ('fff6d8', 'ffb45a', 'ff7a5a'), 14)
        u, (dx, dy) = f / n, shake(f, boom, k=2.6)
        return (mix(-2.5, 1.5, u) + dx, 9.5 + dy, mix(22, 25, ease((f - boom + 4) / 10))), (dx, 7.0 + dy, -12), 47, mix(3, -2, u)
    return s, draw

def logo(n):  # all of them dance, and the name comes down
    s = day()
    cast = [dict(key=f'm{i}', kind=k, id=i * 4 + 1, path=still(n, x, z, -x * 2), size=1.1, dance=True) for i, (k, x, z) in enumerate((('gran', -5.1, -2), ('cook', 5.1, -2), ('runner2', -2.2, -4.5), ('walker2', 2.2, -4.5), ('courier', -6.8, -8), ('nurse', 6.8, -8), ('coach', 0, -9)))]
    pets = [dict(key=k, kind=k, path=still(n, x, 9.4, -x * 5), size=0.9, glad=0) for k, x in (('dog', -2.7), ('duck', 0), ('cat', 2.7))]
    G = play('logo', cast + pets + [dict(key='big', kind='slobber', path=still(n, 0, -19, 0), size=2.1, dance=True)])
    def draw(f):
        for k in G:
            act(s, G[k], f)
        b = f / BEAT * math.pi
        for i, (x, z, who) in enumerate(((-1.6, 5, HERO), (1.6, 5, MATES[0]), (-4.3, 1.5, MATES[1]), (4.3, 1.5, MATES[2]))):
            w = math.sin(b + i * math.pi)
            s.kid((x, abs(math.sin(b)) * 0.55, z), -x * 2, 0.95, {'body': (0, 0, 7 * w), 'head': (-4, 0, -9 * w), 'armL': (-100 - 75 * w, 0, 4), 'armR': (-100 + 75 * w, 0, -4), 'foreL': (-50 + 45 * w, 0, 0), 'foreR': (-50 - 45 * w, 0, 0),
                'legL': (-22 * max(0, w), 0, 6), 'legR': (-22 * max(0, -w), 0, -6), 'shinL': (34 * max(0, w), 0, 0), 'shinR': (34 * max(0, -w), 0, 0)}, **who)
        for i in range(46):  # paper from the sky
            rng = random.Random(i)
            y = 19 - ((rng.uniform(0, 19) + f * rng.uniform(0.16, 0.28)) % 19)
            s.shape('box', T(V3((rng.uniform(-8, 8) + math.sin(f / 7 + i) * 0.6, y, rng.uniform(-9, 8)))) @ turn(f * 9 + i * 40, f * 5, i * 70), (0.34, 0.05, 0.22), ('ff4fa8', '36d8ff', 'ffd23e', '5dff8a', 'ff7a3d')[i % 5], bevel=0, glow=0.8)
        return (0, 6.0, mix(30, 27.5, ease(f / 14))), (0, 7.6, 0), 46, 0
    return s, draw


SHOTS = (('stroll', stroll, 48), ('uhoh', uhoh, 30), ('chase', chase, 40), ('shoot', shoot, 40), ('tyres', tyres, 70), ('king', king, 30), ('toad', toad, 30), ('party', party, 30), ('friends', friends, 60), ('finale', finale, 50), ('logo', logo, 52))
START, TOTAL = {}, 0
for _name, _, _n in SHOTS:
    START[_name], TOTAL = TOTAL, TOTAL + _n
WORDS = (  # from, to, [(text, x, y, size, colour, tilt, more)]. Nothing in the lowest fifth or at the right edge: the buttons of the apps are there
    (2, 48, [('Not actual gameplay', 0.5, 0.055, 0, None, 0, {})]),
    (61, 78, [('UH-OH!', 0.5, 0.15, 0.1, A.GOLD, -5, {})]),
    (168, 226, [('KEEP', 0.5, 0.115, 0.09, A.GOLD, 2, {}), ('MOVING!', 0.5, 0.205, 0.09, A.GOLD, 2, {})]),
    (230, 318, [('CRAZY', 0.5, 0.1, 0.08, A.GOLD, -2, {}), ('BOSSES!', 0.5, 0.18, 0.08, A.GOLD, -2, {})]),
    (328, 376, [('BRING YOUR', 0.5, 0.1, 0.062, A.SEA, 0, {'side': '1f5fb8'}), ('FRIENDS!', 0.5, 0.175, 0.08, A.SEA, 0, {'side': '1f5fb8'})]),
    (432, 480, [('HORDE', 0.5, 0.14, 0.11, A.GOLD, 2, {'eyes': True}), ('STREET', 0.5, 0.243, 0.11, A.GOLD, 2, {'eyes': True})]),
    (444, 480, [('Play now on Roblox', 0.5, 0.338, 0.042, ('ffffff', 'e8f4ff'), 0, {'hop': 0, 'side': '3a2468'})]),
    (440, 480, [('Not actual gameplay', 0.5, 0.055, 0, None, 0, {})]),
)
FLASH = ((48, 3, 0.5), (168, 2, 0.35), (408, 4, 0.8), (428, 6, 1))  # frame, how long, how white
SOUNDS = [(20, 'roll', 0.25, 1), (48, 'slip', 0.9, 1), (52, 'bark', 0.8, 1), (61, 'boing', 0.7, 1), (64, 'bark', 0.7, 1.1), (72, 'shout', 0.55, 1), (78, 'launch', 0.7, 1), (98, 'bark', 0.5, 1)] \
    + [(118 + h, 'shot', 0.8, 1) for h in (3, 8, 13, 18, 23, 28, 33)] + [(122 + h, 'pop' if i % 2 else 'crack', 0.8, 1) for i, h in enumerate((3, 8, 13, 18, 23, 28, 33))] \
    + [(158 + h, k, v, 1) for h in (10, 20, 30, 40, 50, 60) for k, v in (('boom', 0.55), ('bags', 0.35))] + [(178, 'boing', 0.5, 1), (198, 'boing', 0.5, 0.9), (218, 'boing', 0.5, 1.1)] \
    + [(229, 'shout', 0.5, 0.8), (237, 'roll', 0.8, 1), (238, 'kick', 0.9, 1), (258, 'launch', 0.5, 0.7), (278, 'boom', 1, 0.8), (279, 'slip', 0.5, 0.7), (288, 'beat', 0.9, 1), (298, 'beat', 0.9, 1), (308, 'beat', 0.9, 1)] \
    + [(318, 'horn', 0.6, 1), (330, 'bark', 0.5, 1), (344, 'quack', 0.6, 1), (360, 'bark', 0.4, 1.15)] + [(378 + i * 3, 'launch', 0.5, 0.9 + i * 0.06) for i in range(5)] \
    + [(408, 'boom', 1.2, 0.75), (408, 'boom', 1, 1), (412, 'crack', 0.7, 1), (414, 'bags', 0.6, 1), (430, 'set', 0.8, 1), (432, 'clang', 0.4, 1), (444, 'star', 0.6, 1), (468, 'good', 0.5, 1)]


def draw():
    os.makedirs(f'{WORK}/{NAME}', exist_ok=True)
    only, t0 = [x for x in os.environ.get('SHOTS', '').split(',') if x], time.time()
    for name, build, n in SHOTS:
        todo = [f for f in range(n) if (START[name] + f) % EVERY == 0 and not os.path.exists(f'{WORK}/{NAME}/{START[name] + f:04d}.png')]
        if only and name not in only or not todo:
            continue
        s, frame = build(n)
        cam = bpy.data.objects.new('c', bpy.data.cameras.new('c'))
        s.sc.collection.objects.link(cam)
        s.sc.camera, cam.data.sensor_fit, cam.data.clip_end = cam, 'VERTICAL', 2000
        r, cy = s.sc.render, s.sc.cycles
        r.engine, r.threads_mode, r.threads, r.use_persistent_data = 'CYCLES', 'FIXED', 2, True
        cy.samples, cy.use_denoising, cy.denoiser, cy.max_bounces, cy.transparent_max_bounces, cy.use_light_tree = SPP, True, 'OPENIMAGEDENOISE', 1, 5, False
        cy.denoising_prefilter, cy.denoising_quality = os.environ.get('PRE', 'FAST'), os.environ.get('DQ', 'BALANCED')  # the best ones take longer than the picture itself
        cy.use_adaptive_sampling, cy.caustics_reflective, cy.caustics_refractive, cy.sample_clamp_indirect = False, False, False, 4
        r.resolution_x, r.resolution_y, s.sc.view_settings.view_transform = *RAW, 'Standard'
        r.image_settings.file_format, r.image_settings.compression = 'PNG', 30
        for f in todo:
            t = time.time()
            s.begin()
            at, to, fov, roll = frame(f)
            s.end()
            if WIDE:
                at, to, fov = wide(name, f / n, at, to, fov)
            a, b = C @ V3(at), C @ V3(to)
            cam.matrix_world = T(a) @ (b - a).to_track_quat('-Z', 'Y').to_matrix().to_4x4() @ Matrix.Rotation(rad(roll), 4, 'Z')
            cam.data.angle = rad(fov)
            out = f'{WORK}/{NAME}/{START[name] + f:04d}.png'
            r.filepath = out + '.part.png'
            t1 = time.time()
            bpy.ops.render.render(write_still=True)
            os.replace(r.filepath, out)
            print(f'-- {name} {f}: {t1 - t:.1f} + {time.time() - t1:.1f} s', flush=True)
            if time.time() - t0 > STOP:
                return
    print('-- all there', flush=True)

def wide(name, u, at, to, fov):  # the same scene for 16:9: closer, and lower, for there is room at the sides
    at, to = V3(at), V3(to)
    return to + (at - to) * 0.86, to - V3((0, 0.7, 0)), fov * 0.78


# ---------- putting it together ----------
_made = {}
def card(rows):
    """Words on a clear picture of the full size"""
    from PIL import Image, ImageDraw, ImageFont
    key = str(rows)
    if key not in _made:
        im = Image.new('RGBA', SIZE)
        if WIDE:
            line = sum(1 for r in rows if r[3]) > 1
            if line:  # both words in one row
                rows = [(' '.join(r[0] for r in rows), 0.5, 0.15, max(r[3] for r in rows) * 1.6, *rows[0][4:])]
            elif rows[0][3]:
                rows = [(rows[0][0], 0.5, 0.3 if rows[0][3] < 0.05 else 0.15, rows[0][3] * 1.7, *rows[0][4:])]
        for text, x, y, high, col, tilt, more in rows:
            if high:
                A.words(im, text, (x, y), high, col, tilt=tilt, **more)
            else:
                font = ImageFont.truetype(HERE + '/font/FredokaOne.ttf', 40)
                ImageDraw.Draw(im).text((x * SIZE[0], y * SIZE[1]), text, font=font, fill='#ffffff', anchor='mm', stroke_width=4, stroke_fill='#2b1338')
        box = im.getbbox()
        _made[key] = im.crop(box), ((box[0] + box[2]) / 2, (box[1] + box[3]) / 2)
    return _made[key]

def finish(raw, f):
    """Bloom, colour and dark corners, full size, then words and flashes"""
    from PIL import Image, ImageChops, ImageEnhance, ImageFilter
    im = raw.convert('RGB')
    glow = im.point(lambda v: int(max(0, min(50, v - 205)) * 2.2)).resize((im.width // 4, im.height // 4), Image.BILINEAR).filter(ImageFilter.GaussianBlur(max(im.size) / 300)).resize(im.size, Image.BILINEAR)
    im = ImageEnhance.Contrast(ImageEnhance.Brightness(ImageEnhance.Color(ImageChops.screen(im, glow)).enhance(1.14)).enhance(1.05)).enhance(1.06)
    im = im.resize(SIZE, Image.LANCZOS).filter(ImageFilter.UnsharpMask(1.6, 70, 2))
    im = ImageChops.multiply(im, dark()).convert('RGBA')
    for a, b, rows in WORDS:
        if a <= f < b:
            pic, mid = card(rows)
            t, k = (f - a) / 7, 1
            if rows[0][3]:  # jumps in, a little too big, and back. Later a small beat
                k = 1 - math.exp(-5 * t) * math.cos(7.5 * t) if t < 2 else 1
                k *= 1 + 0.025 * max(0, math.cos((f - 48) / BEAT * 2 * math.pi)) ** 3
                k *= 1 - ease((f - b + 3) / 3) if b < TOTAL else 1
            if k > 0.05:
                p = pic.resize((max(1, int(pic.width * k)), max(1, int(pic.height * k))), Image.BILINEAR if k != 1 else Image.NEAREST)
                im.alpha_composite(*fit(p, int(mid[0] - p.width / 2), int(mid[1] - p.height / 2)))
    im = im.convert('RGB')
    for a, n, k in FLASH:
        if 0 <= f - a < n:
            im = Image.blend(im, Image.new('RGB', SIZE, '#fff6e0'), k * (1 - (f - a) / n))
    return im

def fit(p, x, y):
    l, t = max(0, -x), max(0, -y)
    return p.crop((l, t, min(p.width, SIZE[0] - x), min(p.height, SIZE[1] - y))), (max(0, x), max(0, y))

def dark(edge=0.26, _keep=[]):
    from PIL import Image
    if not _keep:
        y, x = np.mgrid[-1:1:SIZE[1] * 1j, -1:1:SIZE[0] * 1j]
        v = (255 * (1 - edge * np.clip((x * x + y * y) / 2 - 0.25, 0, 1))).astype('uint8')
        _keep.append(Image.fromarray(np.stack([v] * 3, -1)))
    return _keep[0]

SR = 48000
def sound():
    def load(name, rate=1.0):
        x = subprocess.run(['ffmpeg', '-v', 'error', '-i', f'{HERE}/../audio/{name}.ogg', '-ac', '2', '-ar', str(int(SR / rate)), '-f', 'f32le', '-'], capture_output=True, check=True).stdout
        return np.frombuffer(x, 'f4').reshape(-1, 2).astype(float)
    n = TOTAL * SR // FPS
    mus, fx = np.zeros((n, 2)), np.zeros((n, 2))
    def put(to, x, f, k):
        i = int(f * SR / FPS)
        x = x[:n - i]
        to[i:i + len(x)] += x * k
    a = load('street')[:48 * SR // FPS]  # a calm street, until it is not
    a = a * np.minimum(1, (len(a) - np.arange(len(a))) / 900)[:, None]
    put(mus, a, 0, 0.55)
    bar = 40 * SR // FPS
    put(mus, load('boss')[bar * 5:], 48, 0.95)  # from bar 5, so that its last note is ours
    for f, name, k, rate in SOUNDS:
        put(fx, load(name, rate), f, k)
    duck = np.ones(n)  # the music makes room for the big ones
    for f, name, k, _ in SOUNDS:
        if name == 'boom':
            i = int(f * SR / FPS)
            m = min(n - i, SR)
            duck[i:i + m] = np.minimum(duck[i:i + m], 1 - 0.35 * k / 1.2 * np.exp(-np.arange(m) / SR * 5))
    out = mus * duck[:, None] * 0.62 + fx * 0.6
    out[-int(SR * 0.25):] *= np.linspace(1, 0, int(SR * 0.25))[:, None]
    out = np.tanh(out / max(np.abs(mus).max(), 1e-6) / 0.85) * 0.89
    return out

def join():
    from PIL import Image
    have = lambda f: f'{WORK}/{NAME}/{f:04d}.png'
    if os.environ.get('SHEET'):
        fs = [f for f in range(0, TOTAL, EVERY) if os.path.exists(have(f))]
        only = [x for x in os.environ.get('SHOTS', '').split(',') if x]
        fs = [f for f in fs if not only or any(START[q] <= f < START[q] + n for q, _, n in SHOTS if q in only)]
        cols, w = int(os.environ.get('COLS', 8)), int(os.environ.get('CELL', 230))
        h = w * SIZE[1] // SIZE[0]
        sheet = Image.new('RGB', (cols * w, -(-len(fs) // cols) * h))
        for i, f in enumerate(fs):
            sheet.paste(finish(Image.open(have(f)), f).resize((w - 4, h - 4)), (i % cols * w, i // cols * h))
        sheet.save(os.environ['SHEET'])
        return
    (sound() * 32767).astype('<i2').tofile(f'{WORK}/{NAME}.pcm')
    out = f'{os.environ.get("OUT", HERE + "/../store")}/{NAME}.mp4'
    p = subprocess.Popen(['ffmpeg', '-y', '-v', 'error', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', '%dx%d' % SIZE, '-r', str(FPS), '-i', '-', '-f', 's16le', '-ar', str(SR), '-ac', '2', '-i', f'{WORK}/{NAME}.pcm',
        '-c:v', 'libx264', '-threads', '2', '-preset', 'slow', '-crf', '19', '-maxrate', '11M', '-bufsize', '16M', '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-b:a', '192k', '-movflags', '+faststart', '-shortest', out], stdin=subprocess.PIPE)
    last = None
    for f in range(TOTAL):
        if os.path.exists(have(f)):
            last = Image.open(have(f))
        p.stdin.write(finish(last, f).tobytes())
    p.stdin.close()
    assert p.wait() == 0
    print(out, os.path.getsize(out) // 1000, 'KB', TOTAL / FPS, 's')


if __name__ == '__main__':
    {'draw': draw, 'join': join}[sys.argv[1]]()
