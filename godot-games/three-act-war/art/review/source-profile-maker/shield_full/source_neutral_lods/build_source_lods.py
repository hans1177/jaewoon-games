import bpy,json,hashlib,pathlib,numpy as np
sha=lambda p:hashlib.sha256(pathlib.Path(p).read_bytes()).hexdigest()
assert sha('source-head.json')=='e2f83dcf0760890842497789271068cee59c4206f826560dcac747f0535a67fc'
assert sha('silhouette-locks.json')=='da2b6d38c4ac5f975ea36f60065a92fc38e0254e2858657a35d6be55160ffcdf'
D=json.load(open('source-head.json'));P=json.load(open('protected-lineage.json'));L=json.load(open('silhouette-locks.json'));vv=D['vertices'];ff=P['full_source_triangles'];lock=set(L['locked_local_indices'])
assert len(vv)==4562 and len(ff)==9056 and set(P['protected_source_local_ids'])<=lock
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False);m=bpy.data.meshes.new('Source head LOD geometry');m.from_pydata(vv,[],ff);m.update();o=bpy.data.objects.new('CC0 fitted head',m);bpy.context.collection.objects.link(o)
# Original V10 source UV generation, no new texture or painting.
layer=m.uv_layers.new(name='SourceUV')
for p in m.polygons:
 p.use_smooth=True
 for k,li in enumerate(p.loop_indices):
  a=vv[p.vertices[k]];xp=a[0]*333+325;zp=610-a[2]*333
  if p.normal.y>.50:u,vi=1218-(xp-325),zp
  elif abs(p.normal.x)>.91 and abs(p.normal.y)<.4 and 40<zp<109:u,vi=756-a[1]*333*1.18,zp
  else:u,vi=xp,zp
  layer.data[li].uv=(u/1536,1-vi/1792)
def geom(m):
 m.calc_loop_triangles()
 return {'vertices':[list(v.co) for v in m.vertices],'triangles':[list(t.vertices) for t in m.loop_triangles],'loops':[list(t.loops) for t in m.loop_triangles],'loop_uv':[list(x.uv) for x in m.uv_layers.active.data],'loop_normals':[list(x.vector) for x in m.corner_normals]}
near=geom(m);assert len(near['vertices'])==4562 and len(near['triangles'])==9056
json.dump(near,open('near-head-geometry.json','w'))
# Only far silhouette-preserving candidate is decimated; no global tessellation.
head=o.vertex_groups.new(name='head');head.add(list(range(len(vv))),1,'REPLACE')
for i,k in enumerate(D['source_ids']):
 g=o.vertex_groups.new(name='source_'+str(k));g.add([i],1,'REPLACE')
allowed=o.vertex_groups.new(name='decimate_allowed_only');allowed.add([i for i in range(len(vv)) if i not in lock],1,'REPLACE')
attr=m.attributes.new(name='source_position',type='FLOAT_VECTOR',domain='POINT');attr.data.foreach_set('vector',np.asarray(vv,dtype=np.float32).ravel())
bpy.context.view_layer.objects.active=o;dec=o.modifiers.new('Source silhouette and feature protected far','DECIMATE');dec.ratio=L['far_target_ratio'];dec.vertex_group=allowed.name;dec.vertex_group_factor=1.;dec.invert_vertex_group=False
bpy.ops.object.modifier_apply(modifier=dec.name);m=o.data;far=geom(m);json.dump(far,open('far-head-geometry.json','w'))
lineage=[[[int(o.vertex_groups[g.group].name.removeprefix('source_')),float(g.weight)] for g in v.groups if o.vertex_groups[g.group].name.startswith('source_')] for v in m.vertices]
attr=m.attributes['source_position'];a=np.empty(len(m.vertices)*3,dtype=np.float32);attr.data.foreach_get('vector',a)
json.dump({'source_ids':D['source_ids'],'source_weights':lineage,'direct_source_position':a.reshape(-1,3).tolist(),'near_source_ids_exact':D['source_ids']},open('lod-lineage.json','w'))
print('LOD0',len(near['vertices']),len(near['triangles']),'FAR',len(far['vertices']),len(far['triangles']),'LOCKED',len(lock),'REMAIN_NONFEATURE',len(far['vertices'])-len(lock))

