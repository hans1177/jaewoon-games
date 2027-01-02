import bpy,sys,os,json,math,hashlib
from mathutils import Vector
from pathlib import Path
p=Path(__file__).parent
assert hashlib.sha256((p/'head_m.glb').read_bytes()).hexdigest()=='55d1e522a69a2adf04252229f6a285c61c15b38ab323f764f3675fea3c430231'
bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=str(p/'head_m.glb'))
obs=[o for o in bpy.context.scene.objects if o.type=='MESH'];print('MESHES')
for o in obs:
 print(o.name,len(o.data.vertices),len(o.data.polygons),o.matrix_world,[m.name for m in o.data.materials])
data={}
for o in obs:
 m=o.data;m.calc_loop_triangles();v=[list(o.matrix_world@x.co) for x in m.vertices]
 f=[list(x.vertices) for x in m.loop_triangles]
 data[o.name]={'vertices':v,'triangles':f,'mesh_name':m.name,'material_names':[m.name for m in o.data.materials]}
 print('BOUNDS',o.name,[min(x[i] for x in v) for i in range(3)],[max(x[i] for x in v) for i in range(3)])
(p/'mesh_source.json').write_text(json.dumps(data))
