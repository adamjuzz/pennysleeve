"""The icon and the store pictures, made from the game's own models.
python3 tools/store_art.py NAME...   names: icon horde bosses moving things friends. FAST=1 draws a small, rough one.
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
def words(im, text, at, high, col=('fff6c8', 'ffc22e'), edge='2b1338', tilt=0, anchor='mm', thick=0.1):
    """Fat letters with a dark edge and a shadow. at: 0 to 1 across the picture. high: letter size, as a share of its height"""
    from PIL import Image, ImageDraw, ImageFont
    W, H = im.size
    f = ImageFont.truetype(HERE + '/font/FredokaOne.ttf', int(high * H))
    e = int(high * H * thick)
    l, t, r, b = ImageDraw.Draw(im).textbbox((0, 0), text, font=f, stroke_width=e)
    w, h = r - l + e * 4, b - t + e * 4
    pos = (2 * e - l, 2 * e - t)
    def mask(stroke):
        m = Image.new('L', (w, h))
        ImageDraw.Draw(m).text(pos, text, font=f, fill=255, stroke_width=stroke)
        return m
    rgb = lambda c: np.array([int(c[i:i + 2], 16) for i in (0, 2, 4)], float)
    y = np.clip((np.arange(h) / h - 0.28) / 0.44, 0, 1)[:, None, None]
    face = Image.fromarray((rgb(col[0]) * (1 - y) + rgb(col[1]) * y).repeat(w, 1).astype('uint8'))
    o = Image.new('RGBA', (w, h))
    dark = Image.new('RGBA', (w, h), (*rgb(edge).astype(int), 255))
    o.paste(dark, (0, e), mask(e)), o.paste(dark, (0, 0), mask(e)), o.paste(face, (0, 0), mask(0))
    o = o.rotate(tilt, expand=True, resample=Image.BICUBIC)
    x = at[0] * W - {'l': 0, 'm': o.width / 2, 'r': o.width}[anchor[0]]
    im.alpha_composite(o, (max(0, int(x)), max(0, int(at[1] * H - o.height / 2))))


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


def icon():
    s = Stage(1024, 1024, ((0, 'ffb35c'), (0.42, 'ffb35c'), (0.66, 'ff6f7a'), (1, '5a2f9c')), 'ff9a6e', far=(22, 80), much=0.8)
    s.street(deep=4, wide=15)
    # one giant right behind the player
    s.add('walker', (-1.5, 0, -3.4), 8, 2.0, {'body': (20, 0, -3), 'head': (-12, 4, 6), 'armL': (-112, 0, 30), 'foreL': (-50, 0, 0), 'armR': (-112, 0, -30), 'foreR': (-50, 0, 0), 'legL': (-20, 0, 0), 'legR': (20, 0, 0)})
    s.horde([(-7.2, -7), (7.6, -7.5), (-11, -13), (11, -13), (-5, -16), (5.5, -16), (-14, -20), (14, -20), (0, -22), (-9, -26), (8, -26)], ['runner', 'walker2', 'foreman', 'tyreking', 'gran', 'cook'], (0, 6), 5, 1.15)
    s.kid((1.5, 0.3, 6.6), -6, 0.9, {**RUN, 'head': (-14, -4, 5), 'armR': (-74, -62, 0), 'foreR': (-14, 0, 0), 'armL': (46, 0, 26), 'foreL': (-85, 0, 0)}, item={'R': ('nail', 0.95)}, vest='ffb52e')
    return s.shoot((0, 5.2, 16.2), (0, 5.7, 0), 45, 'icon', 110)


def horde():
    s = Stage(1920, 1080, SUNSET, 'ff9a72', far=(45, 150))
    s.street()
    s.horde([p for p in crowd(11, 15, -9, 5, hole=2)], MOB, (0, 8), 4)
    s.add('foreman', (-10, 0, -30), 12, 2.3, {'armR': (-60, 0, -30), 'armL': (-120, 0, 35), 'head': (-12, 0, 0)})
    s.add('tyreking', (10.5, 0, -33), -12, 2.3, {'armR': (-120, 0, -30), 'armL': (-60, 0, 30), 'head': (-12, 0, 0)})
    s.kid((0, 0, 4), 180 - 24, 1, {'body': (4, 0, 0), 'head': (0, 14, 0), 'legL': (-22, 0, 10), 'legR': (18, 0, -10), 'armR': (-92, 0, 0), 'armL': (-86, -20, 0), 'foreL': (-14, 0, 0)}, item={'R': ('nail', 1.05), 'L': ('nail', 1.05)}, vest='ffb52e')
    for a, b in (((-0.6, 3.6, 0), (-4.6, 3.4, -9)), ((-2.2, 3.7, 0.6), (-7.5, 3.6, -6)), ((1.4, 3.6, 0), (4.5, 3.4, -9)), ((0.4, 3.6, -1), (0.8, 3.4, -10))):
        s.streak(a, b)
    s.add('dog', (4.2, 0, 4.5), 200, 1, {'head': (-14, 0, 8), 'tail': (0, 0, 20)})
    return s.shoot((0.5, 6.6, 19), (0, 6.0, -10), 48, 'horde')


def bosses():
    s = Stage(1920, 1080, ((0, 'ff8f6b'), (0.4, 'ff8f6b'), (0.62, 'c2478f'), (1, '2f1f6b')), 'c2608c', far=(45, 130), rim='ff7ab8', rimkey=6)
    s.street(road='463a72', deep=4, wide=22, cross=3)
    up = lambda l, r, h=-10, b=8: {'body': (b, 0, 0), 'head': (h, 0, 0), 'armL': (l, 0, 24), 'armR': (r, 0, -24), 'foreL': (-24, 0, 0), 'foreR': (-24, 0, 0)}
    for k, x, z, ry, sz, p in (('foreman', -6.2, -1, 14, 1.0, up(-90, -30, -12)), ('slobber', 6.4, -1, -12, 1.05, {'head': (-6, 0, 0)}), ('frost', 12.9, -2, -20, 1.0, up(-50, -20)), ('ringmaster', -12.2, -2, 20, 0.95, {}),
            ('mayor', 0, -6, 0, 1.12, up(-60, -30, -8, 4)), ('oak', -10.2, -10, 12, 1.65, up(-60, -30)), ('tyreking', 10.2, -10, -12, 1.6, up(-30, -60)), ('queen', -19.5, -9, 24, 1.45, {}), ('captain', 19.5, -9, -24, 1.5, up(-30, -50)),
            ('purl', -8.2, -22, 6, 2.3, {}), ('suds', 8.2, -22, -6, 2.3, up(-60, -60)), ('dj', 18.5, -22, -14, 2.25, {}), ('gong', -18.5, -22, 14, 2.1, {}), ('professor', 0, -20, 0, 2.75, {})):
        s.add(k, (x, 0, z), ry, sz, p)
    s.kid((0, 0, 4.6), 180, 0.8, {'legL': (0, 0, 9), 'legR': (0, 0, -9), 'armR': (-20, 0, -14), 'armL': (-150, 0, 14), 'foreL': (0, 0, 0)}, item={'R': ('nail', 1.05)}, vest='ffb52e')
    return s.shoot((0, 7.8, 25.5), (0, 9.0, -8), 41, 'bosses')


def moving():
    s = Stage(1920, 1080, SUNSET, 'ff9a72', far=(50, 150))
    s.street()
    spots = [(-8, 0), (8.4, 1.5), (9.5, -9), (-2, -9.5), (-12.5, -9)]
    for i, (x, z) in enumerate(spots):
        s.ring((x, 0.12, z), 3.5, 'ff3b3b', 0.2, 3, 0.35)
        y = (4.8, 6.6, 5, 7, 8)[i]
        s.add('tyre', (x, y, z), 60 * i + 20, 1.15, rx=18 * i - 30, rz=24)
        for q in (-1, 0, 1):
            s.streak((x + q, y + 4.2, z), (x + q, y + 9.5 + abs(q) * -2, z), 'ffffff', 0.09, 1.4)
    s.horde([(x, z) for x, z in crowd(8, 15, -16, 5.2, 7)], MOB[::-1], (0, 6), 9)
    s.horde([(-12, 1.5), (13.8, -3)], ['runner', 'mutt'], (0, 6), 2, 1.05)
    s.kid((0.2, 0.35, 6.5), 16, 1.15, {**RUN, 'body': (20, 0, -6), 'head': (-16, -10, 6), 'armL': (-70, 0, 14), 'foreL': (-80, 0, 0), 'armR': (55, 0, -18), 'foreR': (-80, 0, 0)}, mood='oh', vest='ffb52e')
    return s.shoot((-0.6, 6.2, 19.5), (0.2, 5.4, -4), 46, 'moving')


def things():
    s = Stage(1920, 1080, ((0, '6a4bd0'), (0.45, '6a4bd0'), (0.7, '4a2fa0'), (1, '261a5e')), '6a4bb8', far=(40, 120), warm='fff0dc', rim='4be0ff', rimkey=5, fill='8d86dc', fillkey=1.0)
    s.street(road='4a4590', line='6ff0ea', walk='8a7ad0', leaf='ff7fc0', deep=4)
    s.horde([(x, z) for x, z in crowd(8, 15, -11, 5.2, 11, 3)], MOB, (0, 0), 6)
    for i, (k, d) in enumerate((('walker', (-11, 5.5, -3)), ('runner', (11.6, 6.5, -4)), ('walker2', (7, 9, -9)), ('walker3', (-6.8, 9.4, -9)))):  # these are flying
        s.add(k, d, 40 * i, 1.05, {'armL': (-150, 0, 40), 'armR': (-140, 0, -40), 'legL': (-40, 0, 20), 'legR': (30, 0, -20), 'head': (20, 0, 10)}, rx=-50 + 20 * i, rz=35 - 25 * i)
    s.kid((0, 0, 3), 0, 1.2, {'legL': (-8, 0, 12), 'legR': (6, 0, -12), 'armR': (-84, -24, 0), 'armL': (-172, 0, 16), 'head': (-4, 0, 4)}, item={'R': ('nail', 1.15), 'L': ('star', 0.5)}, vest='ffb52e')
    for r, c in ((5.2, '4be8ff'), (7.4, 'ff6fd0')):
        s.ring((0, 0.1, 3), r, c, 0.16, 3)
    s.add('boombox', (-5.9, 0.1, 4.6), 24, 0.85)
    s.add('vacuum', (5.9, 0, 4.4), -34, 0.85)
    s.add('ball', (-9.4, 0.1, 1.2), 30, 1)
    s.add('rocket', (5.0, 5.8, 0.6), 0, 1.15, rz=-38)
    s.add('gnome', (9.6, 0, 1.2), -20, 0.72)
    for i in range(5):
        s.shape('ball', Matrix.Translation(V3((4.5 - i * 0.55, 4.9 - i * 0.62, 0.5))), (0.95 - i * 0.12,) * 3, ('ffe27a', 'ffb52e', 'ff8a3d', 'ff6f5a', 'c86a8a')[i], glow=2.2)
    s.add('dog', (-2.7, 0, 6.4), 30, 0.8, {'head': (-8, 0, 0), 'tail': (0, 0, 24)})
    return s.shoot((0, 5.4, 21.5), (0, 5.2, -4), 42, 'things')


def friends():
    s = Stage(1920, 1080, ((0, 'ffd28a'), (0.45, 'ffd28a'), (0.7, '7fc8f0'), (1, '3f7fe0')), 'ffd9a8', far=(50, 160), rim='ffd08a', fill='9fb4e8', fillkey=1.0)
    s.street(road='6a5c86', leaf='ff9fc8')
    s.horde([(x, z) for x, z in crowd(9, 15, -10, 5.2, 13)], MOB, (0, 6), 12)
    aim = {'legL': (-14, 0, 9), 'legR': (12, 0, -9)}
    s.kid((-1.9, 0, 5), 14, 1, {**aim, 'armR': (-140, -50, 0), 'foreR': (-10, 0, 0), 'armL': (-24, 0, 26), 'foreL': (-60, 0, 0)}, item={'R': ('nail', 0.9)}, vest='ffb52e')
    s.kid((2.0, 0, 5.2), -12, 1, {**aim, 'armL': (-168, 0, 20), 'armR': (-28, 0, -30), 'foreR': (-80, 0, 0), 'head': (0, 0, -6)}, skin='8a5536', shirt='22a7a0', sleeve='22a7a0', legs='463a72', hair='2a1a22', hat='hatpropeller', long=True, belt=False, item={'L': ('star', 0.5)})
    s.kid((-6.4, 0, 3.6), 22, 1, {**aim, 'armR': (-84, -72, 0), 'armL': (-60, -10, 0), 'head': (0, -10, 5)}, skin='ffd9b8', shirt='8a5be0', sleeve='ffd23e', legs='3a3350', hair='e8813a', hat='hatpan', long=True, item={'R': ('nail', 0.9)}, belt=False)
    s.kid((6.5, 0, 3.6), -22, 1, {**aim, 'armL': (-84, 72, 0), 'armR': (-40, 0, -30), 'foreR': (-50, 0, 0)}, skin='c98a5e', shirt='ffd23e', sleeve='fff4e2', legs='2f7a52', hair='3a2420', hat='hatcone', item={'L': ('nail', 0.9)}, belt=False)
    for x, z, k, r, sz in ((-4.1, 7.4, 'dog', 20, 0.9), (4.3, 7.4, 'cat', -20, 0.95), (0.1, 7.8, 'duck', 0, 0.9), (8.0, 6.6, 'raccoon', -26, 0.9), (-7.9, 6.6, 'tortoise', 26, 0.9)):
        s.add(k, (x, 0, z), r, sz)
    return s.shoot((0, 5.0, 21.5), (0, 5.2, -4), 43, 'friends')


GOLD, WHITE, PINK, SEA = ('fff6c8', 'ffb91e'), ('ffffff', 'ffe9c0'), ('fff0fa', 'ff8fd0'), ('f0ffff', '6ff0ea')
TEXT = {
    'horde': (('HORDE STREET', (0.5, 0.15), 0.19, GOLD, 2),),
    'bosses': (('14 CRAZY BOSSES', (0.5, 0.1), 0.135, GOLD, 0),),
    'moving': (('KEEP MOVING!', (0.5, 0.14), 0.17, GOLD, 2),),
    'things': (('SILLY WEAPONS', (0.5, 0.13), 0.16, SEA, -2),),
    'friends': (('TEAM UP WITH FRIENDS', (0.5, 0.13), 0.135, GOLD, 0),),
}
if __name__ == '__main__':
    for name in sys.argv[1:]:
        os.makedirs(OUT + '/plain', exist_ok=True)
        raw = globals()[name]() if os.environ.get('WORDS') != '1' else f'{OUT}/raw_{name}.png'
        im = polish(raw)
        if name == 'icon':
            im.convert('RGB').resize((512, 512)).save(f'{OUT}/icon.png')
        else:
            im.convert('RGB').save(f'{OUT}/plain/{name}.jpg', quality=92)
            for text, at, high, col, tilt in TEXT[name]:
                words(im, text, at, high, col, tilt=tilt)
            im.convert('RGB').save(f'{OUT}/{name}.png')
