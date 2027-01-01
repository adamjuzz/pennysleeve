"""The pictures of the shop items and the badges, made from the game's own models.
python3 tools/shop_art.py NAME...   names: shop, badges, all, or the key of one picture. FAST=1 draws small, rough ones.
SHEETS=folder also makes a sheet to look at; with SHEET=1 only the sheet.
Writes store/shop/KEY.png and store/badges/KEY.png. Roblox cuts these pictures to a circle, so everything that matters is inside it.
Roblox's rules for pictures: no gun pointed at anybody, no hitting, no wounds or open heads, no gambling."""
import math, os, random, sys
os.environ.setdefault('OUT', os.path.dirname(os.path.abspath(__file__)) + '/../store')
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import store_art as A
import bpy
from mathutils import Matrix, Vector as V3
from store_art import Stage, turn, GOLD, SEA
T = lambda *p: Matrix.Translation(V3(p))
OUT, LIME = A.OUT, ('fbffd0', '8be04a')


class Scene(Stage):  # the things are drawn in 3D, what is behind them is painted
    def __init__(s, mid, edge, rim='ffb04a', fill='8f9ae0', key=4.2, at=(0.5, 0.45), spin=6, **k):
        super().__init__(640, 640, ((0, mid), (1, edge)), mid, far=(900, 999), key=key, rim=rim, rimkey=3.2, fill=fill, fillkey=1.0, **k)
        s.back, s.sc.render.film_transparent = (mid, edge, at, spin), True
    def load(s, name):
        new = name not in s.meshes
        rows = super().load(name)
        if new and name == 'kit':  # a green cross: a red one on white belongs to the Red Cross
            for me, *_ in rows:
                for c in me.color_attributes['C'].data:
                    r, g, b, _ = c.color
                    if r > 0.3 and g < r * 0.35 and b < r * 0.35:
                        c.color = (*A.hx('22b455'), 1)
        return rows

def behind(mid, edge, at, spin, w, n=12):  # a light middle, a dark edge, and rays
    import numpy as np
    from PIL import Image
    rgb = lambda c: np.array([int(c[i:i + 2], 16) for i in (0, 2, 4)], float)
    y, x = np.mgrid[0:1:w * 1j, 0:1:w * 1j]
    x, y = x - at[0], y - at[1]
    u = np.clip(np.hypot(x, y) / 0.55, 0, 1)[..., None]
    ray = np.clip(np.sin(np.arctan2(y, x) * n + spin) * np.hypot(x, y) * w / n / 1.5 + 0.5, 0, 1)[..., None]
    c = rgb(mid) * (1 - u) + rgb(edge) * u
    light = c + (rgb(mid) * 0.75 + 255 * 0.25 - c) * 0.34
    c = c * (1 - ray) + light * ray
    return Image.fromarray(np.clip(c, 0, 255).astype('uint8')).convert('RGBA')

def floor(s, top, side, y=-3.2, r=6.4):  # a round stage
    s.shape('rod', T(0, y - 0.45, 0), (r * 2, 0.9, r * 2), side)
    s.shape('rod', T(0, y - 0.03, 0), (r * 1.9, 0.1, r * 1.9), top, rough=1)

def sparkle(s, spots, col='fff6c8'):
    for x, y, z, k in spots:
        for a in (0, 90):
            s.shape('ball', T(x, y, z) @ turn(0, 0, a), (k * 0.2, k, k * 0.2), col, glow=3)

def coin(s, at, k=1, ry=0, rx=0, rz=0):
    s.add('coin', base=T(*at) @ turn(rx, ry, rz) @ Matrix.Scale(k, 4) @ T(0, -1.3, 0))
def bolt(s, at, k=1, ry=0, rx=0, rz=0):
    s.add('bolt', base=T(*at) @ turn(rx, ry, rz) @ Matrix.Scale(k, 4) @ T(0, -1.4, 0))
def kit(s, at, k=1, ry=0, rz=0):
    s.add('kit', at, ry, k, rz=rz)
def star(s, at, k=1, rz=0):
    s.add('star', base=T(*at) @ turn(0, 0, rz) @ Matrix.Scale(k, 4) @ T(0, -2.32, 0))

def heap(s, put, at, r, high, n, k, seed=1):  # many things in a pile
    g = random.Random(seed)
    for i in range(n):
        u = (i + 0.5) / n
        a, q = i * 2.39996, math.sqrt(u) * r
        y = high * (1 - (q / r) ** 1.3) + k * 0.25
        put(s, (at[0] + math.cos(a) * q, at[1] + y, at[2] + math.sin(a) * q), k * g.uniform(0.92, 1.08), g.uniform(0, 360), g.uniform(-75, -25), g.uniform(-25, 25))
def tower(s, at, n, k, seed=1):  # coins on top of each other
    g = random.Random(seed)
    for i in range(n):
        coin(s, (at[0] + g.uniform(-0.09, 0.09), at[1] + k * (0.25 + i * 0.5), at[2] + g.uniform(-0.09, 0.09)), k, g.uniform(0, 360), -90)
def towers(s, at, r, high, k, seed=1):  # a hill of towers, the highest in the middle
    g, gap = random.Random(seed), 1.84 * k
    for row in range(-6, 7):
        for col in range(-6, 7):
            x, z = (col + (row % 2) / 2) * gap, row * gap * 0.87
            d = math.hypot(x, z)
            if d < r:
                tower(s, (at[0] + x, at[1], at[2] + z), max(1, round(high * (1 - d / r) ** 0.8 / k * 2 + g.uniform(-1, 1))), k, g.random())


# ---------- the shop: what you get, and how much of it ----------
def revive():
    s = Scene('c8f06a', '0f8a50', rim='d8ffb0', fill='8fd0b0')
    floor(s, '3fc46a', '1b7a4a')
    for r, c in ((2.5, 'f6ffb0'), (3.5, '9bff7a')):
        s.ring((0, -3.1, 0), r, c, 0.13, 3)
    s.kid((-0.5, -2.1, 0.2), 8, 1.06, {'body': (-6, 0, 2), 'head': (-10, 0, 4), 'armL': (-158, 0, 24), 'armR': (-166, 0, -26), 'legL': (-34, 0, 8), 'shinL': (58, 0, 0), 'legR': (14, 0, -8), 'shinR': (22, 0, 0)}, vest='ffb52e')
    kit(s, (2.75, -3.1, 2.2), 0.78, -20)
    for x, y, k in ((-3.3, -0.4, 1), (3.3, 1.3, 0.8)):  # up!
        s.shape('tip', T(x, y + 0.75 * k, 0.5), (1.5 * k, 1.1 * k, 0.5), 'f8ffb8', glow=1.4)
        s.shape('box', T(x, y - 0.25 * k, 0.5), (0.62 * k, 1.2 * k, 0.4), 'f8ffb8', glow=1.4)
    return s, None

def starter():
    s = Scene('f08af0', '5a20b0', fill='a890e8')
    floor(s, '9a5ae0', '5a2a9a')
    s.add('toolbelt', base=T(0, 1.75, -0.2) @ turn(16, 0, -5) @ Matrix.Scale(1.5, 4) @ T(0, -1.6, 0))
    sparkle(s, [(-2.9, 3.2, 1, 1.5), (3.0, 3.0, 1, 1.2), (0.2, 3.9, 0, 1)])
    tower(s, (-3.0, -3.2, 0.9), 4, 0.85, 2), tower(s, (-1.75, -3.2, 1.9), 2, 0.85, 4)
    coin(s, (-2.5, -0.9, 1.3), 0.95, 12, 0, 10)
    for x, y, z, r in ((3.35, -2.1, 0.6, -10), (2.25, -2.0, 1.0, 8), (2.9, -2.2, 2.0, -4)):
        bolt(s, (x, y, z), 0.72, 20, 0, r)
    kit(s, (-0.5, -3.15, 2.5), 0.62, 10)
    kit(s, (1.1, -3.15, 1.6), 0.62, -12)
    return s, None

def revives():
    s = Scene('ff9a7a', 'c01a50', rim='ffd0a0', fill='d898b8')
    floor(s, 'ff6f7e', 'a82048')
    kit(s, (-1.75, -2.6, 0.2), 1.0, 14)
    kit(s, (1.75, -2.6, 0.2), 1.0, -14)
    kit(s, (0, 0.25, 0.1), 1.0, 0)
    sparkle(s, [(-2.9, 1.9, 1, 1.3), (2.9, 2.2, 1, 1.5)])
    return s, ('x3', (0.5, 0.82), 0.2, GOLD, {})

def coins1():
    s = Scene('5ac8ff', '1a4ec0', rim='ffe08a', fill='90b0f0')
    floor(s, '3f8cf0', '2350a8', y=-2.5)
    tower(s, (-1.5, -2.5, 0), 5, 1.15, 2)
    tower(s, (1.0, -2.5, 0.2), 3, 1.15, 4)
    coin(s, (-0.1, 1.3, 1.2), 1.45, -14, 0, 8)
    sparkle(s, [(-2.6, 2.6, 1, 1.2), (2.3, 2.3, 1, 1)])
    return s, ('1000', (0.5, 0.79), 0.17, GOLD, {})

def coins2():
    s = Scene('ff7ad0', '5018b8', rim='ffe08a', fill='b090f0')
    floor(s, '8a4ae8', '4f22a0', y=-3)
    towers(s, (0, -3, -0.4), 4.5, 5.6, 0.9, 7)
    coin(s, (-2.5, -1.5, 3.2), 1.25, 18, 0, 8)
    coin(s, (2.5, -1.5, 3.2), 1.25, -18, 0, -8)
    for x, y, z, r in ((-3.1, 2.6, 0, 20), (3.2, 2.2, 0, -25), (-1.5, 4.0, -0.5, -12), (1.6, 3.9, -0.5, 30)):
        coin(s, (x, y, z), 0.85, r, 0, r)
    sparkle(s, [(-2.1, 1.4, 2, 1.4), (2.2, 0.9, 2, 1.6), (0, 3.2, 2, 1.3)])
    return s, ('5000', (0.5, 0.79), 0.2, GOLD, {})

def bolts1():
    s = Scene('7af0b0', '0c7a6a', rim='ffffff', fill='90b0f0', warm='fff4e8')
    floor(s, '2fc09a', '127060', y=-2.5)
    for x, y, z, k, r in ((-2.0, -1.2, -0.2, 0.95, -6), (1.9, -1.2, -0.2, 0.95, 8), (0.1, 0.4, 0.8, 1.45, 14)):
        bolt(s, (x, y, z), k, 20, 0, r)
    sparkle(s, [(-2.4, 2.4, 1, 1.2), (2.3, 2.5, 1, 1)])
    return s, ('80', (0.5, 0.79), 0.19, SEA, {'side': '1f5fb8'})

def bolts2():
    s = Scene('ffc84a', 'd83a10', rim='ffffff', fill='9ab0f0', warm='fff4e8')
    floor(s, 'ff9a3d', 'b04812', y=-3)
    heap(s, bolt, (0, -2.8, -0.6), 4.3, 5.2, 80, 0.86, 9)
    for x, y, z, k, r in ((-2.9, -1.3, 2.0, 0.9, 12), (2.9, -1.3, 2.0, 0.9, -12), (0, 3.2, 0.4, 1.0, 16)):
        bolt(s, (x, y, z), k, 20, 0, r)
    sparkle(s, [(-2.1, 2.4, 2, 1.3), (2.4, 1.9, 2, 1.5)])
    return s, ('400', (0.5, 0.79), 0.2, SEA, {'side': '1f5fb8'})

def double():
    s = Scene('ffe04a', 'e85a08', rim='ffffff', fill='e8b890')
    floor(s, 'ffb02e', 'b85a10', y=-2.9)
    coin(s, (1.5, 0.9, -1.2), 2.3, -16, 0, -8)
    coin(s, (-1.3, 0.5, 0.6), 2.5, 14, 0, 8)
    sparkle(s, [(-3.1, 2.7, 2, 1.5), (3.0, 3.0, 2, 1.3)])
    return s, ('x2', (0.5, 0.8), 0.25, LIME, {'side': '2f8a3a'})

def vip():
    s = Scene('b878ff', '2c1078', rim='ffd070', fill='a088e0')
    floor(s, 'ffc22e', 'a86a10')
    s.kid((0, -3.1, 0.2), 0, 0.86, {'body': (-3, 0, 0), 'head': (-4, 0, 4), 'armL': (-150, 0, 26), 'armR': (34, 0, -24), 'foreR': (-96, 30, 0), 'legL': (0, 0, 7), 'legR': (0, 0, -7)}, shirt='8a3fe0', sleeve='ffc62e', legs='3a2a6a', hat=None, belt=False)
    for x, r in ((-2.9, 16), (2.9, -16)):  # twice the daily gift
        s.add('parcel', (x, -3.1, 1.2), r, 0.82)
    sparkle(s, [(-2.9, 0.6, 1, 1.3), (3.2, 0.9, 1, 1.1)])
    return s, ('VIP', (0.5, 0.19), 0.19, GOLD, {})

def season():
    s = Scene('ffb05a', 'd81a78', rim='8af0ff', fill='c898d8')
    floor(s, '5a3aa8', '36206e')
    for i, c in enumerate(('ff4a5e', 'ffb52e', 'fff06a', '5ae07a', '4bc8ff', 'a06aff')):  # a trail of colours behind a runner
        for q in range(40):
            u = q / 39
            s.shape('ball', T(0.3 - u * 5.2, -0.1 - i * 0.36 + math.sin(u * 5.5) * 0.55 * u, -0.9 - u * 1.2), (0.42, 0.42, 0.42), c, glow=0.9)
    s.kid((1.0, -2.7, 0.6), 42, 1.06, {**A.RUN, 'body': (16, 0, 0), 'head': (-10, -20, 0), 'armL': (-155, 0, 20), 'foreL': (-10, 0, 0), 'armR': (55, 0, -14), 'foreR': (-80, 0, 0)}, shirt='22c0b8', sleeve='ff6fae', legs='5a3ac8', shoe='ffe04a', hat=None, belt=False)
    star(s, (-2.9, 2.5, 0.4), 0.85, 14), star(s, (3.3, 2.6, 0), 0.6, -16), star(s, (-3.5, -2.2, 1.4), 0.6, 20)
    return s, None

def bundle():
    s = Scene('5ae0ff', '1a2cb0', rim='ffd070', fill='98a8f0')
    floor(s, '4a6af0', '26389c')
    for x, r in ((-1.35, 12), (1.35, -12)):  # on crates, so that they are seen
        s.add('crate', (x, -3.15, -1.1), 0, 0.86)
        kit(s, (x, -0.9, -1.1), 0.95, r)
    towers(s, (-1.95, -3.2, 1.5), 1.75, 2.4, 0.72, 3)
    coin(s, (-1.9, -2.1, 3.2), 0.9, 8, 0, 8)
    heap(s, bolt, (2.0, -3.0, 1.9), 1.6, 1.4, 18, 0.62, 5)
    sparkle(s, [(-3.0, 1.9, 1, 1.3), (3.1, 1.8, 1, 1.1), (0.2, 3.2, 0, 1.1)])
    return s, None


# ---------- the badges: one round shield, a colour for each kind ----------
# the middle and the edge of the back, the ring, its studs
KIND = {
    'green': ('c8f48a', '2f9a4a', 'fff0c8', '2f9a4a'), 'blue': ('9ae8ff', '2460d0', 'fff0c8', '2f7ae0'), 'night': ('7a70e0', '20184e', 'c8d0ff', '6a5ae0'),
    'purple': ('f0b0ff', '7a2ac8', 'fff0c8', '8a3ae0'), 'red': ('ffc08a', 'd02a3e', 'fff0c8', 'd83a48'), 'gold': ('fff2a0', 'f08a1a', 'ffc22e', 'e0502e'),
}
def shield(kind):
    mid, edge, ring, stud = KIND[kind]
    s = Scene(mid, edge, rim='ffe0a0', fill='a0a0e0', key=4.0, at=(0.5, 0.48), sun=(-0.45, 0.6, 0.9))
    for r, c, k in ((4.2, ring, 0.33), (3.82, stud, 0.13)):
        bpy.ops.mesh.primitive_torus_add(major_radius=r, minor_radius=k, major_segments=96, minor_segments=16)
        o = bpy.context.object
        me = o.data
        bpy.data.objects.remove(o)
        me.polygons.foreach_set('use_smooth', [True] * len(me.polygons))
        s.put(me, T(0, 0, 2.0), s.mat(c, rough=0.35))
    for i in range(16):
        a = i / 16 * math.tau + math.pi / 16
        s.shape('ball', T(math.cos(a) * 4.2, math.sin(a) * 4.2, 2.3), (0.3, 0.3, 0.26), stud, rough=0.3)
    return s
def face(s, name, high=4.6, at=(0, 0.7), ry=12, pose=None, z=0):  # somebody from the chest up, with a head this high
    vs = [v.co for me, j, *_ in s.load(name) if j == 'head' for v in me.vertices]
    lo, hi = min(v.y for v in vs), max(v.y for v in vs)
    mid = V3((0, (lo + hi) / 2, sum(v.z for v in vs) / len(vs)))
    s.add(name, base=T(at[0], at[1], z) @ turn(0, ry, 0) @ Matrix.Scale(high / (hi - lo), 4) @ Matrix.Translation(-mid), pose=pose or {'armL': (-20, 0, 12), 'armR': (-20, 0, -12), 'head': (2, 0, 4)})

def b_first():
    s = shield('green')
    star(s, (0, 0.3, -1.4), 3.6)
    s.kid((0, -4.3, 0.4), 0, 1.12, {'head': (-4, 0, 5), 'armL': (-160, 0, 26), 'armR': (-160, 0, -26)}, vest='ffb52e')
    return s, None
def b_boss():
    s = shield('red')
    face(s, 'foreman', 4.5, (0, 0.1))
    return s, None
def b_team():
    s = shield('blue')
    s.kid((-1.55, -3.7, 0.2), 14, 0.98, {'head': (0, 0, -4), 'armL': (-158, 0, 4), 'armR': (10, 0, -14)}, vest='ffb52e')
    s.kid((1.55, -3.7, 0.2), -14, 0.98, {'head': (0, 0, 4), 'armR': (-158, 0, -4), 'armL': (10, 0, 14)}, skin='8a5536', shirt='22a7a0', sleeve='ffd23e', legs='463a72', hair='2a1a22', hat='hatpropeller', long=True, belt=False)
    sparkle(s, [(0, 2.9, 1.5, 1.8)])
    return s, None
def b_daily():
    s = shield('blue')
    star(s, (0, 0.1, -1.2), 3.5)
    s.add('goldkey', base=T(0, 0, 1.0) @ turn(0, 14, -28) @ Matrix.Scale(1.75, 4) @ T(0, -2, 0))
    sparkle(s, [(-2.6, 2.2, 1.5, 1.4), (2.6, -1.8, 1.5, 1.2)])
    return s, None
def b_night():
    s = shield('night')
    s.shape('ball', T(-0.9, 1.5, -2.4), (4.4, 4.4, 0.6), 'ffd95a', glow=0.55)
    for x, y, k in ((2.3, 2.6, 0.5), (3.2, 1.0, 0.35), (1.6, 3.3, 0.3), (-3.3, -0.6, 0.35)):
        s.shape('ball', T(x, y, -1.6), (k, k, k), 'fffbe0', glow=3)
    s.add('lantern', (2.0, -4.1, 0), 0, 0.74)
    s.kid((-0.9, -4.5, 0.6), 10, 1.12, {'head': (0, 0, 5), 'armL': (-150, 0, 26), 'armR': (-20, 0, -16)}, hat='hatnightcap', shirt='5a8af0', sleeve='fff4e2', legs='5a8af0', belt=False)
    return s, None
def b_week():
    s = shield('purple')
    s.add('balloons', base=T(0, 0.5, -1.2) @ Matrix.Scale(0.95, 4) @ T(0, -6.4, 0))
    s.add('hatcake', base=T(0, -2.1, 0.9) @ turn(12, 0, 0) @ Matrix.Scale(2.3, 4) @ T(0, -0.4, 0))
    return s, None
def b_album():
    s = shield('purple')
    for side in (-1, 1):  # an open book, and somebody looks out
        m = T(0, -1.9, 0.5) @ turn(58) @ turn(0, 0, side * 9)
        s.shape('box', m @ T(side * 1.62, -0.18, 0), (3.3, 0.2, 3.0), 'd8324a')
        s.shape('box', m @ T(side * 1.52, 0, 0), (3.0, 0.3, 2.7), 'fff6e0')
        for i, (x, z, c) in enumerate(((0.85, -0.7, 'ff5a6e'), (2.2, -0.7, '3fb8f0'), (0.85, 0.65, '4bc86a'), (2.2, 0.65, 'ffb52e'))):  # stickers
            s.shape('rod', m @ T(side * x, 0.17, z), (1.0, 0.06, 1.0), c)
            s.add('star', base=m @ T(side * x, 0.24, z) @ turn(-90) @ Matrix.Scale(0.34, 4) @ T(0, -2.32, 0))
    for x, n, r in ((-1.75, 'runner', 16), (1.75, 'cook', -16)):
        face(s, n, 2.3, (x * 1.05, 0.9), r, z=-1.0)
    face(s, 'walker', 3.3, (0, 1.1), 4, z=0.1)
    return s, None
def b_encore():
    s = shield('red')
    who = s.kid((0, -6.8, 0), 8, 1.48, {'head': (0, 0, 4), 'armL': (-150, 0, 20), 'armR': (-150, 0, -20)}, hat=None, vest='ffb52e')
    s.add('hatstars', base=who['head'] @ T(0, 1.78, 0) @ Matrix.Scale(0.85, 4))
    return s, None
def b_encore5():
    s = shield('gold')
    s.add('hattrophy', base=T(0, -1.0, 0.4) @ turn(8, -12, 0) @ Matrix.Scale(2.7, 4) @ T(0, -0.72, 0))
    for x, y, k in ((-2.75, 1.55, 0.52), (-1.5, 2.45, 0.6), (0, 2.8, 0.7), (1.5, 2.45, 0.6), (2.75, 1.55, 0.52)):  # five encores
        star(s, (x, y, 0.5), k, -x * 9)
    return s, None
def level(n, who, kind, high=4.2, at=(0, 0.55), **k):  # the boss you beat there
    def make():
        s = shield(kind)
        face(s, who, high, at, **k)
        return s, (str(n), (0.5, 0.83), 0.23, GOLD, {})
    return make

SHOP = {f.__name__: f for f in (revive, starter, revives, coins1, coins2, bolts1, bolts2, double, vip, season, bundle)}
BADGES = {
    'first': b_first, 'boss': b_boss, 'team': b_team, 'daily': b_daily, 'night': b_night, 'level10': level(10, 'tyreking', 'green'), 'level20': level(20, 'ringmaster', 'green', 6.3, (0, 1.0)),
    'level30': level(30, 'queen', 'blue', 5.0, (0, 0.8)), 'level40': level(40, 'dj', 'blue'), 'level50': level(50, 'purl', 'purple', 3.8), 'level60': level(60, 'mayor', 'gold', 5.6, (0, 0.9)),
    'week': b_week, 'album': b_album, 'encore': b_encore, 'encore5': b_encore5,
}

def draw(folder, key, make):
    from PIL import Image, ImageChops, ImageFilter
    s, text = make()
    r = s.sc.render
    r.threads_mode, r.threads = 'FIXED', 2
    raw = s.shoot((0, 3.4, 21), (0, 0, 0), 29, key, 24) if folder == 'shop' else s.shoot((0, 0, 30), (0, 0, 0), 18.4, key, 24)
    im = Image.open(raw).convert('RGBA')
    back, soft = behind(*s.back, im.width), im.width // 60
    shade = Image.new('RGBA', im.size, (30, 8, 50, 0))
    shade.putalpha(ImageChops.offset(im.getchannel('A'), 0, soft).filter(ImageFilter.GaussianBlur(soft)).point(lambda v: int(v * 0.4)))
    for q in (shade, im):
        back.alpha_composite(q)
    back.save(raw)
    im = A.polish(raw, light=1.0, edge=0.1)
    if text:
        t, at, high, col, more = text
        A.words(im, t, at, high, col, hop=0.02, **more)
    os.makedirs(f'{OUT}/{folder}', exist_ok=True)
    im.convert('RGB').resize((512, 512), 1).save(f'{OUT}/{folder}/{key}.png', optimize=True)
    os.remove(raw)

def sheet(folder, keys):  # as Roblox shows them: cut to the circle, big and small
    from PIL import Image, ImageDraw
    n, w = 4, 300
    im = Image.new('RGB', (n * (w + 110), -(-len(keys) // n) * w), '#232527')
    m = Image.new('L', (2048, 2048))
    ImageDraw.Draw(m).ellipse((0, 0, 2047, 2047), fill=255)
    for i, k in enumerate(keys):
        p = Image.open(f'{OUT}/{folder}/{k}.png')
        for q, dx in ((w - 10, 0), (100, w)):
            im.paste(p.resize((q, q), 1), (i % n * (w + 110) + dx, i // n * w), m.resize((q, q), 1))
    im.save(f'{os.environ["SHEETS"]}/sheet_{folder}.png')

if __name__ == '__main__':
    want = sys.argv[1:]
    for folder, all_ in (('shop', SHOP), ('badges', BADGES)):
        keys = [k for k in all_ if k in want or folder in want or 'all' in want]
        for k in keys if os.environ.get('SHEET') != '1' else ():
            draw(folder, k, all_[k])
        if keys and os.environ.get('SHEETS'):
            sheet(folder, keys)
