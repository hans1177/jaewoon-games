import bpy,json,numpy as np,collections,hashlib,pathlib
assert hashlib.sha256(pathlib.Path("source-head.json").read_bytes()).hexdigest()=="e2f83dcf0760890842497789271068cee59c4206f826560dcac747f0535a67fc"
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
D=json.load(open('source-head.json'));vv=D['vertices'];ff=D['faces'];m=bpy.data.meshes.new('CC0 fitted head');m.from_pydata(vv,[],ff);m.update();o=bpy.data.objects.new('CC0 fitted head',m);bpy.context.collection.objects.link(o);m.calc_loop_triangles()
full_tris=[list(t.vertices) for t in m.loop_triangles]
# Fix the original loop triangulation before collapse: no new vertices or face diagonals can drift on completely locked source polygons.
m.clear_geometry();m.from_pydata(vv,[],full_tris);m.update()
adj=[set() for _ in vv];edges=collections.Counter()
for f in ff:
 for a,b in zip(f,f[1:]+f[:1]):adj[a].add(b);adj[b].add(a);edges[tuple(sorted((a,b)))]+=1
target=np.zeros(len(vv),bool)
for d in D['deltas'].values():target|=np.linalg.norm(np.asarray(d),axis=1)>0
protected=set(np.flatnonzero(target).tolist())
for i in list(protected):protected.update(adj[i])
bound=set(i for e,c in edges.items() if c==1 for i in e);protected.update(bound)
seen=set();comps=[]
for i in range(len(vv)):
 if i in seen:continue
 comp={i};stack=[i];seen.add(i)
 while stack:
  a=stack.pop()
  for b in adj[a]:
   if b not in seen:seen.add(b);comp.add(b);stack.append(b)
 comps.append(comp)
assert len(comps)==3
for c in comps:
 if len(c)<300:protected.update(c)
# Original UV generation retained. Zero-weight endpoints are protected by Blender 4.3.2 collapse implementation.
layer=m.uv_layers.new(name='SourceUV')
for p in m.polygons:
 p.use_smooth=True
 for k,li in enumerate(p.loop_indices):
  a=vv[p.vertices[k]];xp=a[0]*333+325;zp=610-a[2]*333
  if p.normal.y>.50:u,vi=1218-(xp-325),zp
  elif abs(p.normal.x)>.91 and abs(p.normal.y)<.4 and 40<zp<109:u,vi=756-a[1]*333*1.18,zp
  else:u,vi=xp,zp
  layer.data[li].uv=(u/1536,1-vi/1792)
head=o.vertex_groups.new(name='head');head.add(list(range(len(vv))),1,'REPLACE')
for i,k in enumerate(D['source_ids']):
 g=o.vertex_groups.new(name='source_'+str(k));g.add([i],1,'REPLACE')
allowed=o.vertex_groups.new(name='decimate_allowed_only');allowed.add([i for i in range(len(vv)) if i not in protected],1,'REPLACE')
for key,arr in [('source_position',vv)]+list(D['deltas'].items()):
 a=m.attributes.new(name=key,type='FLOAT_VECTOR',domain='POINT');a.data.foreach_set('vector',np.array(arr,dtype=np.float32).ravel())
bpy.context.view_layer.objects.active=o;dec=o.modifiers.new('Feature-preserving anatomical topology reduction','DECIMATE');dec.ratio=.40;dec.vertex_group=allowed.name;dec.vertex_group_factor=1.;dec.invert_vertex_group=False
bpy.ops.object.modifier_apply(modifier=dec.name);m=o.data;m.calc_loop_triangles()
data={'vertices':[list(v.co) for v in m.vertices],'triangles':[list(t.vertices) for t in m.loop_triangles],'lineage':[[[int(o.vertex_groups[g.group].name.removeprefix('source_')),float(g.weight)] for g in v.groups if o.vertex_groups[g.group].name.startswith('source_')] for v in m.vertices],'attrs':{},'protected_source_local_ids':sorted(protected),'target_support_ids':np.flatnonzero(target).tolist(),'original_boundary_ids':sorted(bound),'full_source_triangles':full_tris,'component_sizes':[len(c) for c in comps]}
for key in ['source_position']+list(D['deltas']):
 attr=m.attributes[key];a=np.empty(len(m.vertices)*3,dtype=np.float32);attr.data.foreach_get('vector',a);data['attrs'][key]=a.reshape(-1,3).tolist()
json.dump(data,open('protected-lineage.json','w'));print('PROTECTED',len(vv),len(full_tris),'source support',sum(target),'locked',len(protected),'boundary',len(bound),'components',[len(c) for c in comps],'->',len(m.vertices),len(m.loop_triangles))


# Native proof export: actual Blender loop normals/UVs; no new texture or rendering.
uv=m.uv_layers.active.data;nc=m.corner_normals
geom={"vertices":[list(v.co) for v in m.vertices],"triangles":[list(t.vertices) for t in m.loop_triangles],"loops":[list(t.loops) for t in m.loop_triangles],"loop_uv":[list(x.uv) for x in uv],"loop_normals":[list(x.vector) for x in nc]}
json.dump(geom,open("neutral-head-geometry.json","w"))
