"""Exact GLB structural connection repair. No source art, bones, motion or other geometry modified.
Run on exact prior drafts only. Component JSON produced by diagnose_components.py from exact main checker.
"""
from pathlib import Path
import argparse,struct,json,hashlib,math,numpy as np
from glbcheck import load,trs
GIT={'bones':'12f763b641b0d9d56e46a0520729f049c26d8adc','bone_archer':'c6706dcf29c87e59d663de4f4fa7801dc557e5f9'}
def sha(b):return hashlib.sha1(b'blob '+str(len(b)).encode()+b'\0'+b).hexdigest()
def unit(v):return v/max(np.linalg.norm(v),1e-10)
def unpack(raw):
 n,=struct.unpack_from('<I',raw,12);j=json.loads(raw[20:20+n]);return j,bytearray(raw[28+n:28+n+j['buffers'][0]['byteLength']])
def write(j,b,out):
 j['buffers'][0]['byteLength']=len(b);a=json.dumps(j,separators=(',',':')).encode();a+=b' '*((-len(a))%4);b=bytes(b)+b'\0'*((-len(b))%4);out.write_bytes(struct.pack('<4sII',b'glTF',2,28+len(a)+len(b))+struct.pack('<I4s',len(a),b'JSON')+a+struct.pack('<I4s',len(b),b'BIN\0')+b)
def apply(source,diag,out):
 raw=source.read_bytes();role=source.stem;assert sha(raw)==GIT[role]
 J,acc=load(source);j,b=unpack(raw);pr=j['meshes'][0]['primitives'][0];at=pr['attributes']
 arrays={s:acc(i) for s,i in at.items()};F=acc(pr['indices']).reshape(-1,3);P=arrays['POSITION'];N=arrays['NORMAL']
 D=json.loads(diag.read_text());cloth=next(x for x in D if x['faces']==64);ids=np.array(cloth['vertex_ids']);assert np.all(arrays['JOINTS_0'][ids,arrays['WEIGHTS_0'][ids].argmax(1)]==1)
 # Rear drape's original lower silhouette is unchanged; only top band enters the belt.
 y=P[ids,1];t=np.clip((y-.90)/.104,0,1);delta=.026*(t*t*(3-2*t));derivative=.026*6*t*(1-t)/.104
 P[ids,2]+=delta;N[ids,1]-=derivative*N[ids,2];N[ids]/=np.linalg.norm(N[ids],axis=1)[:,None]
 changed=ids[delta>0];report={'base_git':sha(raw),'cloth_vertices_total':len(ids),'cloth_vertices_changed':len(changed),'cloth_max_displacement_mm':float(delta.max()*1000),'cloth_lower_y_unchanged':.90,'cloth_bone':'pelvis','old_face_count':len(F),'wrist_added_triangles':0}
 if role=='bone_archer':
  # Preserve all original 266 source hand triangles. Bridge skeletal wrist gap only.
  hand=next(x for x in D if x['faces']==266);assert hand['node_names']==['bone_archer_mesh']
  nodes=J['nodes'];par={c:i for i,n in enumerate(nodes) for c in n.get('children',[])}
  def world(k):return (world(par[k]) if k in par else np.eye(4))@trs(nodes[k])
  nm={n['name']:i for i,n in enumerate(nodes)};joint={nodes[k]['name']:i for i,k in enumerate(j['skins'][0]['joints'])};C=world(nm['hand_r'])[:3,3];middle=world(nm['middle_01_r'])[:3,3];axis=unit(middle-C);u=unit(np.cross(axis,[0,1,0]));v=unit(np.cross(axis,u))
  hand_ids=np.array(hand['vertex_ids']);q0=np.array(hand['own_point_m']);near=hand_ids[np.argsort(np.linalg.norm(P[hand_ids]-q0,axis=1))[:12]]
  uv=arrays['TEXCOORD_0'][near].mean(0);newP=[];newN=[];newU=[];newJ=[];newW=[];newF=[];start=len(P);segments=12
  # Proximal ring overlaps the lowerarm; distal ring overlaps the source palm.
  rings=[(-.014,.032,(1,0,0)),(.010,.032,(.72,.25,.03)),(.035,.027,(.22,.59,.19)),(.058,.024,(0,.65,.35))]
  bones=[joint['lowerarm_r'],joint['wrist_h_r'],joint['hand_r'],0]
  def vert(p,n,w,q):newP.append(p);newN.append(n);newU.append(uv+np.array([.003*math.cos(q),.003*math.sin(q)]));newJ.append(bones);newW.append([*w,0]);return start+len(newP)-1
  ringsids=[]
  for dt,r,w in rings:
   ring=[]
   for k in range(segments):
    theta=2*math.pi*k/segments;rad=math.cos(theta)*u+math.sin(theta)*v;ring.append(vert(C+axis*dt+rad*r,rad,w,theta))
   ringsids.append(ring)
  for k in range(len(ringsids)-1):
   for q in range(segments):
    s=(q+1)%segments;a,c,d,e=ringsids[k][q],ringsids[k][s],ringsids[k+1][s],ringsids[k+1][q];newF.extend([(a,c,d),(a,d,e)])
  for k,sg in [(0,-1),(-1,1)]:
   dt,r,w=rings[k];center=vert(C+axis*dt,axis*sg,w,0)
   for q in range(segments):newF.append((center,ringsids[k][q],ringsids[k][(q+1)%segments]))
  newF=np.asarray(newF,int);pp=np.asarray(newP);nn=np.asarray(newN);local=newF-start;g=np.cross(pp[local[:,1]]-pp[local[:,0]],pp[local[:,2]]-pp[local[:,0]]);flip=(g*nn[local].mean(1)).sum(1)<0;newF[flip]=newF[flip][:,[0,2,1]]
  for k,x in [('POSITION',newP),('NORMAL',newN),('TEXCOORD_0',newU),('JOINTS_0',newJ),('WEIGHTS_0',newW)]:arrays[k]=np.concatenate([arrays[k],np.asarray(x,dtype=arrays[k].dtype)])
  F=np.concatenate([F,newF]);report.update(wrist_added_triangles=len(newF),wrist_added_vertices=len(newP),wrist_bone_weights=['lowerarm_r','wrist_h_r','hand_r'],wrist_source_hand_faces_preserved=266,wrist_connector_span_mm=72)
 # Update only geometric accessors. Source existing animation, skeleton, materials, image and other accessor bytes preserved.
 for name,i in at.items():
  a=j['accessors'][i];arr=np.ascontiguousarray(arrays[name]);view=j['bufferViews'][a['bufferView']]
  if role=='bones':
   if name not in ['POSITION','NORMAL']:continue
   assert view.get('byteStride',arr.dtype.itemsize*arr.shape[1])==arr.dtype.itemsize*arr.shape[1]
   start=view.get('byteOffset',0)+a.get('byteOffset',0);b[start:start+arr.nbytes]=arr.tobytes()
  else:
   while len(b)%4:b.append(0)
   view['byteOffset']=len(b);view['byteLength']=arr.nbytes;view.pop('byteStride',None);a['byteOffset']=0;a['count']=len(arr);b.extend(arr.tobytes())
  if name=='POSITION':a['min']=arr.min(0).tolist();a['max']=arr.max(0).tolist()
 if role=='bone_archer':
  i=pr['indices'];a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];dtype=np.uint32 if a['componentType']==5125 else np.uint16
  f=np.ascontiguousarray(F.ravel(),dtype=dtype);while_dummy=0
  while len(b)%4:b.append(0)
  v['byteOffset']=len(b);v['byteLength']=f.nbytes;a['byteOffset']=0;a['count']=len(f);b.extend(f.tobytes())
 report['new_body_faces']=len(F);write(j,b,out);res=out.read_bytes();report.update(new_git=sha(res),new_sha256=hashlib.sha256(res).hexdigest(),old_sha256=hashlib.sha256(raw).hexdigest())
 (out.parent/(out.stem+'_repair.json')).write_text(json.dumps(report,indent=2));print(json.dumps(report,indent=2))
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('source',type=Path);p.add_argument('diagnosis',type=Path);p.add_argument('output',type=Path);a=p.parse_args();apply(a.source,a.diagnosis,a.output)
