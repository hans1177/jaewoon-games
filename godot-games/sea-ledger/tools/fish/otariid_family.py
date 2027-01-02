#!/usr/bin/env python3
"""Source-bound otariid candidate: observed paired flippers and external ears.
The preserved swimming side/dorsal supplement is creative art, not a scan.
No phocid locomotion or land gait is inferred from it.
"""
import argparse,hashlib,json,math
from pathlib import Path
import numpy as np
from PIL import Image
import cetacean_generator as core
import baleen_family as base
def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
CLIPS={"Idle":(3.,1,.025,True),"Idle_Look":(2.8,1,.075,True),"Swim_Slow":(1.8,1,.38,True),"Swim_Fast":(.86,2,.55,True),"Swim_Start":(1.8,1,.38,False),"Swim_Stop":(1.8,1,.38,False),"Turn_L":(1.8,1,.30,False),"Turn_R":(1.8,1,.30,False),"Feed":(2.,1,.09,True),"Alert":(.9,1,.17,False),"Flee_Start":(.8,1,.55,False),"Surface":(1.8,1,.25,False),"Dive":(1.8,1,.25,False)}
def motion(g,bones,clips):
    for name,(dur,cycles,amp,loop) in clips.items():
        tt=np.linspace(0,dur,int(dur*30)+1,dtype=np.float32);ti=g.acc(tt,"SCALAR",5126,mm=True);an={"name":name,"samplers":[],"channels":[]}
        for i,(bone,pa,_) in enumerate(bones):
            arr=[]
            for t in tt:
                z=float(t/dur);sm=z*z*(3-2*z);env=sm if name=="Swim_Start" else 1-sm if name=="Swim_Stop" else 1. if loop else math.sin(math.pi*z)**2
                w=2*math.pi*cycles*z;turn=.15 if name=="Turn_L" else -.15 if name=="Turn_R" else 0
                if bone.startswith("fore_"):
                    sign=-1 if bone.endswith("_l") else 1
                    # Sea lion fore-flipper power stroke; hind flippers steer.
                    rot=core.quat_mul(core.quat_axis(sign*amp*.9*math.sin(w)*env,2),core.quat_axis(sign*amp*.55*(1-math.cos(w))*env,1))
                elif bone.startswith("hind_") and i>=10:
                    sign=-1 if bone.endswith("_l") else 1
                    rot=core.quat_mul(core.quat_axis((amp*.11*math.sin(w-.6)+turn)*env,1),core.quat_axis(sign*amp*.06*math.sin(w)*env,2))
                elif 1<=i<=7:
                    f=(i-1)/6
                    rot=core.quat_mul(core.quat_axis((turn*f+amp*.10*f*math.sin(w-f))*env,1),core.quat_axis(amp*.12*(1-f)*math.sin(w)*env,0))
                else:rot=core.quat_axis(0.,0)
                arr.append(rot)
            ai=g.acc(np.asarray(arr,dtype="<f4"),"VEC4",5126);an["samplers"].append({"input":ti,"output":ai,"interpolation":"LINEAR"});an["channels"].append({"sampler":len(an["samplers"])-1,"target":{"node":i+1,"path":"rotation"}})
        g.j["animations"].append(an)
class OtariidGLB(core.GLB):
    def save(self,path):
        self.j["asset"]["generator"]="Sea Ledger independent source-bound otariid"
        self.j["meshes"][0]["name"]="sea lion body, four flippers and paired external ears"
        super().save(path)
def produce(ref,out,lod,profile):
    base.load_deps();p=json.loads(Path(profile).read_text())['profile'];im=Image.open(ref)
    if sha(ref)!=p['source_sha256'] or Path(ref).stat().st_size!=p['source_bytes'] or im.mode!='RGB' or im.size!=(1254,1254):raise ValueError('exact sea lion supplement changed')
    rgb=np.asarray(im);pr,bounds,counts,bg=base.source_edges(rgb,p)
    def param(u,pr):return base.params(u,pr,p)
    def inside(q,pr):
        u=.5-q[2]
        if not 0<=u<=p['umax']:return False
        yc,yr,xr=param(u,pr);return (q[0]/xr)**2+((q[1]-yc)/yr)**2<1.01
    bones=[("root",None,[0,0,0])]
    for i,f in enumerate(core.AXIAL):bones.append((("head","body","spine_1","spine_2","pelvis","hind_base","hind_tip")[i],i,[0,0,.5-f]))
    bones += [(n,pa,[sgn*d['root_span'],d['root_y'],.5-d['root_u']]) for n,d,pa,sgn in [('fore_l',p['fore'],2,-1),('fore_r',p['fore'],2,1),('hind_l',p['hind'],6,-1),('hind_r',p['hind'],6,1)]]
    body=core.body(pr,lod,param,p['umax']);fins=[]
    for i,(name,d,sign,bone) in enumerate([('fore_l',p['fore'],-1,8),('fore_r',p['fore'],1,9),('hind_l',p['hind'],-1,10),('hind_r',p['hind'],1,11),('ear_l',p['ear'],-1,1),('ear_r',p['ear'],1,1)]):
        points=d['left'] if sign<0 else d['right']
        def project(q):
            u=(q[0]-p['top0'])/p['top_length'];span=abs(q[1]-p['top_center'])/p['top_length'];f=float(np.clip((span-d['root_span'])/(d['tip_span']-d['root_span']),0,1));x=sign*max(0.,span-d['inset']*(1-f));y=d['root_y']+(d['tip_y']-d['root_y'])*f
            return np.array([x,y,.5-u])
        m=core.fin(name,points,project,(0,1,0),d['thickness'],bone,pr,lod,inside,core.axial_skin,(d['root_span'],.05));fins.append((name,m))
    out=Path(out);out.mkdir(parents=True,exist_ok=False);tex,ft=base.bake(rgb,pr,p,bg,out)
    old_motion,old_glb=core.motion,core.GLB;core.motion=motion;core.GLB=OtariidGLB
    try:glb,met=core.export_candidate(out,tex,ft,{'key':p['key']},bones,body,fins,'sea_lion',CLIPS)
    finally:core.motion,core.GLB=old_motion,old_glb
    rec={'schema':'sea-ledger-otariid-family-producer-v1','species':'sea_lion','asset_key':p['key'],'lod':lod,'source_sha256':sha(ref),'source_git_blob':p['source_git_blob'],'profile_sha256':sha(profile),'panel_bounds':bounds,'visible_edge_samples':counts,'geometry':met,'triangles':sum(x['triangles'] for x in met.values()),'bone_count':len(bones),'clips':list(CLIPS),'glb':glb.name,'glb_sha256':sha(glb),'glb_bytes':glb.stat().st_size,'texture_sha256':{'body':sha(tex),'fins':sha(ft)},'paired_fore_flippers':2,'paired_hind_flippers':2,'paired_external_ears':2,'external_dorsal_fin':False,'motion_family':'fore_flipper_propulsion','source_limitations':p['description'],'status':'REVIEW_HOLD','visual_approval':False,'native_render_verified':False,'production_activation':False};(out/'receipt.json').write_text(json.dumps(rec,indent=2)+'\n');return rec
if __name__=='__main__':
    a=argparse.ArgumentParser();a.add_argument('--reference',type=Path,required=True);a.add_argument('--output',type=Path,required=True);a.add_argument('--lod',choices=('pc','mobile'),required=True);a.add_argument('--profile',type=Path,required=True);q=a.parse_args();print(json.dumps(produce(q.reference,q.output,q.lod,q.profile)))
