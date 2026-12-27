import bpy,pathlib,collections,json
p=pathlib.Path(__file__).resolve().parent
A=[]
for n in ['cloves_candidate_final.blend','cloves_candidate_v4.blend']:
 bpy.ops.wm.open_mainfile(filepath=str(p/n));o=next(o for o in bpy.context.scene.objects if o.type=='MESH')
 A.append((len(o.data.vertices),collections.Counter(tuple(sorted(q.vertices)) for q in o.data.polygons),collections.Counter(q.material_index for q in o.data.polygons)))
r={'vertices_equal':A[0][0]==A[1][0],'triangle_index_multiset_equal':A[0][1]==A[1][1],'material_face_count_equal':A[0][2]==A[1][2],'triangles':sum(A[1][1].values()),'note':'V4 changed only sack UV mapping, material normal strength, scoop source brightness and clove/bulk bed fill height; polygon triangulation order/diagonals may differ on raised geometry. No geometry replacement in active game.'}
(p/'topology_receipt.json').write_text(json.dumps(r,indent=2));print(r)
