import bpy, json, pathlib,hashlib
P=pathlib.Path(__file__).parent
bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=str(P/'head_m.glb'));orig=json.loads((P/'mesh_source.json').read_text());data={}
for n in ['SuperHero_Male','Eyes','Eyebrows']:
 o=bpy.data.objects[n];m=o.data;m.calc_loop_triangles()
 v=[list(o.matrix_world@x.co) for x in m.vertices];assert v==orig[n]['vertices']
 f=[list(t.vertices) for t in m.loop_triangles];assert f==orig[n]['triangles'];z=m.uv_layers[0];uv=[[list(z.data[i].uv) for i in t.loops] for t in m.loop_triangles]
 data[n]={'triangles':f,'uv':uv,'uv_name':z.name,'uv_layer_names':[x.name for x in m.uv_layers]}
 print(n,z.name,'min/max',[[min(q[i] for t in uv for q in t),max(q[i] for t in uv for q in t)] for i in [0,1]],len(uv))
(P/'source_uv.json').write_text(json.dumps(data,separators=(',',':'))+'\n')
