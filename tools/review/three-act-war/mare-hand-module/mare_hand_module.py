import sys,copy,json,hashlib,struct
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def load(path):
    d=Path(path).read_bytes()
    assert d[:4]==b"glTF" and struct.unpack_from("<I",d,8)[0]==len(d)
    n=struct.unpack_from("<I",d,12)[0]; j=json.loads(d[20:20+n])
    off=20+n; m,typ=struct.unpack_from("<II",d,off); assert typ==0x004E4942
    return j,d[off+8:off+8+m]
def add(j,b,x,typ,component):
 x=np.ascontiguousarray(x,dtype={5123:'<u2',5126:'<f4'}[component]);b.extend(b'\0'*(-len(b)%4));vi=len(j['bufferViews']);j['bufferViews'].append(dict(buffer=0,byteOffset=len(b),byteLength=x.nbytes));b.extend(x.tobytes());a=len(j['accessors']);v=dict(bufferView=vi,componentType=component,count=len(x),type=typ)
 if typ=='VEC3' and component==5126:v.update(min=x.min(0).tolist(),max=x.max(0).tolist())
 j['accessors'].append(v);return a
def put_glb(j,buf,out):
    while len(buf)%4:buf.append(0)
    j["buffers"][0]["byteLength"]=len(buf)
    z=json.dumps(j,separators=(",",":")).encode();z+=b" "*((-len(z))%4)
    result=struct.pack("<4sII",b"glTF",2,12+8+len(z)+8+len(buf))+struct.pack("<II",len(z),0x4E4F534A)+z+struct.pack("<II",len(buf),0x004E4942)+buf
    Path(out).write_bytes(result)
SOURCE='072e0568d275b5a418134dad2644c7778e2803e86d2daa590b1bc1f1e6f33661'
TARGET='d581089b7e57d2428ac9f87ce32cb0599d4a02052f2a961793b9c8b8f934797f'
def acc(j,b,i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']]; n={'VEC2':2,'VEC3':3,'VEC4':4,'SCALAR':1,'MAT4':16}[a['type']]
 return np.frombuffer(b,{5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4'}[a['componentType']],count=a['count']*n,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,n).copy()
def world(j):
 p={c:i for i,n in enumerate(j['nodes']) for c in n.get('children',[])};cache={}
 def g(i):
  if i in cache:return cache[i]
  n=j['nodes'][i];x=np.array(n.get('translation',[0,0,0]));r=Rotation.from_quat(n.get('rotation',[0,0,0,1]));assert np.allclose(n.get('scale',[1,1,1]),[1,1,1],atol=1e-6)
  if i in p: rr,xx=g(p[i]);x=rr.apply(x)+xx;r=rr*r
  cache[i]=(r,x);return cache[i]
 return g,p
def basis(d,l):
 d=d/np.linalg.norm(d);l=l-d*np.dot(l,d);l=l/np.linalg.norm(l);return np.column_stack([d,l,np.cross(d,l)])
def main(src,tgt,tex,out,receipt):
 assert sha(src)==SOURCE and sha(tgt)==TARGET
 assert sha(tex)=='b871ea0a3f172b9852cb2b1631a7d4f9370a5aeb68ed0762b0f40284edc46431'
 sj,sb=load(src);tj,tb=load(tgt);j=copy.deepcopy(tj);buf=bytearray(tb);sg,sp=world(sj);tg,tp=world(tj)
 sl=sj['skins'][0]['joints'];tl=tj['skins'][1]['joints'];sn={sj['nodes'][i]['name']:i for i in sl};tn={tj['nodes'][i]['name']:i for i in tl}
 assert len(sl)==69 and len(tl)==49 and len(j['animations'])==139
 p=sj['meshes'][5]['primitives'][0];assert sj['meshes'][5]['name']=='body'
 V,N,U,J,W=[acc(sj,sb,p['attributes'][k]) for k in ['POSITION','NORMAL','TEXCOORD_0','JOINTS_0','WEIGHTS_0']];F=acc(sj,sb,p['indices']).reshape(-1,3)
 weld,iv=np.unique(np.round(V,6),axis=0,return_inverse=True);f=iv[F];a=f.ravel();c=np.roll(f,-1,axis=1).ravel();n,lab=connected_components(coo_matrix((np.ones(len(a)),(a,c)),shape=(len(weld),len(weld))).tocsr(),directed=False);assert n==3
 xyz=Path(tex).read_bytes();assert xyz[:2]==b'\xff\xd8';buf.extend(b'\0'*(-len(buf)%4));bv=len(j['bufferViews']);j['bufferViews'].append(dict(buffer=0,byteOffset=len(buf),byteLength=len(xyz)));buf.extend(xyz);iid=len(j['images']);j['images'].append(dict(bufferView=bv,mimeType='image/jpeg',name='Mare skin_m_light exact'));tid=len(j['textures']);j['textures'].append(dict(source=iid));mid=len(j['materials']);j['materials'].append(dict(name='Mare original neutral light skin',doubleSided=True,pbrMetallicRoughness=dict(baseColorTexture=dict(index=tid),metallicFactor=0,roughnessFactor=.8)))
 ib=acc(tj,tb,tj['skins'][1]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);ibnew=ib.copy();stats=[];modified=[]
 for side,mi in [('L',31),('R',32)]:
  k=side.lower();wt=tn['hand.'+side];ws=sn['hand_'+k];sw=sg(ws)[1];tw=tg(wt)[1];se=sg(sn['lowerarm_'+k])[1];te=tg(tn['forearm.'+side])[1]
  sbasis=basis(sw-se,sg(sn['index_01_'+k])[1]-sg(sn['pinky_01_'+k])[1]);tbasis=basis(tw-te,tg(tn['index.01.'+side])[1]-tg(tn['little.01.'+side])[1]);rot=Rotation.from_matrix(tbasis@sbasis.T);scale=np.linalg.norm(tw-te)/np.linalg.norm(sw-se)
  place=lambda v:tw+scale*rot.apply(v-sw)
  labels=[q for q in range(n) if (weld[lab==q,0].mean()*(1 if side=='L' else -1))>.4];assert len(labels)==1
  sel=lab[iv]==labels[0];vid=np.flatnonzero(sel);assert len(vid)==1945;fs=F[sel[F].all(1)];assert not np.any(sel[F].any(1)&~sel[F].all(1));lookup=np.full(len(V),-1);lookup[vid]=np.arange(len(vid));outf=lookup[fs]
  mapping={'hand_'+k:'hand.'+side,'lowerarm_'+k:'forearm.'+side,'wrist_h_'+k:'hand.'+side,'forearm_tw_'+k:'forearm.'+side}
  # Exact source transformed digit rest; old target digit global rotations preserved.
  for d in ('thumb','index','middle','ring','pinky'):
   for i in range(1,4):
    sname=f'{d}_{i:02}_{k}';tname=f'{d if d!="pinky" else "little"}.{i:02}.{side}';mapping[sname]=tname;target=tn[tname];source=sn[sname]
    _,x=sg(source);newpos=place(x);ng,np_=world(j);pr,pp=ng(tp[target]);j['nodes'][target]['translation']=pr.inv().apply(newpos-pp).tolist();nr,nx=world(j)[0](target)
    oldr,_=tg(target);assert np.allclose(nr.as_matrix(),oldr.as_matrix(),atol=1e-7)
    mat=np.eye(4);mat[:3,:3]=nr.as_matrix();mat[:3,3]=nx;ibnew[tl.index(target)]=np.linalg.inv(mat);modified.append(target)
  newj=np.zeros((len(vid),4),np.uint16);neww=np.zeros_like(W[vid]); used=set()
  for q,v in enumerate(vid):
   collect={}
   for a,z in zip(J[v],W[v]):
    if z<=0:continue
    name=sj['nodes'][sl[a]]['name'];used.add(name)
    if name=='middle_01_l' and k=='r': assert z<.001;name='middle_01_r'
    assert name in mapping,name
    dest=tl.index(tn[mapping[name]]);collect[dest]=collect.get(dest,0)+float(z)
   for l,(a,z) in enumerate(sorted(collect.items(),key=lambda x:-x[1])):newj[q,l]=a;neww[q,l]=z
  assert np.allclose(neww.sum(1),1,atol=1e-6)
  attrs={}
  for name,data,typ,c in [('POSITION',place(V[vid]),'VEC3',5126),('NORMAL',rot.apply(N[vid]),'VEC3',5126),('TEXCOORD_0',U[vid],'VEC2',5126),('JOINTS_0',newj,'VEC4',5123),('WEIGHTS_0',neww,'VEC4',5126)]:attrs[name]=add(j,buf,data,typ,c)
  jp={'attributes':attrs,'indices':add(j,buf,outf.ravel(),'SCALAR',5123),'material':mid}
  j['meshes'][mi]={'name':'Mare original hand '+side,'primitives':[jp]}
  stats.append(dict(side=side,welded_vertices=int((lab==labels[0]).sum()),source_uv_split_vertices=len(vid),source_triangles=len(fs),uniform_scale=scale,source_weights_remap=sorted(used),world_forearm_mm=float(np.linalg.norm(tw-te)*1000),source_exact_uv=True,source_morphs_not_transferred=True))
 j['skins'][1]['inverseBindMatrices']=add(j,buf,ibnew.transpose(0,2,1).reshape(-1,16),'MAT4',5126)
 assert len(modified)==30
 assert j['animations']==tj['animations'] and j['skins'][0]==tj['skins'][0]
 assert all(j['nodes'][i]==tj['nodes'][i] for i in range(len(tj['nodes'])) if i not in modified)
 assert all(x==y for i,(x,y) in enumerate(zip(j['meshes'],tj['meshes'])) if i not in (31,32))
 assert bytes(buf[:len(tb)])==tb
 put_glb(j,buf,out);report=dict(status='MARE_ORIGINAL_HAND_REVIEW_HOLD',source_sha256=SOURCE,target_sha256=TARGET,output_sha256=sha(out),source_texture_sha256=sha(tex),source_texture_gitblob='11b88ea32de107f8d6f655f3381e4cc453fbc89a',sides=stats,modified_digit_rest_nodes=30,body_rest_and_all139_animation_curves_exact=True,old_digit_overlay_pose_semantics_hold=True,helper_collapse='wrist_h→hand, forearm_tw→forearm',grip_hold=True,cross_side_source_weight_correction='one right hand vertex middle_01_l weight 0.00060006004 mapped to physical right middle')
 Path(receipt).write_text(json.dumps(report,indent=2));print(json.dumps(report,indent=2))
if __name__=='__main__':main(*sys.argv[1:])

