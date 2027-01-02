"""Independent exact CC0 neutral anatomical finger chain and weights for offline review."""
import pathlib,json,hashlib,numpy as np,collections
P=pathlib.Path(__file__).parent;S=P.parent/'shield-hand-actual';OBJ=S/'mh08.obj'
assert hashlib.sha256(OBJ.read_bytes()).hexdigest()=='8e761e6624b8f54536409135d1636da63b32486a90d4897f84e121d144f6fb4c'
D=json.loads((S/'fitted_anatomy_v10.json').read_text());v=[];faces=[];gs={};g=None
for l in OBJ.read_text().splitlines():
 a=l.split()
 if not a:continue
 if a[0]=='v':v.append(tuple(map(float,a[1:4])))
 if a[0]=='g':g=a[1]
 if a[0]=='f' and g:
  f=[int(x.split('/')[0])-1 for x in a[1:]];faces.append((g,f));gs.setdefault(g,set()).update(f)
v=np.asarray(v);lm={k:v[list(ids)].mean(0) for k,ids in gs.items() if k.startswith('joint-')}
def norm(a):return a/max(np.linalg.norm(a),1e-9)
def smooth(x):x=np.clip(x,0,1);return x*x*(3-2*x)
def seg(q,p0,p1):
 d=p1-p0;t=np.clip(((q-p0)@d)/max(d@d,1e-12),0,1);return t,p0+t[...,None]*d
out={}
for s,sign in [('L',1),('R',-1)]:
 pref='joint-'+s.lower()+'-';wr=lm[pref+'hand'];ax=norm(lm[pref+'finger-3-4']-wr);u=norm(np.array([sign,0,0])-np.dot([sign,0,0],ax)*ax);w=norm(np.cross(u,ax));spread=w*sign*-1
 grip=D['grips'][s];a=np.array(grip['cross']);b=np.array(grip['axis']);c=np.array(grip['front']);wp=np.array(grip['center'])-a*.070-c*.019
 def local(p):q=p-wr;return np.array([q@ax*.059,q@spread*.117,-q@u*.063])
 def world(q):return wp+a*q[0]+b*q[1]+c*q[2]
 selected=[f for g,f in faces if g=='body' and all(v[i,0]*sign>3.55 and (v[i]-wr)@ax>-.23 for i in f)]
 ids=sorted(set(i for f in selected for i in f));idx={k:i for i,k in enumerate(ids)};ff=[[idx[i] for i in f] for f in selected];q=np.array([local(v[i]) for i in ids]);assert len(q)==1655
 src={fi:np.array([local(lm[pref+f'finger-{fi}-{j}']) for j in range(1,5)]) for fi in range(1,6)}
 digit_names=['thumb','index','middle','ring','little'];palm='finger_palm.'+s
 bones={palm:{'head':world(np.zeros(3)).tolist(),'tail':world(np.mean([src[fi][0] for fi in range(2,6)],axis=0)).tolist(),'parent':'hand.'+s}}
 for fi,pts in src.items():
  for k in range(3):
   name=f'{digit_names[fi-1]}.{k+1:02d}.{s}';parent=palm if k==0 else f'{digit_names[fi-1]}.{k:02d}.{s}'
   bones[name]={'head':world(pts[k]).tolist(),'tail':world(pts[k+1]).tolist(),'parent':parent}
 dist=[];params=[]
 for fi in range(1,6):
  dd=[];tt=[]
  for k in range(3):
   t,p=seg(q,src[fi][k],src[fi][k+1]);dd.append(np.linalg.norm(q-p,axis=1));tt.append(t+k)
  ar=np.argmin(dd,axis=0);dist.append(np.min(dd,axis=0));params.append(np.choose(ar,tt))
 dist=np.array(dist);params=np.array(params);labels=np.argmin(dist,axis=0)+1
 weights=[];joint_regions={}
 for i,fi in enumerate(labels):
  pts=src[fi];t=params[fi-1,i]
  blend=float(smooth(((q[i]-pts[0])@norm(pts[1]-pts[0])+.006)/.018)*smooth((.028-dist[fi-1,i])/.012))
  pw=float(smooth((q[i,0]+.004)/.020))*(1-blend);bw={(palm):pw,'hand.'+s:1-blend-pw}
  k=max(0,min(2,int(np.floor(t-.5))));frac=float(np.clip(t-.5-k,0,1))
  nm=lambda k:f'{digit_names[fi-1]}.{k+1:02d}.{s}'
  bw[nm(k)]=blend*(1-frac if k<2 else 1)
  if k<2:bw[nm(k+1)]=blend*frac
  bw={k:float(w) for k,w in bw.items() if w>1e-8};total=sum(bw.values());bw={k:w/total for k,w in bw.items()};assert len(bw)<=4 and abs(sum(bw.values())-1)<1e-8
  weights.append(bw)
  for hinge in [1,2]:
   if abs(t-hinge)<.22 and dist[fi-1,i]<.015:joint_regions.setdefault(f'{digit_names[fi-1]}.{hinge}.{s}',[]).append(i)
 edges=collections.Counter()
 for f in ff:
  for x,y in zip(f,f[1:]+f[:1]):edges[tuple(sorted((x,y)))]+=1
 assert not any(n>2 for n in edges.values()) and sum(n==1 for n in edges.values())==22
 out[s]={'vertices':[world(x).tolist() for x in q],'faces':ff,'bones':bones,'weights':weights,'hinge_regions':joint_regions,'curl_axis_world':norm(np.cross(a,c)).tolist(),'source_grip_frame':grip,'source_open_wrist_boundary_edges':22}
(P/'neutral_finger_authoring.json').write_text(json.dumps(out));print('SOURCE_NEUTRAL',[(s,len(d['vertices']),len(d['faces']),len(d['bones'])) for s,d in out.items()])
