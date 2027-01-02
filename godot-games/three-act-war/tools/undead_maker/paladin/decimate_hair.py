import bpy,numpy as np,bmesh
from pathlib import Path
p=Path(__file__).resolve().parent;a=np.load(p/'hair_source.npz');bpy.ops.wm.read_factory_settings(use_empty=True)
me=bpy.data.meshes.new('exact_source_hair');me.from_pydata(a['p'].tolist(),[],a['f'].tolist());me.update()
bm=bmesh.new();bm.from_mesh(me);bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=0.00004);bm.to_mesh(me);bm.free()
o=bpy.data.objects.new('source_hair',me);bpy.context.collection.objects.link(o);bpy.context.view_layer.objects.active=o;o.select_set(True);m=o.modifiers.new('bounded_hair_QEM','DECIMATE');m.ratio=.42;m.use_collapse_triangulate=True;bpy.ops.object.modifier_apply(modifier=m.name)
me=o.data;me.calc_loop_triangles();P=np.array([v.co[:]for v in me.vertices]);N=np.array([v.normal[:]for v in me.vertices]);F=np.array([t.vertices[:]for t in me.loop_triangles]);np.savez(p/'hair_decimated.npz',p=P,n=N,f=F);print('hair faces',len(F),'vertices',len(P))
