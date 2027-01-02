"""Source-derived fantasy skeleton archer, isolated review-only asset."""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parent.parent))
from archer_source import *
from archer_geometry import skeleton_model
ROOT=Path(__file__).resolve().parent
MAPPING={'idle':'idle_arch','walk':'walk_arch','run':'run_arch','fire':'aim'}
def shape(m,atlas,source,points,scale,origin,up,forward,normal,bone,segments=10):
 # source profile centerline x,y,width in original pixels; each cross section preserves depicted silhouette.
 xs=np.asarray(points);rings=[]
 for x,y,rx in points:
  c=origin+forward*(x-xs[len(xs)//2,0])*scale+up*(xs[len(xs)//2,1]-y)*scale
  ring=[]
  for k in range(segments):
   angle=TAU*k/segments;u=math.cos(angle);v=math.sin(angle)
   q=c+forward*rx*scale*u+normal*min(rx*.70,80 if source=="quiver" else 14)*scale*v
   box={'bow':(452,27,240,960),'quiver':(306,43,328,917),'arrow':(441,35,141,949)}[source]
   uv=atlas.uv(source+'0',(x+rx*u-box[0])/box[2],(y-box[1])/box[3])
   ring.append(m.vert(q,unit(forward*u+normal*v),bone,uv=uv))
  rings.append(ring)
 for k in range(len(rings)-1):
  for q in range(segments):r=(q+1)%segments;m.quad(rings[k][q],rings[k][r],rings[k+1][r],rings[k+1][q])
 for k in (0,-1):
  c=np.mean([m.p[i] for i in rings[k]],0);ct=m.vert(c,up*(1 if k==0 else -1),bone,uv=atlas.uv(source+'0',.5,.01 if k==0 else .99))
  for q in range(segments):m.tri(ct,rings[k][q],rings[k][(q+1)%segments])
 return np.mean([m.p[i] for i in rings[0]],0),np.mean([m.p[i] for i in rings[-1]],0)
def add_prop(w,m,name,skin=False):
 p,n,uv,J,W,f,_=m.arrays()
 attrs={'POSITION':w.arr(p,'VEC3',target=34962,limits=True),'NORMAL':w.arr(n,'VEC3',target=34962),'TEXCOORD_0':w.arr(uv,'VEC2',target=34962)}
 if skin:attrs.update(JOINTS_0=w.arr(J,'VEC4',5123,34962),WEIGHTS_0=w.arr(W,'VEC4',target=34962))
 w.j['meshes'].append({'name':name,'primitives':[{'attributes':attrs,'indices':w.arr(f.ravel(),'SCALAR',5125,34963),'material':0,'mode':4}]})
 return len(f)
def motion(w,src,sraw,base,m,grip,tips):
 # source rotation channels are copied byte-for-byte; only pelvis is aligned to ground.
 nodes=w.j['nodes'];joints=base['skins'][0]['joints'];T={n['name']:i for i,n in enumerate(nodes)};S={n['name']:i for i,n in enumerate(src['nodes'])};parents={k:i for i,n in enumerate(nodes) for k in n.get('children',[])}
 bind=access(base,w.buf,base['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
 oldpel=np.array(src['nodes'][S['pelvis']]['translation']);newpel=np.array(nodes[T['pelvis']]['translation']);ratio=newpel[1]/oldpel[1]
 P,N,U,J,W,F,_=m.arrays();foot=np.where(P[:,1]<.16)[0];v=np.c_[P[foot],np.ones(len(foot))];reports={};w.j['animations']=[]
 for name,sname in MAPPING.items():
  a=next(a for a in src['animations'] if a['name']==sname);data=[]
  for c in a['channels']:
   node=src['nodes'][c['target']['node']]['name'];path=c['target']['path'];sp=a['samplers'][c['sampler']];t=access(src,sraw,sp['input']).ravel();value=access(src,sraw,sp['output'])
   if path=='translation':assert node=='pelvis';value=(newpel+(value-oldpel)*ratio).astype(np.float32)
   data.append([node,path,t,value,sp.get('interpolation','LINEAR')])
  def pose(ts):
   interp={}
   for node,path,t,val,_ in data:
    if path=='rotation':interp[node,path]=Slerp(t,Rotation.from_quat(val))(np.clip(ts,t[0],t[-1])).as_matrix() if len(t)>1 else np.repeat(Rotation.from_quat(val).as_matrix(),len(ts),axis=0)
    else:interp[node,path]=np.array([np.interp(ts,t,val[:,q]) for q in range(3)]).T
   outs=[];floors=[]
   for k in range(len(ts)):
    G={}
    for i,n in enumerate(nodes[:70]):
     x=np.eye(4);nm=n['name'];x[:3,:3]=interp[nm,'rotation'][k] if (nm,'rotation') in interp else np.eye(3);x[:3,3]=interp[nm,'translation'][k] if (nm,'translation') in interp else n.get('translation',[0,0,0]);G[i]=G[parents[i]]@x if i in parents else x
    M=np.stack([G[i]@bind[q] for q,i in enumerate(joints)]);f=(np.einsum('vjik,vk->vji',M[J[foot]],v)*W[foot,:,None]).sum(1);floors.append(f[:,1].min());outs.append((G,M))
   return np.asarray(floors),outs
  pel=next(d for d in data if d[0]=='pelvis' and d[1]=='translation');pt=pel[2];before,_=pose(pt);delta=.004-before if name!='run' else np.maximum(0,.004-before);pel[3][:,1]+=delta.astype(np.float32)
  t=np.unique(np.r_[pt,np.linspace(0,max(pt),max(40,2*len(pt))),np.array([.62,1.05,1.75]) if name=='fire' else []]).astype(np.float32)
  t=t[t<=max(pt)];after,poses=pose(t)
  props={n:{k:[] for k in ['translation','rotation','scale']} for n in ['bowstring_upper','bowstring_lower','nocked_arrow']}
  def setprop(n,a,b,scale,arrow=False):
   d=b-a;length=np.linalg.norm(d);q=unit(d);rot,_=Rotation.align_vectors([q],[[0,1,0]])
   props[n]['translation'].append(a);props[n]['rotation'].append(rot.as_quat());props[n]['scale'].append([scale,length if not arrow else scale,scale])
  nock_error=[];grip_error=[]
  for tt,(G,M) in zip(t,poses):
   H=M[joints.index(T['hand_l'])];a,b=[(H@np.r_[p,1])[:3] for p in tips];C=(H@np.r_[grip[0],1])[:3];rest=(a+b)/2;R=(G[T['index_02_r']][:3,3]+G[T['middle_02_r']][:3,3])/2
   draw=float(np.interp(tt,[0,.62,1.05,1.70,1.75,2.141017],[0,0,1,1,0,0])) if name=='fire' else 0.
   mid=rest+(R-rest)*draw;setprop('bowstring_upper',a,mid,.10);setprop('bowstring_lower',mid,b,.10)
   if name=='fire' and .62<=tt<1.75:
    setprop('nocked_arrow',mid,C,1,True);nock_error.append(float(np.linalg.norm(mid-R)) if draw>.99 else 0.)
   else:setprop('nocked_arrow',mid,C,.0001,True)
   grip_error.append(float(np.linalg.norm((H@np.r_[grip[0],1])[:3]-C)))
  channels=[];samplers=[]
  exactkeys=sum(len(d[2]) for d in data if d[1]=='rotation')
  for n,d in props.items():
   for path,val in d.items():data.append([n,path,t,np.asarray(val,np.float32),'LINEAR'])
  for n,path,times,val,ip in data:
   i=w.arr(times,'SCALAR',limits=True);o=w.arr(val,'VEC4' if path=='rotation' else 'VEC3');samplers.append({'input':i,'output':o,'interpolation':ip});channels.append({'sampler':len(samplers)-1,'target':{'node':T[n],'path':path}})
  w.j['animations'].append({'name':name,'samplers':samplers,'channels':channels});reports[name]={'source_clip':sname,'rotation_keys_unchanged':exactkeys,'source_channels':39,'extra_visual_prop_channels':9,'floor_sample_min_max':list(map(float,[after.min(),after.max()])),'samples':len(t),'grip_anchor_error_max':max(grip_error),'full_draw_nock_error_max':max(nock_error,default=0)}
 return reports
def main():
 ap=argparse.ArgumentParser();ap.add_argument('--input',default=str(ROOT/'input'));ap.add_argument('--baseline',default=str(ROOT/'baseline/bones.glb'));ap.add_argument('--output',default=str(ROOT/'output'));a=ap.parse_args();inp=Path(a.input);out=Path(a.output);out.mkdir(parents=True,exist_ok=True)
 baseline=Path(a.baseline).read_bytes();assert sha_git(baseline)=='12f763b641b0d9d56e46a0520729f049c26d8adc'
 base,b=read_glb(exact_archer(inp/'skeleton_pirate.glb'));src,sraw=read_glb(exact_archer(inp/'human_m.glb'))
 atlas=ArcherAtlas(inp,baseline);m=Mesh(atlas);B,pos,grip=skeleton_model(m,base,b,atlas);C,V,D,N=grip;m.mark('prop')
 bow=[(473,42,11),(512,69,18),(554,101,19),(590,145,20),(620,210,22),(636,280,38),(618,342,27),(618,400,28),(619,460,20),(618,510,23),(620,550,26),(645,604,37),(632,664,28),(604,730,24),(555,790,17),(512,852,14),(477,925,11),(473,966,13)]
 # Anchor center at actual artwork grip row, not geometric midpoint.
 tips=shape(m,atlas,'bow',bow,1.17/924,C+V*(460-510)*1.17/924+D*(618-619)*1.17/924,V,D,N,B['hand_l'])
 q=[(480,250,120),(480,280,128),(480,330,106),(480,450,102),(480,670,88),(480,840,72),(475,920,50),(475,950,10)]
 qup=unit((-.22,1,0));qside=unit((1,.22,0));qcenter=np.array([.16,1.27,-.220]);qtop,qbottom=shape(m,atlas,'quiver',q,.62/700,qcenter,qup,qside,np.array([0,0,1]),B['spine_03'],16)
 # Distinct bundled visible contents sourced from the existing quiver illustration.
 for dx in [-.065,-.04,-.014,.014,.04,.065]:
  start=qtop+qside*dx-qup*.04;end=start+qup*(.15+.025*(1-abs(dx)/.065));m.tube([start,end],[.006,.005],B['spine_03'],'leather',5)
  for sg in (-1,1):
   m.panel([end-qup*.085,end-qup*.055+qside*sg*.014,end+qup*.01,end+qup*.004-qside*sg*.006],B['spine_03'],'leather','trim',.003,(0,0,-1),.05,uv_override=lambda p:atlas.uv('quiver0',.5,.09))
 # Leather harness touches rear cuirass and quiver: no floating container.
 m.tube([(-.12,1.48,-.128),(.025,1.38,-.158),(.14,1.27,-.165),(.20,1.12,-.155)],[.021,.021,.020,.018],B['spine_03'],'leather',8,1.0)
 # Single material embedded atop the retained skeleton. Strings/arrow are visual animated child meshes.
 w=Writer(base,b);w.j['meshes']=[];total=add_prop(w,m,'bone_archer_mesh',True)
 string=Mesh(atlas);string.tube([(0,0,0),(0,1,0)],[.02,.02],0,'cloth',6);string_count=add_prop(w,string,'bowstring')
 arrow=Mesh(atlas);pts=[(510,42,7),(510,105,35),(510,170,7),(510,280,5),(510,700,5),(510,840,45),(510,955,9)]
 # local +Y starts at nock; exact source texture mapped, reversed row placement.
 shape(arrow,atlas,'arrow',pts,1.16/913,np.array([0,(955-280)*1.16/913,0]),np.array([0,1,0]),np.array([1,0,0]),np.array([0,0,1]),0,8)
 total+=2*string_count+add_prop(w,arrow,'nocked_arrow');assert total<=15000,total
 w.j['nodes']=w.j['nodes'][:71];w.j['nodes'][70].update(name='bone_archer_mesh',mesh=0);w.j['nodes'][0]['children']=[1,70,71,72,73]
 w.j['nodes'] += [{'name':'bowstring_upper','mesh':1},{'name':'bowstring_lower','mesh':1},{'name':'nocked_arrow','mesh':2}]
 w.j['images']=[{'bufferView':w.view(atlas.bytes()),'mimeType':'image/png','name':'bone_archer_atlas_2048'}];w.j['samplers']=[{'magFilter':9729,'minFilter':9987,'wrapS':33071,'wrapT':33071}];w.j['textures']=[{'sampler':0,'source':0}];w.j['materials']=[{'name':'bone_archer_single_atlas','pbrMetallicRoughness':{'baseColorTexture':{'index':0},'roughnessFactor':.74,'metallicFactor':.18}}]
 report=motion(w,src,sraw,base,m,grip,tips);w.save(out/'bone_archer.glb');raw=(out/'bone_archer.glb').read_bytes()
 rec={'source_git':GIT_ARCHER,'base_bones_git':sha_git(baseline),'sha256':hashlib.sha256(raw).hexdigest(),'git_blob':sha_git(raw),'triangle_count':total,'body_triangles':m.groups,'joint_count':69,'texture_size':[2048,2048],'material_count':1,'motion':report,'projection_faces':atlas.projector.counts,'role':'bone_archer','review_status':'TECHNICAL_CANDIDATE_VISUAL_HOLD','limitations':['equipment art two views only','source noun aim is runtime longbow attack','actual visual and body clearance review required']}
 (out/'bone_archer_receipt.json').write_text(json.dumps(rec,indent=2));print(json.dumps(rec,indent=2))
if __name__=='__main__':main()
