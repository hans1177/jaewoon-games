#!/usr/bin/env python3
"""Separate exact orca source profile. Body geometry and pattern from measured
side/dorsal silhouettes, front informs fin cant; no dolphin scale/color proxy.
No inferred underside or native game adoption claim."""
import argparse,json, math
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import distance_transform_edt
from cetacean_generator import sha,body,fin,export_candidate,CLIPS,axial_skin

PROFILE={'sha':'267c483825043720de8c8701c8309fe5b8677f4879961fb182a9f6e6aa930119','key':'zoo_orca'}
# Occluded body sections behind dorsal fin and flippers are interpolated.
XS=np.array([66,75,90,120,150,180,210,240,270,300,340,380,420,460,480,520,560,600,640,680,720,760,800,850,900,950,1000,1040,1080,1095])
UP=np.array([277,268,251,229,214,204,194,185,178,172,168,165,163,160,159,158,159,163,171,180,184,193,203,216,229,241,253,264,278,282])
DN=np.array([292,304,317,331,341,349,356,361,365,369,374,378,381,382,382,384,384,381,377,372,364,358,350,343,337,333,330,322,312,308])
TX=np.array([81,90,105,130,160,190,220,240,260,300,340,380,420,460,500,550,600,650,700,750,800,850,900,950,1000,1020,1040,1060])
TL=np.array([626,613,603,590,577,569,562,558,555,550,547,544,543,543,543,546,550,556,563,575,585,594,604,613,618,619,619,620])
TR=np.array([641,652,663,678,692,700,706,710,716,722,725,726,727,727,727,724,720,714,707,696,687,678,666,656,651,650,650,649])
SIDE0=66.; SL=1136.; TOP0=81.; TLEN=1091.; UMAX=(1095-SIDE0)/SL
DORSAL=[(453,170),(485,151),(512,121),(541,75),(566,34),(585,12),(598,10),(601,47),(608,91),(619,121),(637,148),(661,163),(697,181),(629,187),(558,190),(493,183)]
PECTORAL=[(233,701),(245,723),(251,752),(271,782),(300,806),(335,819),(356,817),(370,803),(372,778),(363,751),(344,725),(315,711),(275,706)]
FLUKE_L=[(994,635),(1020,616),(1038,594),(1062,554),(1091,521),(1120,503),(1150,495),(1168,500),(1162,526),(1159,552),(1161,585),(1157,612),(1150,635),(1090,640),(1030,641)]
FLUKE_R=[(994,635),(1022,652),(1039,674),(1062,714),(1090,750),(1120,769),(1150,780),(1170,775),(1162,751),(1161,721),(1162,688),(1158,657),(1150,635),(1090,630),(1030,630)]

def profiles():return [PchipInterpolator(XS,y) for y in (UP,DN)]+[PchipInterpolator(TX,y) for y in (TL,TR)]
def values(u,pr):return tuple(f(SIDE0+u*SL if i<2 else TOP0+u*TLEN) for i,f in enumerate(pr))
def params(u,pr):
    up,dn,tl,tr=values(u,pr)
    return (290-(up+dn)/2)/SL,max(.0007,(dn-up)/2/SL),max(.0007,(tr-tl)/2/TLEN)
def contains(p,pr):
    u=.5-p[2]
    if not 0<=u<=UMAX:return False
    yc,yr,xr=params(u,pr)
    return (p[0]/xr)**2+((p[1]-yc)/yr)**2<1.01

def inspect(rgb):
    if rgb.shape!=(1254,1254,3):raise ValueError('source shape')
    # Third panel overlaps second panel vertically (fin tips): region-limited
    # extraction excludes those tips rather than pretending rectangular gutters.
    views=[(0,435,0,1254),(440,790,0,1254),(790,1254,375,880)]
    bounds=[];masks=[]
    for y0,y1,x0,x1 in views:
        a=rgb[y0:y1,x0:x1].astype(float); bg=np.median(a[:,:8].reshape(-1,3),0)
        m=np.max(abs(a-bg),2)>25
        yy,xx=np.where(m)
        bounds.append([int(xx.min()+x0),int(yy.min()+y0),int(xx.max()+x0),int(yy.max()+y0)]);masks.append(m)
    err=[]
    for idx,ys,cols,lo,ids in [(0,UP,XS,True,range(14)),(0,UP,XS,True,range(19,29)),(0,DN,XS,False,[*range(10),*range(13,29)]),(1,TL,TX,True,[*range(7),*range(11,25)]),(1,TR,TX,False,[*range(7),*range(11,25)])]:
        for i in ids:
            q=np.flatnonzero(masks[idx][:,cols[i]])+views[idx][0]
            if len(q):err.append(abs(int(q[0] if lo else q[-1])-int(ys[i])))
    if not err or max(err)>5:raise ValueError('visible orca source landmarks differ '+str(max(err)))
    return bounds,{'visible_anchor_samples':len(err),'visible_anchor_max_px':max(err),'front_reference':'wide rounded head, flat paddle flippers cant down and back; front crop excludes adjacent dorsal-panel flippers','fin_occluded_body_edges':'author interpolation'}

def bake(rgb,pr,out):
    # Source side black/white pattern preserved including eye flank patch,
    # chin and saddle; dorsal blend excludes unobserved lower surface.
    h,w=512,1024; yy,xx=np.mgrid[:h,:w];u=xx/(w-1)*UMAX;a=yy/(h-1)*2*math.pi
    xs=SIDE0+u*SL;xd=TOP0+u*TLEN
    up,dn,tl,tr=[f(xs if i<2 else xd) for i,f in enumerate(pr)]
    sy=(up+dn)/2-(dn-up)/2*np.sin(a);dy=(tl+tr)/2+(tr-tl)/2*np.cos(a)
    def sample(x,y):return rgb[np.rint(y).astype(int).clip(0,1253),np.rint(x).astype(int).clip(0,1253)]
    s,d=sample(xs,sy),sample(xd,dy)
    blend=np.clip((np.sin(a)-.32)/.68,0,1)**2
    p=out/'orca_body.png';Image.fromarray(np.uint8(s*(1-blend[:,:,None])+d*blend[:,:,None])).save(p)
    fg=np.max(abs(rgb.astype(float)-np.array([220.,219.,219.])),2)>25
    dist,nearest=distance_transform_edt(~fg,return_indices=True)
    fin_rgb=rgb.copy();rim=(~fg)&(dist<16);fin_rgb[rim]=rgb[nearest[0][rim],nearest[1][rim]]
    f=out/'orca_fins.png';Image.fromarray(fin_rgb).resize((1024,1024),Image.Resampling.LANCZOS).save(f)
    return p,f
def bones():
    b=[('root',None,[0,0,0])]
    for i,f in enumerate([.08,.27,.46,.63,.76,.86,.92]):
        b.append((('head','body','spine_1','spine_2','peduncle','tail_base','tail')[i],i,[0,0,.5-f]))
    return b+[('pectoral_l',2,[-.05,-.055,.5-.18]),('pectoral_r',2,[.05,-.055,.5-.18]),('dorsal',3,[0,.095,.5-.45]),('fluke_l',7,[-.012,-.005,.5-.88]),('fluke_r',7,[.012,-.005,.5-.88])]
def produce(reference,out,lod):
    if sha(reference)!=PROFILE['sha']:raise ValueError('exact original mismatch')
    rgb=np.asarray(Image.open(reference));bounds,anchor=inspect(rgb);pr=profiles();bs=bones()
    bm=body(pr,lod,params,UMAX)
    def side(q):return np.array([0.,(290-q[1])/SL,.5-(q[0]-SIDE0)/SL])
    def pect(q,sign):
        u=(q[0]-TOP0)/TLEN;span=abs(q[1]-635)/TLEN
        f=float(np.clip((span-.065)/.075,0,1));x=sign*(span-.022*(1-f))
        # Broad paddle fin: inner root near lower side; strong downward
        # span cant and chord pitch independently measured from front/side.
        y=-.035-.075*f-.80*(u-.18)
        return np.array([x,y,.5-u])
    def fluke(q):return np.array([(q[1]-635)/TLEN,-.004-.013*(abs(q[1]-635)/145)**1.5,.5-(q[0]-TOP0)/TLEN])
    def f(name,o,proj,n,t,b):return (name,fin(name,o,proj,n,t,b,pr,lod,contains,axial_skin,(.045,.06)))
    fs=[f('dorsal',DORSAL,side,(1,0,0),.010,10),f('pectoral_l',PECTORAL,lambda q:pect(q,-1),(0,1,0),.012,8),f('pectoral_r',PECTORAL,lambda q:pect(q,1),(0,1,0),.012,9),f('fluke_l',FLUKE_L,fluke,(0,1,0),.009,11),f('fluke_r',FLUKE_R,fluke,(0,1,0),.009,12)]
    # Larger cetacean has slower, lower-amplitude swimming than dolphin;
    # existing native clip contract and start/stop phase remain preserved.
    clips={k:(dur*1.24,cyc,amp*.82,trn*.90,pitch*.9,loop) for k,(dur,cyc,amp,trn,pitch,loop) in CLIPS.items()}
    out.mkdir(parents=True,exist_ok=False);tex,ft=bake(rgb,pr,out)
    glb,met=export_candidate(out,tex,ft,PROFILE,bs,bm,fs,'orca',clips)
    rec={'schema':'sea-ledger-orca-producer-v1','source_sha256':sha(reference),'lod':lod,'species':'orca','asset_key':PROFILE['key'],'geometry':met,'triangles':sum(x['triangles'] for x in met.values()),'bone_count':len(bs),'clips':list(clips),'panel_bounds':bounds,'measured_anchors':anchor,'glb':glb.name,'glb_sha256':sha(glb),'texture_sha256':{'body':sha(tex),'fins':sha(ft)},'anatomical_limit':'Side and dorsal are measured, front paddle cant interpreted. Unseen ventral pattern and exact front geometry not proven. Separate closed fin parts overlap roots; not single solid. Normalized scale, not actual world size.','measured_repair':'First actual front render pectoral paddles edge-on, changed side-observed chord pitch and reduced span slope; source dorsal plan unchanged. Source background bleed reduced at projected fin edges by nearest foreground padding.','status':'REVIEW_HOLD','visual_approval':False,'native_render_verified':False,'production_activation':False}
    (out/'receipt.json').write_text(json.dumps(rec,indent=2)+'\n');return rec
if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--reference',type=Path,required=True);p.add_argument('--output',type=Path,required=True);p.add_argument('--lod',choices=('pc','mobile'),required=True)
    a=p.parse_args();print(json.dumps(produce(a.reference,a.output,a.lod)))
