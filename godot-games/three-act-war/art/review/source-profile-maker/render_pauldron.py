"""Actual exported GLB capture using the prior helmet camera/light settings."""
import bpy,sys
from mathutils import Vector
from pathlib import Path
args=sys.argv[sys.argv.index('--')+1:];model=Path(args[0]).resolve();out=Path(args[1]).resolve();out.mkdir(exist_ok=True,parents=True)
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath=str(model))
meshes=[o for o in bpy.context.scene.objects if o.type=='MESH'];print('ACTUAL_EXPORT',[(o.name,len(o.data.polygons)) for o in meshes])
scene=bpy.context.scene;world=scene.world;world.use_nodes=True;world.node_tree.nodes['Background'].inputs[0].default_value=(.22,.19,.17,1);world.node_tree.nodes['Background'].inputs[1].default_value=.40
bpy.ops.object.camera_add();cam=bpy.context.object;cam.data.type='ORTHO';cam.data.ortho_scale=.58;scene.camera=cam
for loc,power,col,sz in [((1.6,-2.7,4.2),380,(1,.93,.84),2.8),((-2,-2,3.5),180,(.74,.83,1),3),((0,2,3.8),330,(.83,.90,1),2.5)]:
 bpy.ops.object.light_add(type='AREA',location=Vector(loc)+Vector((.385,.075,-.46)));l=bpy.context.object;l.data.energy=power;l.data.color=col;l.data.shape='DISK';l.data.size=sz;l.rotation_euler=(Vector((.385,.075,1.81))-l.location).to_track_quat('-Z','Y').to_euler()
scene.render.engine='CYCLES';scene.cycles.use_denoising=False;scene.cycles.samples=48
scene.render.resolution_x=560;scene.render.resolution_y=560;scene.render.resolution_percentage=100;scene.view_settings.view_transform='AgX'
for name,loc in [('threequarter',(2,-4,2.55)),('front',(0,-4,2.27)),('side',(4,0,2.27)),('rear',(0,4,2.27))]:
 cam.location=Vector(loc)+Vector((.385,.075,-.46));cam.rotation_euler=(Vector((.385,.075,1.81))-cam.location).to_track_quat('-Z','Y').to_euler()
 scene.render.filepath=str(out/(name+'.png'));bpy.ops.render.render(write_still=True)
