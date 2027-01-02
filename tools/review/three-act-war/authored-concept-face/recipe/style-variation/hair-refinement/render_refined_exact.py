import bpy,sys,math,json,hashlib
from mathutils import Vector
from pathlib import Path
P=Path(__file__).parent;sha=lambda p:hashlib.sha256(Path(p).read_bytes()).hexdigest()
rec=json.loads((P/'face_exact_restore_receipt.json').read_text());assert sha(P/'hair_refined_exact_face_review.glb')==rec['final_sha256']
bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=str(P/'hair_refined_exact_face_review.glb'))
print([(o.name,len(o.data.polygons),[m.name for m in o.data.materials]) for o in bpy.context.scene.objects if o.type=='MESH'],flush=True)
scene=bpy.context.scene;scene.render.engine='CYCLES';scene.cycles.device='CPU';scene.cycles.samples=48;scene.cycles.use_denoising=False;scene.render.threads_mode='FIXED';scene.render.threads=4
scene.world=bpy.data.worlds.new('World');scene.world.use_nodes=True;bg=scene.world.node_tree.nodes['Background'];bg.inputs['Color'].default_value=(.25,.25,.25,1);bg.inputs['Strength'].default_value=.75;scene.view_settings.view_transform='Standard';scene.render.resolution_x=724;scene.render.resolution_y=724;scene.render.resolution_percentage=100
center=Vector((0,0,1.666));S=133/(2*.0337761);z0=1.69857204
def look(o,t):o.rotation_euler=(t-o.location).to_track_quat('-Z','Y').to_euler()
for vec,pow,size in [((3,-2,3),25,.85),((2,3,1),15,.85),((-3,1,3),20,.85)]:
 bpy.ops.object.light_add(type='AREA',location=center+Vector(vec)*.4);l=bpy.context.object;l.data.energy=pow;l.data.shape='DISK';l.data.size=size;look(l,center)
bpy.ops.object.camera_add();cam=bpy.context.object;cam.data.type='ORTHO';cam.data.ortho_scale=724/S;scene.camera=cam
for name in ['front','threequarter','side']:
 if name=='front':
  t=Vector(((362-381.5)/S,0,z0-(362-289)/S));cam.location=t+Vector((0,-3,0))
 elif name=='side':
  t=Vector((0,-(362-336)/S,z0-(362-280)/S));cam.location=t+Vector((-3,0,0))
 else:
  t=center;cam.location=t+Vector((2,-2,0))
 look(cam,t);scene.render.filepath=str(P/('refined_exact_'+name+'.png'));bpy.ops.render.render(write_still=True)
rec['render_engine']='Blender 4.3.2 Cycles CPU 48 samples actual static GLB reimport';rec['render_hashes']={name:sha(P/('refined_exact_'+name+'.png')) for name in ['front','threequarter','side']}
(P/'refinement_exact_render_receipt.json').write_text(json.dumps(rec,indent=2)+'\n')
