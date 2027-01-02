import bpy,numpy as np
from pathlib import Path
R=Path(__file__).parent;a=np.load(R/'input/head_native_mesh.npz');bpy.ops.wm.read_factory_settings(use_empty=True);me=bpy.data.meshes.new('source anatomical head');me.from_pydata(a['P'].tolist(),[],a['F'].tolist());me.update();o=bpy.data.objects.new('h',me);bpy.context.collection.objects.link(o);bpy.context.view_layer.objects.active=o;o.select_set(True)
# Weld duplicate original UV splits before decimation. Source facial features retained.
bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.mesh.remove_doubles(threshold=0.00004);bpy.ops.object.mode_set(mode='OBJECT')
mod=o.modifiers.new('surface decimate','DECIMATE');mod.ratio=min(.99,1050/max(1,len(me.polygons)));bpy.ops.object.modifier_apply(modifier=mod.name)
me=o.data;me.calc_loop_triangles();P=np.array([v.co[:]for v in me.vertices]);N=np.array([v.normal[:]for v in me.vertices]);F=np.array([t.vertices[:]for t in me.loop_triangles]);np.savez(R/'input/head_decimated.npz',P=P,N=N,F=F);print('head',len(F))
