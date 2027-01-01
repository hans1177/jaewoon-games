import bpy,bmesh,sys,math,json,pathlib,hashlib
from mathutils import Vector
from mathutils.bvhtree import BVHTree
args=sys.argv[sys.argv.index('--')+1:];raw,out=map(pathlib.Path,args[:2]);assert hashlib.sha256(raw.read_bytes()).hexdigest()=='43860d098fc5b9215eeae39b7c2b6149f269e1ede89023a4fa52efd04fed8f38';assert not out.exists()
bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=str(raw.resolve()));ob=next(o for o in bpy.context.scene.objects if o.type=='MESH');bpy.context.view_layer.objects.active=ob;ob.select_set(True)
def geometry(o):
 bm=bmesh.new();bm.from_mesh(o.data);report={'verts':len(bm.verts),'edges':len(bm.edges),'faces':len(bm.faces),'quads':sum(len(f.verts)==4 for f in bm.faces),'boundary':sum(e.is_boundary for e in bm.edges),'nonmanifold':sum(not e.is_manifold for e in bm.edges),'zero_faces':sum(f.calc_area()<1e-14 for f in bm.faces)};bm.free();return report
old=geometry(ob);print('INPUT',old,flush=True);assert old['nonmanifold']==0
verts=[v.co.copy() for v in ob.data.vertices];faces=[list(p.vertices) for p in ob.data.polygons];tree=BVHTree.FromPolygons(verts,faces,all_triangles=True)
# Native QuadriFlow rejected raw winding/degenerate condition on first attempt.
# Make a scratch-only minimal preconditioned copy; original raw geometry remains the distance reference.
bm=bmesh.new();bm.from_mesh(ob.data);before_count=(len(bm.verts),len(bm.faces));bmesh.ops.dissolve_degenerate(bm,dist=1e-6,edges=list(bm.edges));bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));bm.to_mesh(ob.data);bm.free();ob.data.update();pre=geometry(ob);print('MINIMAL PRECONDITION',pre,'delta',before_count[0]-pre['verts'],before_count[1]-pre['faces'],flush=True);assert pre['nonmanifold']==0 and pre['zero_faces']==0 and before_count[0]-pre['verts']<=10
# No symmetry, no boundary constraints; closed source. Preserve sharp feature constraints if supported.
print('QFLOW PROPERTIES',[(p.identifier,p.type) for p in bpy.ops.object.quadriflow_remesh.get_rna_type().properties],flush=True)
res=bpy.ops.object.quadriflow_remesh(use_mesh_symmetry=False,use_preserve_sharp=True,use_preserve_boundary=True,preserve_attributes=False,mode='FACES',target_faces=20000,seed=0);print('QFLOW RESULT',res,flush=True);assert 'FINISHED' in res
new=geometry(ob);print('OUTPUT',new,flush=True);assert new['nonmanifold']==0 and new['zero_faces']==0 and new['quads']>.95*new['faces']
pts=[v.co.copy() for v in ob.data.vertices];newpol=[list(p.vertices) for p in ob.data.polygons];ntree=BVHTree.FromPolygons(pts,newpol,all_triangles=False)
d1=sorted(tree.find_nearest(v)[3] for v in pts);d2=sorted(ntree.find_nearest(v)[3] for v in verts);dim=max(max(p[i] for p in verts)-min(p[i] for p in verts) for i in range(3))
def stats(d):return {'p50':d[len(d)//2],'p95':d[int(len(d)*.95)],'p99':d[int(len(d)*.99)],'max':d[-1]}
r={'status':'HOLD_QUADRIFLOW_GEOMETRY_REVIEW','raw_sha256':hashlib.sha256(raw.read_bytes()).hexdigest(),'blender_version':bpy.app.version_string,'target_quads':20000,'mesh_symmetry':False,'preserve_sharp':True,'preserve_boundary':True,'source':old,'scratch_preconditioned':pre,'candidate':new,'raw_to_candidate_distance':stats(d2),'candidate_to_raw_distance':stats(d1),'source_extent':dim,'visual_approval':False,'game_registration':False}
print(r,flush=True);assert max(d1[-1],d2[-1])<.035*dim
ob.name='Head_QuadriFlow_review';ob.data.materials.clear();mat=bpy.data.materials.new('Neutral topology review');mat.diffuse_color=(.45,.45,.45,1);ob.data.materials.append(mat)
for p in ob.data.polygons:p.use_smooth=True
bpy.ops.wm.save_as_mainfile(filepath=str(out.resolve()));r['output_sha256']=hashlib.sha256(out.read_bytes()).hexdigest();out.with_suffix('.json').write_text(json.dumps(r,indent=2))
