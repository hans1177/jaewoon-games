import bpy,bmesh,pathlib,json,collections
p=pathlib.Path(__file__).resolve().parent
bpy.ops.wm.open_mainfile(filepath=str(p/'cloves_candidate_v4.blend'))
o=next(o for o in bpy.context.scene.objects if o.type=='MESH');bm=bmesh.new();bm.from_mesh(o.data)
seen=set();components=[]
for v in bm.verts:
 if v in seen:continue
 todo=[v];seen.add(v);n=0
 while todo:
  w=todo.pop();n+=1
  for e in w.link_edges:
   q=e.other_vert(w)
   if q not in seen:seen.add(q);todo.append(q)
 components.append(n)
r={'triangles':len(bm.faces),'nonmanifold_edges':sum(not e.is_manifold for e in bm.edges),'degenerate_faces':sum(f.calc_area()<1e-12 for f in bm.faces),'connected_component_vertex_counts':dict(collections.Counter(components)),'packed_image_count':sum(bool(im.packed_file) for im in bpy.data.images),'external_file_images':[im.name for im in bpy.data.images if im.source=='FILE' and not im.packed_file], 'note':'Contained spice pieces, tie and packaging intentionally contact or overlap; no global self-intersection-free claim.'}
bm.free();print(r);(p/'blend_receipt.json').write_text(json.dumps(r,indent=2))
