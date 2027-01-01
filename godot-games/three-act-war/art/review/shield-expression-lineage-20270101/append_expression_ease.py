import pathlib,sys,struct,json,hashlib,copy,math
import numpy as np
sha=lambda b:hashlib.sha256(b).hexdigest()
inp,out=map(pathlib.Path,sys.argv[1:3]);raw=inp.read_bytes();assert sha(raw)=='6f2c38506f5857d83858b72d08f7a41a6568f34a69d4b4ee5b530eed3d8eb19b' and not out.exists()
n,_=struct.unpack_from('<II',raw,12);j=json.loads(raw[20:20+n]);b=raw[28+n:];orig=copy.deepcopy(j);B=bytearray(b)
head_node=next(i for i,x in enumerate(j['nodes']) if x.get('mesh')==6);p=j['meshes'][6]['primitives'][0];assert len(p['targets'])==6
def acc(i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];dt={5126:'<f4',5123:'<u2',5125:'<u4'}[a['componentType']];c={'VEC3':3,'SCALAR':1}[a['type']]
 return np.frombuffer(b,dt,count=a['count']*c,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,c)
V=acc(p['attributes']['POSITION']).astype(float);F=acc(p['indices']).reshape(-1,3);delta=np.array([acc(t['POSITION']) for t in p['targets']],dtype=float)
schedule=[(2,11,[0,1]),(12,22,[2,3]),(23,33,[4]),(34,45,[5])]
def ease(x):
 w=np.zeros(6)
 for a,z,idx in schedule:
  if a<=x<=z:w[idx]=math.sin(math.pi*(x-a)/(z-a))**2
 return w
fps=60;t=np.arange(241,dtype='<f4')/fps;weights=np.array([ease(i/5) for i in range(len(t))],dtype='<f4')
assert np.all(weights>=0) and np.all(weights<=1) and np.all(weights[0]==0) and np.all(weights[-1]==0)
assert all(np.allclose(weights[i*5],ease(i),atol=1e-7) for i in range(48))
A=V[F];norm=np.cross(A[:,1]-A[:,0],A[:,2]-A[:,0]);base=np.linalg.norm(norm,axis=1);worst=[math.inf,0,math.inf]
for w in weights:
 v=V+np.sum(delta*w[:,None,None],axis=0);a=v[F];n=np.cross(a[:,1]-a[:,0],a[:,2]-a[:,0]);l=np.linalg.norm(n,axis=1);area=l/base;co=(n*norm).sum(1)/np.maximum(l*base,1e-30)
 worst=[min(worst[0],float(area.min())),max(worst[1],float(area.max())),min(worst[2],float(co.min()))]
assert worst[0]>=.2 and worst[1]<=5 and worst[2]>=.2
def append(a):
 a=np.asarray(a,dtype='<f4').reshape(-1)
 while len(B)%4:B.append(0)
 j['bufferViews'].append({'buffer':0,'byteOffset':len(B),'byteLength':a.nbytes});B.extend(a.tobytes());j['accessors'].append({'bufferView':len(j['bufferViews'])-1,'componentType':5126,'count':len(a),'type':'SCALAR','min':[float(a.min())],'max':[float(a.max())]});return len(j['accessors'])-1
ia=append(t);oa=append(weights)
j['animations'].append({'name':'face_expression_review','samplers':[{'input':ia,'output':oa,'interpolation':'LINEAR'}],'channels':[{'sampler':0,'target':{'node':head_node,'path':'weights'}}]})
assert j['animations'][:-1]==orig['animations'] and j['meshes']==orig['meshes'] and j['nodes']==orig['nodes'] and j['skins']==orig['skins'] and bytes(B[:len(b)])==b
while len(B)%4:B.append(0)
j['buffers'][0]['byteLength']=len(B);js=json.dumps(j,separators=(',',':'),ensure_ascii=False).encode();js+=b' '*((-len(js))%4);out.write_bytes(struct.pack('<4sII',b'glTF',2,28+len(js)+len(B))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(B),b'BIN\x00')+B)
r={'status':'HOLD_SMOOTH_CAPPED_EXPRESSION_REVIEW','input_sha256':sha(raw),'output_sha256':sha(out.read_bytes()),'original_binary_prefix_exact':True,'original_five_body_animations_exact':True,'head_morphs_exact':True,'head_node':head_node,'fps':fps,'samples':len(t),'duration_s':4.0,'schedule_frame_at_12fps':schedule,'ease':'sin^2(pi*u) continuous zero derivative at endpoints, LINEAR at 60Hz samples','max_adjacent_sample_weight_delta':float(np.abs(np.diff(weights,axis=0)).max()),'actual_geometry_samples_safe':len(t),'geometry_worst_area_min_max_normal_cos':worst,'visual_approval':False,'game_registration':False}
pathlib.Path('ease-receipt.json').write_text(json.dumps(r,indent=2));print(json.dumps(r,indent=2))

