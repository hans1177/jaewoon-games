#!/usr/bin/env python3
"""Exact narwhal source body/fin profile on existing cetacean loft and bake.
Single tapered helical tusk from observed side/top outline, no generic dolphin,
no invented external dorsal fin. Hidden tooth core/scale are inferred.
"""
import argparse,json,math,hashlib
from pathlib import Path
import numpy as np
from PIL import Image
import baleen_family as base
import cetacean_generator as core

def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def tusk(p,lod,params,inside,pr):
    t=p['tusk'];n,m=(64,20) if lod=='pc' else (36,12);start=.5-t['root_inset_u'];length=(t['side_base'][0]-t['side_tip'][0])/p['side_length']+t['root_inset_u'];x0=t['front_offset_u'];y0=(p['side_center']-t['side_base'][1])/p['side_length'];y1=(p['side_center']-t['side_tip'][1])/p['side_length'];pos=[];uv=[];tris=[];jo=[];we=[]
    for i,f in enumerate(np.linspace(0,1,n)):
        rad=(t['base_radius_px']*(1-f)**.84+t['tip_radius_px']*f)/p['side_length'];sx=t['side_base'][0]+(t['side_tip'][0]-t['side_base'][0])*f;sy=t['side_base'][1]+(t['side_tip'][1]-t['side_base'][1])*f
        for k in range(m):
            a=k/m*2*math.pi;groove=1+t['helix_depth_fraction']*math.cos(a-2*math.pi*t['helix_turns']*f);q=rad*groove;pos.append([x0+q*math.cos(a),y0+(y1-y0)*f+q*math.sin(a),start+length*f]);uv.append([sx/1253,(sy+q*p['side_length']*math.sin(a))/1253]);jo.append([1,0,0,0]);we.append([1.,0.,0.,0.])
    for i in range(n-1):
        for k in range(m):
            a=i*m+k;b=i*m+(k+1)%m;c=a+m;d=b+m;tris.extend(((a,c,b),(b,c,d)))
    for i in (0,n-1):
        ring=range(i*m,(i+1)*m);ci=len(pos);pos.append(np.mean([pos[k] for k in ring],axis=0));uv.append(np.mean([uv[k] for k in ring],axis=0));jo.append([1,0,0,0]);we.append([1.,0.,0.,0.]);q=list(ring)
        for a,b in zip(q,q[1:]+q[:1]):tris.append((ci,a,b) if i==0 else (ci,b,a))
    P,T,N,metrics=core.closed_metrics(pos,tris,'source single tusk');metrics['root_intersection_vertices']=int(sum(inside(q,pr) for q in P));metrics['source_tusk_length_normalized']=length;metrics['single_tusk']=True
    if metrics['root_intersection_vertices']<3:raise ValueError('source tusk root not attached')
    return P,T,N,np.asarray(uv),np.asarray(jo),np.asarray(we),metrics

def produce(ref,out,lod,profile):
    base.load_deps();p=json.loads(Path(profile).read_text())['profile'];im=Image.open(ref)
    if sha(ref)!=p['source_sha256'] or Path(ref).stat().st_size!=p['source_bytes'] or im.mode!='RGB' or im.size!=(1254,1254):raise ValueError('exact narwhal source changed')
    rgb=np.asarray(im);pr,bounds,counts,bg=base.source_edges(rgb,p);bs=base.rig(p)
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
    body=core.body(pr,lod,param,p['umax']);fins=[f('pectoral_l',p['pectoral'],lambda q:pect(q,-1),(0,1,0),p['pect_thickness'],8),f('pectoral_r',p['pectoral'],lambda q:pect(q,1),(0,1,0),p['pect_thickness'],9),f('fluke_l',p['fluke_l'],fluke,(0,1,0),p['fluke_thickness'],11),f('fluke_r',p['fluke_r'],fluke,(0,1,0),p['fluke_thickness'],12),('single_tusk',tusk(p,lod,param,inside,pr))]
    clips={k:(dur*p['motion_time'],cyc,amp*p['motion_amp'],trn*.83,pitch*.8,loop) for k,(dur,cyc,amp,trn,pitch,loop) in core.CLIPS.items()}
    out=Path(out);out.mkdir(parents=True,exist_ok=False);tex,ft=base.bake(rgb,pr,p,bg,out);glb,met=core.export_candidate(out,tex,ft,{'key':p['key']},bs,body,fins,'narwhal',clips)
    rec={'schema':'sea-ledger-narwhal-source-producer-v1','species':'narwhal','asset_key':p['key'],'lod':lod,'source_sha256':sha(ref),'source_git_blob':p['source_git_blob'],'profile_sha256':sha(Path(profile)),'panel_bounds':bounds,'visible_edge_samples':counts,'geometry':met,'triangles':sum(x['triangles'] for x in met.values()),'bone_count':len(bs),'clips':list(clips),'glb':glb.name,'glb_sha256':sha(glb),'glb_bytes':glb.stat().st_size,'texture_sha256':{'body':sha(tex),'fins':sha(ft)},'external_dorsal_fin':False,'source_limitations':p['description']+' Existing neutral dorsal control retained only for rig compatibility; no external dorsal geometry. Source underside and exact tusk core/helix depths inferred.','status':'REVIEW_HOLD','visual_approval':False,'native_render_verified':False,'production_activation':False};(out/'receipt.json').write_text(json.dumps(rec,indent=2)+'\n');return rec
if __name__=='__main__':
    a=argparse.ArgumentParser();a.add_argument('--reference',type=Path,required=True);a.add_argument('--output',type=Path,required=True);a.add_argument('--lod',choices=('pc','mobile'),required=True);a.add_argument('--profile',type=Path,required=True);q=a.parse_args();print(json.dumps(produce(q.reference,q.output,q.lod,q.profile)))
