import bpy
from pathlib import Path
from mathutils import Vector
P=Path(__file__).parent
for o in list(bpy.context.scene.objects):
 if o.type=='MESH':bpy.data.objects.remove(o,do_unlink=True)
bpy.ops.import_scene.gltf(filepath=str(P/'proof/helmet_atlas_exact_geometry.glb'))
scene=bpy.context.scene;cam=scene.camera
scene.render.engine='CYCLES';scene.cycles.use_denoising=False;scene.cycles.samples=48
for name,loc in [('threequarter',(2,-4,2.55)),('front',(0,-4,2.27)),('side',(4,0,2.27))]:
 cam.location=loc;cam.rotation_euler=(Vector((0,0,2.27))-cam.location).to_track_quat('-Z','Y').to_euler()
 scene.render.filepath=str(P/'proof'/('atlas_'+name+'.png'));bpy.ops.render.render(write_still=True)
