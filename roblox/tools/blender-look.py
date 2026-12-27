# A picture of models, rendered by Blender. python tools/blender-look.py OUT.png name,name,... [folder with Mesh files] [turn in degrees]
import importlib, math, os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
B = importlib.import_module('blender-models')
out, names = sys.argv[1], sys.argv[2].split(',')
folder, turn = (sys.argv[3:] + [B.DIR])[0], math.radians(float((sys.argv[4:] + [25])[0]))
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
mat = bpy.data.materials.new('m')
mat.use_nodes = True
nt = mat.node_tree
bs = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
at = nt.nodes.new('ShaderNodeVertexColor')
at.layer_name = 'c'
nt.links.new(at.outputs[0], bs.inputs['Base Color'])
bs.inputs['Roughness'].default_value = 0.6
x, tallest = 0, 0
for name in names:
    V, N, T, C, n = [], [], [], [], 0
    for row in open(f'{folder}/{name}.luau').read().split('\n'):
        if 'data = "' in row:
            num = lambda k: float(re.search(r'\b%s = (-?[\d.e-]+)' % k, row).group(1))
            p, nn, c, f, pal = B.read(re.search(r'data = "([^"]*)"', row).group(1))
            V.append(p * num('half') / 32000 + [num('x'), num('y'), num('z')]), N.append(nn), T.append(f + n), C.append(pal[c] / 255)
            n += len(p)
    V, N, T, C = map(np.concatenate, (V, N, T, C))
    c, s = math.cos(turn), math.sin(turn)
    rot = lambda q: np.stack([q[:, 0] * c + q[:, 2] * s, -(q[:, 2] * c - q[:, 0] * s), q[:, 1]], 1)  # y up to z up
    V, N = rot(V), rot(N / np.maximum(1e-6, np.linalg.norm(N, axis=1, keepdims=True)))
    lo, hi = V.min(0), V.max(0)
    V = V - [lo[0] - x, 0, lo[2]]
    x += hi[0] - lo[0] + 0.8
    tallest = max(tallest, hi[2] - lo[2])
    m = bpy.data.meshes.new(name)
    m.from_pydata(V.tolist(), [], T.tolist())
    a = m.color_attributes.new('c', 'FLOAT_COLOR', 'POINT')
    lin = np.where(C <= 0.04045, C / 12.92, ((C + 0.055) / 1.055) ** 2.4)
    a.data.foreach_set('color', np.concatenate([lin, np.ones((len(C), 1))], 1).ravel())
    m.polygons.foreach_set('use_smooth', [True] * len(m.polygons))
    m.normals_split_custom_set_from_vertices(N.tolist())
    m.materials.append(mat)
    sc.collection.objects.link(bpy.data.objects.new(name, m))
w, h = x - 0.8, tallest
bpy.ops.mesh.primitive_plane_add(size=400)
g = bpy.data.materials.new('g')
g.use_nodes = True
next(n for n in g.node_tree.nodes if n.type == 'BSDF_PRINCIPLED').inputs['Base Color'].default_value = (0.42, 0.55, 0.62, 1)
bpy.context.object.data.materials.append(g)
W = sc.world = bpy.data.worlds.new('w')
W.use_nodes = True
W.node_tree.nodes['Background'].inputs[0].default_value = (0.62, 0.72, 0.9, 1)
W.node_tree.nodes['Background'].inputs[1].default_value = 0.75
sun = bpy.data.objects.new('s', bpy.data.lights.new('s', 'SUN'))
sun.data.energy, sun.data.angle, sun.rotation_euler = 3.2, 0.08, (0.75, 0.15, 0.6)
sc.collection.objects.link(sun)
cam = bpy.data.objects.new('c', bpy.data.cameras.new('c'))
cam.data.type, cam.data.ortho_scale = 'ORTHO', max(w * 1.06, 1)
tilt = 0.42
cam.location, cam.rotation_euler = (w / 2, -60 * math.cos(tilt), h * 0.48 + 60 * math.sin(tilt)), (math.pi / 2 - tilt, 0, 0)
sc.collection.objects.link(cam)
sc.camera = cam
r = sc.render
r.engine, sc.cycles.samples, sc.cycles.use_denoising = 'CYCLES', int(os.environ.get('FINE', 24)), False
wide = int(os.environ.get('WIDE', 1500))  # WIDE=900 FINE=8 is a quick look
r.resolution_x, r.resolution_y = wide, max(300, int(wide * (h * 1.18 + 1.6) / (w * 1.06)))
sc.view_settings.view_transform = 'Standard'
r.filepath = os.path.abspath(out)
bpy.ops.render.render(write_still=True)
