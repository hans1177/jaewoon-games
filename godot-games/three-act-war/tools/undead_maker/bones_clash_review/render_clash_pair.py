"""Actual evaluated mesh proxy pair at 1.5 m; no enemy gameplay/colliders."""
from pathlib import Path
R=Path(__file__).resolve().parent
exec(compile((R/'render_bones_actions.py').read_text().split("receipt=json.loads")[0],str(R/'render_bones_actions.py'),'exec'))
from mathutils import Matrix
f,acts=set_motion('clash',.25);dep=bpy.context.evaluated_depsgraph_get()
for ob in mesh:
 if ob.name=="Icosphere":continue  # imported armature custom-shape helper, not GLB model mesh
 ev=ob.evaluated_get(dep);m=bpy.data.meshes.new_from_object(ev,depsgraph=dep);o=bpy.data.objects.new('Mirrored pose proxy',m);scene.collection.objects.link(o)
 o.matrix_world=Matrix.Translation((0,-1.5,0))@Matrix.Rotation(math.pi,4,'Z')@ev.matrix_world
# glTF +Z becomes Blender -Y. Two evaluated poses are spaced 1.5m at actor origins.
target=Vector((0,-.75,1.10));cam.location=target+Vector((8,-1,.25));cam.data.ortho_scale=3.4;look(cam,target)
scene.render.filepath=str(out/'clash_pair_side.png');bpy.ops.render.render(write_still=True)
(out/'clash_pair_native.json').write_text(json.dumps({'actor_origins_distance_m':1.5,'actual_import_pose_frame':f,'actions':acts,'proxy':'Static evaluated second pose rotated pi about vertical and moved 1.5m; no opponent engine, physics, collision or AI.'},indent=2))
