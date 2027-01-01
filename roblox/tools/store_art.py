"""The icon and the store pictures, made from the game's own models.
python3 tools/store_art.py NAME...   names: icon horde bosses moving things friends, or translate for the words in other languages. FAST=1 draws a small, rough one.
Writes store/NAME.png. store/plain/NAME.jpg is the same picture without words, for other languages.
Everything is in the game's directions: x right, y up, z towards the camera. Figures look along +z."""
import importlib, math, os, random, re, sys
import bpy
import numpy as np
from mathutils import Matrix, Vector
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
M = importlib.import_module('blender-models')
MESH, OUT = HERE + '/../src/shared/Mesh', os.environ.get('OUT', HERE + '/../store')
FAST = os.environ.get('FAST') == '1'
C = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
rad, V3 = math.radians, Vector
lin = lambda c: np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
def hx(h):
    return tuple(lin(np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])))
def turn(rx=0, ry=0, rz=0):
    return Matrix.Rotation(rad(ry), 4, 'Y') @ Matrix.Rotation(rad(rx), 4, 'X') @ Matrix.Rotation(rad(rz), 4, 'Z')
def root(at, ry=0, s=1, rx=0, rz=0):
    return Matrix.Translation(V3(at)) @ turn(rx, ry, rz) @ Matrix.Scale(s, 4)


class Stage:
    def __init__(s, w, h, sky, haze, far=(60, 170), much=0.75, sun=(-0.5, 0.75, 0.6), warm='ffe3bd', key=4.0, rim='ff9a5a', rimat=(0.4, 0.45, -1), rimkey=5.0, fill='8f86c8', fillkey=0.9):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        s.sc, s.mats, s.meshes, s.w, s.h = bpy.context.scene, {}, {}, w, h
        s.haze, s.far, s.much = hx(haze), far, much
        W = s.sc.world = bpy.data.worlds.new('w')
        W.use_nodes = True
        t, L = W.node_tree, W.node_tree.links
        light = t.nodes['Background']
        light.inputs[0].default_value, light.inputs[1].default_value = (*hx(fill), 1), fillkey
        seen, tc, sep, ramp, mix, path = (t.nodes.new('ShaderNode' + k) for k in ('Background', 'TexCoord', 'SeparateXYZ', 'ValToRGB', 'MixShader', 'LightPath'))
        L.new(tc.outputs['Window'], sep.inputs[0]), L.new(sep.outputs['Y'], ramp.inputs[0]), L.new(ramp.outputs[0], seen.inputs[0])
        e = ramp.color_ramp.elements
        while len(e) < len(sky):
            e.new(0.5)
        for q, (at, c) in zip(e, sky):
            q.position, q.color = at, (*hx(c), 1)
        L.new(path.outputs['Is Camera Ray'], mix.inputs[0]), L.new(light.outputs[0], mix.inputs[1]), L.new(seen.outputs[0], mix.inputs[2])
        L.new(mix.outputs[0], t.nodes['World Output'].inputs[0])
        for way, col, power, soft in ((sun, warm, key, 0.08), (rimat, rim, rimkey, 0.15)):
            o = bpy.data.objects.new('sun', bpy.data.lights.new('sun', 'SUN'))
            o.data.energy, o.data.color, o.data.angle = power, hx(col), soft
            o.rotation_euler = (C.to_3x3() @ V3(way)).to_track_quat('Z', 'Y').to_euler()
            s.sc.collection.objects.link(o)

    def mat(s, col=None, tint=None, glow=0, rough=0.6, clear=1):
        key = (col, tint, glow, rough, clear)
        if key in s.mats:
            return s.mats[key]
        m = bpy.data.materials.new('m')
        m.use_nodes = True
        t, L = m.node_tree, m.node_tree.links
        b, out = t.nodes['Principled BSDF'], t.nodes['Material Output']
        b.inputs['Roughness'].default_value, b.inputs['Alpha'].default_value = rough, clear
        if col:
            b.inputs['Base Color'].default_value = (*hx(col), 1)
        else:
            a = t.nodes.new('ShaderNodeVertexColor')
            a.layer_name = 'C'
            src = a.outputs[0]
            if tint:
                x = t.nodes.new('ShaderNodeVectorMath')
                x.operation = 'MULTIPLY'
                x.inputs[1].default_value = hx(tint)
                L.new(src, x.inputs[0])
                src = x.outputs[0]
            L.new(src, b.inputs['Base Color'])
        if glow:
            b.inputs['Emission Color'].default_value, b.inputs['Emission Strength'].default_value = (*hx(col), 1), glow
        elif clear == 1:  # far things fade into the evening air
            cam, rng, em, mix = (t.nodes.new('ShaderNode' + k) for k in ('CameraData', 'MapRange', 'Emission', 'MixShader'))
            rng.inputs[1].default_value, rng.inputs[2].default_value, rng.inputs[4].default_value = *s.far, s.much
            em.inputs[0].default_value = (*s.haze, 1)
            L.new(cam.outputs['View Distance'], rng.inputs[0]), L.new(rng.outputs[0], mix.inputs[0])
            L.new(b.outputs[0], mix.inputs[1]), L.new(em.outputs[0], mix.inputs[2]), L.new(mix.outputs[0], out.inputs[0])
        s.mats[key] = m
        return m

    def put(s, mesh, m, mat, shadow=True):
        o = bpy.data.objects.new('o', mesh)
        s.sc.collection.objects.link(o)
        o.matrix_world = C @ m
        if not mesh.materials:
            mesh.materials.append(None)
        o.material_slots[0].link, o.material_slots[0].material = 'OBJECT', mat
        o.visible_shadow = shadow
        return o

    def load(s, name):  # the pieces of a model of the game, each with its joint
        if name not in s.meshes:
            rows = []
            for row in open(f'{MESH}/{name}.luau').read().split('\n'):
                if 'data = "' not in row:
                    continue
                num = lambda k: float(re.search(r'\b%s = (-?[\d.e-]+)' % k, row).group(1))
                p, n, c, f, pal = M.read(re.search(r'data = "([^"]*)"', row).group(1))
                me = bpy.data.meshes.new(name)
                me.from_pydata((p * num('half') / 32000 + [num('x'), num('y'), num('z')]).tolist(), [], f.tolist())
                a = me.color_attributes.new('C', 'FLOAT_COLOR', 'POINT')
                a.data.foreach_set('color', np.c_[lin(pal[c] / 255), np.ones(len(p))].ravel())
                me.polygons.foreach_set('use_smooth', [True] * len(me.polygons))
                me.normals_split_custom_set_from_vertices((n / np.maximum(1e-6, np.linalg.norm(n, axis=1, keepdims=True))).tolist())
                j, up, pv = (re.search(k, row) for k in (r'joint = "(\w+)"', r'up = "(\w+)"', r'pivot = \{([^}]*)\}'))
                rows.append((me, j and j.group(1), up and up.group(1), V3([float(x) for x in pv.group(1).split(',')]) if pv else V3()))
            s.meshes[name] = rows
        return s.meshes[name]

    def add(s, name, at=(0, 0, 0), ry=0, size=1, pose=None, tint=None, rx=0, rz=0, base=None):
        base, pose, done, rows = (base or root(at, ry, size, rx, rz)), pose or {}, {}, s.load(name)
        info = {j: (up, pv) for _, j, up, pv in rows if j}
        def world(j):
            if not j or j not in info:
                return base
            if j not in done:
                up, pv = info[j]
                done[j] = world(up) @ Matrix.Translation(pv) @ turn(*pose.get(j, (0, 0, 0))) @ Matrix.Translation(-pv)
            return done[j]
        for me, j, _, _ in rows:
            s.put(me, world(j), s.mat(tint=tint))
        return world

    def shape(s, kind, m, size, col, bevel=0.12, **k):
        key = (kind, tuple(round(x, 3) for x in size) if kind == 'box' else 0, bevel)
        if key not in s.meshes:
            if kind == 'box':
                bpy.ops.mesh.primitive_cube_add(size=1)
                o = bpy.context.object
                o.data.transform(Matrix.Diagonal((*size, 1)))
                if bevel:
                    b = o.modifiers.new('b', 'BEVEL')
                    b.width, b.segments = min(bevel, min(size) * 0.49), 4
            elif kind == 'ball':
                bpy.ops.mesh.primitive_uv_sphere_add(radius=0.5, segments=40, ring_count=20)
            elif kind == 'rod':  # along y
                bpy.ops.mesh.primitive_cylinder_add(radius=0.5, depth=1, vertices=40)
                bpy.context.object.data.transform(Matrix.Rotation(rad(90), 4, 'X'))
            elif kind == 'tip':
                bpy.ops.mesh.primitive_cone_add(radius1=0.5, depth=1, vertices=20)
                bpy.context.object.data.transform(Matrix.Rotation(rad(-90), 4, 'X'))
            o = bpy.context.object
            me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
            bpy.data.objects.remove(o)
            me.polygons.foreach_set('use_smooth', [kind != 'box' or bevel > 0] * len(me.polygons))
            s.meshes[key] = me
        if kind != 'box':
            m = m @ Matrix.Diagonal((*size, 1))
        return s.put(s.meshes[key], m, s.mat(col, **k), k.get('glow', 0) == 0)

    def ring(s, at, r, col, thick=0.25, glow=2.5, fill=None):  # a warning on the street
        bpy.ops.mesh.primitive_torus_add(major_radius=r, minor_radius=thick, major_segments=80, minor_segments=8)
        o = bpy.context.object
        me = o.data
        bpy.data.objects.remove(o)
        s.put(me, Matrix.Translation(V3(at)) @ Matrix.Rotation(rad(90), 4, 'X') @ Matrix.Diagonal((1, 1, 0.3, 1)), s.mat(col, glow=glow), False)
        if fill:
            s.shape('rod', Matrix.Translation(V3(at)), (r * 2, 0.05, r * 2), col, clear=fill, glow=0.6)

    def streak(s, a, b, col='ffd84a', r=0.16, glow=5):  # something fast from a to b
        a, b = V3(a), V3(b)
        q = (b - a).to_track_quat('Y', 'Z').to_matrix().to_4x4()
        s.shape('tip', Matrix.Translation((a + b) / 2) @ q @ Matrix.Rotation(math.pi, 4, 'X'), (r * 2, (b - a).length, r * 2), col, glow=glow)

    def sun(s, x=0, y=16, z=-210, size=86, col='ffe08a', halo='ffb45e'):  # low over the end of the street, so that everything stands out
        for k, c, g, q in ((1, col, 0.35, 1), *((1 + i * 0.07, halo, 0.3, 0.085) for i in range(1, 14))):
            s.shape('rod', Matrix.Translation(V3((x, y, z - k))) @ turn(90), (size * k, 0.1, size * k), c, glow=g, clear=q).visible_diffuse = False

    def burst(s, at, size=1, seed=1, cols=('fff6c8', 'ffc62e', 'ff7a2e'), smoke='7a5a9a', bits=14):  # a bang: a star of light, smoke, pieces
        rng, at = random.Random(seed), V3(at)
        way = lambda: V3((rng.gauss(0, 1), rng.gauss(0.25, 1), rng.gauss(0, 1))).normalized()
        for i in range(16 if smoke else 0):
            d = way()
            r = rng.uniform(0.7, 1.5) * size
            s.shape('ball', Matrix.Translation(at + d * size * rng.uniform(1.3, 2.1) + V3((0, 0, -0.7 * size))), (r, r, r), smoke, rough=1)
        for k, c, g in ((2.5, cols[2], 1.8), (1.8, cols[1], 2.4), (1.1, cols[0], 4)):
            for i in range(18):
                d = way()
                s.streak(at, at + d * size * k * rng.uniform(0.8, 1.25), c, 0.26 * size, g)
        for i in range(bits):
            a = at + way() * size * rng.uniform(2.2, 4)
            s.shape('box', Matrix.Translation(a) @ turn(*(rng.uniform(0, 360) for _ in range(3))), (0.3 * size,) * 3, rng.choice(cols[1:] + ('6a5c86',)), bevel=0.05, glow=0.9)

    def street(s, road='5b4a78', line='ffd9a0', walk='d99a86', shops=(('shop0', 'shop2', 'shop1'), ('shop2', 'shop3', 'shop0')), leaf='ff8a3d', wide=17, deep=5, cross=-6):
        flat = lambda x, z, w, d, y, c: s.shape('box', Matrix.Translation(V3((x, y - 0.5, z))), (w, 1, d), c, bevel=0)
        flat(0, -100, 700, 460, 0, road)
        for side in (-1, 1):
            flat(side * (wide + 100), -100, 200, 460, 0.55, walk)
            s.shape('box', Matrix.Translation(V3((side * (wide + 0.3), 0.2, -100))), (1, 0.9, 460), 'f3dcc4', bevel=0.12)
            for i in range(deep):
                z = -8 - i * 33
                s.add(shops[(side + 1) // 2][i % 3], (side * (wide + 21), 0.5, z), -side * 90)
                s.add('lamp', (side * (wide + 2.2), 0.5, z + 17), 90 + side * 90)
                s.add('tree', (side * (wide + 6), 0.5, z + 17), 40 * i, tint=leaf)
        for i in range(9):
            flat(-wide + 2.2 + i * (wide * 2 - 4.4) / 8, cross, 2.1, 7, 0.04, line)
        for i in range(9):
            flat(0, cross - 12 - i * 13, 0.7, 6, 0.04, line)
        for i in range(deep):  # lights across the street
            for q in range(17):
                u = q / 16 * 2 - 1
                s.shape('ball', Matrix.Translation(V3((u * (wide + 2), 15.5 + u * u * 3.4, -18 - i * 33))), (0.75, 0.9, 0.75), ('ffd23e', 'ff6fae', '4bd8e8')[q % 3], glow=1.6)

    def horde(s, spots, kinds, look, seed=1, size=1):
        rng = random.Random(seed)
        for i, (x, z) in enumerate(spots):
            k = kinds[i % len(kinds)]
            step = rng.uniform(-1, 1)
            up = lambda: rng.uniform(-105, -45)
            pose = {'body': (rng.uniform(2, 14), rng.uniform(-10, 10), rng.uniform(-8, 8)), 'head': (rng.uniform(-22, -4), rng.uniform(-15, 15), rng.uniform(-18, 18)),
                'legL': (step * 28, 0, 0), 'legR': (-step * 28, 0, 0), 'shinL': (max(0, step) * 30, 0, 0), 'shinR': (max(0, -step) * 30, 0, 0),
                'armL': (up(), 0, rng.uniform(0, 25)), 'armR': (up(), 0, rng.uniform(-25, 0)), 'foreL': (rng.uniform(-35, 0), 0, 0), 'foreR': (rng.uniform(-35, 0), 0, 0)}
            if k in ('mutt', 'gobbler'):
                pose = {'head': (-8, 0, rng.uniform(-12, 12))}
            s.add(k, (x, 0, z), math.degrees(math.atan2(look[0] - x, look[1] - z)) + rng.uniform(-12, 12), size * rng.uniform(0.95, 1.12), pose)

    def kid(s, at, ry=0, size=1, pose=None, skin='f2b98f', shirt='e8413c', sleeve='fff4e2', legs='2f4f9e', shoe='fff4e2', hair='5a3220', hat='hardhat', mood='brave', item=None, belt=True, long=False, vest=None, rx=0):
        """The player: a figure of plain blocks, as in Roblox, with clothes and a face of its own"""
        P, base = pose or {}, root(at, ry, size, rx)
        def j(up, pv, k):
            return up @ Matrix.Translation(V3(pv)) @ turn(*P.get(k, (0, 0, 0)))
        body = j(base, (0, 2, 0), 'body')
        head = j(body, (0, 2.02, 0), 'head')
        T = lambda *p: Matrix.Translation(V3(p))
        B = lambda m, p, z, c, b=0.14, **k: s.shape('box', m @ T(*p), z, c, bevel=b, **k)
        B(body, (0, 1, 0), (2, 2, 1.05), shirt, 0.2)
        if vest:
            for x in (-0.62, 0.62):
                B(body, (x, 1.02, 0), (0.42, 2.03, 1.14), vest, 0.06)
        if belt:
            s.add('toolbelt', base=body @ T(0, 0.12, 0) @ Matrix.Scale(0.62, 4) @ T(0, -1.55, 0))
        B(head, (0, 0.78, 0), (1.6, 1.55, 1.5), skin, 0.36)
        if hair:
            B(head, (0, 1.12, -0.2), (1.76, 1.1, 1.4), hair, 0.36)
            for x in (-0.82, 0.82):
                B(head, (x, 0.9, 0.12), (0.16, 0.75, 0.5), hair, 0.07)
            if long:
                B(head, (0, 0.3, -0.62), (1.7, 1.9, 0.5), hair, 0.24)
        z = 0.75
        for x in (-0.36, 0.36):
            s.shape('ball', head @ T(x, 0.84, z - 0.02), (0.38, 0.5, 0.12), 'ffffff', rough=0.25)
            s.shape('ball', head @ T(x * 0.93, 0.82, z + 0.03), (0.25, 0.36, 0.08), '2a1a2e', rough=0.2)
            s.shape('ball', head @ T(x * 0.93 + 0.06, 0.92, z + 0.07), (0.09, 0.11, 0.04), 'ffffff', glow=0.7)
            tilt = 16 if mood == 'brave' else -14
            B(head @ T(x, 1.2, z + 0.02) @ turn(0, 0, tilt * (1 if x > 0 else -1)), (0, 0, 0), (0.46, 0.12, 0.1), hair or '3a2420', 0.05)
        if mood == 'brave':
            s.shape('ball', head @ T(0.06, 0.36, z), (0.66, 0.3, 0.07), '5a1f2a')
            B(head @ T(0.06, 0.43, z + 0.025), (0, 0, 0), (0.5, 0.11, 0.05), 'ffffff', 0.03)
        else:
            s.shape('ball', head @ T(0, 0.34, z), (0.56, 0.5, 0.07), '5a1f2a')
            s.shape('ball', head @ T(0, 0.22, z + 0.02), (0.34, 0.2, 0.06), 'ff7a86')
        if hat:
            fit = 0.62 if hat == 'hardhat' else 0.8
            low = min(v.co.y for me, *_ in s.load(hat) for v in me.vertices)
            s.add(hat, base=head @ T(0, 1.2 if hat == 'hardhat' else 1.36, 0.02) @ Matrix.Scale(fit, 4) @ T(0, -low, 0))
        out = {'head': head, 'body': body}
        for k, x in (('L', 1), ('R', -1)):
            a = j(body, (x * 1.42, 1.72, 0), 'arm' + k)
            f = j(a, (0, -0.82, 0), 'fore' + k)
            B(a, (0, -0.32, 0), (0.86, 1.2, 0.9), sleeve, 0.2)
            B(f, (0, -0.36, 0), (0.74, 1.1, 0.78), skin, 0.2)
            B(f, (0, -0.86, 0), (0.84, 0.5, 0.88), 'ffb52e', 0.18)
            l = j(base, (x * 0.5, 2, 0), 'leg' + k)
            n = j(l, (0, -0.95, 0), 'shin' + k)
            B(l, (0, -0.45, 0), (0.94, 1.25, 0.96), legs, 0.16)
            B(n, (0, -0.35, 0), (0.9, 1.0, 0.92), legs, 0.16)
            B(n, (0, -0.84, 0.1), (0.98, 0.42, 1.2), shoe, 0.16)
            out['hand' + k] = f @ T(0, -0.95, 0)
        for k, (what, sz) in (item or {}).items():
            s.add(what, base=out['hand' + k] @ turn(90, 0, 0) @ Matrix.Scale(sz, 4))
        return out

    def shoot(s, at, to, fov, name, samples=28, roll=0, blur=None):
        cam = bpy.data.objects.new('c', bpy.data.cameras.new('c'))
        s.sc.collection.objects.link(cam)
        s.sc.camera = cam
        a, b = C @ V3(at), C @ V3(to)
        cam.matrix_world = Matrix.Translation(a) @ (b - a).to_track_quat('-Z', 'Y').to_matrix().to_4x4() @ Matrix.Rotation(rad(roll), 4, 'Z')
        cam.data.sensor_fit, cam.data.clip_end = 'VERTICAL', 2000
        cam.data.angle = rad(fov)
        if blur:
            cam.data.dof.use_dof, cam.data.dof.focus_distance, cam.data.dof.aperture_fstop = True, blur[0], blur[1]
        r = s.sc.render
        r.engine, s.sc.cycles.samples, s.sc.cycles.use_denoising, s.sc.cycles.max_bounces = 'CYCLES', 16 if FAST else samples, True, 4
        s.sc.cycles.denoiser = 'OPENIMAGEDENOISE'
        k = 0.4 if FAST else 1
        r.resolution_x, r.resolution_y = int(s.w * k), int(s.h * k)
        s.sc.view_settings.view_transform = 'Standard'
        r.filepath = f'{OUT}/raw_{name}.png'
        bpy.ops.render.render(write_still=True)
        return r.filepath


# ---------- words on a picture ----------
def words(im, text, at, high, col=('fff6c8', 'ffc22e'), edge='2b1338', tilt=0, side='c2461e', hop=0.05, seed=2, eyes=False):
    """A logo: thick letters that hop up and down, with a side, a shine, a dark edge and a light line around it.
    at: the middle, 0 to 1 across the picture. high: letter size, as a share of its height. eyes: an eye in every O"""
    from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont
    k = 2  # drawn twice as big, then made smaller: clean edges
    H = im.height * k
    size = int(high * H)
    long = ImageFont.truetype(HERE + '/font/FredokaOne.ttf', size).getlength(text) + len(text) * size * 0.035 + size * 0.5
    size = int(size * min(1, im.width * k * 0.95 / long))  # long words in other languages get smaller letters
    f, rng = ImageFont.truetype(HERE + '/font/FredokaOne.ttf', size), random.Random(seed)
    e, deep, pad = int(size * 0.085), int(size * 0.09), int(size * 0.5)
    w, h = int(f.getlength(text) + len(text) * size * 0.035) + pad * 2, int(size * 1.25) + pad * 2
    mask, spots, x = Image.new('L', (w, h)), [], pad
    for n, c in enumerate(text):
        adv = f.getlength(c) + size * 0.035
        if c != ' ':
            g = Image.new('L', (w, h))
            ImageDraw.Draw(g).text((x, pad), c, font=f, fill=255)
            l, tp, r, b = g.getbbox()
            dy, mid = (1 if n % 2 else -1) * hop * size * 0.5, ((l + r) / 2, (tp + b) / 2)
            g = g.rotate(rng.uniform(-5, 5) if hop else 0, center=mid, translate=(0, dy), resample=Image.BICUBIC)
            mask = ImageChops.lighter(mask, g)
            if c == 'O' and eyes:
                spots.append((mid[0], mid[1] + dy, (r - l) * 0.335))
        x += adv
    def fat(m, by):
        out = m.filter(ImageFilter.GaussianBlur(by / 2.2))  # a round, soft growth
        return Image.fromarray((np.clip((np.asarray(out, float) - 9) * 9, 0, 255)).astype('uint8'))
    def down(m, by):
        out = m
        for q in range(0, by + 1, max(1, by // 24)):
            out = ImageChops.lighter(out, ImageChops.offset(m, 0, q))
        return out
    rgb = lambda c: np.array([int(c[i:i + 2], 16) for i in (0, 2, 4)], float)
    plain = lambda c: Image.new('RGBA', (w, h), (*rgb(c).astype(int), 255))
    body = down(mask, deep)
    dark = fat(body, e * 1.5)
    gaps = dark.point(lambda v: 255 if v > 127 else 0)  # small holes between the letters are filled
    ImageDraw.floodfill(gaps, (0, 0), 128)
    dark = ImageChops.lighter(dark, gaps.point(lambda v: 255 if v == 0 else 0).filter(ImageFilter.MaxFilter(15)))
    o = Image.new('RGBA', (w, h))
    o.paste(plain('ffffff'), (0, 0), fat(dark, e * 0.55))
    o.paste(plain(edge), (0, 0), dark)
    o.paste(plain(side), (0, 0), body)
    l, tp, r, b = mask.getbbox()
    y = np.clip((np.arange(h) - tp) / (b - tp), 0, 1)[:, None, None]
    face = Image.fromarray((rgb(col[0]) * (1 - y) + rgb(col[1]) * y).repeat(w, 1).astype('uint8')).convert('RGBA')
    o.paste(face, (0, 0), mask)
    rim = ImageChops.subtract(mask, ImageChops.offset(mask, int(size * 0.012), int(size * 0.03)))  # light on the upper edges
    o.paste(plain('ffffff'), (0, 0), rim)
    d = ImageDraw.Draw(o)
    for cx, cy, q in spots:
        oval = lambda x, y, r, c: d.ellipse((x - r, y - r, x + r, y + r), fill='#' + c)
        oval(cx, cy, q, edge), oval(cx, cy, q * 0.88, 'fff3c4'), oval(cx + q * 0.12, cy + q * 0.1, q * 0.55, 'ff7a1e'), oval(cx + q * 0.16, cy + q * 0.13, q * 0.3, '1c0f22'), oval(cx - q * 0.1, cy - q * 0.16, q * 0.16, 'ffffff')
    o = o.resize((w // k, h // k), Image.LANCZOS).rotate(tilt, expand=True, resample=Image.BICUBIC)
    shade = Image.new('RGBA', o.size, (20, 6, 40, 255))
    shade.putalpha(o.getchannel('A').filter(ImageFilter.GaussianBlur(14)).point(lambda v: int(v * 0.55)))
    x, y = int(at[0] * im.width - o.width / 2), int(at[1] * im.height - o.height / 2)
    for q, dy in ((shade, 14), (o, 0)):
        full = Image.new('RGBA', im.size)
        full.paste(q, (x, y + dy))
        im.alpha_composite(full)


def polish(path, light=1.05, colour=1.14, edge=0.28):
    """Bloom around bright things, a little more colour, darker corners"""
    from PIL import Image, ImageChops, ImageEnhance, ImageFilter
    im = Image.open(path).convert('RGB')
    a = np.asarray(im, float)
    glow = Image.fromarray((np.clip(a - 205, 0, 50) * 2.2).astype('uint8')).filter(ImageFilter.GaussianBlur(im.height / 60))
    im = ImageChops.screen(im, glow)
    im = ImageEnhance.Brightness(ImageEnhance.Color(im).enhance(colour)).enhance(light)
    im = ImageEnhance.Contrast(im).enhance(1.06)
    y, x = np.mgrid[-1:1:im.height * 1j, -1:1:im.width * 1j]
    v = 1 - edge * np.clip((x * x + y * y) / 2 - 0.25, 0, 1)
    return Image.fromarray(np.clip(np.asarray(im, float) * v[..., None], 0, 255).astype('uint8')).convert('RGBA')


SUNSET = ((0.0, 'ffb066'), (0.45, 'ffb066'), (0.62, 'ff7d6b'), (0.8, 'a04c9c'), (1.0, '4a2c86'))
MOB = ['walker', 'runner', 'walker2', 'mutt', 'walker3', 'brute', 'walker4', 'runner2', 'gran', 'cook', 'gobbler', 'spitter', 'runner3', 'lid', 'nurse', 'courier']
def crowd(rows, wide=14, near=-9, gap=5.2, seed=3, hole=0):
    rng, out = random.Random(seed), []
    for r in range(rows):
        n = int(wide * 2 / 4.1)
        for i in range(n):
            x = -wide + (i + 0.5) * wide * 2 / n + rng.uniform(-0.9, 0.9)
            if abs(x) >= hole or r > 2:
                out.append((x, near - r * gap + rng.uniform(-1.4, 1.4)))
    return out
RUN = {'body': (12, 0, 0), 'head': (-10, 0, 0), 'legL': (-62, 0, 0), 'shinL': (55, 0, 0), 'legR': (38, 0, 0), 'shinR': (62, 0, 0)}


GRAB = {'body': (20, 0, -3), 'head': (-14, 0, 6), 'armL': (-112, 0, 30), 'foreL': (-50, 0, 0), 'armR': (-112, 0, -30), 'foreR': (-50, 0, 0), 'legL': (-24, 0, 0), 'legR': (24, 0, 0)}
FLY = {'armL': (-150, 0, 40), 'armR': (-140, 0, -40), 'legL': (-40, 0, 20), 'legR': (30, 0, -20), 'head': (20, 0, 10)}
DUSK = ((0.0, 'ffa95e'), (0.42, 'ffa95e'), (0.6, 'ff6a6e'), (0.8, '9a3f9e'), (1.0, '3c2382'))


# Roblox's rules for icons and store pictures: no gun pointed at a figure or at the viewer, no brains, no wounds
def icon():
    s = Stage(1024, 1024, ((0, 'ffb35c'), (0.36, 'ffb35c'), (0.62, 'ff5f78'), (1, '4a2496')), 'ff8a66', far=(20, 70), much=0.85, key=4.4, rim='ffb04a', rimkey=9, fill='7d78cc')
    s.street(deep=4, wide=15, cross=3)
    s.sun(-9, 26, size=84)
    s.add('walker', (-1.0, 0, -3.2), 7, 2.05, {**GRAB, 'body': (24, 0, -5), 'head': (-20, 4, 9), 'armL': (-122, 0, 36), 'foreL': (-38, 0, 0), 'armR': (-118, 0, -34), 'foreR': (-44, 0, 0)})
    s.horde([(-8, -8), (7.8, -6), (-12, -14), (11.5, -13), (5.5, -15), (-5.5, -16), (14, -21), (-15, -21), (1, -22), (9, -26), (-9, -27)], ['runner', 'walker2', 'foreman', 'tyreking', 'gran', 'cook'], (0, 6), 5, 1.2)
    s.kid((1.25, 0.1, 7.0), -8, 0.94, {**RUN, 'body': (22, 0, -8), 'head': (-20, 8, 7), 'armL': (-70, 50, 0), 'foreL': (-70, 0, 0), 'armR': (-96, -8, -34), 'foreR': (-42, 0, 0)}, mood='oh', vest='ffb52e')
    s.add('dog', (-2.1, 1.5, 7.6), 20, 0.92, {'body': (-10, 0, 0), 'head': (-8, -6, 8), 'tail': (0, 0, 24), 'fl': (-50, 0, 0), 'fr': (-30, 0, 0), 'bl': (40, 0, 0), 'br': (25, 0, 0)})
    return s.shoot((0.1, 4.6, 16.6), (-0.1, 5.6, 0), 44, 'icon', 56, roll=-6, blur=(10.5, 0.5))


def horde():
    s = Stage(1920, 1080, DUSK, 'ff8a66', far=(40, 140), much=0.7, rim='ffb04a', rimkey=8, fill='7d78cc')
    s.street(cross=2)
    s.sun(0, 24, size=70)
    spots = crowd(14, 16, -10, 3.9, seed=4)
    s.horde([p for p in spots if not (abs(p[0] - 9) < 3 and p[1] > -14)], MOB, (-2, 8), 4, 1.08)
    s.add('foreman', (-11, 0, -30), 14, 2.15, {**GRAB, 'armR': (-50, 0, -34)})
    s.add('tyreking', (9, 0, -31), -12, 2.15, {**GRAB, 'armL': (-60, 0, 30)})
    s.kid((-4.2, 0, 5.4), 180 - 36, 1.05, {'body': (10, 0, 4), 'head': (-4, 16, 0), 'legL': (-46, 0, 8), 'shinL': (30, 0, 0), 'legR': (34, 0, -8), 'shinR': (20, 0, 0), 'armR': (-172, 0, -16), 'armL': (-60, 0, 42), 'foreL': (-50, 0, 0)}, item={'R': ('nail', 1.15)}, vest='ffb52e')
    s.burst((9.4, 2.8, -12), 1.25, 4)
    for k, at, rx, rz in (('walker', (0.6, 7.2, -14), -40, 50), ('runner', (13.4, 5.6, -11), -30, -46)):
        s.add(k, at, 20, 1.1, FLY, rx=rx, rz=rz)
    s.add('dog', (2.4, 0, 4.6), 160, 1.05, {'body': (-8, 0, 0), 'head': (-10, 10, 8), 'tail': (0, 0, 24), 'fl': (-50, 0, 0), 'fr': (-30, 0, 0), 'bl': (40, 0, 0), 'br': (25, 0, 0)})
    return s.shoot((0.2, 7.0, 20.5), (0.2, 6.1, -10), 47, 'horde', roll=2)


def bosses():
    s = Stage(1920, 1080, ((0, 'ff8f6b'), (0.4, 'ff7f6b'), (0.62, 'b53a92'), (1, '24165e')), 'c2507f', far=(45, 130), much=0.55, rim='ffa05a', rimkey=9, fill='8078d0', fillkey=0.75)
    s.street(road='463a72', deep=4, wide=22, cross=3)
    s.sun(0, 44, size=110, col='ffb06a', halo='ff6f7a')
    up = lambda l, r, h=-10, b=8: {'body': (b, 0, 0), 'head': (h, 0, 0), 'armL': (l, 0, 24), 'armR': (r, 0, -24), 'foreL': (-24, 0, 0), 'foreR': (-24, 0, 0)}
    for k, x, z, ry, sz, p in (('foreman', -6.2, -1, 14, 1.05, up(-90, -30, -12)), ('slobber', 6.4, -1, -12, 1.08, {'head': (-6, 0, 0)}), ('frost', 13.1, -2, -20, 1.02, up(-50, -20)), ('ringmaster', -12.4, -2, 20, 0.97, {}),
            ('mayor', 0, -6, 0, 1.12, up(-60, -30, -8, 4)), ('oak', -10.2, -10, 12, 1.65, up(-60, -30)), ('tyreking', 10.2, -10, -12, 1.6, up(-30, -60)), ('queen', -19.5, -9, 24, 1.45, {}), ('captain', 19.5, -9, -24, 1.5, up(-30, -50)),
            ('purl', -8.2, -22, 6, 2.3, {}), ('suds', 8.2, -22, -6, 2.3, up(-60, -60)), ('dj', 18.5, -22, -14, 2.25, {}), ('gong', -18.5, -22, 14, 2.1, {}), ('professor', 0, -20, 0, 2.75, {})):
        s.add(k, (x, 0, z), ry, sz, p)
    s.kid((0, 0, 5.4), 180, 0.84, {'legL': (0, 0, 12), 'legR': (0, 0, -12), 'armR': (-26, 0, -22), 'armL': (-150, 0, 20), 'head': (-10, 0, 0)}, item={'R': ('nail', 1.05)}, vest='ffb52e')
    return s.shoot((0, 6.2, 25.5), (0, 8.6, -8), 41.5, 'bosses')


def moving():
    s = Stage(1920, 1080, DUSK, 'ff8a66', far=(45, 150), much=0.7, rim='ffb04a', rimkey=8, fill='7d78cc')
    s.street(cross=-4)
    s.sun(8, 22, size=72)
    s.horde([(x, z) for x, z in crowd(10, 16, -15, 4.2, 7)], MOB[::-1], (0, 6), 9, 1.08)
    for i, (x, z, y, sz) in enumerate(((-7.6, 1, 2.2, 1.25), (9.6, -1, 7.0, 1.2), (-13, -9, 7.2, 1.2), (-3.0, -10, 7.4, 1.2), (13.5, -10, 4.2, 1.2))):
        s.ring((x, 0.12, z), 3.5, 'ff3030', 0.22, 3, 0.4)
        s.add('tyre', (x, y - 2.2 * sz, z), (70, 35, 50, 20, 100)[i], sz, rx=(14, -20, 24, 10, -16)[i], rz=(16, 24, -20, 30, 12)[i])
        for q in (-1, 0, 1) if i else ():
            s.streak((x + q, y + 3, z), (x + q, y + 8 - abs(q) * 2, z), 'ffe9c8', 0.09, 1.2)
    s.burst((-7.4, 0.3, 4.0), 0.85, 9, smoke=None, bits=22)  # the first one has landed
    for r, c in ((4.6, 'ffd9a0'), (5.8, 'ff9a5a')):
        s.ring((-7.6, 0.1, 1), r, c, 0.12, 2)
    s.add('runner', (-10.0, 5.2, -2.5), 30, 1.1, FLY, rx=-20, rz=48)
    s.add('mutt', (11.4, 0.4, 0.5), -58, 1.1, {'body': (-12, 0, 0), 'head': (-10, 0, 0)})
    s.kid((1.2, 0.5, 6.6), 14, 1.1, {**RUN, 'body': (24, 0, -8), 'head': (-20, -14, 8), 'armL': (-80, 0, 16), 'foreL': (-76, 0, 0), 'armR': (60, 0, -20), 'foreR': (-80, 0, 0)}, mood='oh', vest='ffb52e')
    return s.shoot((-0.4, 4.6, 20), (0.1, 5.7, -4), 45, 'moving', roll=-4)


def things():
    s = Stage(1920, 1080, ((0, '8a5be8'), (0.42, '7a4fe0'), (0.68, '4427a0'), (1, '1d1450')), '7048c8', far=(40, 120), much=0.6, warm='fff0dc', rim='4be0ff', rimkey=8, fill='8078dc', fillkey=0.85)
    s.street(road='4a4590', line='6ff0ea', walk='8a7ad0', leaf='ff7fc0', deep=4)
    s.sun(0, 26, size=76, col='b890ff', halo='8a6aff')
    s.horde([(x, z) for x, z in crowd(10, 16, -11, 4.2, 11, 3)], MOB, (0, 0), 6, 1.08)
    s.burst((-10, 4.6, -6.5), 1.2, 3, ('ffffff', '6ff0ff', '4b8cff'), smoke='5a48b0')
    s.burst((10.2, 8.0, -7.5), 1.25, 8, smoke='5a48b0')
    for k, at, ry, rx, rz in (('walker', (-12.4, 6.4, -5), 30, -40, 42), ('runner', (13.2, 5.4, -6), -30, -20, -50), ('walker2', (5.4, 7.0, -9), 10, -60, 20), ('walker3', (-5.6, 7.2, -9), -20, -50, -24)):
        s.add(k, at, ry, 1.1, FLY, rx=rx, rz=rz)
    s.kid((0, 0.1, 3.4), 0, 1.3, {'body': (-4, 0, 0), 'legL': (-10, 0, 15), 'legR': (6, 0, -15), 'armR': (-84, -30, 0), 'armL': (-166, 0, 24), 'head': (0, 0, 5)}, item={'R': ('nail', 1.1)}, vest='ffb52e')
    for r, c in ((5.2, '4be8ff'), (7.6, 'ff6fd0'), (10.2, '8a6aff')):
        s.ring((0, 0.1, 3), r, c, 0.16, 3)
    s.add('boombox', (-6.2, 0.1, 4.8), 24, 0.92)
    for i in range(3):  # the sound comes out
        for q in (-1, 1):
            s.shape('ball', Matrix.Translation(V3((-9.4 - i * 0.9, 5.2 + i * 1.0 + q * 0.4, 5.2))), (0.5 - i * 0.08,) * 3, ('ffd23e', 'ff6fae', '4be8ff')[i], glow=1.6)
    s.add('vacuum', (6.3, 0, 4.8), -34, 0.92)
    s.add('ball', (-10.6, 0.1, 0.6), 30, 1.1)
    s.add('gnome', (10.6, 0, 1.0), -20, 0.8)
    s.add('rocket', (5.9, 4.5, 1.2), 0, 1.2, rz=-46)
    for i in range(6):
        k = 1.05 - i * 0.14
        s.shape('ball', Matrix.Translation(V3((5.3 - i * 0.62, 4.0 - i * 0.5, 1.0))), (k, k, k), ('fff6c8', 'ffd84a', 'ffb52e', 'ff8a3d', 'ff6f5a', 'c86a8a')[i], glow=1.1)
    s.add('dog', (-2.9, 0, 7.0), 30, 0.85, {'head': (-8, 0, 0), 'tail': (0, 0, 24)})
    return s.shoot((0, 4.8, 24), (0, 5.9, -4), 40, 'things')


def friends():
    s = Stage(1920, 1080, ((0, 'ffd98f'), (0.4, 'ffd98f'), (0.64, '7fd0f4'), (1, '2f6fdc')), 'ffd29a', far=(45, 150), much=0.65, rim='ffd070', rimkey=8, fill='94a8e8', fillkey=0.9)
    s.street(road='6a5c86', leaf='ff9fc8', cross=6)
    s.sun(0, 26, size=72, col='fff2b8', halo='ffe08a')
    s.horde([(x, z) for x, z in crowd(12, 16, -9, 4, 13)], MOB, (0, 6), 12, 1.12)
    s.add('mayor', (-12.5, 0, -28), 10, 2.3, GRAB)
    s.add('slobber', (12.5, 0, -28), -10, 2.9, {'head': (-10, 0, 0)})
    step = lambda k, **p: {**RUN, 'body': (14, 0, 0), 'head': (-12, 0, 0), **({} if k else {'legL': RUN['legR'], 'legR': RUN['legL'], 'shinL': RUN['shinR'], 'shinR': RUN['shinL']}), **p}
    s.kid((-2.3, 0.45, 5.4), 8, 1.05, step(1, armR=(-158, -20, 0), foreR=(-8, 0, 0), armL=(50, 0, 16), foreL=(-80, 0, 0)), item={'R': ('nail', 0.9)}, vest='ffb52e')
    s.kid((2.3, 0.45, 5.4), -8, 1.05, step(0, armL=(-165, 0, 24), armR=(50, 0, -16), foreR=(-80, 0, 0)), skin='8a5536', shirt='22a7a0', sleeve='22a7a0', legs='463a72', hair='2a1a22', hat='hatpropeller', long=True, belt=False)
    s.kid((-7.0, 0.3, 3.4), 16, 1.05, step(0, armL=(-150, 20, 0), foreL=(-10, 0, 0), armR=(45, 0, -18), foreR=(-80, 0, 0)), skin='ffd9b8', shirt='8a5be0', sleeve='ffd23e', legs='3a3350', hair='e8813a', hat='hatbananas', long=True, item={'L': ('nail', 0.9)}, belt=False)
    s.kid((7.0, 0.3, 3.4), -16, 1.05, step(1, armR=(-150, -20, 0), foreR=(-10, 0, 0), armL=(45, 0, 18), foreL=(-80, 0, 0)), skin='c98a5e', shirt='ff6f5a', sleeve='fff4e2', legs='2f7a52', hair='3a2420', hat='hatcone', item={'R': ('nail', 0.9)}, belt=False)
    for x, z, k, r, sz in ((-4.7, 8.2, 'dog', 14, 0.95), (4.7, 8.2, 'cat', -14, 1.0), (0, 8.8, 'duck', 0, 0.95), (8.9, 7.0, 'raccoon', -22, 0.95), (-8.9, 7.0, 'tortoise', 22, 0.95)):
        s.add(k, (x, 0, z), r, sz)
    return s.shoot((0, 4.6, 24.5), (0, 5.7, -4), 41, 'friends')


GOLD, SEA = ('fffbd0', 'ffae12'), ('f4ffff', '3fe0ea')
TEXT = {
    'horde': (('HORDE STREET', (0.5, 0.155), 0.195, GOLD, 2, {'eyes': True}),),
    'bosses': (('14 CRAZY BOSSES', (0.5, 0.115), 0.15, GOLD, 0, {}),),
    'moving': (('KEEP MOVING!', (0.5, 0.155), 0.19, GOLD, 2, {}),),
    'things': (('SILLY WEAPONS', (0.5, 0.14), 0.175, SEA, -2, {'side': '1f5fb8'}),),
    'friends': (('TEAM UP WITH FRIENDS', (0.5, 0.125), 0.125, GOLD, 0, {}),),
}
OTHER = {  # the same words in the other languages of the game. HORDE STREET is a name and stays
    'de': {'bosses': '14 VERRÜCKTE BOSSE', 'moving': 'BLEIB IN BEWEGUNG!', 'things': 'VERRÜCKTE WAFFEN', 'friends': 'SPIEL MIT FREUNDEN'},
    'es': {'bosses': '14 JEFES LOCOS', 'moving': '¡NO TE PARES!', 'things': 'ARMAS LOCAS', 'friends': 'JUEGA CON AMIGOS'},
    'fr': {'bosses': '14 BOSS DÉLIRANTS', 'moving': 'NE T’ARRÊTE PAS !', 'things': 'DES ARMES FARFELUES', 'friends': 'JOUE ENTRE AMIS'},
    'pt': {'bosses': '14 CHEFES MALUCOS', 'moving': 'NÃO PARE!', 'things': 'ARMAS MALUCAS', 'friends': 'JOGUE COM AMIGOS'},
    'id': {'bosses': '14 BOS KOCAK', 'moving': 'TERUS BERGERAK!', 'things': 'SENJATA KOCAK', 'friends': 'MAIN BARENG TEMAN'},
}
def translate():  # from the pictures without words: no drawing needed
    from PIL import Image
    for lang, T in OTHER.items():
        os.makedirs(f'{OUT}/{lang}', exist_ok=True)
        for name, text in T.items():
            im = Image.open(f'{OUT}/plain/{name}.jpg').convert('RGBA')
            _, at, high, col, tilt, more = TEXT[name][0]
            words(im, text, at, high, col, tilt=tilt, **more)
            im.convert('RGB').save(f'{OUT}/{lang}/{name}.jpg', quality=93)


if __name__ == '__main__':
    if sys.argv[1:] == ['translate']:
        translate()
        sys.exit()
    for name in sys.argv[1:]:
        os.makedirs(OUT + '/plain', exist_ok=True)
        raw = globals()[name]() if os.environ.get('WORDS') != '1' else f'{OUT}/raw_{name}.png'
        im = polish(raw)
        if name == 'icon':
            im.convert('RGB').resize((512, 512)).save(f'{OUT}/icon.png')
        else:
            im.convert('RGB').save(f'{OUT}/plain/{name}.jpg', quality=92)
            for text, at, high, col, tilt, more in TEXT[name]:
                words(im, text, at, high, col, tilt=tilt, **more)
            im.convert('RGB').save(f'{OUT}/{name}.png')
