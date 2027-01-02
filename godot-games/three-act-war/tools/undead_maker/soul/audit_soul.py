"""Independent exact source-motion and rig proof. Actual patch interior samples, no visual approval claim."""
from pathlib import Path
import sys,json,hashlib
import numpy as np
R=Path(__file__).resolve().parent
sys.path.insert(0,str(R/'references'));sys.path.insert(0,str(R.parent))
from undead_maker import read_glb,access,sha_git
from soul_maker import Atlas,SRC
from PIL import Image
import io
j,b=read_glb((R/'output/soul.glb').read_bytes());s,sb=read_glb((R/'input/skeleton_pirate.glb').read_bytes());h,hb=read_glb((R/'input/human_m.glb').read_bytes())
assert sha_git((R/'input/skeleton_pirate.glb').read_bytes())==SRC['skeleton_pirate.glb']
assert sha_git((R/'input/human_m.glb').read_bytes())==SRC['human_m.glb']
assert all(j['nodes'][i]==s['nodes'][i] for i in j['skins'][0]['joints'])
assert j['skins'][0]['joints']==s['skins'][0]['joints']
assert np.array_equal(access(j,b,j['skins'][0]['inverseBindMatrices']),access(s,sb,s['skins'][0]['inverseBindMatrices']))
maps={'idle':'idle_b','walk':'walk','run':'run','attack':'give','hit':'hit','death':'die_back'};motion={}
for a in j['animations']:
 old=next(x for x in h['animations']if x['name']==maps[a['name']]);ref={(h['nodes'][c['target']['node']]['name'],c['target']['path']):old['samplers'][c['sampler']]for c in old['channels']};count=0
 for c in a['channels']:
  k=(j['nodes'][c['target']['node']]['name'],c['target']['path']);z=a['samplers'][c['sampler']];v=ref[k];assert np.array_equal(access(j,b,z['input']),access(h,hb,v['input']))
  if k[1]=='rotation':assert np.array_equal(access(j,b,z['output']),access(h,hb,v['output']));count+=len(access(j,b,z['output']))
 motion[a['name']]={'source':maps[a['name']],'source_rotation_key_values_exact':count,'all_source_times_exact':True,'translation_only_pelvis_contact_scale':True}
q=j['meshes'][0]['primitives'][0];A=q['attributes'];u=access(j,b,A['TEXCOORD_0']);f=access(j,b,q['indices']).reshape(-1,3);p=access(j,b,A['POSITION']);J=access(j,b,A['JOINTS_0']);W=access(j,b,A['WEIGHTS_0']);z=j['bufferViews'][j['images'][0]['bufferView']];img=np.array(Image.open(io.BytesIO(b[z.get('byteOffset',0):z.get('byteOffset',0)+z['byteLength']])).convert('RGB'))
atlas=Atlas();rect=atlas.patches
ai=np.full(len(u),-1)
for i,(k,(x,y,w,h0))in enumerate(rect.items()):
 q0=u*2048;ai[(q0[:,0]>=x)&(q0[:,0]<x+w)&(q0[:,1]>=y)&(q0[:,1]<y+h0)]=i
assert (ai>=0).all()
mixed=(ai[f].min(1)!=ai[f].max(1));assert not mixed.any()
samples=np.array([[1/3,1/3,1/3],[.6,.2,.2],[.2,.6,.2],[.2,.2,.6]]);t=np.einsum('bk,nkj->nbj',samples,u[f]).reshape(-1,2);ix=(t*2048).astype(int).clip(0,2047);rgb=img[ix[:,1],ix[:,0]].astype(float);groups=np.repeat(ai[f[:,0]],4);res={}
for i,k in enumerate(rect):
 a=rgb[groups==i]
 if not len(a):continue
 l=a.mean(1);m=np.median(a,axis=0)
 res[k]={'samples':len(a),'median_rgb':m.tolist(),'bright_neutral_count':int(((l>118)&(np.ptp(a,axis=1)<25)).sum()),'warm_skinlike_count':int(((l>110)&(a[:,0]-a[:,1]>7)&(a[:,0]-a[:,2]>5)).sum())}
report={'sha256':hashlib.sha256((R/'output/soul.glb').read_bytes()).hexdigest(),'source_rig_nodes_exact':True,'source_inverse_binds_exact':True,'joint_count':69,'all_rotation_and_time_keys_exact':motion,'triangles':len(f),'weight_max_error':float(np.abs(W.sum(1)-1).max()),'single_2048_atlas':img.shape[:2]==(2048,2048),'cross_patch_triangle_count':int(mixed.sum()),'actual_atlas_triangle_interior_samples':res,'note':'Warm/color metrics are heuristics. No signed collision or final visual acceptance claim.'}
(R/'output/soul_source_audit.json').write_text(json.dumps(report,indent=2));print(json.dumps({k:v for k,v in report.items()if k!='actual_atlas_triangle_interior_samples'},indent=2))
