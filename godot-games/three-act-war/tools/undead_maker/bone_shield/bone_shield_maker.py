"""Source-specific game-only bone_shield candidate; exact prior approved rig and motion family."""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parent.parent))
from shield_source import *
from shield_geometry import skeleton_model
ROOT=Path(__file__).resolve().parent
MAPPING={'idle':'idle_shield','walk':'walk_shield','run':'run_shield','block':'block_shield','attack_1':'shield_1','attack_2':'shield_2','attack_3':'shield_3'}
class Motion:
 def __init__(self,src,sraw,base,braw,arrays):
  self.base=base;self.nodes=base['nodes'];self.joints=base['skins'][0]['joints'];self.T={n['name']:i for i,n in enumerate(self.nodes)};self.S={n['name']:i for i,n in enumerate(src['nodes'])};self.par={k:i for i,n in enumerate(self.nodes) for k in n.get('children',[])}
  self.bind=access(base,braw,base['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
  assert [self.nodes[i]['name'] for i in self.joints]==[src['nodes'][i]['name'] for i in src['skins'][0]['joints']]
  self.P,self.N,self.U,self.J,self.W,self.F,_=arrays;self.foot=np.where(self.P[:,1]<.16)[0];self.v=np.c_[self.P,np.ones(len(self.P))]
  oldpel=np.array(src['nodes'][self.S['pelvis']]['translation']);newpel=np.array(self.nodes[self.T['pelvis']]['translation']);ratio=newpel[1]/oldpel[1];self.clips={};self.reports={}
  for name,sname in MAPPING.items():
   a=next(a for a in src['animations'] if a['name']==sname);data=[]
   for c in a['channels']:
    node=src['nodes'][c['target']['node']]['name'];path=c['target']['path'];sp=a['samplers'][c['sampler']];t=access(src,sraw,sp['input']).ravel();v=access(src,sraw,sp['output'])
    if path=='translation':assert node=='pelvis';v=(newpel+(v-oldpel)*ratio).astype(np.float32)
    else:assert path=='rotation'
    data.append([node,path,t,v,sp.get('interpolation','LINEAR')])
   self.clips[name]=data;pel=next(x for x in data if x[0]=='pelvis' and x[1]=='translation');pt=pel[2]
   before=np.array([self.skin(M,self.foot)[:,1].min() for M in self.poses(name,pt)])
   delta=.004-before if name!='run' else np.maximum(0,.004-before);pel[3][:,1]+=delta.astype(np.float32)
   ts=np.unique(np.r_[pt,np.linspace(0,max(pt),max(40,2*len(pt)))]);after=np.asarray([self.skin(M,self.foot)[:,1].min() for M in self.poses(name,ts)])
   self.reports[name]={'source_clip':sname,'source_channels':len(data),'rotation_keys_unchanged':sum(len(x[2]) for x in data if x[1]=='rotation'),'duration':float(max(pt)),'pelvis_height_ratio':float(ratio),'pelvis_ground_delta_min_max':list(map(float,[delta.min(),delta.max()])),'dense_floor_min_max':list(map(float,[after.min(),after.max()])),'samples':len(ts)}
 def poses(self,name,ts):
  interp={}
  for node,path,t,v,_ in self.clips[name]:
   if path=='rotation':interp[node,path]=Slerp(t,Rotation.from_quat(v))(np.clip(ts,t[0],t[-1])).as_matrix() if len(t)>1 else np.repeat(Rotation.from_quat(v).as_matrix(),len(ts),axis=0)
   else:interp[node,path]=np.array([np.interp(ts,t,v[:,q]) for q in range(3)]).T
  for k in range(len(ts)):
   G={}
   for i,n in enumerate(self.nodes[:70]):
    M=np.eye(4);nm=n['name'];M[:3,:3]=interp[nm,'rotation'][k] if (nm,'rotation') in interp else np.eye(3);M[:3,3]=interp[nm,'translation'][k] if (nm,'translation') in interp else n.get('translation',[0,0,0]);G[i]=G[self.par[i]]@M if i in self.par else M
   yield np.stack([G[i]@self.bind[q] for q,i in enumerate(self.joints)])
 def skin(self,M,ids=None):
  if ids is None:ids=np.arange(len(self.P))
  return (np.einsum('vjik,vk->vji',M[self.J[ids]],self.v[ids])*self.W[ids,:,None]).sum(1)[:,:3]
 def save(self,w,transforms):
  w.j['animations']=[]
  for name,data in self.clips.items():
   channels=[];samplers=[];ts,props=transforms[name];tracks=list(data);T={n['name']:i for i,n in enumerate(w.j['nodes'])}
   for n,paths in props.items():
    for path,values in paths.items():tracks.append([n,path,ts,np.asarray(values,np.float32),'LINEAR'])
   for n,path,t,v,ip in tracks:
    i=w.arr(t,'SCALAR',limits=True);o=w.arr(v,'VEC4' if path=='rotation' else 'VEC3');samplers.append({'input':i,'output':o,'interpolation':ip});channels.append({'sampler':len(samplers)-1,'target':{'node':T[n],'path':path}})
   w.j['animations'].append({'name':name,'samplers':samplers,'channels':channels})
def fit_shield(motion,B,pos,left_grip):
 # Native source forearm anchor. Correct only the visual equipment-node twist, not source bones.
 fore,hand=pos['lowerarm_l'],pos['hand_l'];fx=unit(hand-fore);nz=unit(np.array([1.,0,0])-fx*fx[0]);origin=fore+(hand-fore)*.62
 RADIUS=.35;angles=np.arange(-180,180,10.);offsets=[.105,.12,.135,.15,.17];frames={}
 for name,rep in motion.reports.items():
  ts=np.linspace(0,rep['duration'],41).astype(np.float32);qs=[];Ms=[];grips=[]
  for M in motion.poses(name,ts):
   inv=np.linalg.inv(M[B['lowerarm_l']]);v=motion.skin(M);q=(np.c_[v,np.ones(len(v))]@inv.T)[:,:3]-origin;qs.append(q.astype(np.float32));Ms.append(M[B['lowerarm_l']]);grips.append((M[B['hand_l']]@np.r_[left_grip[0],1])[:3])
  frames[name]=(ts,np.asarray(qs),np.asarray(Ms),np.asarray(grips))
 # Conservative plate volume plus wrong-side screen. Pick one fixed plausible radial offset.
 # Vary only twist around existing forearm attachment, selecting a smooth circular path.
 trails={}
 for offset in offsets:
  total=0;out={};clip_costs={}
  for name,(ts,qs,Ms,grips) in frames.items():
   scores=[];counts=[];outside=[];depths=[]
   for angle in angles:
    z=Rotation.from_rotvec(fx*np.deg2rad(angle)).apply(nz);x=unit(np.cross(fx,z));Y=qs@fx;X=qs@x;Z=qs@z;rr=np.sqrt(X*X+Y*Y);mask=rr<RADIUS
    back=np.where(rr<RADIUS*.28,.026,.009);front=np.where(rr<RADIUS*.28,.067,.030);hi=Z-offset
    hit=mask&(hi>=-back)&(hi<=front);outward=mask&(hi>-back+.001)
    scores.append(hit.sum(1)*75+outward.sum(1)*3+abs(angle)*.035);counts.append(hit.sum(1));outside.append(outward.sum(1));depths.append(np.max(np.where(mask,hi+back,-1),1))
   scores=np.asarray(scores).T;counts=np.asarray(counts).T;outside=np.asarray(outside).T;depths=np.asarray(depths).T
   dif=(angles[None,:]-angles[:,None]+180)%360-180;transition=.035*dif*dif+np.where(abs(dif)>50,500,0)
   dp=scores[0].copy();paths=[]
   for k in range(1,len(ts)):
    v=dp[:,None]+transition;j=np.argmin(v,axis=0);paths.append(j);dp=scores[k]+v[j,np.arange(len(angles))]
   t=int(dp.argmin());ii=[t]
   for j in reversed(paths):t=int(j[t]);ii.append(t)
   ii=np.asarray(ii[::-1]);indices=np.arange(len(ts));clip_costs[name]=float(dp.min());out[name]=(ii,counts[indices,ii],outside[indices,ii],depths[indices,ii])
  selected=min(['attack_1','attack_2','attack_3'],key=lambda k:clip_costs[k]);total=sum(v for k,v in clip_costs.items() if not k.startswith('attack_'))+clip_costs[selected];trails[offset]=(total+offset*2500,out,selected,clip_costs)
 offset=min(trails,key=lambda z:trails[z][0]);out=trails[offset][1];selected=trails[offset][2];clip_costs=trails[offset][3];X=unit(np.cross(fx,nz));C=origin+nz*offset;report={'runtime_source_mount':'lowerarm_l; native forearm axis and projected +X outward; origin at 62% forearm; nominal offset55mm','selected_offset_m':offset,'radius_m':RADIUS,'source_nominal_offset_m':.055,'method':'41 actual source pose samples per clip, circular forearm twist optimization with continuity penalty; visual prop node only, exact source joint rotations untouched','selected_source_attack':MAPPING[selected],'tested_attack_costs':{k:clip_costs[k] for k in ['attack_1','attack_2','attack_3']},'by_motion':{},'note':'Point/plate-volume screen excludes neither body nor weapon; not whole triangle collision certification.'}
 # Selected attack moves shield toward the left thigh. A bounded wrist/strap pitch
 # and axial shift, not a change in original bone motion, prevents most of that.
 # All other clips retain pure native-axis twist (block already clear).
 ts,qs,Ms,grips=frames[selected]
 AA=np.arange(-110,151,10.);PP=np.array([-40,-30,-20,0,20,30,40.]);SS=np.array([-.060,-.030,0,.030,.060]);states=np.array([(a,p,s) for a in AA for p in PP for s in SS],float)
 scores=[];counts=[];outs=[];base_x=unit(np.cross(fx,nz))
 for a,p,sh in states:
  RR=Rotation.from_rotvec(fx*np.deg2rad(a))*Rotation.from_rotvec(base_x*np.deg2rad(p));x,y,z=RR.apply([base_x,fx,nz]);q=qs-fx*sh
  rr=np.sqrt((q@x)**2+(q@y)**2);hi=q@z-offset;mask=rr<RADIUS;back=np.where(rr<RADIUS*.28,.026,.009);front=np.where(rr<RADIUS*.28,.067,.030)
  n=(mask&(hi>=-back)&(hi<=front)).sum(1);o=(mask&(hi>-back+.001)).sum(1);counts.append(n);outs.append(o);scores.append(n*100+o*3+abs(a)*.025+abs(p)*.07+abs(sh)*120)
 scores=np.array(scores).T;counts=np.array(counts).T;outs=np.array(outs).T
 da=(states[None,:,0]-states[:,None,0]+180)%360-180;dpitch=states[None,:,1]-states[:,None,1];dshift=(states[None,:,2]-states[:,None,2])*1000.
 trans=.05*da**2+.08*dpitch**2+.015*dshift**2+np.where(abs(da)>40,500,0)+np.where(abs(dpitch)>30,500,0)
 dp=scores[0];hist=[]
 for k in range(1,len(ts)):
  v=dp[:,None]+trans;jj=v.argmin(0);hist.append(jj);dp=scores[k]+v[jj,np.arange(len(states))]
 j=int(dp.argmin());ii=[j]
 for jj in reversed(hist):j=int(jj[j]);ii.append(j)
 ii=np.array(ii[::-1]);best_states=states[ii];attack_counts=counts[np.arange(len(ts)),ii];attack_outs=outs[np.arange(len(ts)),ii]
 report['attack_pitch_and_axis_slide']={'pitch_range_deg':list(map(float,[best_states[:,1].min(),best_states[:,1].max()])),'axis_shift_range_m':list(map(float,[best_states[:,2].min(),best_states[:,2].max()])),'plate_volume_hit_frames':int((attack_counts>0).sum()),'peak_plate_volume_hits':int(attack_counts.max()),'note':'bounded flexible shield mount pitch/axis slide only, source rig unchanged'}
 # Animated visual plate and flexible visual leather grip straps.
 transforms={};G,A,_,_=left_grip;plate_anchors=[C+X*.064+fx*.13-nz*.009,C-X*.064+fx*.13-nz*.009]
 for name,(ts,qs,Ms,grips) in frames.items():
  if name.startswith('attack_') and name!=selected:continue
  ii,counts,outs,depths=out[name];ang=np.unwrap(np.deg2rad(angles[ii]));pitch=np.zeros(len(ts));shift=np.zeros(len(ts))
  if name==selected:ang=np.unwrap(np.deg2rad(best_states[:,0]));pitch=np.deg2rad(best_states[:,1]);shift=best_states[:,2];counts=attack_counts;outs=attack_outs
  report['by_motion'][name]={'samples':len(ts),'plate_volume_vertex_hits_frames':int((counts>0).sum()),'peak_plate_volume_vertex_hits':int(counts.max()),'wrong_side_vertex_frames':int((outs>0).sum()),'max_wrong_side_count':int(outs.max()),'twist_range_deg':list(map(float,np.rad2deg([ang.min(),ang.max()]))),'max_twist_step_deg':float(np.max(abs(np.diff(np.rad2deg(ang)))))}
  coarse_ts=ts;auth=np.unique(np.r_[tuple(q[2] for q in motion.clips[name] if len(q[2]))[0],ts]);ts=np.unique(np.r_[auth,(auth[:-1]+auth[1:])*.5]).astype(np.float32);ang=np.interp(ts,coarse_ts,ang);pitch=np.interp(ts,coarse_ts,pitch);shift=np.interp(ts,coarse_ts,shift)
  data={'shield_plate':{'translation':[],'rotation':[],'scale':[]},'shield_grip_strap_a':{'translation':[],'rotation':[],'scale':[]},'shield_grip_strap_b':{'translation':[],'rotation':[],'scale':[]}}
  lengths=[]
  for t,theta,ph,sh,M in zip(ts,ang,pitch,shift,motion.poses(name,ts)):
   Q=np.eye(4);Q[:3,:3]=(Rotation.from_rotvec(fx*theta)*Rotation.from_rotvec(base_x*ph)).as_matrix();Q[:3,3]=origin-Q[:3,:3]@origin+fx*sh;T=M[B['lowerarm_l']]@Q
   data['shield_plate']['translation'].append(T[:3,3]);data['shield_plate']['rotation'].append(Rotation.from_matrix(T[:3,:3]).as_quat());data['shield_plate']['scale'].append([1,1,1])
   for i,k in enumerate(['shield_grip_strap_a','shield_grip_strap_b']):
    a=(M[B['hand_l']]@np.r_[G+A*(.041 if i==0 else -.041),1])[:3];b=(T@np.r_[plate_anchors[i],1])[:3];d=b-a;L=np.linalg.norm(d);lengths.append(L);rot,_=Rotation.align_vectors([unit(d)],[[0,1,0]])
    data[k]['translation'].append(a);data[k]['rotation'].append(rot.as_quat());data[k]['scale'].append([.22,L,.22])
  report['by_motion'][name]['flexible_visual_grip_strap_length_mm']=[float(min(lengths)*1000),float(max(lengths)*1000)]
  transforms[name]=(ts,data)
 report['by_motion']['attack']=report['by_motion'].pop(selected);transforms['attack']=transforms.pop(selected);motion.clips['attack']=motion.clips[selected];motion.reports['attack']=motion.reports[selected]
 for key in ['attack_1','attack_2','attack_3']:motion.clips.pop(key);motion.reports.pop(key)
 return (C,X,fx,nz,RADIUS),report,transforms
def build_shield(m,a,frame,B,pos,left_grip):
 C,X,Y,Z,R=frame;bone=B['lowerarm_l'];m.mark('shield');start=len(m.f)
 def uv(name,xx,yy):return a.uv(name,.5+xx/(2*R)*.97,.5-yy/(2*R)*.97)
 # Front and back geometric domes match shield side photograph, exact source front/back texture.
 # Mesh is a closed fantasy game prop. Physical material/unrealistic combat not simulated.
 segments=56
 def dome(name,profile,sign):
  rings=[];ct=m.vert(C+Z*profile[0][1],Z*sign,bone,uv=uv(name,0,0))
  for radius,height in profile[1:]:
   ring=[]
   for q in range(segments):
    th=TAU*q/segments;xx=R*radius*math.cos(th);yy=R*radius*math.sin(th);rad=math.cos(th)*X+math.sin(th)*Y;nr=unit(Z*sign+rad*(.20 if radius>.3 else .45));ring.append(m.vert(C+X*xx+Y*yy+Z*height,nr,bone,uv=uv(name,xx if sign==1 else -xx,yy)))
   rings.append(ring)
  for i in range(segments):j=(i+1)%segments;m.tri(ct,rings[0][i],rings[0][j])
  for k in range(len(rings)-1):
   for i in range(segments):j=(i+1)%segments;m.quad(rings[k][i],rings[k][j],rings[k+1][j],rings[k+1][i])
  return rings[-1]
 front=dome('shield_front',[(0,.067),(.14,.061),(.24,.043),(.28,.020),(.86,.016),(.93,.030),(.99,.026),(1,.011)],1)
 back=dome('shield_rear',[(0,-.026),(.14,-.024),(.25,-.017),(.29,-.007),(.86,-.007),(.94,-.010),(1,-.010)],-1)
 for i in range(segments):
  j=(i+1)%segments;aa=[]
  for idx in (front[i],front[j],back[j],back[i]):
   p=m.p[idx];v=p-C;nr=unit(v-Z*(v@Z));aa.append(m.vert(p,nr,bone,uv=a.uv('shield_side',.5+(v@Z)*8,.5-(v@Y)/(2*R)*.97)))
  m.quad(*aa)
 disc_end=len(m.f)
 # Two narrow dark forearm straps support the disc at its native lowerarm attachment.
 fore=pos['lowerarm_l'];hand=pos['hand_l'];axis=unit(hand-fore);r=.066
 for frac in (.37,.74):
  pc=fore+(hand-fore)*frac;backpoint=C+Y*((pc-C)@Y)-Z*.009
  # Curved visual band wraps the outer bracer and meets the actual shield reverse.
  pts=[backpoint-X*.045,pc-Z*.005-X*r,pc-Z*r,pc-Z*.005+X*r,backpoint+X*.045]
  m.tube(pts,[.015]*len(pts),bone,'leather',8,1.12)
 return [start,disc_end,len(m.f)]
def main():
 ap=argparse.ArgumentParser();ap.add_argument('--input',default=str(ROOT/'input'));ap.add_argument('--output',default=str(ROOT/'output'));aa=ap.parse_args();inp=Path(aa.input);out=Path(aa.output);out.mkdir(parents=True,exist_ok=True)
 base,b=read_glb(exact_shield(inp/'skeleton_pirate.glb'));src,sraw=read_glb(exact_shield(inp/'human_m.glb'));exact_shield(inp/'bone_shield.webp');exact_shield(inp/'arm_shield.glb');exact_shield(inp/'bone_archer_structural.glb')
 atlas=ShieldAtlas(inp);m=Mesh(atlas);B,pos,grip,headtri=skeleton_model(m,base,b,atlas)
 G,A,_,_=grip;m.mark('grip_handle');m.tube([G-A*.048,G+A*.048],[.012,.012],B['hand_l'],'leather',10)
 print('pre-shield triangles',len(m.f),m.groups,flush=True);mo=Motion(src,sraw,base,b,m.arrays());frame,fit,transforms=fit_shield(mo,B,pos,grip)
 prop=Mesh(atlas);ranges=build_shield(prop,atlas,frame,B,pos,grip)
 strap=Mesh(atlas);strap.tube([(0,0,0),(0,1,0)],[.028,.028],0,'leather',8)
 w=Writer(base,b);w.j['meshes']=[]
 def add(mesh,name,skinned):
  P,N,U,J,W,F,removed=mesh.arrays();attrs={'POSITION':w.arr(P,'VEC3',target=34962,limits=True),'NORMAL':w.arr(N,'VEC3',target=34962),'TEXCOORD_0':w.arr(U,'VEC2',target=34962)}
  if skinned:attrs.update(JOINTS_0=w.arr(J,'VEC4',5123,34962),WEIGHTS_0=w.arr(W,'VEC4',target=34962))
  w.j['meshes'].append({'name':name,'primitives':[{'attributes':attrs,'indices':w.arr(F.ravel(),'SCALAR',5125,34963),'material':0,'mode':4}]})
  return len(F),removed
 bodycount,removed=add(m,'bone_shield_mesh',True);platecount,_=add(prop,'shield_plate',False);strapcount,_=add(strap,'shield_grip_strap',False);total=bodycount+platecount+strapcount*2;print('final triangles',total,'fit',fit,flush=True);assert total<=16000,total
 w.j['nodes']=w.j['nodes'][:71];w.j['nodes'][70].update(name='bone_shield_mesh',mesh=0);w.j['nodes'][0]['children']=[1,70,71,72,73]
 for n,mi in [('shield_plate',1),('shield_grip_strap_a',2),('shield_grip_strap_b',2)]:
  C,X,Y,Z,R=frame
  if n=='shield_plate':default={'translation':[0,0,0],'rotation':[0,0,0,1],'scale':[1,1,1]}
  else:
   sign=1 if n.endswith('_a') else -1;gp=G+A*sign*.041;bp=C+X*sign*.064+Y*.13-Z*.009;d=bp-gp;rot,_=Rotation.align_vectors([unit(d)],[[0,1,0]]);default={'translation':gp.tolist(),'rotation':rot.as_quat().tolist(),'scale':[.22,float(np.linalg.norm(d)),.22]}
  w.j['nodes'].append({'name':n,'mesh':mi,**default})
 w.j['images']=[{'bufferView':w.view(atlas.bytes()),'mimeType':'image/png','name':'bone_shield_atlas_2048'}];w.j['samplers']=[{'magFilter':9729,'minFilter':9987,'wrapS':33071,'wrapT':33071}];w.j['textures']=[{'sampler':0,'source':0}];w.j['materials']=[{'name':'bone_shield_single_atlas','pbrMetallicRoughness':{'baseColorTexture':{'index':0},'roughnessFactor':.74,'metallicFactor':.18}}]
 mo.save(w,transforms);w.save(out/'bone_shield.glb');raw=(out/'bone_shield.glb').read_bytes()
 rec={'source_git':GIT_SHIELD,'role':'bone_shield','triangle_count':total,'triangle_groups':{**m.groups,'shield_plate_and_straps':platecount,'flexible_grip_straps':strapcount*2},'removed_degenerate':removed,'joint_count':69,'material_count':1,'texture_size':[2048,2048],'motion':mo.reports,'visual_equipment_channels_per_clip':9,'shield_fit':fit,'shield_face_ranges_before_filter':ranges,'shield_frame_m':{'center':frame[0].tolist(),'x':frame[1].tolist(),'y':frame[2].tolist(),'outward':frame[3].tolist(),'radius':frame[4]},'grip_center_rest_m':grip[0].tolist(),'projection_faces':atlas.projector.counts,'sha256':hashlib.sha256(raw).hexdigest(),'git_blob':sha_git(raw),'review_status':'TECHNICAL_CANDIDATE_VISUAL_HOLD'}
 (out/'bone_shield_receipt.json').write_text(json.dumps(rec,indent=2));print('GLB',rec['git_blob'],rec['sha256'])
if __name__=='__main__':main()
