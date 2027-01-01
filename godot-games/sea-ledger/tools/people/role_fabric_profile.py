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
CURRENT_ROUTE_SHA='012baa8af2b77c454ed69cc9bda1696aa74bedf5d21564f10d9acfdca8899ad1'
MATERIAL_SHA={
    'linen':{'dif': 'bb2058c56b468df15c83c0d3fb6526c4e6cb60749ba107acbe1812cd282901a7', 'nor': 'f53155d6bc387cf26301a8d5e5fbefca1e8a52b940a4b4fd5f730a8c83809373', 'rou': '2399bc169e0262f353a25582554958d74caf0b052ee9bb2b26921da13b2da59d'},
    'leather':{'dif': '3a98db98ffbd83c915bc9f5a7938c18991982e8e23226c6fb1476071df93416e', 'nor': 'd25aacda6b8f692b013a5d85fa381bbbe1c7fb5e29633722dff1545eee819b6c', 'rou': '4fa0a165648922c280c0f7b5d3f913d78eacd1f410d796be4fdd02738c71d027'},
    'satin':{'dif': 'c05b43b7373a24531334998fafcb93d0ed7751139dc15e1c398c15b7b4ed8075', 'nor': '0b3de1ee09f7e01a1adc0543bf49e271daa13f3d674d4dd83eb39036d7db606f', 'rou': '1db099ff0bab395f355e5fceb8311422445cdf8207168512885321cd874a37fa'},
    'velvet':{'dif': 'e8997dc77aa7594da2fa9557874346005ece9fff7cbd22cbe958e1537528e2fe', 'nor': '1a78f658700f062ec39cc87e4ecdbe753df052d581aaecd4489df4e3e312a816', 'rou': 'e5eb20533bc22a4b9c47072a1e6c4fc86062d83226cd5697aa25effdf0fbedb3'},
}
ROLE_PROFILES={
    'f_caftan': {'sex':'f','outfit':'caftan','body_sha':'ed31c3eed56d67137a81ccaf33b565daf9f7e933cb2cf0dffbe1e35cdccabcc3','route_sha':CURRENT_ROUTE_SHA,
        'role_sha':'ca7ec77a19c52ce5c4b80f6dea85029a766cc9466c59bd6903c5f17c5d91a81b','receipt_sha':'39c075f132db0ee00d0abff001aac68baac0736c9e1e29d7361e89a1b7748d46',
        'parts':{'sash'},'focus':'sash:satin','patches':[(284, 320, 336, 368), (340, 320, 404, 368), (368, 404, 412, 480)],'holdout':(1128, 324, 1244, 372)},
    'f_sari': {'sex':'f','outfit':'sari','body_sha':'ed31c3eed56d67137a81ccaf33b565daf9f7e933cb2cf0dffbe1e35cdccabcc3','route_sha':CURRENT_ROUTE_SHA,
        'role_sha':'04459a500850338acb0d4bd0910f9d364f24078a19b29d47feafb5393af07ce2','receipt_sha':'db20177e1091c902caceeb15d7b5f61b824c262fa64c9427d03288f32a1c6ace',
        'parts':{'shawl'},'focus':'shawl:satin','patches':[(328,225,352,270),(301,327,326,365),(248,403,276,442)],'holdout':(1180,496,1215,542)},
    'f_wife': {'sex':'f','outfit':'wife','body_sha':'ed31c3eed56d67137a81ccaf33b565daf9f7e933cb2cf0dffbe1e35cdccabcc3','route_sha':CURRENT_ROUTE_SHA,
        'role_sha':'a6a4ec321c961650dc71cf35e64776b77b231fca401a1cfa12bf98637bc2ece0','receipt_sha':'82f4ffa7a2abe5406b6d7b76b2745ebc2744ed494d9539d3eb56f39216a4c83a',
        'parts':{'apron'},'focus':'apron:linen','patches':[(224, 480, 292, 580), (312, 504, 388, 640), (236, 664, 324, 780)],'holdout':(1222, 388, 1227, 413)},
    'm_caftan': {'sex':'m','outfit':'caftan','body_sha':BODY_SHA,'route_sha':CURRENT_ROUTE_SHA,
        'role_sha':'27d4145b27ee1afd05c9c9921594377aac8378dcbcda75969276f16357760891','receipt_sha':'eda3053a9cd0fc6c6163a376c36c0a8be41f86fa7b78f2acbfa800427d042bd0',
        'parts':{'sash'},'focus':'sash:satin','patches':[(224, 336, 280, 396), (284, 336, 328, 396), (336, 336, 384, 396)],'holdout':(1148, 348, 1304, 408)},
    'm_hunter': {'sex':'m','outfit':'hunter','body_sha':BODY_SHA,'route_sha':CURRENT_ROUTE_SHA,
        'role_sha':'269fd70e8627ec5287e485e34e41cb0da805823b0b0dd6693cc863133dc696dc','receipt_sha':'757b8b5c053c0ac497100747bcf37e4721605c821e52057f6f914bf4e23a1efa',
        'parts':{'jerkin_trim'},'focus':'jerkin_trim:leather','patches':[(263, 214, 319, 320), (360, 200, 412, 304), (370, 408, 419, 473)],'holdout':(1140, 196, 1232, 332)},
    'm_merchant': {'sex':'m','outfit':'merchant','body_sha':BODY_SHA,'route_sha':CURRENT_ROUTE_SHA,
        'role_sha':'811faa472cdeb35ca71307c3668ea11c23e668cc857a9a9f22a0e916f2b2bb8c','receipt_sha':'a592f79932e6d65c3d0208d8cefa2cc454d67918c02541f18a239c38f4074171',
        'parts':{'coat_trim'},'focus':'coat_trim:velvet','patches':[(236, 204, 256, 336), (372, 220, 388, 344), (216, 512, 240, 596)],'holdout':(1124, 592, 1280, 628)},
    'm_pirate': {'sex':'m','outfit':'pirate','body_sha':BODY_SHA,'route_sha':CURRENT_ROUTE_SHA,
        'role_sha':'5c7f249f3c34dded51b0ceff84f84f6d157e96455f130e2b9bccffad2581b908','receipt_sha':'7c795e6361cdc5433b03480d1955886477652aa05f962bac5c7a39b3c1f21d38',
        'parts':{'sash'},'focus':'sash:linen','patches':[(260, 384, 304, 428), (308, 384, 364, 428), (364, 384, 408, 428)],'holdout':(1124, 380, 1280, 428)},
    'm_sailor': {'sex':'m','outfit':'sailor','body_sha':BODY_SHA,'route_sha':CURRENT_ROUTE_SHA,
        'role_sha':'020ea16d27738af230ac6a0fcfb6d447609f3da7264bab6e8541241ff6927cd5','receipt_sha':'ab62da1479d3c4cf6b42fca5a5a489c1ec1ba3f14fbcfdbffd17c66cdcb5ffce',
        'parts':{'sash'},'focus':'sash:linen','patches':[(256, 376, 304, 424), (308, 376, 356, 424), (360, 376, 412, 420)],'holdout':(1116, 376, 1272, 420)},
    'm_soldier': {'sex':'m','outfit':'soldier','body_sha':BODY_SHA,'route_sha':CURRENT_ROUTE_SHA,
        'role_sha':'5ede589af64ae84ff9cc273016991297d05365bad87954344087fd3659634c25','receipt_sha':'1ba89dfc6a3b908004ab9cd3335cf7036aacad60864228ed2943a24a55c84b7c',
        'parts':{'gambeson'},'focus':'gambeson:linen','patches':[(244, 196, 308, 340), (352, 200, 408, 332), (228, 428, 304, 528)],'holdout':(1144, 200, 1256, 332)},
    'm_voyager': {'sex':'m','outfit':'voyager','body_sha':BODY_SHA,'route_sha':CURRENT_ROUTE_SHA,
        'role_sha':'c921f4d03a1432389336d8ce56dbb1d7e5d0690c5ba8be28018f94011532840d','receipt_sha':'fc00390414ce321ca6fe552434db5f67d24ac226aa1e6334a0f3390cc97c3f9e',
        'parts':{'jerkin_trim'},'focus':'jerkin_trim:leather','patches':[(244, 224, 288, 352), (344, 210, 392, 336), (244, 420, 288, 471)],'holdout':(1140, 204, 1276, 340)},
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
def role_inputs(ref,people,out,patches=PATCHES,holdout=HOLDOUT,material='wool'):
    expected=GENERIC_WOOL_SHA if material=='wool' else MATERIAL_SHA[material]
    prefix='fab_'+material+'_'
    src=read(ref)
    if src.shape!=(1024,1536,3):raise ValueError('unknown source layout')
    if {k:sha(people/'tex'/(prefix+k+'.jpg')) for k in expected}!=expected:
        raise ValueError('unreviewed base fabric texture revision')
    base={k:read(people/'tex'/(prefix+k+'.jpg')) for k in ('dif','nor','rou')}
    dl=lum(base['dif']);size=dl.shape
    if size!=(512,512) or any(a.shape!=(512,512,3) for a in base.values()):raise ValueError('unknown base fabric texture layout')
    target=float(dl.mean()); yy,xx=np.mgrid[:512,:512]
    layers=[]
    for i,box in enumerate(patches):
        p=patch(src,box)
        if not .15<p.mean()<(.80 if material=='linen' else .6):raise ValueError('cloth patch uncertain')
        # Only source microstructure; low-frequency scene lighting removed.
        d=(p-gaussian_filter(p,2))/max(.001,p.mean())
        h,w=d.shape
        x=(xx+17*i)%(2*w);x=np.minimum(x,2*w-1-x)
        y=(yy+29*i)%(2*h);y=np.minimum(y,2*h-1-y)
        layers.append(d[y,x])
    # Blend only local high-frequency texture, with different reversible
    # mirrored phase mappings. Retain original fabric mean/runtime tint.
    weights=[.55+.15*np.sin(xx*math.pi/256)*np.cos(yy*math.pi/256),.25,.20-.15*np.sin(xx*math.pi/256)*np.cos(yy*math.pi/256)]
    detail=sum(w*a for w,a in zip(weights,layers))
    ref=patch(src,holdout);target_contrast=contrast(ref)
    measured=np.std(detail)
    # Derivation is calibrated from FRONT patches only, not held-out rear.
    calibration=float(np.median([contrast(patch(src,b)) for b in patches]))
    # Leather grain varies between panels. Match front panel mean after filtering.
    if material=="leather":
        calibration=float(np.mean([contrast(patch(src,b)) for b in patches]))
        measured=.90*np.std(detail-gaussian_filter(detail,2))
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
    save(np.repeat(dif[:,:,None],3,axis=2),out/(prefix+'dif.jpg'))
    save(n*.5+.5,out/(prefix+'nor.jpg'))
    save(rou,out/(prefix+'rou.jpg'))
    observed=contrast(lum(read(out/(prefix+'dif.jpg'))))
    old=contrast(dl)
    if abs(observed-target_contrast)>=abs(old-target_contrast):
        raise ValueError('held-out source texture statistic did not improve')
    return {'patches':patches,'held_out_patch':holdout,'front_calibration_contrast':calibration,
            'heldout_rear_highpass_contrast':target_contrast,f'generic_{material}_highpass_contrast':old,
            f'derived_{material}_highpass_contrast':observed,'metric':'standardized high-pass luminance std / mean at source pixel scale; material statistic only, not geometry or full-game visual score',
            'generic_input_sha256':{k:sha(people/'tex'/(prefix+k+'.jpg')) for k in base},
            'derived_input_sha256':{k:sha(out/(prefix+k+'.jpg')) for k in base}}
def run(people,ref,receipt,human,baker,out,role='m_farmer'):
    profile=ROLE_PROFILES.get(role)
    if not profile:raise ValueError('unreviewed role profile')
    sex,outfit=profile['sex'],profile['outfit']
    body_sha,role_sha,receipt_sha=profile['body_sha'],profile['role_sha'],profile['receipt_sha']
    material=profile['focus'].split(':')[1]
    route_sha=profile.get('route_sha',HUMAN_SHA)
    model=people/('human_'+sex+'.glb')
    if (sha(model),sha(ref),sha(receipt),sha(human),blob(baker))!=(body_sha,role_sha,receipt_sha,route_sha,BAKER_BLOB):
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
    metrics=role_inputs(ref,people,isolated/'tex',profile['patches'],profile['holdout'],material)
    # Existing maker is invoked unchanged. Only role-specific material inputs
    # are available here; unrelated parts are not new source claims.
    # The active baker samples these fabrics from an untinted weave image.
    # Supply the measured role detail, never the full figure or generic cloth.
    refs=out/'role_reference';refs.mkdir()
    weave=material in ('linen','satin','leather')
    if weave:
        source=isolated/'tex'/('fab_'+material+'_dif.jpg')
        shutil.copyfile(source,refs/(material+'_original_ref.jpg'))
    stage=out/'existing_baker_stage'
    subprocess.run([sys.executable,str(baker.resolve()),'--sex',sex,'--outfit',outfit,
                    '--people',str(isolated.resolve()),'--refs',str(refs.resolve()),
                    '--human-script',str(human.resolve()),'--output',str(stage.resolve())],check=True,timeout=120)
    result=json.loads((stage/'receipt.json').read_text())
    if result.get('source_sha256')!=body_sha or result.get('route_source_sha256')!=route_sha:
        raise ValueError('existing baker source changed')
    selected=[];target=out/'role_candidate';target.mkdir()
    for row in result.get('pieces',[]):
        if row.get('piece') not in profile['parts']:continue
        if row.get('material')!=material or row.get('status')!='READY_NATIVE_REVIEW' or row.get('overlap_conflict_pixels')!=0:
            raise ValueError('role garment not eligible; retain original')
        if row.get('material_source_sha256')!=metrics['derived_input_sha256']:
            raise ValueError('existing baker used wrong role input')
        if weave and row.get('original_reference_sha256')!=metrics['derived_input_sha256']['dif']:
            raise ValueError('active baker did not sample the measured role weave')
        for f in row['files']:
            p=stage/row['stage_path']/f['file']
            if sha(p)!=f['sha256']:raise ValueError('atlas digest mismatch')
            shutil.copyfile(p,target/f['file'])
        selected.append(row)
    if {r['piece'] for r in selected}!=profile['parts']:raise ValueError('all reviewed role garment routes required')
    report={'schema':'sea-ledger-source-role-garment-profile-v1','role':role,'body_sha256':body_sha,'body_git_blob':blob(model),
            'source_sha256':role_sha,'source_receipt_sha256':receipt_sha,'existing_baker_git_blob':BAKER_BLOB,
            'existing_route_sha256':route_sha,'existing_baker_receipt_sha256':sha(stage/'receipt.json'),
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
