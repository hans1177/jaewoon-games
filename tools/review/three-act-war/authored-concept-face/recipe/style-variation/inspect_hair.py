import bpy,json,hashlib
from pathlib import Path
P=Path(__file__).parent;assert hashlib.sha256((P/'hair_simpleparted.glb').read_bytes()).hexdigest()=='a31340dc686be5988e221029ce70ac069086a3e2fd9d653e09e1158a9b3ed6b1'
bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=str(P/'hair_simpleparted.glb'))
out={}
for o in bpy.context.scene.objects:
 if o.type!='MESH' or o.name=='Icosphere':continue
 m=o.data;m.calc_loop_triangles();v=[list(o.matrix_world@x.co) for x in m.vertices];f=[list(t.vertices) for t in m.loop_triangles];uv=[[list(m.uv_layers[0].data[i].uv) for i in t.loops] for t in m.loop_triangles]
 out[o.name]={'vertices':v,'triangles':f,'uv':uv,'materials':[x.name for x in m.materials],'bounds':[[min(q[k] for q in v) for k in range(3)],[max(q[k] for q in v) for k in range(3)]]}
 print(o.name,len(v),len(f),out[o.name]['bounds'],out[o.name]['materials'])
(P/'hair_geometry.json').write_text(json.dumps(out,separators=(',',':'))+'\n')
