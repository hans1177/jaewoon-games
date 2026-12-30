#!/usr/bin/env python3
"""Role-specific source fabric preparation for existing Godot outfit baker.
Exact reviewed role/body/source rows only. Reuses unchanged existing atlas,
seam, wrinkle, UV and skinning calculations; does not replace body/materials.
"""
import argparse, hashlib, json, math, shutil, subprocess, sys
from pathlib import Path
import numpy as np
from scipy.ndimage import gaussian_filter
from PIL import Image

BODY_SHA='072e0568d275b5a418134dad2644c7778e2803e86d2daa590b1bc1f1e6f33661'
ROLE_SHA='26b82de02cf71c3cea34f02773254f4571138bcd07c7002451bda003f0a72127'
RECEIPT_SHA='1d4238515f0c1ce7a486612edca033c6f0cf6ac91cc53c0fc5ec1b22307182b9'
HUMAN_SHA='39415e03b451027614459e929738d8613a67de7df67e49f03a316abb4c320db8'
BAKER_BLOB='1e2ca9903adaef09aa10d9c87adde5945d14b7b0'
PARTS={'doublet','doublet_in'}
GENERIC_WOOL_SHA={'dif':'fb0f8e880c370d1f2e08f24b0943dbc384072b8aa40dc4ea70112976ccc06766','nor':'b59e65dbbcfaf4bce2d92086de8f05f9686c6f22110a3228929035fcdf8ab603','rou':'89a675ed9a31656bf07a911872a67ebd6058c9586978cc10b5f8648be7ea75e0'}
# Measured conservative cloth-only patches in exact source. No buttons,
# face, hands, seam, belt or background. Rear patch held out from derivation.
PATCHES=[(305,210,369,290),(214,209,276,289),(215,303,271,367)]
HOLDOUT=(1263,202,1315,282)
ROLE_PROFILES={
    'm_farmer': {'sex':'m','outfit':'farmer','body_sha':BODY_SHA,'role_sha':ROLE_SHA,'receipt_sha':RECEIPT_SHA,'parts':PARTS,'focus':'doublet:wool','patches':PATCHES,'holdout':HOLDOUT},
    'f_fishwife': {'sex':'f','outfit':'fishwife','body_sha':'ed31c3eed56d67137a81ccaf33b565daf9f7e933cb2cf0dffbe1e35cdccabcc3',
        'role_sha':'ea4e4cebeab3a08a01285efd80f1d8c48a6a7f6adbe98b85f763af5034d2d8b5','receipt_sha':'545e96f678d0b6cc1f46e99b39fa49a2672947ecfd9d438b0a5e8291932810c1',
        'parts':{'shawl'},'focus':'shawl:wool','patches':[(210,178,252,220),(355,179,395,220),(292,248,335,278)],'holdout':(1185,191,1238,235)},
}
def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()
def blob(path):
    b=path.read_bytes();return hashlib.sha1(b'blob '+str(len(b)).encode()+b'\0'+b).hexdigest()
def lum(rgb):return np.asarray(rgb,dtype=float)@[.2126,.7152,.0722]
def read(path):return np.array(Image.open(path).convert('RGB'),dtype=float)/255
def patch(img,box):
    x,y,X,Y=box;return lum(img[y:Y,x:X])
def contrast(a):
    return float(np.std(a-gaussian_filter(a,2))/max(.001,float(a.mean())))
def save(a,path):
    Image.fromarray(np.uint8(np.clip(a*255,0,255)),'RGB').save(path,'JPEG',quality=94,subsampling=0)
def role_inputs(ref,people,out,patches=PATCHES,holdout=HOLDOUT):
    src=read(ref)
    if src.shape!=(1024,1536,3):raise ValueError('unknown source layout')
    if {k:sha(people/'tex'/('fab_wool_'+k+'.jpg')) for k in GENERIC_WOOL_SHA}!=GENERIC_WOOL_SHA:
        raise ValueError('unreviewed base wool texture revision')
    base={k:read(people/'tex'/('fab_wool_'+k+'.jpg')) for k in ('dif','nor','rou')}
    dl=lum(base['dif']);size=dl.shape
    if size!=(512,512) or any(a.shape!=(512,512,3) for a in base.values()):raise ValueError('unknown base wool texture layout')
    target=float(dl.mean()); yy,xx=np.mgrid[:512,:512]
    layers=[]
    for i,box in enumerate(patches):
        p=patch(src,box)
        if not .15<p.mean()<.6:raise ValueError('cloth patch uncertain')
        # Only source microstructure; low-frequency scene lighting removed.
        d=(p-gaussian_filter(p,2))/max(.001,p.mean())
        h,w=d.shape
        x=(xx+17*i)%(2*w);x=np.minimum(x,2*w-1-x)
        y=(yy+29*i)%(2*h);y=np.minimum(y,2*h-1-y)
        layers.append(d[y,x])
    # Blend only local high-frequency texture, with different reversible
    # mirrored phase mappings. Retain original wool mean/runtime tint.
    weights=[.55+.15*np.sin(xx*math.pi/256)*np.cos(yy*math.pi/256),.25,.20-.15*np.sin(xx*math.pi/256)*np.cos(yy*math.pi/256)]
    detail=sum(w*a for w,a in zip(weights,layers))
    ref=patch(src,holdout);target_contrast=contrast(ref)
    measured=np.std(detail)
    # Derivation is calibrated from FRONT patches only, not held-out rear.
    calibration=float(np.median([contrast(patch(src,b)) for b in patches]))
    detail*=calibration/max(.001,measured)
    # Keep a restrained portion of the existing physical weave; role source
    # replaces excess high-frequency contrast, never the authored palette.
    low=gaussian_filter(dl,3)-target
    dif=np.clip(target+.90*target*detail+.10*low,.12,.94)
    dgrad_y,dgrad_x=np.gradient(gaussian_filter(detail,.5))
    oldn=base['nor']*2-1
    n=np.stack([-.8*dgrad_x,.8*dgrad_y,np.ones_like(detail)],-1)
    n=.72*n+.28*oldn;n/=np.maximum(np.linalg.norm(n,axis=2,keepdims=True),1e-6)
    rou=np.clip(base['rou']+.045*detail[:,:,None],0,1)
    out.mkdir(parents=True,exist_ok=False)
    save(np.repeat(dif[:,:,None],3,axis=2),out/'fab_wool_dif.jpg')
    save(n*.5+.5,out/'fab_wool_nor.jpg')
    save(rou,out/'fab_wool_rou.jpg')
    observed=contrast(lum(read(out/'fab_wool_dif.jpg')))
    old=contrast(dl)
    if abs(observed-target_contrast)>=abs(old-target_contrast):
        raise ValueError('held-out source texture statistic did not improve')
    return {'patches':patches,'held_out_patch':holdout,'front_calibration_contrast':calibration,
            'heldout_rear_highpass_contrast':target_contrast,'generic_wool_highpass_contrast':old,
            'derived_wool_highpass_contrast':observed,'metric':'standardized high-pass luminance std / mean at source pixel scale; material statistic only, not geometry or full-game visual score',
            'generic_input_sha256':{k:sha(people/'tex'/('fab_wool_'+k+'.jpg')) for k in base},
            'derived_input_sha256':{k:sha(out/('fab_wool_'+k+'.jpg')) for k in base}}
def run(people,ref,receipt,human,baker,out,role='m_farmer'):
    profile=ROLE_PROFILES.get(role)
    if not profile:raise ValueError('unreviewed role profile')
    sex,outfit=profile['sex'],profile['outfit']
    body_sha,role_sha,receipt_sha=profile['body_sha'],profile['role_sha'],profile['receipt_sha']
    model=people/('human_'+sex+'.glb')
    if (sha(model),sha(ref),sha(receipt),sha(human),blob(baker))!=(body_sha,role_sha,receipt_sha,HUMAN_SHA,BAKER_BLOB):
        raise ValueError('unreviewed existing source/role/baker revision')
    doc=json.loads(receipt.read_text())
    if (doc.get('schema')!='sea-ledger-original-source-art-v1' or doc.get('target_asset_key')!=role
        or doc.get('source_kind')!='active_outfit_role_front_side_rear_reference'
        or doc.get('source_sha256')!=sha(ref) or doc.get('source_git_blob')!=blob(ref)
        or doc.get('source_bytes')!=ref.stat().st_size or doc.get('project_original') is not True
        or doc.get('role_identity',{}).get('runtime_glb_git_blob')!=blob(model)
        or profile['focus'] not in doc.get('role_identity',{}).get('source_focus',[])
        or doc.get('production_activation') is not False):
        raise ValueError('source receipt mismatch')
    out.mkdir(parents=True,exist_ok=False)
    isolated=out/'isolated_people';isolated.mkdir()
    shutil.copyfile(model,isolated/model.name)
    metrics=role_inputs(ref,people,isolated/'tex',profile['patches'],profile['holdout'])
    # Existing maker is invoked unchanged. Only role-specific wool materials
    # are available here; unrelated leather/linen are not new source claims.
    refs=out/'empty_generic_reference';refs.mkdir()
    stage=out/'existing_baker_stage'
    subprocess.run([sys.executable,str(baker.resolve()),'--sex',sex,'--outfit',outfit,
                    '--people',str(isolated.resolve()),'--refs',str(refs.resolve()),
                    '--human-script',str(human.resolve()),'--output',str(stage.resolve())],check=True,timeout=120)
    result=json.loads((stage/'receipt.json').read_text())
    if result.get('source_sha256')!=body_sha or result.get('route_source_sha256')!=HUMAN_SHA:
        raise ValueError('existing baker source changed')
    selected=[];target=out/'role_candidate';target.mkdir()
    for row in result.get('pieces',[]):
        if row.get('piece') not in profile['parts']:continue
        if row.get('material')!='wool' or row.get('status')!='READY_NATIVE_REVIEW' or row.get('overlap_conflict_pixels')!=0:
            raise ValueError('role garment not eligible; retain original')
        if row.get('material_source_sha256')!=metrics['derived_input_sha256']:
            raise ValueError('existing baker used wrong role input')
        for f in row['files']:
            p=stage/row['stage_path']/f['file']
            if sha(p)!=f['sha256']:raise ValueError('atlas digest mismatch')
            shutil.copyfile(p,target/f['file'])
        selected.append(row)
    if {r['piece'] for r in selected}!=profile['parts']:raise ValueError('all reviewed role garment routes required')
    report={'schema':'sea-ledger-source-role-garment-profile-v1','role':role,'body_sha256':body_sha,'body_git_blob':blob(model),
            'source_sha256':role_sha,'source_receipt_sha256':receipt_sha,'existing_baker_git_blob':BAKER_BLOB,
            'existing_route_sha256':HUMAN_SHA,'existing_baker_receipt_sha256':sha(stage/'receipt.json'),
            'role_material_metrics':metrics,'selected_parts':selected,'other_parts_not_adopted':True,
            'geometry_rig_skin_weights_uv_unchanged':sha(isolated/model.name)==body_sha,
            'native_render_verified':False,'production_activation':False,'visual_approval':False,'status':'REVIEW_HOLD'}
    (out/'role_receipt.json').write_text(json.dumps(report,indent=2)+'\n')
    return report
def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--people',type=Path,required=True);p.add_argument('--reference',type=Path,required=True)
    p.add_argument('--receipt',type=Path,required=True);p.add_argument('--human-script',type=Path,required=True)
    p.add_argument('--baker',type=Path,required=True);p.add_argument('--out',type=Path,required=True)
    p.add_argument('--role',choices=sorted(ROLE_PROFILES),default='m_farmer')
    a=p.parse_args()
    if 'godot-games' in Path(__file__).resolve().parts and a.out.resolve().is_relative_to(Path(__file__).resolve().parents[4]):
        raise SystemExit('external review directory required')
    print(json.dumps(run(a.people,a.reference,a.receipt,a.human_script,a.baker,a.out,a.role),indent=2))
if __name__=='__main__':main()
