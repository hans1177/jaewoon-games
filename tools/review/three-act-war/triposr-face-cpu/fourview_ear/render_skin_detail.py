import bpy, math, os,sys
from mathutils import Vector,Matrix
args=sys.argv[sys.argv.index('--')+1:];src,label,*requested=args
bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=os.path.abspath(src))
objs=[o for o in bpy.context.scene.objects if o.type=='MESH'];assert len(objs)==1
ob=objs[0]
for poly in ob.data.polygons:poly.use_smooth=True
ob.matrix_world=Matrix.Rotation(-math.pi/2,4,'X')@ob.matrix_world;bpy.context.view_layer.update()
pts=[ob.matrix_world@Vector(c) for c in ob.bound_box];lo=Vector([min(p[i] for p in pts) for i in range(3)]);hi=Vector([max(p[i] for p in pts) for i in range(3)]);center=(lo+hi)*.5;dim=max(hi-lo)
if not ob.data.materials and 'Color' in ob.data.color_attributes:
 mat=bpy.data.materials.new('Actual original vertex RGB');mat.use_nodes=True;n=mat.node_tree.nodes.new('ShaderNodeVertexColor');n.layer_name='Color';bs=mat.node_tree.nodes.get('Principled BSDF');bs.inputs['Roughness'].default_value=.82;bs.inputs['Metallic'].default_value=0.;mat.node_tree.links.new(n.outputs['Color'],bs.inputs['Base Color']);ob.data.materials.append(mat)
print('ACTUAL',label,len(ob.data.vertices),len(ob.data.polygons),list(ob.data.uv_layers.keys()),list(ob.data.color_attributes.keys()),flush=True)
for mat in ob.data.materials:
 print('MATERIAL',mat.name,[n.bl_idname for n in mat.node_tree.nodes] if mat.use_nodes else [],flush=True)
scene=bpy.context.scene;scene.render.engine='CYCLES';scene.cycles.device='CPU';scene.cycles.samples=24;scene.cycles.use_denoising=False
scene.world=bpy.data.worlds.new('ReviewWorld');scene.world.use_nodes=True;bg=scene.world.node_tree.nodes['Background'];bg.inputs['Color'].default_value=(.25,.25,.25,1);bg.inputs['Strength'].default_value=.75
scene.view_settings.view_transform='Standard';scene.render.resolution_x=960;scene.render.resolution_y=960;scene.render.resolution_percentage=100;scene.render.image_settings.file_format='PNG';scene.render.film_transparent=False
def look(o):o.rotation_euler=(center-o.location).to_track_quat('-Z','Y').to_euler()
for vec,pow,size in [((3,-2,3),240,3.5),((2,3,1),160,3),((-3,1,3),180,3.5)]:
 bpy.ops.object.light_add(type='AREA',location=center+Vector(vec)*dim);l=bpy.context.object;l.data.energy=pow*dim*dim;l.data.shape='DISK';l.data.size=size*dim;look(l)
bpy.ops.object.camera_add();cam=bpy.context.object;cam.data.type='ORTHO';cam.data.ortho_scale=dim*.68;scene.camera=cam
center=center+Vector((0,0,.10))*dim
for i,deg in enumerate([float(x) for x in requested] if requested else [0,-90,180,90,45]):
 a=math.radians(deg);cam.location=center+Vector((math.cos(a),math.sin(a),.025))*dim*3;look(cam);scene.render.filepath=os.path.abspath(f'{label}_{i:02d}.png');bpy.ops.render.render(write_still=True)

