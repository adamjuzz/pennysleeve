# Draws a scene saved by test/moves, test/gallery or test/play. python3 tools/blender-scene.py IN.json OUT.png
import json,sys,math,bpy
import numpy as np
from mathutils import Matrix
src,out=sys.argv[1:3]
d=json.load(open(src))
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene
T=Matrix(((1,0,0,0),(0,0,-1,0),(0,1,0,0),(0,0,0,1)))
lin=lambda c:np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
hx=lambda h:lin(np.array([int(h[i:i+2],16)/255 for i in(1,3,5)]))
mats={}
def mat(key,col=None):
    if key in mats:return mats[key]
    m=bpy.data.materials.new('m');m.use_nodes=True;b=m.node_tree.nodes['Principled BSDF'];b.inputs['Roughness'].default_value=.75
    if col is None:
        a=m.node_tree.nodes.new('ShaderNodeVertexColor');a.layer_name='C';m.node_tree.links.new(a.outputs[0],b.inputs['Base Color'])
    else:
        b.inputs['Base Color'].default_value=(*col,1)
        b.inputs['Alpha'].default_value=key[1]
    mats[key]=m;return m
ms={}
def mesh(k):
    if k in ms:return ms[k]
    if k.startswith('mesh'):
        q=d['meshes'][int(k[4:])-1];p=np.array(q['p'],float).reshape(-1,3)/np.array(q['s']);n=len(p)
        me=bpy.data.meshes.new(k);me.from_pydata(p.tolist(),[],[(i,i+1,i+2) for i in range(0,n,3)])
        a=me.color_attributes.new('C','FLOAT_COLOR','POINT');a.data.foreach_set('color',np.c_[lin(np.array(q['c'],float).reshape(-1,3)),np.ones(n)].ravel())
        me.polygons.foreach_set('use_smooth',[True]*(n//3));me.normals_split_custom_set_from_vertices(np.array(q['n'],float).reshape(-1,3).tolist())
        me.materials.append(mat('v'))
    else:
        if k=='ball':bpy.ops.mesh.primitive_uv_sphere_add(radius=.5,segments=16,ring_count=8)
        elif k=='Cylinder':bpy.ops.mesh.primitive_cylinder_add(radius=.5,depth=1,rotation=(0,math.pi/2,0));bpy.ops.object.transform_apply()
        else:bpy.ops.mesh.primitive_cube_add(size=1)
        o=bpy.context.object;me=o.data;bpy.data.objects.remove(o);me.materials.append(None)
    ms[k]=me;return me
def M(c):
    x,y,z,*r=c;return Matrix((( *r[0:3],x),(*r[3:6],y),(*r[6:9],z),(0,0,0,1)))
for p in d['parts']:
    if p['o']<.05:continue
    o=bpy.data.objects.new('o',mesh(p['k']));sc.collection.objects.link(o)
    o.matrix_world=T@M(p['m'])@Matrix.Diagonal((*p['s'],1))
    if not p['k'].startswith('mesh'):
        o.material_slots[0].link='OBJECT';o.material_slots[0].material=mat((p['c'],round(p['o'],2)),hx(p['c']))
    o.visible_shadow=p.get('sh',True)
cam=bpy.data.objects.new('c',bpy.data.cameras.new('c'));sc.collection.objects.link(cam);cam.matrix_world=T@M(d['cam']);sc.camera=cam
W,H=d['w'],d['h'];cam.data.sensor_fit='VERTICAL';cam.data.angle=math.radians(d['fov']);cam.data.clip_end=2000
s=bpy.data.objects.new('s',bpy.data.lights.new('s','SUN'));sc.collection.objects.link(s);s.data.energy=3;s.data.angle=.03;s.rotation_euler=(.7,.25,.5)
w=bpy.data.worlds.new('w');sc.world=w;w.use_nodes=True;w.node_tree.nodes['Background'].inputs[0].default_value=(.55,.66,.85,1);w.node_tree.nodes['Background'].inputs[1].default_value=.8
r=sc.render;r.engine='CYCLES';sc.cycles.samples=12;sc.cycles.use_denoising=False;sc.cycles.max_bounces=3;r.threads_mode='FIXED';r.threads=2
r.resolution_x,r.resolution_y=W,H;sc.view_settings.view_transform='Standard';r.filepath=out;bpy.ops.render.render(write_still=True)
