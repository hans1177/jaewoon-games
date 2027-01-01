import bpy,bmesh,sys,json
from pathlib import Path
f=sys.argv[sys.argv.index('--')+1];bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=str(Path(f).resolve()));o=next(o for o in bpy.context.scene.objects if o.type=='MESH');bm=bmesh.new();bm.from_mesh(o.data)
def stat():
 return {'vertices':len(bm.verts),'faces':len(bm.faces),'edge_nonmanifold':sum(not e.is_manifold for e in bm.edges),'edge_inconsistent_winding':sum(not e.is_contiguous for e in bm.edges),'vertex_nonmanifold':sum(not v.is_manifold for v in bm.verts),'zero_area_faces':sum(f.calc_area()<1e-14 for f in bm.faces),'vertex_nonmanifold_points':[[float(c) for c in v.co] for v in bm.verts if not v.is_manifold][:40]}
a=stat();bmesh.ops.dissolve_degenerate(bm,dist=1e-6,edges=list(bm.edges));bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));b=stat();print('DIAG',a,b,flush=True);Path('quad-head-review/topology_diagnosis.json').write_text(json.dumps({'raw':a,'minimal_repair':b},indent=2))
