import sys,json,pathlib,struct,hashlib,copy,collections,itertools
import numpy as np
sha=lambda b:hashlib.sha256(b).hexdigest()
PIN="cbc9b5b14059bd1d34ab3bbb154f101e1ed5bb2714e9774cbf4587279d1390a8"
inp,out=map(pathlib.Path,sys.argv[1:3]);raw=inp.read_bytes();assert sha(raw)==PIN and not out.exists()
D=json.load(open('decimate-lineage.json'));S=json.load(open('source-head.json'))
n,_=struct.unpack_from('<II',raw,12);j=json.loads(raw[20:20+n]);b=raw[28+n:];orig=copy.deepcopy(j);buf=bytearray(b);p=j['meshes'][6]['primitives'][0];assert j['meshes'][6]['name']=='CC0 fitted head'
def acc(i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];dt={5126:'<f4',5123:'<u2',5125:'<u4',5121:'u1'}[a['componentType']];c={'VEC3':3,'SCALAR':1,'VEC4':4,'VEC2':2}[a['type']]
 return np.frombuffer(b,dt,count=a['count']*c,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,c)
def xyz(a):
 return (np.asarray(a,dtype='<f4')[:,[0,2,1]]*np.array([1,1,-1],dtype='<f4')).astype('<f4')
V=acc(p['attributes']['POSITION']);N=acc(p['attributes']['NORMAL']);F=acc(p['indices']).reshape(-1,3);Q=xyz(D['vertices']);assert len(np.unique(Q,axis=0))==len(Q)
lookup={tuple(x):i for i,x in enumerate(Q)};m=np.array([lookup[tuple(x)] for x in V]);assert len(set(m))==len(Q)
def canon(face):
 a,b,c=map(int,face);return min((a,b,c),(b,c,a),(c,a,b))
T=np.array(D['triangles']);assert collections.Counter(map(canon,T))==collections.Counter(map(canon,m[F]))
lin=D['lineage'];src={i:k for k,i in enumerate(S['source_ids'])};sums=np.array([sum(x[1] for x in g) for g in lin]);assert np.max(abs(sums-1))<1e-6
res={};names=list(S['deltas']);full=[];caps=dict(zip(names,[.30,.30,1.,1.,.40,.12]))
assert names==['eye-left-closure','eye-right-closure','eyebrows-left-down','eyebrows-right-down','mouth-corner-puller','mouth-open']
for key in ['source_position']+names:
 srcv=np.asarray(S['vertices'] if key=='source_position' else S['deltas'][key]);a=np.asarray(D['attrs'][key]);w=np.array([sum(srcv[src[i]]*k for i,k in g) for g in lin]);err=float(np.linalg.norm(w-a,axis=1).max());res[key]=err
 assert err<(3e-7 if key=='source_position' else 5e-9)
 if key!='source_position':full.append(xyz(a))
full=np.asarray(full,dtype='<f4')
# Independent full target transport is archived, not used at unsafe amplitude.
np.savez_compressed('head_full_source_deltas.npz',names=np.array(names),full_glb_deltas=full[:,m],full_decimated_deltas=full,glb_to_decimated=m)
with open('exact-source-lineage.json','w') as f0:json.dump({'source_base_sha256':'8e761e6624b8f54536409135d1636da63b32486a90d4897f84e121d144f6fb4c','glb_sha256':PIN,'glb_to_decimated':m.tolist(),'decimated_to_source_weights':lin},f0,separators=(',',':'))
P=Q.astype(float);A=P[T];norm=np.cross(A[:,1]-A[:,0],A[:,2]-A[:,0]);base=np.linalg.norm(norm,axis=1)
def geom(P):
 a=P[T];q=np.cross(a[:,1]-a[:,0],a[:,2]-a[:,0]);l=np.linalg.norm(q,axis=1);co=(q*norm).sum(1)/np.maximum(base*l,1e-30);ar=l/base
 return [float(ar.min()),float(ar.max()),float(co.min()),int(sum(co<=0))]
def safe(s):return s[0]>=.20 and s[1]<=5 and s[2]>=.20
stats={};applied=[]
for i,key in enumerate(names):
 d=full[i].astype(float);cap=caps[key];sweep=[geom(P+d*cap*w) for w in np.linspace(0,1,101)];assert all(safe(k) for k in sweep)
 stats[key]={'source_target_stats':S['target_stats'][key],'full_weight':geom(P+d),'cap':cap,'individual_samples':101,'range_worst':[min(x[0] for x in sweep),max(x[1] for x in sweep),min(x[2] for x in sweep)],'moved_glb_vertices':int(sum(np.linalg.norm(d[m],axis=1)>1e-10)),'max_full_delta_m':float(np.linalg.norm(d,axis=1).max())}
 applied.append((d*cap).astype('<f4'))
applied=np.asarray(applied)
comb=[]
for weights in itertools.product([0,.5,1],repeat=6):
 k=geom(P+np.sum(applied.astype(float)*np.array(weights)[:,None,None],axis=0));assert safe(k);comb.append(k)
# Derive only geometry normals; base neutral normal and all non-head arrays untouched.
def vnorm(pos):
 tr=pos[T];c=np.cross(tr[:,1]-tr[:,0],tr[:,2]-tr[:,0]);nn=np.zeros_like(pos)
 for i in range(3):np.add.at(nn,T[:,i],c)
 return nn/np.maximum(np.linalg.norm(nn,axis=1)[:,None],1e-20)
rn=vnorm(P)
def append(data,target=34962):
 while len(buf)%4:buf.append(0)
 v={'buffer':0,'byteOffset':len(buf),'byteLength':len(data),'target':target};j['bufferViews'].append(v);buf.extend(data);return len(j['bufferViews'])-1
def accessor(a):
 a=np.asarray(a,dtype='<f4');v=append(a.tobytes());j['accessors'].append({'bufferView':v,'componentType':5126,'count':len(a),'type':'VEC3','min':a.min(0).tolist(),'max':a.max(0).tolist()});return len(j['accessors'])-1
morph=[]
for i,key in enumerate(names):
 d=applied[i];dn=vnorm(P+d.astype(float))-rn;newn=N.astype(float)+dn[m];newn/=np.maximum(np.linalg.norm(newn,axis=1)[:,None],1e-20)
 morph.append({'POSITION':accessor(d[m]),'NORMAL':accessor(newn-N)})
p['targets']=morph;j['meshes'][6]['weights']=[0.]*6;j['meshes'][6].setdefault('extras',{})['targetNames']=['review_'+x.replace('-','_') for x in names]
assert bytes(buf[:len(b)])==b and j['nodes']==orig['nodes'] and j['skins']==orig['skins'] and j['animations']==orig['animations']
assert all(a==c for i,(a,c) in enumerate(zip(j['meshes'],orig['meshes'])) if i!=6)
assert p['attributes']==orig['meshes'][6]['primitives'][0]['attributes'] and p['indices']==orig['meshes'][6]['primitives'][0]['indices']
while len(buf)%4:buf.append(0)
j['buffers'][0]['byteLength']=len(buf);js=json.dumps(j,separators=(',',':'),ensure_ascii=False).encode();js+=b' '*((-len(js))%4);out.write_bytes(struct.pack('<4sII',b'glTF',2,28+len(js)+len(buf))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(buf),b'BIN\x00')+buf)
receipt={'status':'HOLD_CAPPED_EXPRESSIONS_REVIEW_ONLY','input_sha256':PIN,'output_sha256':sha(out.read_bytes()),'base_binary_prefix_exact':True,'base_nodes_skins_animations_exact':True,'original_head_indices_and_all_attributes_exact':True,'non_head_meshes_exact':30,'glb_vertices_exact_mapped':len(m),'decimated_unique_vertices':len(Q),'oriented_triangles_exact':len(T),'max_source_id_weights_per_vertex':max(map(len,lin)),'multi_source_id_vertices':sum(len(g)>1 for g in lin),'max_source_weight_sum_error':float(abs(sums-1).max()),'direct_attribute_vs_weighted_source_residual_m':res,'qem_rest_position_not_affine_residual_max_m':float(np.linalg.norm(np.array(D['attrs']['source_position'])-np.array(D['vertices']),axis=1).max()),'range_thresholds':{'min_area_ratio':.2,'max_area_ratio':5,'min_normal_cosine':.2},'individual_samples':606,'combined_samples':len(comb),'combined_worst':[min(x[0] for x in comb),max(x[1] for x in comb),min(x[2] for x in comb)],'targets':stats,'full_deltas_sha256':sha(pathlib.Path('head_full_source_deltas.npz').read_bytes()),'lineage_sha256':sha(pathlib.Path('exact-source-lineage.json').read_bytes()),'visual_approval':False,'game_registration':False,'self_intersection_tested':False,'combinations_scope':'3^6 discrete grid only; not proof all continuous combinations; review amplitude caps are reduced and incomplete'}
pathlib.Path('expression-transfer-receipt.json').write_text(json.dumps(receipt,indent=2));print(json.dumps({k:v for k,v in receipt.items() if k!='targets'},indent=2))
