#!/usr/bin/env python3
"""Data-pinned compatible baleen-whale profiles using existing cetacean loft,
fin, skin, motion and GLB exporter. Not a new queue or generic proxy."""
import argparse,hashlib,json,math
from pathlib import Path
def load_deps():
    global np,Image,PchipInterpolator,distance_transform_edt,core
    import numpy as np
    from PIL import Image
    from scipy.interpolate import PchipInterpolator
    from scipy.ndimage import distance_transform_edt
    import cetacean_generator as core
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def source_edges(rgb,p):
    bg=np.median(rgb[:8,:8].reshape(-1,3),0);masks=[];bounds=[]
    for y0,y1 in p['views']:
        m=np.max(abs(rgb[y0:y1].astype(float)-bg),2)>25; yy,xx=np.nonzero(m);b=[int(xx.min()),int(yy.min()+y0),int(xx.max()),int(yy.max()+y0)]
        bounds.append(b);masks.append(m)
    if bounds!=p['bounds']:raise ValueError('exact source panel drift')
    def edge(which,upper,occlusion,end_override=None):
        start=p['side0'] if which==0 else p['top0'];length=p['side_length'] if which==0 else p['top_length'];end=start+p['umax']*length
        xs=[];ys=[];y0=p['views'][which][0]
        for x in range(int(start),int(math.floor(end))+1):
            if any(lo<=x<=hi for lo,hi in occlusion):continue
            q=np.flatnonzero(masks[which][:,x])
            if len(q):xs.append(x);ys.append(int((q[0] if upper else q[-1])+y0))
        if len(xs)<100:raise ValueError('insufficient visible body edge')
        if end_override is not None:xs.append(end);ys.append(end_override)
        elif xs[-1]<end:
            xs.append(end);ys.append(ys[-1])
        if xs[0]>start:xs.insert(0,start);ys.insert(0,ys[0])
        return PchipInterpolator(xs,ys),len(xs)
    pairs=[edge(0,True,p['side_upper_occlusion']),edge(0,False,p['side_lower_occlusion']),edge(1,True,p['top_occlusion'],p['top_end'][0]),edge(1,False,p['top_occlusion'],p['top_end'][1])]
    return [x[0] for x in pairs],bounds,[x[1] for x in pairs],bg
def values(u,pr,p):
    return tuple(f(p['side0']+u*p['side_length'] if i<2 else p['top0']+u*p['top_length']) for i,f in enumerate(pr))
def params(u,pr,p):
    up,dn,tl,tr=values(u,pr,p)
    return (p['side_center']-(up+dn)/2)/p['side_length'],max(.0007,(dn-up)/2/p['side_length']),max(.0007,(tr-tl)/2/p['top_length'])
def rig(p):
    bones=[('root',None,[0,0,0])]
    for i,f in enumerate([.08,.27,.46,.63,.76,.86,.92]):
        bones.append((('head','body','spine_1','spine_2','peduncle','tail_base','tail')[i],i,[0,0,.5-f]))
    u=p['pect_root_u'];return bones+[('pectoral_l',2,[-p['pect_span_root'],p['pect_root_y'],.5-u]),('pectoral_r',2,[p['pect_span_root'],p['pect_root_y'],.5-u]),('dorsal',4,[0,.04,.5-.7]),('fluke_l',7,[-.01,0,.5-.88]),('fluke_r',7,[.01,0,.5-.88])]
def bake(rgb,pr,p,bg,out):
    h,w=512,1024;yy,xx=np.mgrid[:h,:w];u=xx/(w-1)*p['umax'];a=yy/(h-1)*2*math.pi
    xs=p['side0']+u*p['side_length'];xd=p['top0']+u*p['top_length'];up,dn,tl,tr=[f(xs if i<2 else xd) for i,f in enumerate(pr)]
    sy=(up+dn)/2-(dn-up)/2*np.sin(a);dy=(tl+tr)/2+(tr-tl)/2*np.cos(a)
    def sample(x,y):return rgb[np.rint(y).astype(int).clip(0,1253),np.rint(x).astype(int).clip(0,1253)]
    s,d=sample(xs,sy),sample(xd,dy);blend=np.clip((np.sin(a)-.32)/.68,0,1)**2
    body=out/'baleen_body.png';Image.fromarray(np.uint8(s*(1-blend[:,:,None])+d*blend[:,:,None])).save(body)
    fg=np.max(abs(rgb.astype(float)-bg),2)>25;dist,nearest=distance_transform_edt(~fg,return_indices=True);f=rgb.copy();rim=(~fg)&(dist<18);f[rim]=rgb[nearest[0][rim],nearest[1][rim]]
    fins=out/'baleen_fins.png';Image.fromarray(f).resize((1024,1024),Image.Resampling.LANCZOS).save(fins);return body,fins
def produce(reference,out,species,lod,profiles):
    load_deps()
    data=json.loads(Path(profiles).read_text())
    if data.get('schema')!='sea-ledger-baleen-family-profiles-v1':raise ValueError('profile schema')
    p=data['profiles'][species]
    if sha(reference)!=p['source_sha256'] or reference.stat().st_size!=p['source_bytes']:raise ValueError('exact source mismatch')
    im=Image.open(reference)
    if im.mode!='RGB' or im.size!=(1254,1254):raise ValueError('source format')
    rgb=np.asarray(im);pr,bounds,counts,bg=source_edges(rgb,p);bs=rig(p)
    def param(u,pr):return params(u,pr,p)
    def inside(q,pr):
        u=.5-q[2]
        if not 0<=u<=p['umax']:return False
        yc,yr,xr=param(u,pr);return (q[0]/xr)**2+((q[1]-yc)/yr)**2<1.01
    def side(q):return np.array([0.,(p['side_center']-q[1])/p['side_length'],.5-(q[0]-p['side0'])/p['side_length']])
    def pect(q,sign):
        u=(q[0]-p['top0'])/p['top_length'];span=abs(q[1]-p['top_center'])/p['top_length'];f=float(np.clip((span-p['pect_span_root'])/(p['pect_span_tip']-p['pect_span_root']),0,1));x=sign*max(0.,span-p.get('pect_root_inset',0.)*(1-f))
        y=p['pect_root_y']+(p['pect_tip_y']-p['pect_root_y'])*f-p['pect_pitch']*(u-p['pect_root_u'])
        return np.array([x,y,.5-u])
    def fluke(q):
        u=(q[0]-p['top0'])/p['top_length'];span=(q[1]-p['top_center'])/p['top_length'];yc,_,_=param(min(u,p['umax']),pr)
        return np.array([span,yc-p['fluke_cant']*min(1,abs(span)/.15),.5-u])
    def f(name,o,proj,n,t,b):return name,core.fin(name,o,proj,n,t,b,pr,lod,inside,core.axial_skin,(p['pect_span_root'],.055))
    body=core.body(pr,lod,param,p['umax'])
    fins=[f('dorsal',p['dorsal'],side,(1,0,0),p['dorsal_thickness'],10),f('pectoral_l',p['pectoral'],lambda q:pect(q,-1),(0,1,0),p['pect_thickness'],8),f('pectoral_r',p['pectoral'],lambda q:pect(q,1),(0,1,0),p['pect_thickness'],9),f('fluke_l',p['fluke_l'],fluke,(0,1,0),p['fluke_thickness'],11),f('fluke_r',p['fluke_r'],fluke,(0,1,0),p['fluke_thickness'],12)]
    clips={k:(dur*p['motion_time'],cyc,amp*p['motion_amp'],trn*.83,pitch*.8,loop) for k,(dur,cyc,amp,trn,pitch,loop) in core.CLIPS.items()}
    out.mkdir(parents=True,exist_ok=False);tex,ft=bake(rgb,pr,p,bg,out);mp={'key':p.get('model_key',p['key'])}
    glb,met=core.export_candidate(out,tex,ft,mp,bs,body,fins,species,clips)
    rec={'schema':'sea-ledger-baleen-family-producer-v1','species':species,'asset_key':p.get('model_key',p['key']),'canonical_card':p['key'],'lod':lod,'source_sha256':sha(reference),'source_git_blob':p['source_git_blob'],'profile_sha256':sha(Path(profiles)),'panel_bounds':bounds,'visible_edge_samples':counts,'geometry':met,'triangles':sum(x['triangles'] for x in met.values()),'bone_count':len(bs),'clips':list(clips),'glb':glb.name,'glb_sha256':sha(glb),'glb_bytes':glb.stat().st_size,'texture_sha256':{'body':sha(tex),'fins':sha(ft)},'source_limitations':['OCCLUDED_BODY_EDGE_INTERPOLATION','CREATIVE_REFERENCE_NOT_PHYSICAL_SCAN','VENTRAL_UNOBSERVED','FRONT_PROPORTION_REQUIRES_INDEPENDENT_RENDER','NORMALIZED_SCALE_NOT_WORLD_SIZE','FIN_THICKNESS_INFERRED','FINE_HEAD_TUBERCLE_GEOMETRY_NOT_VERIFIED'],'description':p['description'],'status':'REVIEW_HOLD','visual_approval':False,'native_render_verified':False,'production_activation':False}
    (out/'receipt.json').write_text(json.dumps(rec,indent=2)+'\n');return rec
if __name__=='__main__':
    a=argparse.ArgumentParser();a.add_argument('--reference',type=Path,required=True);a.add_argument('--output',type=Path,required=True);a.add_argument('--species',required=True);a.add_argument('--lod',choices=('pc','mobile'),required=True);a.add_argument('--profiles',type=Path,default=Path(__file__).with_name('baleen_family_profiles.json'));q=a.parse_args();print(json.dumps(produce(q.reference,q.output,q.species,q.lod,q.profiles)))
