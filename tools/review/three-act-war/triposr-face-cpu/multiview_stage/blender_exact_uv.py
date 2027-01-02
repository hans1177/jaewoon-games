import bpy,numpy as np,struct,pathlib,math,time
raw=pathlib.Path('head.uvat').read_bytes();assert raw[:4]==b'UVAT'
nv,nf=struct.unpack_from('<II',raw,4)
P=np.frombuffer(raw,'<f4',count=nv*3,offset=12).reshape(-1,3);F=np.frombuffer(raw,'<u4',count=nf*3,offset=12+nv*24).reshape(-1,3)
assert nv==73655 and nf==147298
bpy.ops.wm.read_factory_settings(use_empty=True);m=bpy.data.meshes.new('exact_triposr_uv_source');m.from_pydata(P.tolist(),[],F.tolist());m.update();assert len(m.polygons)==nf
o=bpy.data.objects.new('exact_triposr_uv_source',m);bpy.context.collection.objects.link(o);bpy.context.view_layer.objects.active=o;o.select_set(True)
bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=math.radians(66),island_margin=.006,area_weight=0.,correct_aspect=True,scale_to_bounds=True)
bpy.ops.object.mode_set(mode='OBJECT');u=m.uv_layers.active
assert u and len(u.data)==nf*3
uv=np.empty((nf*3,2),np.float32);u.data.foreach_get('uv',uv.ravel());uv=uv.reshape(nf,3,2);uv[:,:,1]=1-uv[:,:,1]
ii=np.empty(nf*3,np.int32);m.loops.foreach_get('vertex_index',ii);assert np.array_equal(ii.reshape(-1,3),F)
assert np.isfinite(uv).all() and uv.min()>=-1e-5 and uv.max()<=1.00001
# Link adjacent faces only through exact UV-shared edge, then assign each island.
parent=np.arange(nf,dtype=np.int32)
def find(i):
 while parent[i]!=i:
  parent[i]=parent[parent[i]];i=parent[i]
 return int(i)
def union(a,b):
 a,b=find(a),find(b)
 if a!=b:parent[b]=a
edges={};uvw=uv.view(np.uint32).reshape(nf,3,2)
for i in range(nf):
 for j,k in [(0,1),(1,2),(2,0)]:
  a=(int(F[i,j]),int(uvw[i,j,0]),int(uvw[i,j,1]));b=(int(F[i,k]),int(uvw[i,k,0]),int(uvw[i,k,1]))
  e=tuple(sorted((a,b)))
  if e in edges:union(i,edges[e])
  else:edges[e]=i
_,chart=np.unique(np.array([find(i) for i in range(nf)]),return_inverse=True)
# Build UV seam records with exact original source xref; no triangle or vertex position changes.
remap={};records=[];ix=np.empty((nf,3),dtype='<u4')
for i in range(nf):
 for k in range(3):
  key=(int(F[i,k]),int(chart[i]),int(uvw[i,k,0]),int(uvw[i,k,1]))
  q=remap.get(key)
  if q is None:q=len(records);remap[key]=q;records.append((key[0],0,key[1],float(uv[i,k,0]),float(uv[i,k,1])))
  ix[i,k]=q
rec=np.array(records,dtype=np.dtype([('xref','<u4'),('atlas','<u4'),('chart','<u4'),('u','<f4'),('v','<f4')]))
assert np.array_equal(rec['xref'][ix],F)
ar=np.abs(np.cross((uv[:,1]-uv[:,0]),(uv[:,2]-uv[:,0])))
assert np.isfinite(ar).all()
print('BLENDER_UV',len(rec),len(np.unique(chart)),'tiny/zero',int(np.sum(ar<1e-12)),int(np.sum(ar==0)),flush=True)
# Native Blender smart UV record (not xatlas). Triangle atlas raster later verifies overlap.
pathlib.Path('head.buv').write_bytes(b'BUV1'+struct.pack('<6If',2048,2048,len(np.unique(chart)),len(rec),ix.size,1,0.)+rec.tobytes()+ix.tobytes())

