#!/usr/bin/env python3
"""Exact sperm whale source with observed open lower jaw as distinct geometry.
Existing cetacean loft/fin/bake/motion reused; measured bounded closing angle
from known source silhouette, no fabricated individual teeth or oral internals.
"""
import argparse,json,math,hashlib
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.interpolate import PchipInterpolator
import baleen_family as base
import cetacean_generator as core

def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def edges(rgb,p):
    pr,bounds,counts,bg=base.source_edges(rgb,p)
    # Source first visible dark-run lower boundary excludes the separated jaw.
    # At x180..249 overlapping/touching lips obscure the split; bounded explicit
    # interpolation to the observed joined body is source-informed not a scan.
    x=pr[1].x;anchors={float(q):float(pr[1](q)) for q in x}
    anchors.update({float(q):float(y) for q,y in p['upper_jaw_lower_edge']});xs=sorted(anchors);pr[1]=PchipInterpolator(xs,[anchors[x] for x in xs]);return pr,bounds,counts,bg

def lower_jaw(p,lod,param,inside,pr):
    j=p['jaw'];a=np.asarray(j['side_stations'],float);f=[PchipInterpolator(a[:,0],a[:,i]) for i in (1,2,3)];x0,x1=a[0,0],a[-1,0];n,m=(48,24) if lod=='pc' else (28,14);origin=np.array([0.,(p['side_center']-j['pivot'][1])/p['side_length'],.5-(j['pivot'][0]-p['side0'])/p['side_length']]);pos=[];uv=[];tris=[];jo=[];we=[]
    def center(x):return (p['side_center']-(f[0](x)+f[1](x))/2)/p['side_length']
    def top(x):return np.array([0.,(p['side_center']-f[0](x))/p['side_length'],.5-(x-p['side0'])/p['side_length']])
    for i,x in enumerate(np.linspace(x0,x1,n)):
        c=center(x);dy=(f[1](x)-f[0](x))/2/p['side_length'];dx=f[2](x)/p['top_length'];z=.5-(x-p['side0'])/p['side_length']
        for k in range(m):
            a0=k/m*2*math.pi;py=c+dy*math.sin(a0);pos.append([dx*math.cos(a0),py,z]);uv.append([x/1253,(p['side_center']-py*p['side_length'])/1253]);jo.append([13,0,0,0]);we.append([1.,0.,0.,0.])
    for i in range(n-1):
        for k in range(m):
            a0=i*m+k;b=i*m+(k+1)%m;c=a0+m;d=b+m;tris.extend(((a0,c,b),(b,c,d)))
    for i in (0,n-1):
        ring=list(range(i*m,(i+1)*m));cap=len(pos);pos.append(np.mean([pos[k] for k in ring],axis=0));uv.append(np.mean([uv[k] for k in ring],axis=0));jo.append([13,0,0,0]);we.append([1.,0.,0.,0.])
        for a0,b in zip(ring,ring[1:]+ring[:1]):tris.append((cap,a0,b) if i==0 else (cap,b,a0))
    P,T,N,metrics=core.closed_metrics(pos,tris,'observed lower jaw');metrics['root_intersection_vertices']=int(sum(inside(q,pr) for q in P));metrics['articulated_lower_jaw']=True
    if metrics['root_intersection_vertices']<3:raise ValueError('source jaw root not attached')
    def gap(angle,x):
        q=top(x)-origin;c,s=math.cos(-angle),math.sin(-angle);m0=np.array([q[0],c*q[1]-s*q[2],s*q[1]+c*q[2]])+origin;u=.5-m0[2];yc,yr,_=param(u,pr);return float(yc-yr-m0[1])
    xs=j['forward_clearance_samples'];rest=[gap(0,x) for x in xs];lo,hi=0.,j['maximum_close_radians']
    if min(rest)<=j['min_normalized_clearance']:raise ValueError('source open mouth gap not proven')
    for _ in range(35):
        mid=(lo+hi)*.5
        if min(gap(mid,x) for x in xs)>=j['min_normalized_clearance']:lo=mid
        else:hi=mid
    closed=[gap(lo,x) for x in xs]
    if lo<.025 or min(closed)>min(rest)*.30:raise ValueError('source-informed jaw closing ineffective')
    metrics['source_open_close']={'pivot_source_xy':j['pivot'],'sample_source_x':xs,'rest_clearance_normalized':rest,'closed_clearance_normalized':closed,'close_angle_radians':lo,'observed_open_pose':True,'closed_pose_inferred_limited':True,'individual_teeth_geometry':False,'oral_interior_unobserved':True}
    return (P,T,N,np.asarray(uv),np.asarray(jo),np.asarray(we),metrics),origin,lo

def produce(ref,out,lod,profile):
    base.load_deps();p=json.loads(Path(profile).read_text())['profile'];im=Image.open(ref)
    if sha(ref)!=p['source_sha256'] or Path(ref).stat().st_size!=p['source_bytes'] or im.mode!='RGB' or im.size!=(1254,1254):raise ValueError('exact sperm-whale source changed')
    rgb=np.asarray(im);pr,bounds,counts,bg=edges(rgb,p);bs=base.rig(p)
    def param(u,pr):return base.params(u,pr,p)
    def inside(q,pr):
        u=.5-q[2]
        if not 0<=u<=p['umax']:return False
        yc,yr,xr=param(u,pr);return (q[0]/xr)**2+((q[1]-yc)/yr)**2<1.01
    def pect(q,sign):
        u=(q[0]-p['top0'])/p['top_length'];span=abs(q[1]-p['top_center'])/p['top_length'];f=float(np.clip((span-p['pect_span_root'])/(p['pect_span_tip']-p['pect_span_root']),0,1));x=sign*max(0.,span-p['pect_root_inset']*(1-f));y=p['pect_root_y']+(p['pect_tip_y']-p['pect_root_y'])*f-p['pect_pitch']*(u-p['pect_root_u']);return np.array([x,y,.5-u])
    def fluke(q):
        u=(q[0]-p['top0'])/p['top_length'];span=(q[1]-p['top_center'])/p['top_length'];yc,_,_=param(min(u,p['umax']),pr);return np.array([span,yc-p['fluke_cant']*min(1,abs(span)/.15),.5-u])
    def f(name,o,proj,n,t,b):return name,core.fin(name,o,proj,n,t,b,pr,lod,inside,core.axial_skin,(p['pect_span_root'],.055))
    body=core.body(pr,lod,param,p['umax']);jaw,origin,angle=lower_jaw(p,lod,param,inside,pr);bs.append(('jaw',1,origin.tolist()))
    fins=[f('pectoral_l',p['pectoral'],lambda q:pect(q,-1),(0,1,0),p['pect_thickness'],8),f('pectoral_r',p['pectoral'],lambda q:pect(q,1),(0,1,0),p['pect_thickness'],9),f('fluke_l',p['fluke_l'],fluke,(0,1,0),p['fluke_thickness'],11),f('fluke_r',p['fluke_r'],fluke,(0,1,0),p['fluke_thickness'],12),('lower_jaw',jaw)]
    clips={k:(dur*p['motion_time'],cyc,amp*p['motion_amp'],trn*.83,pitch*.8,loop) for k,(dur,cyc,amp,trn,pitch,loop) in core.CLIPS.items()};old_motion=core.motion
    def jaw_motion(g,bones,clips):
        # Preserve actual existing cetacean animation channels for first 13 bones.
        # Append independently bounded lower jaw relative-to-head channel only.
        old_motion(g,bones[:-1],clips)
        for an in g.j['animations']:
            dur=clips[an['name']][0];tt=np.linspace(0,dur,int(dur*30)+1,dtype=np.float32);arr=[]
            for t in tt:
                u=float(t/dur);a=-angle*.5*(1-math.cos(2*math.pi*u)) if an['name']=='Feed' else 0.
                arr.append(core.quat_axis(a,0))
            ti=an['samplers'][0]['input'];ai=g.acc(np.asarray(arr,dtype='<f4'),'VEC4',5126);an['samplers'].append({'input':ti,'output':ai,'interpolation':'LINEAR'});an['channels'].append({'sampler':len(an['samplers'])-1,'target':{'node':14,'path':'rotation'}})
    out=Path(out);out.mkdir(parents=True,exist_ok=False);tex,ft=base.bake(rgb,pr,p,bg,out)
    core.motion=jaw_motion
    try:glb,met=core.export_candidate(out,tex,ft,{'key':p['key']},bs,body,fins,'sperm_whale',clips)
    finally:core.motion=old_motion
    rec={'schema':'sea-ledger-sperm-whale-source-producer-v1','species':'sperm_whale','asset_key':p['key'],'lod':lod,'source_sha256':sha(ref),'source_git_blob':p['source_git_blob'],'profile_sha256':sha(Path(profile)),'panel_bounds':bounds,'visible_edge_samples':counts,'geometry':met,'triangles':sum(x['triangles'] for x in met.values()),'bone_count':len(bs),'clips':list(clips),'glb':glb.name,'glb_sha256':sha(glb),'glb_bytes':glb.stat().st_size,'texture_sha256':{'body':sha(tex),'fins':sha(ft)},'external_dorsal_fin':False,'jaw_control':{'bone':'jaw','feed_close_angle_radians':angle,'source_open_pose':True,'closed_pose_inferred':True},'source_limitations':p['description'],'status':'REVIEW_HOLD','visual_approval':False,'native_render_verified':False,'production_activation':False};(out/'receipt.json').write_text(json.dumps(rec,indent=2)+'\n');return rec
if __name__=='__main__':
    a=argparse.ArgumentParser();a.add_argument('--reference',type=Path,required=True);a.add_argument('--output',type=Path,required=True);a.add_argument('--lod',choices=('pc','mobile'),required=True);a.add_argument('--profile',type=Path,required=True);q=a.parse_args();print(json.dumps(produce(q.reference,q.output,q.lod,q.profile)))
