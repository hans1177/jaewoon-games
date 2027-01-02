#!/usr/bin/env python3
"""Detached source-specific llama proof. Reuses common quadruped geometry, rig, motion and texture.
Never edits the registered camel or live game. Front/rear depths are independent source measurements;
hidden ear surface and mirrored side depth are inferred, not anatomical scan claims."""
import argparse,hashlib,json,sys,math
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as nd
import beast as B,auto
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
SOURCE_SHA="60a9f151148d2dc8786c1861ca683740b0346087203f3e988b947f1f9805a5ab"
PROFILE={"species":"llama","source_crop":{"side":[0,0,1100,1024],"front":[1105,0,1536,455],"rear":[1105,465,1536,1024]},"mask_threshold":18,"creative_shoulder_height_m":1.10,"withers_y":350,"ground_y":984,"side_fit":.46,"landmarks":{"nose":[151,134],"eye":[245,108],"ear":[286,84],"head":[278,123],"neck2":[302,250],"neck1":[319,355],"tail1":[920,371],"tail2":[956,378],"tail3":[982,405],"tail4":[984,448],"tail5":[980,478]}}

def mask(a):
    a=np.asarray(a,float)
    bg=np.median(np.concatenate([a[:4].reshape(-1,3),a[:,:4].reshape(-1,3),a[:,-4:].reshape(-1,3)]),0)
    f=np.max(abs(a-bg),axis=2)>PROFILE['mask_threshold']
    labels,_=nd.label(nd.binary_closing(f,iterations=2))
    c=np.bincount(labels.ravel());c[0]=0
    return labels==np.argmax(c),bg

def bbox(a):
    y,x=np.where(a);return [int(x.min()),int(y.min()),int(x.max()+1),int(y.max()+1)]

def spans(a,y):return [(int(x),int(z)) for x,z in auto.runs(a[y])]
def pair(m,y):
    r=spans(m,y)
    if len(r)!=2:raise ValueError('two distinct actual source tracks required at '+str(y))
    return r

def produce(source,out):
    if hashlib.sha256(source.read_bytes()).hexdigest()!=SOURCE_SHA:raise ValueError('exact source required')
    im=Image.open(source);im.load()
    if im.mode!='RGB' or im.size!=(1536,1024):raise ValueError('source layout changed')
    out.mkdir(exist_ok=False)
    n='llama';p=PROFILE; cuts={k:im.crop(tuple(v)) for k,v in p['source_crop'].items()}
    masks={k:mask(v)[0] for k,v in cuts.items()}; bounds={k:bbox(v) for k,v in masks.items()}
    side=cuts['side'];ss,fs,rs=[masks[k] for k in ('side','front','rear')]
    sz=(round(side.width*p['side_fit']),round(side.height*p['side_fit']));ox=(1000-sz[0])//2;oy=(500-sz[1])//2
    bg=tuple(mask(side)[1].astype(int));norm=Image.new('RGB',(1000,1000),bg)
    norm.paste(side.resize(sz,Image.Resampling.LANCZOS),(ox,oy));npng=out/'normalized_source.png';norm.save(npng)
    ni=np.asarray(norm,float)[:500];fg=mask(Image.fromarray(ni.astype('uint8')))[0]
    # Exact same visible silhouette parser family, with separately observed pale source threshold.
    B.SHEETS[n]=str(npng);old_outline=B.outline
    B.outline=lambda key:(ni,fg.copy()) if key==n else old_outline(key)
    x=np.where(fg)[1];lo=max(0,x.min()-12);hi=min(1000,x.max()+13);L=auto.legs(fg[:,lo:hi])
    if len(L)!=2:raise ValueError('expected observed two sagittal tracks; never split overlap artificially')
    for q in L:
        q['toe']=q['toe']*(hi-lo)/1000+lo;q['tr'][:,1]=q['tr'][:,1]*(hi-lo)/1000+lo;q['tr'][:,2]*=(hi-lo)/1000
    if abs(L[0]['bot']-L[1]['bot'])>3:raise ValueError('ground alignment mismatch')
    xy=lambda q:(round(ox+q[0]*sz[0]/side.width,2),round(oy+q[1]*sz[1]/side.height,2))
    m=p['creative_shoulder_height_m']/((p['ground_y']-p['withers_y'])*sz[1]/side.height)
    raw_m=m*sz[1]/side.height; hand=dict(m=m,**{k:xy(v) for k,v in p['landmarks'].items()})
    old_leg=auto.legs;auto.legs=lambda _:L
    try:marks=auto.marks(fg,hand,hoof=True)
    finally:auto.legs=old_leg
    # Frontal/rear axis widths scaled by full observed ear-to-ground span. Both limb separations are observed.
    height=bounds['side'][3]-bounds['side'][1]
    front_scale=raw_m*height/(bounds['front'][3]-bounds['front'][1]);rear_scale=raw_m*height/(bounds['rear'][3]-bounds['rear'][1])
    def pw(f,ys,scale):
        rows=[pair(f,y) for y in ys];w=float(np.median([b-a+1 for q in rows for a,b in q]))*scale
        sep=float(np.median([(q[1][0]+q[1][1]-q[0][0]-q[0][1])/2 for q in rows]))*scale
        return w,sep,rows
    fw,fsep,frows=pw(fs,[431,435,439],front_scale);rw,rsep,rrows=pw(rs,[513,517,521],rear_scale)
    fl,_,_=pw(fs,[387,390,399],front_scale);rl,_,_=pw(rs,[477,480,483],rear_scale)
    marks['_leg']=(fl+rl)/4
    # Side view has overlapping near/far feet. Visible rightmost distal rear footprint is isolated on these rows.
    pad_len=float(np.median([spans(ss,y)[-1][1]-spans(ss,y)[-1][0]+1 for y in (974,976,978,980)]))*raw_m
    pad_h=26*raw_m
    B.REF[n]=marks;B.HAND[n]=hand
    B.CUT[n]=[[xy(v) for v in [(205,0),(310,0),(311,83),(296,104),(279,91),(251,78),(215,76)]]]
    def width(M,ys,scale):return float(np.median([np.ptp(np.where(M[y])[0])+1 for y in ys]))*scale
    body_depth=float(np.median([np.ptp(np.where(ss[:,x])[0])+1 for x in range(510,760,20)]))*raw_m
    bw=(width(fs,range(203,256,7),front_scale)+width(rs,range(196,246,7),rear_scale))/2
    head_width=width(fs,range(62,83,4),front_scale); muzzle_height=50*raw_m
    neck_width=width(fs,range(110,150,7),front_scale);neck_side=float(np.median([np.ptp(np.where(ss[y])[0])+1 for y in range(200,300,12)]))*raw_m
    B.WID[n]=(float(np.clip(head_width/muzzle_height,.72,1.0)),float(np.clip(neck_width/neck_side,.65,1.10)),float(np.clip(bw/body_depth,.65,1.10)))
    spec=B.W_(n,**dict(B.HOOF,earside=0,ear=1.0,fur=.38,mane=1.0,tailfur=1.5,tailr=.72,mw=1.05,reach=1.5,hump=0,tris=10000))
    spec['fresh_source']=True;B.SPEC[n]=spec;B.autoset(spec)
    old_rig=B.rig
    def rig(s):
        J,P,N=old_rig(s)
        if s['name']==n:
            for label,sep in [('fpaw',fsep),('wri',fsep),('ftoe',fsep),('hpaw',rsep),('hock',rsep),('htoe',rsep)]:
                for sd,x in [('l',1),('r',-1)]:J[label+'_'+sd][0]=x*sep/2
        return J,P,N
    B.rig=rig
    old_flesh=B.flesh
    def flesh(s,J):
        a=old_flesh(s,J)
        for label,w in [('fpaw_l',fw),('fpaw_r',fw),('hpaw_l',rw),('hpaw_r',rw)]:
            toe=label.replace('paw','toe');p=J[toe];xp=J[label][0]
            for d in (-1,1):
                c=np.array([xp+d*w*.265,pad_h*.54,p[2]+pad_len*.1])
                r=np.array([w*.235,pad_h*.50,pad_len*.47])
                a.append(((lambda c,r:lambda q:B.egg(q,c,r))(c,r),toe,.0025))
        return a
    B.flesh=flesh
    # Replace generic ear triangles with the actual pair of curved front silhouettes and the visible sagittal ear profile.
    old_extras=B.extras
    def extras(s,J,N,dist):
        parts=old_extras(s,J,N,dist)
        if s['name']!=n:return parts
        E=[]
        for sd,k,x in [('l',1,1),('r',0,-1)]:
            bins=[]; angles=np.linspace(0,2*np.pi,12,endpoint=False)
            # Ring measurements tip→root; side near ear and both front ear curves are source-derived.
            for yf,ys in zip([12,16,20,24,28,32,36,40],[14,22,30,38,46,54,60,65]):
                f=pair(fs,yf)[k];g=pair(ss,ys)[1]
                # Side visible near ear used symmetrically; front actual left/right separate.
                xc=((f[0]+f[1])/2-163.5)*front_scale
                zc=(ox+(marks['chest'][0]+marks['pelvis'][0])/2-ox-(ox+(g[0]+g[1])/2*sz[0]/side.width))*m
                yc=(marks['g']-(oy+ys*sz[1]/side.height))*m
                rx=max(.001,(f[1]-f[0]+1)*front_scale/2);rz=max(.001,(g[1]-g[0]+1)*raw_m/2)
                bins.append((np.array([xc,yc,zc]),rx,rz,yf,f))
            # Last ear root lies inside the actual skull; source front silhouette joins here.
            root=J['ear_'+sd].copy();root[0]=x*abs(bins[-1][0][0])*.55
            bins.append((root,bins[-1][1]*.68,bins[-1][2]*.70,40,pair(fs,40)[k]))
            verts=[];colors=[];normals=[]
            for c,rx,rz,yf,f in bins:
                rr=np.stack([rx*np.cos(angles),np.zeros_like(angles),rz*np.sin(angles)],1)
                verts.extend(c+rr);nn=np.stack([np.cos(angles)/rx,np.zeros_like(angles),np.sin(angles)/rz],1);normals.extend(nn/np.linalg.norm(nn,axis=1)[:,None])
                ca=np.asarray(cuts['front'],float)[yf, f[0]:f[1]+1].mean(0)/255;colors.extend(np.tile(ca,(12,1)))
            verts=np.array(verts);normals=np.array(normals);tri=[]
            for a in range(len(bins)-1):
                for j in range(12):
                    k2=(j+1)%12;v=a*12;tri.extend([(v+j,v+k2,v+12+j),(v+k2,v+12+k2,v+12+j)])
            # Closed nondegenerate end caps: use separate center samples at each end.
            for start,normal in [(0,np.array([0.,1.,0.])),((len(bins)-1)*12,np.array([0.,-1.,0.]))]:
                vi=len(verts);verts=np.vstack([verts,verts[start:start+12].mean(0)]);normals=np.vstack([normals,normal]);colors.append(np.mean(colors[start:start+12],axis=0))
                for j in range(12):tri.append((vi,start+j,start+(j+1)%12) if start==0 else (vi,start+(j+1)%12,start+j))
            tri=np.array(tri);fc=np.cross(verts[tri[:,1]]-verts[tri[:,0]],verts[tri[:,2]]-verts[tri[:,0]])
            if np.sum(fc*normals[tri[:,0]])<0:tri=tri[:,::-1]
            W=np.zeros((len(verts),len(N)));W[:,N.index('ear_'+sd)]=1
            cb=np.tile([0.,1.,0.],(len(verts),1));cb-=np.sum(cb*normals,axis=1)[:,None]*normals;cb=B.nrm(cb)
            E.append((verts,tri,normals,W,np.array(colors),np.zeros(len(verts)),cb))
        parts['ears']=tuple(np.concatenate([x[i] for x in E]) if i!=1 else np.concatenate([E[0][1],E[1][1]+len(E[0][0])]) for i in range(7))
        # Existing generic back-ear sheets were put in mouth primitive; remove exact ear-bone triangles only.
        q=parts.get('mouth')
        if q:
            keep=np.sum(q[3][:,[N.index('ear_l'),N.index('ear_r')]],axis=1)<.5
            ids=np.flatnonzero(keep);rev=np.full(len(keep),-1);rev[ids]=np.arange(len(ids))
            tri=q[1][np.all(keep[q[1]],axis=1)]
            parts['mouth']=tuple(rev[tri] if i==1 else x[ids] for i,x in enumerate(q))
        return parts
    B.extras=extras
    old_clips=B.clips
    def clips(s):
        c=old_clips(s);return {k:c[k] for k in ('idle','walk','trot','run','graze','die')}
    B.clips=clips
    J,P,N,v,t,nn,W,dist=B.build(spec);scores=B.score(spec,v,t);print('source score',scores)
    proof={'source_sha256':SOURCE_SHA,'bounds':bounds,'tracks':len(L),'front_foot_rows':frows,'rear_foot_rows':rrows,'source_leg_radius_m':marks['_leg'],'pad_widths_m':[fw,rw],'foot_sep_m':[fsep,rsep],'pad_length_m':pad_len,'pad_height_m':pad_h,'body_width_ratios':B.WID[n],'source_scores':scores,'hump':0}
    # Genuine distal split checks at actual mesh SDF.
    for label,w in [('fpaw_l',fw),('fpaw_r',fw),('hpaw_l',rw),('hpaw_r',rw)]:
        p0=J[label.replace('paw','toe')];xp=J[label][0];xs=np.linspace(xp-w*.65,xp+w*.65,161);count=0
        for y in (pad_h*.3,pad_h*.45,pad_h*.60):
            for z in (p0[2]+pad_len*.15,p0[2]+pad_len*.25,p0[2]+pad_len*.35):
                q=np.stack([xs,np.full_like(xs,y),np.full_like(xs,z)],1)
                count+=len(auto.runs(dist(q)<0))==2
        proof[label+'_paired_sections']=count
        if not count:raise ValueError('paired actual distal pad missing')
    print(json.dumps(proof,default=lambda v:float(v)))
    B.write(spec,str(out/'legacy'))
    from quadruped_family_stage import embed_skin
    import vibe_native_job as native
    meta=native.read_json(out/'legacy/beasts.json')[n]
    target=out/'llama_original.glb'
    proof['body_repair']=embed_skin(out/'legacy/llama.glb',out/'legacy/llama_skin.jpg',meta,target)
    proof['actual']=native.actual_glb(target)
    proof.update(native_render_verified=False,visual_approval=False,production_activation=False)
    (out/'proof.json').write_text(json.dumps(proof,indent=2,default=lambda v:float(v))+'\n')
    print(json.dumps(proof,default=lambda v:float(v)))
if __name__=='__main__':
    ap=argparse.ArgumentParser();ap.add_argument('--source',type=Path,required=True);ap.add_argument('--output',type=Path,required=True);a=ap.parse_args()
    produce(a.source.resolve(),a.output.resolve())
