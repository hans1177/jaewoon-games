import pathlib,json,hashlib,struct,collections,math,argparse
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import binary_erosion,distance_transform_edt
sha=lambda p:hashlib.sha256(pathlib.Path(p).read_bytes()).hexdigest()
D=json.load(open('source-head.json'));L=json.load(open('silhouette-locks.json'));near=json.load(open('near-head-geometry.json'));far=json.load(open('far-head-geometry.json'));W=json.load(open('lod-lineage.json'))
V=np.asarray(D['vertices'],dtype='<f4');N=np.asarray(near['vertices'],dtype='<f4');F=np.asarray(near['triangles']);Q=np.asarray(far['vertices'],dtype='<f4');T=np.asarray(far['triangles']);assert np.array_equal(N,V) and near['triangles']==json.load(open('protected-lineage.json'))['full_source_triangles']
srcmap={i:k for k,i in enumerate(D['source_ids'])};exact={}
for i,g in enumerate(W['source_weights']):
 if len(g)==1 and g[0][1]==1:exact[srcmap[g[0][0]]]=i
locked=set(L['locked_local_indices']);assert all(i in exact and np.array_equal(Q[exact[i]],V[i]) for i in locked)
def canon(t):
 a,b,c=map(int,t);return min((a,b,c),(b,c,a),(c,a,b))
protected=[canon([exact[i] for i in t]) for t in F if all(int(i) in locked for i in t)];ct=collections.Counter(map(canon,T));assert all(ct[k]>=v for k,v in collections.Counter(protected).items())
weights=np.array([sum(x[1] for x in g) for g in W['source_weights']]);assert abs(weights-1).max()<1e-6
p=np.array([sum(V[srcmap[i]].astype(float)*k for i,k in g) for g in W['source_weights']]);err=float(np.linalg.norm(p-np.asarray(W['direct_source_position']),axis=1).max());assert err<3e-7
ret=(len(Q)-len(locked))/L['allowed_vertices'];assert ret>=L['nonfeature_retention_floor']
# Compare exact projected silhouette masks. Same fixed orthographic eight azimuth views, 3x source pixels.
def read_glb(path):
 raw=pathlib.Path(path).read_bytes();n,_=struct.unpack_from('<II',raw,12);j=json.loads(raw[20:20+n]);b=raw[28+n:];p=j['meshes'][6]['primitives'][0]
 def a(i):
  x=j['accessors'][i];v=j['bufferViews'][x['bufferView']];dt={5126:'<f4',5123:'<u2',5125:'<u4'}[x['componentType']];c={'VEC3':3,'SCALAR':1}[x['type']];return np.frombuffer(b,dt,count=x['count']*c,offset=v.get('byteOffset',0)+x.get('byteOffset',0)).reshape(-1,c)
 v=a(p['attributes']['POSITION']);return v[:,[0,2,1]]*np.array([1,-1,1]),a(p['indices']).reshape(-1,3)
cli=argparse.ArgumentParser();cli.add_argument('--old-v10',type=pathlib.Path,required=True);cli.add_argument('--rejected-protected',type=pathlib.Path,required=True);cli.add_argument('--out',type=pathlib.Path,required=True);args=cli.parse_args()
assert sha(args.old_v10)=='cbc9b5b14059bd1d34ab3bbb154f101e1ed5bb2714e9774cbf4587279d1390a8' and sha(args.rejected_protected)=='82a8bd7690c333e51b23b324f1c15eb2ea39bc244468b0a9b3fa199bcd5ecd2d'
old,of=read_glb(args.old_v10);bad,bf=read_glb(args.rejected_protected)
S=L['projection_size'];scale=L['projection_scale']
def silhouette(v,f,a):
 th=math.radians(a);xy=np.column_stack([(v[:,0]*math.cos(th)+v[:,1]*math.sin(th))*scale+S/2,(1.66-v[:,2])*scale+S/2]);im=Image.new('1',(S,S));dr=ImageDraw.Draw(im)
 for t in f:dr.polygon([tuple(x) for x in xy[t]],fill=1)
 return np.asarray(im,dtype=bool)
def score(ref,m):
 ed=ref&~binary_erosion(ref);md=m&~binary_erosion(m);d=distance_transform_edt(~md)[ed].max();e=distance_transform_edt(~ed)[md].max()
 return {'iou':float(np.sum(ref&m)/np.sum(ref|m)),'max_boundary_drift_source_px':float(max(d,e)/(scale/333))}
views={}
for a in range(0,360,45):
 ref=silhouette(N,F,a)
 views[str(a)]={k:score(ref,silhouette(v,t,a)) for k,v,t in [('old_v10',old,of),('rejected_feature_only',bad,bf),('far',Q,T)]}
worst={k:{'min_iou':min(v[k]['iou'] for v in views.values()),'max_boundary_drift_source_px':max(v[k]['max_boundary_drift_source_px'] for v in views.values())} for k in ['old_v10','rejected_feature_only','far']}
passed=worst['far']['min_iou']>=.985 and worst['far']['max_boundary_drift_source_px']<=1.5
r={'status':'HOLD_TECHNICAL_LODS_ONLY','near_source_xyz_exact':True,'near_source_triangles_exact':True,'near_vertices':len(N),'near_triangles':len(F),'far_vertices':len(Q),'far_triangles':len(T),'far_locked_vertices_exact':len(locked),'far_fully_locked_triangles_exact':len(protected),'nonfeature_retention':ret,'far_source_position_attribute_lineage_residual_m':err,'max_lineage_sum_error':float(abs(weights-1).max()),'projection_bound':{'min_iou':.985,'max_boundary_drift_source_px':1.5,'pass':passed},'source_projected_silhouette_scores':worst,'views':views,'source_head_sha256':sha('source-head.json'),'lock_sha256':sha('silhouette-locks.json'),'lineage_sha256':sha('lod-lineage.json'),'visual_approval':False,'game_registration':False}
args.out.write_text(json.dumps(r,indent=2));print(json.dumps({k:v for k,v in r.items() if k!='views'},indent=2))
