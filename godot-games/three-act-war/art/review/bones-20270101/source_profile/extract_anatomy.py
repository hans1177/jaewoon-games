import bpy,json
from pathlib import Path
C=bpy.data.collections['Skeleton - Realistic']
for o in C.objects:
 for m in o.modifiers:
  if m.type=='SUBSURF':m.show_viewport=False;m.show_render=False
bpy.context.view_layer.update()
dg=bpy.context.evaluated_depsgraph_get()
d={}
for o in C.objects:
 if o.type!='MESH':continue
 e=o.evaluated_get(dg);me=e.to_mesh()
 d[o.name.replace('GEO-skeletion.','')]={'verts':[tuple(o.matrix_world@v.co) for v in me.vertices],'faces':[tuple(p.vertices) for p in me.polygons]}
 e.to_mesh_clear()
Path('source_profile/anatomy_exact_base.json').write_text(json.dumps(d))
print('EXACT_ANATOMY',len(d),sum(len(k['verts']) for k in d.values()),sum(len(k['faces']) for k in d.values()))
