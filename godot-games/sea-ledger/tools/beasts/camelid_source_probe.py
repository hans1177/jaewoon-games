#!/usr/bin/env python3
"""Optional detached camelid source producer reproduction (HOLD only).
No trusted automatic maker exports, no registry or runtime activation.
The current exact candidate still has a body opening; do not register it.
"""
import argparse, hashlib, json, sys
from pathlib import Path
import numpy as np, beast as B, auto
from PIL import Image
from scipy import ndimage as nd
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
def produce(source,output,profile):
    output.mkdir(exist_ok=False)
    n=profile["species"]; path=source
    if hashlib.sha256(path.read_bytes()).hexdigest()!=profile["source_sha256"]:raise ValueError("exact independent camelid source required")
    im=Image.open(path); im.load()
    if im.mode!="RGB" or list(im.size)!=profile["source_dimensions"]:raise ValueError("source layout changed")
    side=im.crop(tuple(profile["side_crop"])); front=im.crop(tuple(profile["front_crop"]));rear=im.crop(tuple(profile["rear_crop"]))
    def mask(a):
     a=np.asarray(a,float); bg=np.median(np.concatenate([a[:4].reshape(-1,3),a[:,:4].reshape(-1,3),a[:,-4:].reshape(-1,3)]),0)
     fg=np.max(abs(a-bg),axis=2)>30
     labels,n=nd.label(nd.binary_closing(fg,iterations=2));counts=np.bincount(labels.ravel());counts[0]=0
     return labels==np.argmax(counts)
    def bbox(a):
     y,x=np.where(a);return int(x.min()),int(y.min()),int(x.max()+1),int(y.max()+1)
    fs,rs,ss=mask(front),mask(rear),mask(side); sb,fb,rb=map(bbox,[ss,fs,rs])
    print('boxes',sb,fb,rb)
    for m,b in [(fs,fb),(rs,rb)]:
     print('feet rows')
     for y in range(b[3]-23,b[3],4):print(y,auto.runs(m[y]))
    size=(round(side.width*profile['side_fit_factor']),round(side.height*profile['side_fit_factor']));ox=(1000-size[0])//2;oy=(500-size[1])//2
    bg=tuple(np.median(np.asarray(side)[:12].reshape(-1,3),0).astype(int)); normal=Image.new('RGB',(1000,1000),bg);normal.paste(side.resize(size,Image.Resampling.LANCZOS),(ox,oy));normal.save(output/'normalized_source.png')
    xy=lambda p:(round(ox+p[0]*size[0]/side.width,2),round(oy+p[1]*size[1]/side.height,2))
    met=profile['scale']['creative_shoulder_height_m']/((profile['scale']['ground_y']-profile['scale']['withers_y'])*size[1]/side.height)
    hand=dict(m=met,**{k:xy(v) for k,v in profile['head_tail_landmarks_pixels'].items()})
    B.SHEETS[n]=str(output/'normalized_source.png');_,fg=B.outline(n);w=fg.shape[1]; xs=np.where(fg)[1]; lo=max(0,xs.min()-12);hi=min(w,xs.max()+13)
    legs=auto.legs(fg[:,lo:hi])
    for q in legs:
     q['toe']=(q['toe']*(hi-lo)/1000+lo)*1000/w
     q['tr'][:,1]=(q['tr'][:,1]*(hi-lo)/1000+lo)*1000/w
     q['tr'][:,2]=q['tr'][:,2]*(hi-lo)/w
    print('tracks',[(q['bot'],q['tr'][0,1],q['tr'][-1,1],len(q['tr']))for q in legs], 'met',met)
    old_legs=auto.legs
    auto.legs=lambda _:legs
    try:marks=auto.marks(fg,hand,hoof=True)
    finally:auto.legs=old_legs
    # Separately observed rear limb thickness rather than merged fore pair.
    track=legs[-1]['tr'];a=round(marks['hock'][1]+.225*(marks['g']-marks['hock'][1]));b=round(marks['g']-.324*(marks['g']-marks['hock'][1]));region=track[(track[:,0]>a)&(track[:,0]<b),2]
    if not len(region):raise ValueError('individual hind limb radius missing')
    marks['_leg']=float(np.median(region))/2*met
    print('marks',marks)
    # exact source width band
    widths=[]
    for m,b in [(fs,fb),(rs,rb)]:
     ys=range(round(b[1]+.4*(b[3]-b[1])),round(b[1]+.58*(b[3]-b[1])))
     widths.append(float(np.median([np.ptp(np.where(m[y])[0])+1 for y in ys if m[y].any()]))*(sb[3]-sb[1])/(b[3]-b[1]))
    print('widths',widths)
    # Measured front/rear pad widths at floor bands, scale from common measured shoulder height.
    pad_widths=[]
    for m,b in [(fs,fb),(rs,rb)]:
     ys=range(b[3]-17,b[3]-4,3)
     spans=[r[1]-r[0]+1 for y in ys for r in auto.runs(m[y]) if r[1]-r[0]>15]
     pad_widths.append(float(np.median(spans))*(sb[3]-sb[1])/(b[3]-b[1])*size[1]/side.height*met)
    pad_width=float(np.mean(pad_widths))
    print('source pad widths m',pad_widths,pad_width)
    # Side pad length and height on the separately visible actual rear foot, normalized source.
    raw_m=size[1]/side.height*met
    pad_len=float(np.median([auto.runs(ss[y])[-1][1]-auto.runs(ss[y])[-1][0]+1 for y in profile['side_pad_length_rows']]))*raw_m
    pad_height=profile['side_pad_height_px']*raw_m
    print('source pad length/height m',pad_len,pad_height)
    # Source-derived hoof skeleton and camel distinct paired padded toes; no pointed hoof or claw.
    B.REF[n]=marks; B.HAND[n]=hand; B.CUT[n]=[[xy(v) for v in profile['ear_cut_polygon_pixels']]]
    xs=np.linspace(*profile['side_body_sample_x'],12).astype(int);depth=float(np.median([np.ptp(np.where(ss[:,x])[0])+1 for x in xs if ss[:,x].any()]))
    wr=float(np.clip(np.mean(widths)/depth*.90,.55,.8));B.WID[n]=tuple(profile['fixed_inferred_width_ratios'])+(wr,)
    spec=B.W_(n,**dict(B.HOOF,**profile['shape']))
    spec['fresh_source']=True;spec['camelid_pads']=dict(width=pad_width,length=pad_len,height=pad_height)
    B.SPEC[n]=spec;B.autoset(spec)
    original_flesh=B.flesh
    def camel_flesh(s,J):
     out=original_flesh(s,J)
     w=s['camelid_pads']['width'];L=s['camelid_pads']['length'];H=s['camelid_pads']['height']
     for label in ('fpaw_l','fpaw_r','hpaw_l','hpaw_r'):
      toe=label.replace('paw','toe');p=J[toe];xp=J[label][0]
      for d in (-1,1):
       c=np.array([xp+d*w*.265,H*.54,p[2]+L*.10])
       r=np.array([w*.235,H*.50,L*.47])
       out.append(((lambda c,r:lambda q:B.egg(q,c,r))(c,r),toe,.0035))
     return out
    B.flesh=camel_flesh
    # Only existing common gait/motion; camelid fast pace uses same-side diagonals adjusted below.
    J,P,N,v,t,nn,W,dist=B.build(spec);print('body/head IoU',B.score(spec,v,t),'tris',len(t),'bounds',v.min(0),v.max(0),'bones',len(N))
    # Distal double pad must be measured on each actual paired toe, not simply inferred from topology.
    for label in ('fpaw_l','fpaw_r','hpaw_l','hpaw_r'):
     toe=label.replace('paw','toe'); p=J[toe];xp=J[label][0]
     xs=np.linspace(xp-pad_width*.65,xp+pad_width*.65,161)
     found=[]
     for y in (pad_height*.30,pad_height*.45,pad_height*.60):
      for z in (p[2]+pad_len*.15,p[2]+pad_len*.25,p[2]+pad_len*.35):
       pts=np.stack([xs,np.full_like(xs,y),np.full_like(xs,z)],1)
       runs=auto.runs(dist(pts)<0)
       if len(runs)==2:found.append((float(y),float(z),runs))
     print(label,'paired sections',len(found),found[:1])
     if not found:raise ValueError('actual paired pad silhouette missing')
    # Reuse same source rig and existing locomotion trajectories: camel fast pace uses lateral pairs.
    old_clips=B.clips
    def camel_clips(sp):
     C=old_clips(sp); out={k:C[k] for k in profile['required_clips']}
     for name in ('trot','run'):
      source,T,spd=B.gait('trot',sp)
      steps=len(source)-1
      frames=[]
      stretch=1.12 if name=='run' else 1.0
      dur=.62 if name=='run' else .70
      for i in range(steps+1):
       k={a:(v.copy() if isinstance(v,np.ndarray) else v) for a,v in source[i%steps].items()}
       # Same-side pace: shift original diagonal fore trajectories by half cycle.
       for l in ('fl','fr'):
        k[l]=source[(i+steps//2)%steps][l].copy()
       for l in ('fl','fr','hl','hr'):k[l][2]*=stretch
       k['gait']=name
       k['tail']=np.array([.10,.08*np.sin(2*np.pi*i/steps),0]);k['jaw'][0]=0.
       frames.append(k)
      out[name]=(frames,dur,True,spd*T/dur*stretch)
     return out
    B.clips=camel_clips
    try:B.write(spec,str(output/'legacy'))
    finally:
        B.flesh=original_flesh
        B.clips=old_clips
    from quadruped_family_stage import embed_skin
    import vibe_native_job as native
    meta=native.read_json(output/'legacy'/'beasts.json')[n]
    candidate=output/(n+'_original.glb')
    repair=embed_skin(output/'legacy'/(n+'.glb'),output/'legacy'/(n+'_skin.jpg'),meta,candidate)
    actual=native.actual_glb(candidate)
    receipt={"schema":"sea-ledger-camelid-source-hold-v1","species":n,"source_sha256":profile["source_sha256"],"body_index_repair":repair,"actual":actual,"status":"HOLD_BODY_OPEN","automatic_dispatch":False,"visual_approval":False,"production_activation":False}
    (output/'hold_receipt.json').write_text(json.dumps(receipt,indent=2)+"\n")
    print(json.dumps(receipt))
    
    
if __name__=="__main__":
    a=argparse.ArgumentParser()
    a.add_argument("--species",required=True)
    a.add_argument("--source",type=Path,required=True)
    a.add_argument("--output",type=Path,required=True)
    args=a.parse_args()
    profiles=json.loads(Path(__file__).with_name("camelid_source_hold_profiles.json").read_text())
    p=profiles[args.species]
    if p["automatic_dispatch"] is not False or p["status"]!="HOLD_BODY_OPEN":raise ValueError("not an explicit source-only HOLD profile")
    produce(args.source.resolve(),args.output.resolve(),p)
