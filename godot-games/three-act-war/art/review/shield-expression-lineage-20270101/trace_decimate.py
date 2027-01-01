import bpy,sys,json,os,numpy as np
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
D=json.load(open('source-head.json'));vv=D['vertices'];ff=D['faces'];m=bpy.data.meshes.new('CC0 fitted head');m.from_pydata(vv,[],ff);m.update();o=bpy.data.objects.new('CC0 fitted head',m);bpy.context.collection.objects.link(o)
# Preserve exact original V10 UV generation to prevent decimator topology changes.
layer=m.uv_layers.new(name='SourceUV')
for p in m.polygons:
 p.use_smooth=True
 for k,li in enumerate(p.loop_indices):
  a=vv[p.vertices[k]];xp=a[0]*333+325;zp=610-a[2]*333
  if p.normal.y>.50:u,vi=1218-(xp-325),zp
  elif abs(p.normal.x)>.91 and abs(p.normal.y)<.4 and 40<zp<109:u,vi=756-a[1]*333*1.18,zp
  else:u,vi=xp,zp
  layer.data[li].uv=(u/1536,1-vi/1792)
# One-hots in deform layer plus float-vector source delta layer per target.
head=o.vertex_groups.new(name='head');head.add(list(range(len(vv))),1,'REPLACE')
for i,k in enumerate(D['source_ids']):
 g=o.vertex_groups.new(name='source_'+str(k));g.add([i],1,'REPLACE')
for key,arr in [('source_position',vv)]+list(D['deltas'].items()):
 a=m.attributes.new(name=key,type='FLOAT_VECTOR',domain='POINT');a.data.foreach_set('vector',np.array(arr,dtype=np.float32).ravel())
bpy.context.view_layer.objects.active=o;dec=o.modifiers.new('Mobile anatomical topology reduction','DECIMATE');dec.ratio=.40
bpy.ops.object.modifier_apply(modifier=dec.name)
m=o.data;m.calc_loop_triangles()
data={'vertices':[list(v.co) for v in m.vertices],'triangles':[list(t.vertices) for t in m.loop_triangles],'lineage':[[[int(o.vertex_groups[g.group].name.removeprefix('source_')),float(g.weight)] for g in v.groups if o.vertex_groups[g.group].name.startswith('source_')] for v in m.vertices],'attrs':{}}
for key in ['source_position']+list(D['deltas']):
 attr=m.attributes[key];a=np.empty(len(m.vertices)*3,dtype=np.float32);attr.data.foreach_get('vector',a);data['attrs'][key]=a.reshape(-1,3).tolist()
json.dump(data,open('decimate-lineage.json','w'));print('HEAD_PROVENANCE',len(m.vertices),len(m.loop_triangles),max(map(len,data['lineage'])))
