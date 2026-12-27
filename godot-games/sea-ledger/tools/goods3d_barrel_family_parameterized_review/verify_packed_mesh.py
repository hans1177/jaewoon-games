import bpy,bmesh,pathlib,json
p=pathlib.Path(__file__).resolve().parent;rows=[]
for n in ['beer_param.blend','wine_sample_param.blend']:
 bpy.ops.wm.open_mainfile(filepath=str(p/n))
 o=next(o for o in bpy.context.scene.objects if o.type=='MESH');bm=bmesh.new();bm.from_mesh(o.data)
 row={'file':n,'triangles':len(bm.faces),'nonmanifold_edges':sum(not e.is_manifold for e in bm.edges),'degenerate_faces':sum(f.calc_area()<1e-12 for f in bm.faces),'packed_images':sum(bool(im.packed_file) for im in bpy.data.images),'external_file_images':[im.name for im in bpy.data.images if im.source=='FILE' and not im.packed_file]}
 bm.free();rows.append(row)
(p/'packed_mesh_receipt.json').write_text(json.dumps(rows,indent=2));print(rows)
