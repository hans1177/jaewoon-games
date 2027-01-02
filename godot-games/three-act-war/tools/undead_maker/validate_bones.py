"""Read-only exact source binding/curve validation; no visual approval inferred."""
from undead_maker import *
from collections import Counter
root=ROOT; inp=root/'input'; out=root/'output'
base,bb=read_glb(exact(inp/'skeleton_pirate.glb')); src,sb=read_glb(exact(inp/'human_m.glb')); t,tb=read_glb((out/'bones.glb').read_bytes())
bn=[base['nodes'][i]['name'] for i in base['skins'][0]['joints']];tn=[t['nodes'][i]['name'] for i in t['skins'][0]['joints']]
assert bn==tn and len(tn)==69
assert all(base['nodes'][i]==t['nodes'][i] for i in base['skins'][0]['joints'])
assert np.array_equal(access(base,bb,base['skins'][0]['inverseBindMatrices']),access(t,tb,t['skins'][0]['inverseBindMatrices']))
def channels(j,b,anim):
 return {(j['nodes'][c['target']['node']]['name'],c['target']['path']):(access(j,b,anim['samplers'][c['sampler']]['input']),access(j,b,anim['samplers'][c['sampler']]['output']),anim['samplers'][c['sampler']].get('interpolation','LINEAR')) for c in anim['channels']}
mapping={'idle':'idle_blade','walk':'walk_blade','run':'run_blade','attack':'slash1'}
clips={}
for a in t['animations']:
 original=next(x for x in src['animations'] if x['name']==mapping[a['name']]);sc=channels(src,sb,original);tc=channels(t,tb,a)
 assert set(sc)==set(tc)
 r=0;trans=0
 for k,(st,sv,si) in sc.items():
  tt,tv,ti=tc[k]; assert np.array_equal(st,tt) and si==ti
  if k[1]=='rotation':assert np.array_equal(sv,tv);r+=len(st)
  else:
   assert k==('pelvis','translation'); trans+=len(st)
 clips[a['name']]={'source':original['name'],'rotation_keys_exact':r,'pelvis_translation_keys_adjusted':trans}
p=t['meshes'][0]['primitives'][0];a=p['attributes'];pos=access(t,tb,a['POSITION']);idx=access(t,tb,p['indices']).reshape(-1,3);w=access(t,tb,a['WEIGHTS_0']);j=access(t,tb,a['JOINTS_0']);uv=access(t,tb,a['TEXCOORD_0'])
assert len(idx)<=15000 and idx.max()<len(pos) and j.max()<69 and j.min()>=0 and np.isfinite(pos).all() and np.isfinite(w).all() and np.max(abs(w.sum(1)-1))<1e-6 and w.min()>=0 and uv.min()>=0 and uv.max()<=1
areas=np.linalg.norm(np.cross(pos[idx[:,1]]-pos[idx[:,0]],pos[idx[:,2]]-pos[idx[:,0]]),axis=1);assert (areas>1e-10).all()
normal=access(t,tb,a['NORMAL']);normal_length=np.linalg.norm(normal,axis=1);assert np.isfinite(normal).all() and normal_length.min()>.99 and normal_length.max()<1.01
assert len(t['images'])==len(t['materials'])==len(t['textures'])==1
view=t['bufferViews'][t['images'][0]['bufferView']];img=Image.open(io.BytesIO(tb[view['byteOffset']:view['byteOffset']+view['byteLength']]));assert img.size==(2048,2048)
r={'pass':True,'source_normal_all_finite':True,'source_normal_length_min_max':[float(normal_length.min()),float(normal_length.max())],'triangle_double_area_min':float(areas.min()),'source_joint_names_and_transforms_exact':69,'inverse_bind_matrices_exact':69,'clips':clips,'triangle_count':len(idx),'texture':img.size,'materials':len(t['materials']),'weight_sum_max_error':float(np.max(abs(w.sum(1)-1))),'sha256':hashlib.sha256((out/'bones.glb').read_bytes()).hexdigest()}
(out/'bones_exact_verification.json').write_text(json.dumps(r,indent=2));print(json.dumps(r,indent=2))
