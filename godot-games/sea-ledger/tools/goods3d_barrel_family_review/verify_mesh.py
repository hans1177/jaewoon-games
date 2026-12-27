import bpy,bmesh,json,pathlib
p=pathlib.Path(__file__).resolve().parent
bpy.ops.wm.open_mainfile(filepath=str(p/'beer_candidate_final.blend'))
o=next(o for o in bpy.context.scene.objects if o.type=='MESH')
bm=bmesh.new();bm.from_mesh(o.data)
rows={'triangles':len(bm.faces),'nonmanifold_edges':sum(not e.is_manifold for e in bm.edges),'degenerate_faces':sum(f.calc_area()<1e-12 for f in bm.faces),'note':'Separate construction parts contact/overlap physically by design (hoops, rivets, binding, cup handle); no global intersection-free claim.'}
bm.free();print(rows);(p/'mesh_receipt.json').write_text(json.dumps(rows,indent=2))
