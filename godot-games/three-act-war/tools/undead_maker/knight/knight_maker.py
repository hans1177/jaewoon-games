"""Actual game-only mounted death knight composite, source-derived seated retarget.
Horse exterior, rig, inverse binds, materials and underlying source animation accessor bytes untouched.
No native mounted rider clip exists in exact human_m; all rider poses explicitly derived."""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parent.parent))
from knight_source import *
from knight_geometry import skeleton_model
ROOT=Path(__file__).resolve().parent
SCALE=1.20;HIP_OFFSET=np.array([0.,-.024,0.])
HORSE={'idle':'idle','walk':'walk','run':'run','attack':'guard','hit':'hit','death':'die'}
RIDER={'idle':'idle_pole','walk':'idle_pole','run':'idle_pole','attack':'pole_1','hit':'hit','death':'die_back'}
def mat(nd,t=None,r=None,s=None):
 if 'matrix'in nd and t is None and r is None and s is None:return np.asarray(nd['matrix']).reshape(4,4).T
 t=np.asarray(nd.get('translation',[0,0,0]) if t is None else t);r=np.asarray(nd.get('rotation',[0,0,0,1]) if r is None else r);s=np.asarray(nd.get('scale',[1,1,1]) if s is None else s)
 m=np.eye(4);m[:3,:3]=Rotation.from_quat(r).as_matrix()*s;m[:3,3]=t;return m
def qalign(a,b):
 a=unit(a);b=unit(b);d=float(np.clip(a@b,-1,1));cr=np.cross(a,b)
 if d>1-1e-9:return Rotation.identity()
 if d<-1+1e-8:
  ref=np.array([1.,0,0]) if abs(a[0])<.8 else np.array([0.,1,0]);return Rotation.from_rotvec(unit(np.cross(a,ref))*np.pi)
 return Rotation.from_rotvec(unit(cr)*math.acos(d))
def twobone(A,C,l1,l2,bend):
 v=C-A;d=np.linalg.norm(v);assert abs(l1-l2)<d<l1+l2,(A,C,d,l1,l2)
 u=v/d;x=(l1*l1-l2*l2+d*d)/(2*d);h=math.sqrt(max(l1*l1-x*x,0));q=unit(bend-u*(bend@u));return A+u*x+q*h
def raw_tracks(J,b,a):
 out={}
 for c in a['channels']:
  s=a['samplers'][c['sampler']];out[c['target']['node'],c['target']['path']]=(access(J,b,s['input']).ravel(),access(J,b,s['output']),s.get('interpolation','LINEAR'))
 return out
def eval_track(t,v,path,x):
 x=np.clip(x,t[0],t[-1])
 if path=='rotation':return Slerp(t,Rotation.from_quat(v))([x]).as_quat()[0] if len(t)>1 else v[0]
 return np.array([np.interp(x,t,v[:,k]) for k in range(v.shape[1])])
def global_pose(nodes,tracks,t):
 par={k:i for i,n in enumerate(nodes) for k in n.get('children',[])};G={}
 def g(i):
  if i not in G:
   nd=nodes[i];d={}
   for k in ['translation','rotation','scale']:
    if (i,k) in tracks:d[k]=eval_track(*tracks[i,k][:2],k,t)
   G[i]=(g(par[i]) if i in par else np.eye(4))@mat(nd,d.get('translation'),d.get('rotation'),d.get('scale'))
  return G[i]
 for i in range(len(nodes)):g(i)
 return G
class Rider:
 def __init__(self,base,src,sraw,grips,seat):
  self.base=base;self.nodes=base['nodes'][:70];self.name={n['name']:i for i,n in enumerate(self.nodes)};self.par={k:i for i,n in enumerate(self.nodes) for k in n.get('children',[]) if k<70};self.pos={k:v for k,v in [(self.nodes[i]['name'],p) for i,p in global_pos(base).items() if i<70] if k in self.name};self.src=src;self.sraw=sraw;self.sn={n['name']:i for i,n in enumerate(src['nodes'])};self.grips=grips
  self.pelvis=self.pos['pelvis'];self.anchor=HIP_OFFSET-SCALE*self.pelvis;self.seat=seat
  self.sit=raw_tracks(src,sraw,next(a for a in src['animations'] if a['name']=='sit'));self.sitdur=max(t[-1] for t,_,_ in self.sit.values())
  self.sitQ={k:Rotation.from_quat(eval_track(*self.sit[self.sn[k],'rotation'][:2],'rotation',self.sitdur)).as_matrix() for k in self.name if k in self.sn and (self.sn[k],'rotation') in self.sit}
  Q={};self.leg_targets={}
  # Actual stirrup components identified in the exact mount mesh: lower bar sample
  # symmetric x=±.370, y≈1.032, z≈.139. Top support surface y≈1.041.
  for s,side in [(-1,'r'),(1,'l')]:
   A=self.pos['thigh_'+side];restk=self.pos['calf_'+side];restf=self.pos['foot_'+side];l1=np.linalg.norm(restk-A);l2=np.linalg.norm(restf-restk)
   sole=0.007;stirrup=np.array([s*.370,1.041,.135]);foot_world=stirrup+np.array([0,SCALE*(restf[1]-sole),-SCALE*(.10-.021)])
   target=(foot_world-seat-self.anchor)/SCALE;K=twobone(A,target,l1,l2,np.array([s*.82,0,.57]));prior=self.sitQ['thigh_'+side];R1=qalign(prior@(restk-A),K-A).as_matrix()@prior;prior2=R1@self.sitQ['calf_'+side];R2=qalign(prior2@(restf-restk),target-K).as_matrix()@prior2
   Q['thigh_'+side]=R1;Q['calf_'+side]=R1.T@R2;Q['foot_'+side]=R2.T # actual sole horizontal relative saddle/stirrup
   self.leg_targets[side]={'hip_local':A.tolist(),'knee_local':K.tolist(),'ankle_local':target.tolist(),'stirrup_top_rest_world_m':stirrup.tolist(),'ankle_target_rest_world_m':foot_world.tolist(),'bone_lengths_m':[float(l1*SCALE),float(l2*SCALE)]}
  self.legs=Q
  self.upper_names=['spine_01','spine_02','spine_03','neck_01','head','clavicle_l','clavicle_r','upperarm_r','lowerarm_r','hand_r']
 def globals(self,Q):
  G={}
  for i,n in enumerate(self.nodes):
   m=np.eye(4);m[:3,:3]=Q.get(n['name'],np.eye(3));m[:3,3]=n.get('translation',[0,0,0]);G[i]=(G[self.par[i]]@m if i in self.par else m)
  return G
 def arm_ik(self,Q,side,grip_target,forward):
  G=self.globals(Q);A=G[self.name['upperarm_'+side]][:3,3];a=self.pos['upperarm_'+side];e=self.pos['lowerarm_'+side];h=self.pos['hand_'+side]
  C,ax,fwd,norm=self.grips[side]
  # Align closed hand's grip axis with actual role orientation (left reins across grip, right lance forward/down).
  if side=='l':
   desiredAxis=unit(np.array([1.,0,.05]));desiredFwd=unit(np.array([0,-.1,1.])-desiredAxis*(np.array([0,-.1,1.])@desiredAxis));Rhand=Rotation.align_vectors([desiredAxis,desiredFwd],[ax,fwd])[0].as_matrix()
  else:
   lance_dir=unit(forward);desiredAxis=-lance_dir;desiredFwd=unit(np.array([-.9,.4,.1])-desiredAxis*(np.array([-.9,.4,.1])@desiredAxis));Rhand=Rotation.align_vectors([desiredAxis,desiredFwd],[ax,fwd])[0].as_matrix()
  H=grip_target-Rhand@(C-h);l1=np.linalg.norm(e-a);l2=np.linalg.norm(h-e);s=1 if side=='l' else -1;D=H-A;distance=np.linalg.norm(D)
  if distance>l1+l2-.008:H=A+unit(D)*(l1+l2-.008)
  if distance<abs(l1-l2)+.012:H=A+unit(D)*(abs(l1-l2)+.012)
  E=twobone(A,H,l1,l2,np.array([s*.85,-.38,.20]));parent=G[self.par[self.name['upperarm_'+side]]][:3,:3];prior=parent@self.sitQ.get('upperarm_'+side,np.eye(3));R1=qalign(prior@(e-a),E-A).as_matrix()@prior
  prior2=R1@self.sitQ.get('lowerarm_'+side,np.eye(3));R2=qalign(prior2@(h-e),H-E).as_matrix()@prior2
  Q['upperarm_'+side]=parent.T@R1;Q['lowerarm_'+side]=R1.T@R2;Q['hand_'+side]=R2.T@Rhand
 def frame(self,clip,t,duration):
  Q={k:v.copy() for k,v in self.legs.items()}
  for k in ['spine_01','spine_02','spine_03','neck_01','head','clavicle_l','clavicle_r']:Q[k]=self.sitQ.get(k,np.eye(3)).copy()
  a=next(z for z in self.src['animations'] if z['name']==RIDER[clip]);tr=raw_tracks(self.src,self.sraw,a);dur=max(x[0][-1] for x in tr.values());u=np.clip(t/duration*dur,0,dur)
  # Source-relative upper motion only. Static seated pelvis and lower-body contact remain exact.
  amp={'idle':.10,'walk':.13,'run':.16,'attack':.28,'hit':.38,'death':.42}[clip]
  def delta(k):
   d=tr.get((self.sn.get(k,-1),'rotation'))
   if d is None:return Rotation.identity()
   qa=Rotation.from_quat(eval_track(*d[:2],'rotation',0));qb=Rotation.from_quat(eval_track(*d[:2],'rotation',u));return qa.inv()*qb
  for k in ['spine_01','spine_02','spine_03','neck_01','head']:
   Q[k]=Q[k]@Rotation.from_rotvec(delta(k).as_rotvec()*amp).as_matrix()
  # Seated source-derived hand fit: left hand maintains the physical rein loop,
  # right one holds the exact role lance. Only source-relative upper action layered.
  gl=self.pelvis+(np.array([.20,.44,.40])-HIP_OFFSET)/SCALE
  gr=self.pelvis+(np.array([-.44,.38,.14])-HIP_OFFSET)/SCALE
  self.arm_ik(Q,'l',gl,[0,0,1]);self.arm_ik(Q,'r',gr,[-.05,.998,.025] if clip=='idle' else [.04,-.23,.97])
  actionamp={'idle':.08,'walk':.10,'run':.10,'attack':.50,'hit':.32,'death':.35}[clip]
  for k in ['upperarm_r','lowerarm_r','hand_r']:Q[k]=Q[k]@Rotation.from_rotvec(delta(k).as_rotvec()*actionamp).as_matrix()
  return Q
def source_anim(W,horse,hr,a,duration=None):
 # For 5 exact full source clips, use exact existing samplers. Only attack guard trimmed.
 if duration is None:return copy.deepcopy(a)
 samplers=[];channels=[]
 for c in a['channels']:
  s=a['samplers'][c['sampler']];t=access(horse,hr,s['input']).ravel();v=access(horse,hr,s['output']);path=c['target']['path'];mask=t<duration
  times=np.r_[t[mask],duration].astype(np.float32);values=np.concatenate([v[mask],np.asarray(eval_track(t,v,path,duration))[None]]).astype(np.float32)
  i=W.arr(times,'SCALAR',limits=True);o=W.arr(values,'VEC4'if path=='rotation'else 'VEC3');samplers.append({'input':i,'output':o,'interpolation':s.get('interpolation','LINEAR')});channels.append({'sampler':len(samplers)-1,'target':copy.deepcopy(c['target'])})
 return {'name':a['name'],'channels':channels,'samplers':samplers}
def main():
 ap=argparse.ArgumentParser();ap.add_argument('--input',default=str(ROOT/'input'));ap.add_argument('--output',default=str(ROOT/'output'));args=ap.parse_args();inp=Path(args.input);out=Path(args.output);out.mkdir(parents=True,exist_ok=True)
 horse,hr=read_glb(kexact(inp/'knight_mount.glb'));base,br=read_glb(kexact(inp/'skeleton_pirate.glb'));src,sraw=read_glb(kexact(inp/'human_m.glb'));kexact(inp/'knight.webp');kexact(inp/'knight_horse.png');kexact(inp/'knight_horse_tack.png');kexact(inp/'bone_archer_structural.glb')
 a=KnightAtlas(inp);mesh=Mesh(a);B,pos,grips=skeleton_model(mesh,base,br,a);P,N,U,J,W,F,zero=mesh.arrays();seat_node=next(i for i,n in enumerate(horse['nodes']) if n['name']=='saddle');seat=np.asarray(horse['nodes'][seat_node]['translation']);r=Rider(base,src,sraw,grips,seat)
 # Preserve the horse container and original bytes. Add a second exact source skeleton under animated saddle.
 w=Writer(horse,hr);matidx=len(w.j['materials']);imgidx=len(w.j['images']);texidx=len(w.j['textures']);sampidx=len(w.j['samplers'])
 w.j['images'].append({'bufferView':w.view(a.bytes()),'mimeType':'image/png','name':'knight_rider_atlas_2048'});w.j['samplers'].append({'magFilter':9729,'minFilter':9987,'wrapS':33071,'wrapT':33071});w.j['textures'].append({'sampler':sampidx,'source':imgidx});w.j['materials'].append({'name':'knight_rider_single_atlas','pbrMetallicRoughness':{'baseColorTexture':{'index':texidx},'roughnessFactor':.74,'metallicFactor':.18}})
 def add_mesh(name,m,skin):
  p,n,uv,jx,wt,f,_=m.arrays();at={'POSITION':w.arr(p,'VEC3',target=34962,limits=True),'NORMAL':w.arr(n,'VEC3',target=34962),'TEXCOORD_0':w.arr(uv,'VEC2',target=34962)}
  if skin:at.update(JOINTS_0=w.arr(jx,'VEC4',5123,34962),WEIGHTS_0=w.arr(wt,'VEC4',target=34962))
  idx=len(w.j['meshes']);w.j['meshes'].append({'name':name,'primitives':[{'attributes':at,'indices':w.arr(f.ravel(),'SCALAR',5125,34963),'material':matidx,'mode':4}]});return idx,len(f)
 rider_mesh,rt=add_mesh('knight_rider_mesh',mesh,True);reinmesh=Mesh(a);reinmesh.tube([(0,0,0),(0,1,0)],[.025,.025],0,'leather',8);rein_idx,rein_tri=add_mesh('rider_rein_extension_mesh',reinmesh,False)
 mount_tri=sum(access(horse,hr,p['indices']).size//3 for m in horse['meshes'] for p in m['primitives']);total=mount_tri+rt+2*rein_tri;print('triangles',mount_tri,rt,rein_tri*2,total,flush=True);assert total<=16000,total
 anchor_idx=len(w.j['nodes']);offset=anchor_idx+1;w.j['nodes'].append({'name':'rider_anchor','translation':r.anchor.tolist(),'scale':[SCALE]*3,'children':[offset],'extras':{'role':'seated_rider_under_exact_animated_saddle','source_pose':'Sea Ledger sit-relative lower body with two-bone fit to existing stirrups'}});w.j['nodes'][seat_node].setdefault('children',[]).append(anchor_idx)
 default_Q=r.frame('idle',0,6)
 for i,n in enumerate(base['nodes'][:71]):
  node=copy.deepcopy(n);node['name']='rider_'+n['name'];node['extras']={**node.get('extras',{}),'source_joint_name':n['name']}
  if 'children'in node:node['children']=[offset+k for k in node['children'] if k<71]
  if i<70 and n['name'] in default_Q:node['rotation']=Rotation.from_matrix(default_Q[n['name']]).as_quat().tolist()
  if i==70:node['name']='knight_rider_mesh';node['mesh']=rider_mesh;node['skin']=len(w.j['skins'])
  w.j['nodes'].append(node)
 origskin=base['skins'][0];bind=w.arr(access(base,br,origskin['inverseBindMatrices']),'MAT4');skin=copy.deepcopy(origskin);skin['joints']=[offset+k for k in origskin['joints']];skin['inverseBindMatrices']=bind
 if 'skeleton'in skin:skin['skeleton']+=offset
 skin['name']='knight_rider_source_69';w.j['skins'].append(skin)
 # Approved original reins terminate on spine2 as determined from actual 40-face components.
 reins={-1:np.array([-.16,1.86,.4]),1:np.array([.16,1.86,.4])};hb=horse['skins'][0]['joints'];hbind=access(horse,hr,horse['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);spine=next(i for i in hb if horse['nodes'][i]['name']=='spine2');bi=hb.index(spine)
 anchor_mat=np.eye(4);anchor_mat[:3,:3]*=SCALE;anchor_mat[:3,3]=r.anchor
 def reins_pose(G,Q):
  M=G[spine]@hbind[bi];R=G[seat_node]@anchor_mat@r.globals(Q)[r.name['hand_l']];handrest=grips['l'][0];ax=grips['l'][1]
  # Rider bind inverse to obtain actual current hand endpoint from original rest grip.
  rb=access(base,br,origskin['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);handindex=B['hand_l'];T=R@rb[handindex];result={}
  for sign in [-1,1]:
   start=(M@np.r_[reins[sign],1])[:3];end=(T@np.r_[handrest+ax*sign*.022,1])[:3];d=end-start;len_=float(np.linalg.norm(d));rot=qalign(np.array([0.,1,0]),d)
   result[sign]={'translation':start,'rotation':rot.as_quat(),'scale':np.array([.28,len_,.28])}
  return result
 GH=global_pose(horse['nodes'],{},0);default_reins=reins_pose(GH,default_Q);rein_nodes={}
 for sign,side in [(-1,'r'),(1,'l')]:
  i=len(w.j['nodes']);rein_nodes[sign]=i;w.j['nodes'].append({'name':'rider_rein_extension_'+side,'mesh':rein_idx,**{k:v.tolist() for k,v in default_reins[sign].items()}});w.j['nodes'][0]['children'].append(i)
 # Exact horse source animations are preserved in independent approved GLB and all original
 # source accessor bytes remain in composite BIN. Export only actual combined game clips.
 w.j['animations']=[];report={}
 for clip,hname in HORSE.items():
  ah=next(z for z in horse['animations'] if z['name']==hname);ht=raw_tracks(horse,hr,ah);dur0=float(max(t[-1] for t,_,_ in ht.values()));ad=next(z for z in src['animations'] if z['name']==RIDER[clip]);dr=float(max(access(src,sraw,s['input']).max() for s in ad['samplers']));duration=dr if clip=='attack' else dur0
  anim=source_anim(w,horse,hr,ah,duration if clip=='attack' else None);anim['name']=clip
  ts=np.unique(np.r_[np.linspace(0,duration,int(duration*30)+2),np.array([0,duration])]).astype(np.float32);ts=np.unique(ts)
  Qs=[r.frame(clip,float(t),duration) for t in ts]
  def add(node,path,values):
   i=w.arr(ts,'SCALAR',limits=True);o=w.arr(np.asarray(values,np.float32),'VEC4'if path=='rotation'else 'VEC3');anim['samplers'].append({'input':i,'output':o,'interpolation':'LINEAR'});anim['channels'].append({'sampler':len(anim['samplers'])-1,'target':{'node':node,'path':path}})
  for name in sorted(set().union(*(q.keys() for q in Qs))):
   add(offset+r.name[name],'rotation',[Rotation.from_matrix(q.get(name,np.eye(3))).as_quat() for q in Qs])
  rr=[reins_pose(global_pose(horse['nodes'],ht,float(t)),Q) for t,Q in zip(ts,Qs)]
  for sign in [-1,1]:
   for path in ['translation','rotation','scale']:add(rein_nodes[sign],path,[z[sign][path] for z in rr])
  w.j['animations'].append(anim);report[clip]={'horse_source_clip':hname,'horse_source_channels':len(ah['channels']),'horse_full_track_data_exact':clip!='attack','horse_attack_source_trimmed_prefix':clip=='attack','rider_source_upper_relative_clip':RIDER[clip],'rider_motion':'source sit pose retargeted to actual saddle and stirrups; relative upper source motion; NOT existing native mounted rider clip','duration':duration,'rider_samples':len(ts),'total_channels':len(anim['channels']),'rein_length_m_min_max':[float(min(v[s]['scale'][1] for v in rr for s in [-1,1])),float(max(v[s]['scale'][1] for v in rr for s in [-1,1]))]}
 w.save(out/'knight.glb');raw=(out/'knight.glb').read_bytes();receipt={'role':'knight','source_git':K_GIT,'horse_exact_geometry_unchanged':True,'mount_triangles':mount_tri,'rider_triangles':rt,'rein_triangles':2*rein_tri,'triangle_count':total,'material_count':len(w.j['materials']),'image_count':len(w.j['images']),'horse_bones':len(hb),'rider_bones':len(origskin['joints']),'rider_bone_prefix':'rider_','rider_scale':SCALE,'saddle_rest_world':seat.tolist(),'rider_hip_offset_relative_saddle':HIP_OFFSET.tolist(),'rider_anchor_local':r.anchor.tolist(),'leg_fit':r.leg_targets,'rein_terminal_rest_world':{str(k):v.tolist() for k,v in reins.items()},'rider_grip_local':{k:v[0].tolist() for k,v in grips.items()},'source_projection_faces':a.projector.counts,'rider_triangle_groups':mesh.groups,'animations':report,'git_blob':sha_git(raw),'sha256':hashlib.sha256(raw).hexdigest(),'review_status':'NEW_COMPOSITE_TECHNICAL_VISUAL_HOLD','limitations':['No native mounted rider clip in exact Sea Ledger human_m; custom seated IK + relative upper-body source motion.','Death is a seated source-derived collapse, native/visual/ground/horse contact must be validated.','Exact approved horse unchanged; separate new rider and visual rein extensions.']}
 (out/'knight_receipt.json').write_text(json.dumps(receipt,indent=2));print(json.dumps(receipt,indent=2),flush=True)
if __name__=='__main__':main()
