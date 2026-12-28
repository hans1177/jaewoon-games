#!/usr/bin/env python3
"""Own approved multi-view dog reference -> same SDF producer, same named skeleton and clips.
Review only; no active asset replacement from this script.
"""
import json,hashlib,argparse,tempfile,shutil,sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.optimize import minimize
from scipy import ndimage as nd
SOURCE_ROOT=Path(__file__).parent
parser=argparse.ArgumentParser()
parser.add_argument("--reference",type=Path,default=SOURCE_ROOT/"reference_dog.png")
parser.add_argument("--output",type=Path,required=True)
opts=parser.parse_args()
OUT=opts.output.resolve()
OUT.mkdir(parents=True,exist_ok=True)
_temp=tempfile.TemporaryDirectory()
ROOT=Path(_temp.name)
(ROOT/"ref").mkdir()
for filename in ("beast.py","heads.py","repair_dog_neck.py"):
 shutil.copy2(SOURCE_ROOT/filename,ROOT/filename)
sys.path.insert(0,str(ROOT))
import beast as B, heads as H
SRC=opts.reference.resolve()
assert hashlib.sha256(SRC.read_bytes()).hexdigest()=="faf1308e39363b6173b9e4ef509010afa7cdbbef30ed829bbaa2d465fe5cbd57"
im=Image.open(SRC).convert("RGB")
assert im.size==(1536,1024)
# Use only neutral side view for the body; front and rear are NOT fused into it.
# Preserve aspect ratio, then adapt visual landmark coordinates to existing 1000x500 contract.
side=im.crop((0,0,850,540))
w=round(850*500/540); off=(1000-w)//2; sy=500/540; sx=w/850
sheet=Image.new("RGB",(1000,1000),(130,130,130))
sheet.paste(side.resize((w,500),Image.Resampling.LANCZOS),(off,0))
sheet.save(ROOT/"ref/dog.png")
def pt(x,y):return (round(off+x*sx,3),round(y*sy,3))
landmarks={"nose":(60,88),"eye":(145,58),"ear":(192,48),"head":(179,76),
           "neck2":(222,109),"neck1":(267,147),"chest":(333,191),
           "spine2":(432,178),"spine1":(532,174),"pelvis":(643,189),
           "tail1":(728,216),"tail2":(748,277),"tail3":(766,334),"tail4":(783,386),"tail5":(793,424),
           "scap":(325,159),"shl":(287,255),"elb":(329,330),"wri":(314,461),"fpaw":(296,508),"ftoe":(267,519),
           "hip":(649,221),"knee":(618,322),"hock":(696,410),"hpaw":(707,512),"htoe":(678,520)}
# Same original shoulder height 0.526m; model sizing stays consistent.
R={"m":.526/(sy*(530-159)),"g":round(530*sy,3),"tz":(pt(373,0)[0],pt(570,0)[0])}
R.update({k:pt(*v) for k,v in landmarks.items()})
B.REF["dog"]=R
# Front view defines real eye spacing, muzzle width and drooping ears; side head for projection.
head=Image.new("RGB",(1000,667),(130,130,130))
scale=1.60
hc=im.crop((40,0,310,210));fw,fh=round(hc.width*scale),round(hc.height*scale); ox=(500-fw)//2; oy=(667-fh)//2
head.paste(hc.resize((fw,fh),Image.Resampling.LANCZOS),(ox,oy))
fc=im.crop((925,0,1135,210));ww,hh=round(fc.width*scale),round(fc.height*scale);fx=500+(500-ww)//2;fy=(667-hh)//2
head.paste(fc.resize((ww,hh),Image.Resampling.LANCZOS),(fx,fy))
head.save(ROOT/"ref/dog_head.png")
def hp(x,y): return (round(ox+(x-40)*scale),round(oy+y*scale))
def fp(x,y): return (round(fx+(x-925)*scale),round(fy+y*scale))
H.H_["dog"]=(hp(60,88),hp(145,58),round(29*scale),round(33*scale),fp(970,48),fp(955,129),round(30*scale))
H.EYE_R["dog"]=round(8*scale)
# Derived section proportions reusing exact model silhouette, not separate head-flesh balls.
B.WID["dog"]=(.79,.64,.70)
spec=dict(B.SPEC["dog"]);spec.update({"scale":.86,"head":1.02,"fur":.40,"mane":.24,"tailfur":1.10,"stand":(0.,0.),"slice":1,"_dog_neck_base":True})
# Front silhouette is a real projection of the same approved dog, not guessed widths.
# The front signed distance clips only the front torso/neck/shoulders, not tail/rear.
front=np.asarray(im.crop((900,0,1160,540))).astype(float)
bg=np.median(np.r_[front[:10].reshape(-1,3),front[:,:8].reshape(-1,3),front[:,-8:].reshape(-1,3)],axis=0)
mask=nd.binary_fill_holes(nd.binary_opening((np.abs(front-bg).max(2)>32)|(front.max(2)-front.min(2)>25),iterations=1))
labels,n=nd.label(mask);largest=1+np.argmax(nd.sum(mask,labels,range(1,n+1)));mask=labels==largest
field=nd.gaussian_filter(nd.distance_transform_edt(~mask)-nd.distance_transform_edt(mask),1.2)
spec["_dog_front_sdf"]=(field,130.,530.,.526/(530-159))
# Anatomical head weighting in the producer, before top4 skin export. Shared animal types unaffected.
build_original=B.build
def build(sp):
 J,P,N,v,t,n,W,dist=build_original(sp)
 if sp["name"]!="dog":return J,P,N,v,t,n,W,dist
 ids={k:i for i,k in enumerate(N)}
 axis=J["head"]-J["chest"]; u=((v-J["chest"])@axis)/(axis@axis)
 sm=B.sm
 head_id=ids["head"];ch=ids["chest"];n1=ids["neck1"];n2=ids["neck2"]
 amount=W[:,head_id]*(1-sm(.60,.94,u))*.99
 W[:,head_id]-=amount
 neck=sm(.05,.55,u);up=sm(.43,.82,u)
 W[:,ch]+=amount*(1-neck);W[:,n1]+=amount*neck*(1-up);W[:,n2]+=amount*neck*up
 for side_ in ("l","r"):
  sh=ids["shl_"+side_];sc=ids["scap_"+side_]
  y=v[:,1];above=sm(J["shl_"+side_][1],J["scap_"+side_][1]-.03,y)
  inner=1-sm(abs(J["shl_"+side_][0])*.6,abs(J["shl_"+side_][0])*1.45,np.abs(v[:,0]))
  front=sm(J["chest"][2]-.03,J["neck1"][2],v[:,2])
  shift=W[:,sh]*above*inner*front*.80
  W[:,sh]-=shift;W[:,ch]+=shift*.7;W[:,sc]+=shift*.3
 W/=np.maximum(W.sum(1,keepdims=True),1e-10)
 print("anatomical head correction",int((amount>.05).sum()),"weight sum error",float(np.max(abs(W.sum(1)-1))))
 return J,P,N,v,t,n,W,dist
B.build=build
# Keep individual original dog colors, but tame the fur thickness at the neck-chest interface.
coat_original=B.coat
def coat(sp,J,p,n,dist):
 ln,col,cb=coat_original(sp,J,p,n,dist)
 if sp["name"]=="dog":
  u=((p-J["chest"])@(J["head"]-J["chest"]))/np.linalg.norm(J["head"]-J["chest"])**2
  band=B.sm(-.15,.18,u)*(1-B.sm(.60,.93,u))
  ln=np.minimum(ln,ln*(1-band)+.008*band)
 return ln,col,cb
B.coat=coat
J,P,N=B.rig(spec.copy())
rig=B.Rig(J,P,N,spec["scale"]);rig.stand=spec["stand"]
# Fit a real sniff pose to body reference: nose near ground, body incline limited,
# original paw IK targets maintained. No collapsing spine/flex.
def sniff_pose(a):
 root,body,neck,hd,tilt=a
 return dict(B.K0,root=(0,root,0),body=(body,0,0),neck=(neck,0),head=(hd,0,0),_dog_neck_tilt=(tilt,))
def objective(a):
 G,Q=rig.pose(sniff_pose(a))
 nose=Q["nose"][1]
 return (nose-.075)**2*70+a[0]**2*6.0+a[1]**2*1.4+(a[2]+1.05)**2*.045+(a[3]+.45)**2*.03+a[4]**2*.08
res=minimize(objective,[-.04,-.035,-1.1,-.5,.65],bounds=[(-.045,0),(-.07,0),(-1.5,-.70),(-.85,-.15),(0,.95)],method="L-BFGS-B")
a=res.x; k=sniff_pose(a)
# Keep the same original 2.5s clip identity and four foot targets.
clip_original=B.clips
def clips(sp):
 cs=clip_original(sp)
 if sp["name"]=="dog":
  k0=B.K0
  keys=[(0,{}),(.35,dict(root=(0,a[0]*.55,0),body=(a[1]*.55,0,0),neck=(a[2]*.55,0),head=(a[3]*.55,0,0))),
        (.72,k),(1.05,dict(neck=(a[2],.07),head=(a[3],0,0))),
        (1.42,dict(neck=(a[2],-.07),head=(a[3],0,0))),(1.8,k),(2.5,dict(k0))]
  fr,T=B.keyed(keys)
  for i,frame in enumerate(fr):
   phase=i/B.FPS;f=B.sm(0,.72,phase)*(1-B.sm(1.8,2.5,phase));frame["_dog_neck_tilt"]=np.array([a[4]*f])
  cs["sniff"]=(fr,T,False,0.)
  poses=[rig.pose(x)[1] for x in fr]
  print("sniff fitted parameters",a,"nose minimum",min(z["nose"][1] for z in poses),
     "torso pitch range",np.degrees([min(np.arctan2(z["chest"][1]-z["pelvis"][1],z["chest"][2]-z["pelvis"][2]) for z in poses),max(np.arctan2(z["chest"][1]-z["pelvis"][1],z["chest"][2]-z["pelvis"][2]) for z in poses)]))
 return cs
B.clips=clips
B.write(spec,str(OUT))
# Preserve original reference color identity while correcting the dog-specific dark shell projection.
for name in ("dog_skin.jpg","dog_head.jpg"):
 path=OUT/name; pix=np.asarray(Image.open(path).convert("RGB"),np.float32)/255.
 pix=np.clip(pix**.92,0,1);Image.fromarray(np.uint8(pix*255),"RGB").save(path,quality=90)
(OUT/"review_landmarks.json").write_text(json.dumps({"source_sha256":hashlib.sha256(SRC.read_bytes()).hexdigest(),"body_landmarks":R,"head_landmarks":H.H_["dog"],"sniff_pose":a.tolist(),"status":"review only"},indent=2))

