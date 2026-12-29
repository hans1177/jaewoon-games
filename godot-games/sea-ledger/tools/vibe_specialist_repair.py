#!/usr/bin/env python3
"""Optional exact, one-attempt marine specialist repair adapter.

The common Vibe history still owns scheduling, verification and activation.
This standalone adapter accepts only the pinned measured manta failure and
original recipe/source identities. It does not approve visuals or write live
game assets, and it never retries an unknown or unchanged failure.
"""
import argparse,hashlib,json,re,struct,subprocess,sys
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import binary_closing,label

SCHEMA='sea-ledger-vibe-specialist-repair-v1'
REASON='MANTA_SOURCE_MASK_GAP_BRIDGE'
SOURCE='0bda211125c75e19a3407dab9b2992a10da4b9c97033353838be829174f07667'
EVIDENCE='603e71f26d9bd0c940768e882584d78fa1dfdeed59b00af8f3bd3cc078802795'
RECIPE={
 'manta_profile.py':'892df13705f69b6854def325404ce9ca7682012501bd37763ae9e6b033fb32dc',
 'manta_motion_probe.gd':'33a715a3fad3b0e46fb90b04ad0a2b1cf4c29e615ac0e0adf9993fb7bc99c1cc',
 'fish_gltf.py':'48709842053b104899c5f29ad1f6e96b96237e7eb85f50d70e9d36689b28715c',
 'swim_motion.py':'13d05dbeaefaffe1b84503058838a019cd6b0ffd5427c5ee4bf6b799d9e36a77',
 'flat_ray_generator.py':'ea9fdce272f4400811bed6236a1b0c7255df54d3160755d89495db9f3850313f',
 'cetacean_generator.py':'ed6c1e88347df96b2b224e4ebfc2122ae11e04d5cc0e64e2d5c3fde930541e87'}
# Limits for this exact measured recipe and normalized geometry, not a global
# visual quality bar and not a physical-device performance certification.
BUDGETS={'pc':(18000,2500000),'mobile':(7100,2100000)}
CLIPS={'Idle','Idle_Look','Swim_Slow','Swim_Fast','Swim_Start','Swim_Stop','Turn_L','Turn_R','Feed','Alert','Flee_Start','Surface','Dive'}
KNOWN_UNREPAIRED={
 'MANTA_WING_ROOT_VISUAL_JOIN':'needs independent surface-continuity and native rendered view evidence',
 'MANTA_SIDE_UV_TEETH':'needs measured atlas-side seam repair and rendered proof',
 'MANTA_UNOBSERVED_VENTRAL':'needs actual underside reference; no invented hidden anatomy',
 'MANTA_ORAL_INTERIOR_UNVERIFIED':'needs appropriate reference/visual check'}
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def hold(reason,**kw):return {'schema':SCHEMA,'status':'HOLD','reason':reason,'visual_approval':False,'production_activation':False,**kw}
def source_mask(reference):
    # Exact original only; separate upper dorsal from lower side/front.
    if sha(reference)!=SOURCE:raise ValueError('source hash mismatch')
    im=Image.open(reference)
    if im.mode!='RGB' or im.size!=(1254,1254):raise ValueError('source format mismatch')
    a=np.asarray(im)[:990].astype(float);bg=np.median(a[:,:8].reshape(-1,3),0)
    m=binary_closing(np.max(abs(a-bg),2)>28,iterations=1);lab,_=label(m);co=np.bincount(lab.ravel());co[0]=0
    out=np.zeros((1254,1254),bool);out[:990]=lab==co.argmax()
    gap=np.zeros(out.shape,bool)
    # Interior missing regions that fore-aft min/max loft incorrectly filled.
    # Ignore a 3px margin at each side of any >8px source gap.
    for x in range(280,700):
        y=np.flatnonzero(out[:,x])
        for a,b in zip(y[:-1],y[1:]):
            if b-a-1>8:gap[a+4:b-3,x]=True
    if int(gap.sum())!=29554:raise ValueError('pinned source-gap measurement changed')
    return out,gap

def read_mesh(path):
    raw=path.read_bytes()
    if len(raw)<28 or struct.unpack_from('<4sII',raw)!=(b'glTF',2,len(raw)):raise ValueError('invalid GLB')
    n,tag=struct.unpack_from('<I4s',raw,12)
    if tag!=b'JSON' or n>len(raw)-28:raise ValueError('invalid GLB JSON chunk')
    j=json.loads(raw[20:20+n]);size,tag=struct.unpack_from('<I4s',raw,20+n);data=raw[28+n:]
    if tag!=b'BIN\0' or size!=len(data):raise ValueError('invalid GLB BIN chunk')
    def read(idx):
        a=j['accessors'][idx];v=j['bufferViews'][a['bufferView']]
        dtype={5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4'}[a['componentType']]
        d={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
        off=v.get('byteOffset',0)+a.get('byteOffset',0);width=d*np.dtype(dtype).itemsize
        if a.get('sparse') or v.get('byteStride',width)!=width or off<0 or off+width*a['count']>len(data):raise ValueError('unsupported packed mesh accessor')
        return np.frombuffer(data,dtype,count=a['count']*d,offset=off).reshape(-1,d)
    p=[];t=[];offset=0;err=0.;vertex_count=0
    for mesh in j['meshes']:
        for q in mesh['primitives']:
            a=q['attributes'];pos=read(a['POSITION']);tri=read(q['indices']).reshape(-1,3);w=read(a['WEIGHTS_0']);joints=read(a['JOINTS_0'])
            if len(pos)!=len(w) or not np.isfinite(pos).all() or not np.isfinite(w).all() or min(w.min(),0)<0 or tri.max()>=len(pos) or joints.max()>=20:
                raise ValueError('invalid skinned geometry')
            err=max(err,float(np.max(abs(w.sum(1)-1))));p.append(pos);t.append(tri+offset);offset+=len(pos);vertex_count+=len(pos)
    names={a['name'] for a in j['animations']}
    if names!=CLIPS or len(j['skins'])!=1 or len(j['skins'][0]['joints'])!=20 or err>1e-6:raise ValueError('animation/skin contract mismatch')
    return np.concatenate(p),np.concatenate(t),{'triangles':sum(len(x) for x in t),'vertices':vertex_count,'weight_sum_max_error':err,'bones':20,'clips':sorted(names),'file_bytes':len(raw)}
def measure(path,mask,gap):
    p,t,met=read_mesh(path)
    xy=np.c_[84+(.5-p[:,2])*1094,471+p[:,0]*1094]
    canvas=Image.new('1',(1254,1254),0);draw=ImageDraw.Draw(canvas)
    for face in t:draw.polygon([tuple(q) for q in xy[face]],fill=1)
    a=np.asarray(canvas)>0
    return {**met,'source_gap_pixels':int(gap.sum()),'gap_filled_pixels':int(np.sum(a&gap)),'dorsal_iou':float(np.sum(a&mask)/np.sum(a|mask)),'source_cover':float(np.sum(a&mask)/np.sum(mask)),'outside_source_pixels':int(np.sum(a&~mask))}

def choose_rule(species,reason,prior,source_sha,attempts):
    """Pure route decision; caller must still verify existing native history."""
    if species!='manta' or source_sha!=SOURCE:return hold('NO_EXACT_SUPPORTED_SOURCE_RULE')
    if reason in KNOWN_UNREPAIRED:return hold('NO_PROVEN_REPAIR_RECIPE',failure=reason,detail=KNOWN_UNREPAIRED[reason])
    if reason not in (REASON,'AUTO_MEASURED'):return hold('UNKNOWN_MEASURED_FAILURE_NO_RETRY',failure=reason)
    if attempts!=0:return hold('AUTO_REPAIR_LINEAGE_LIMIT_RETAIN_CANDIDATE')
    if prior['source_gap_pixels']!=29554 or prior['gap_filled_pixels']<.5*prior['source_gap_pixels']:
        return hold('MEASURED_SOURCE_GAP_DEFECT_NOT_PRESENT')
    return {'schema':SCHEMA,'status':'REPAIR_RECIPE_SELECTED','reason':REASON,'recipe':'manta_profile.py:spanwise_swept_wings_and_split_atlas_seams','recipe_sha256':RECIPE['manta_profile.py'],'attempt_limit':1,'visual_approval':False,'production_activation':False}

def native_ok(r):
    return (r.get('engine')=='Godot 4.3 native' and r.get('failures')==0
        and len(r.get('clip_rows',[]))==13 and {x['clip'] for x in r['clip_rows']}==CLIPS
        and all(x.get('pass') is True for x in r['clip_rows'])
        and len(r.get('transition_rows',[]))==2 and all(x.get('pass') is True for x in r['transition_rows']))
def topology_ok(r):
    return (r.get('bone_count')==20 and set(r.get('clips',[]))==CLIPS and r.get('visual_approval') is False
        and r.get('production_activation') is False and r.get('status')=='REVIEW_HOLD'
        and all(not any(q.get(f,1) for f in ('boundary_edges','nonmanifold_edges','degenerate_faces')) and q.get('uv_seam_skin_mismatch',0)==0
            and ('root_intersection_vertices' not in q or q['root_intersection_vertices']>=3) for q in r['geometry'].values()))
def run(reference,prior_glb,recipe_dir,evidence,out,lod,reason,attempts=0):
    # Job identity/lineage is supplied from common native history in future
    # integration. CLI fixture is path-local, not a second scheduling engine.
    if attempts!=0:return hold('AUTO_REPAIR_LINEAGE_LIMIT_RETAIN_CANDIDATE')
    if lod not in BUDGETS:return hold('UNSUPPORTED_LOD')
    if out.exists():return hold('ATTEMPT_DESTINATION_ALREADY_EXISTS_NO_RETRY')
    scope=Path(__file__).resolve().parent
    live_game=scope.parent if scope.name=='tools' and scope.parent.name=='sea-ledger' else None
    if out.is_relative_to(recipe_dir) or (live_game is not None and out.is_relative_to(live_game)):
        return hold('EXTERNAL_CANDIDATE_OUTPUT_REQUIRED')
    created=False
    try:
        if sha(evidence)!=EVIDENCE:raise ValueError('exact archived native evidence mismatch')
        ev=json.loads(evidence.read_text())
        if ev['source_sha256']!=SOURCE or ev['status']!='REVIEW_HOLD' or ev['production_activation'] is not False or ev['visual_approval'] is not False:raise ValueError('archived source/authority mismatch')
        old=ev[lod];expected=ev['v2_'+lod]
        if sha(prior_glb)!=old['producer']['glb_sha256']:raise ValueError('prior exact candidate bytes mismatch')
        if not native_ok(old['native']) or not topology_ok(old['producer']):raise ValueError('prior baseline evidence invalid')
        for name,digest in RECIPE.items():
            f=recipe_dir/name
            if f.is_symlink() or sha(f)!=digest:raise ValueError('changed or missing exact recipe '+name)
        m,g=source_mask(reference);before=measure(prior_glb,m,g)
        decision=choose_rule('manta',reason,before,SOURCE,attempts)
        if decision['status']!='REPAIR_RECIPE_SELECTED':return decision
        # Exclusive one-attempt folder. Existing directory, including
        # interrupted work, never gets overwritten or blindly retried.
        out.mkdir(parents=True,exist_ok=False);created=True;reason=decision['reason']
        (out/'attempt.json').write_text(json.dumps({'reason':reason,'attempt':1,'source_sha256':SOURCE,'prior_sha256':sha(prior_glb),'recipe_sha256':RECIPE['manta_profile.py'],'visual_approval':False,'production_activation':False},indent=2)+'\n')
        job_out=out/'candidate'
        p=subprocess.run([sys.executable,str(recipe_dir/'manta_profile.py'),'--reference',str(reference),'--output',str(job_out),'--lod',lod],capture_output=True,text=True,check=True,cwd=recipe_dir,timeout=120)
        (out/'producer.log').write_text(p.stdout+p.stderr)
        model=job_out/'zoo_manta_original.glb';rec=json.loads((job_out/'receipt.json').read_text())
        actual_sha=sha(model);after=measure(model,m,g);limit_tris,limit_bytes=BUDGETS[lod]
        # Reuse prior *actual* native4.3 evidence only for byte-identical GLB and
        # exact validated archived receipt. It is not a new native engine run.
        verified=actual_sha==expected['producer']['glb_sha256'] and native_ok(expected['native'])
        checks={'same_exact_source':rec['source_sha256']==SOURCE,
                'changed_candidate_bytes':actual_sha!=old['producer']['glb_sha256'],
                'target_gap_pixels_decrease_at_least_80pct':after['gap_filled_pixels']<=before['gap_filled_pixels']*.20,
                'dorsal_iou_nonregression':after['dorsal_iou']>=before['dorsal_iou'],
                'source_cover_loss_at_most_point_one_percentage_point':after['source_cover']>=before['source_cover']-.001,
                'outside_source_nonregression':after['outside_source_pixels']<=before['outside_source_pixels'],
                'closed_parts_skin_no_measured_regression':topology_ok(rec),
                'exact_candidate_identity':actual_sha==rec['glb_sha256'],
                'recipe_specific_geometry_budget':after['triangles']<=limit_tris and after['file_bytes']<=limit_bytes,
                'byte_identical_archived_native_evidence':verified}
        result={'schema':SCHEMA,'status':'MEASURED_IMPROVEMENT_HOLD' if all(checks.values()) else 'REPAIR_REGRESSION_HOLD','reason':reason,'attempt':1,'lod':lod,
                'source_sha256':SOURCE,'prior_glb_sha256':sha(prior_glb),'candidate_glb_sha256':actual_sha,'recipe_sha256':RECIPE['manta_profile.py'],'native_evidence_sha256':EVIDENCE,
                'before':before,'after':after,'checks':checks,'native_evidence':'reused exact byte-identical previously actually tested Godot4.3 GLB; no new native playback run' if verified else 'no verified matching native playback',
                'unresolved':KNOWN_UNREPAIRED,'candidate_disposition':'retain in isolated candidate stage only' if all(checks.values()) else 'reject candidate and preserve previous bytes',
                'native_render_verified':False,'visual_approval':False,'production_activation':False,'physical_device_performance_verified':False}
        (out/'repair_receipt.json').write_text(json.dumps(result,indent=2)+'\n')
        return result
    except (ValueError,OSError,KeyError,TypeError,IndexError,struct.error,subprocess.SubprocessError) as e:
        result=hold('REPAIR_INPUT_OR_EXECUTION_NOT_VERIFIED',detail=str(e)[:500])
        if created and out.is_dir() and (out/'attempt.json').is_file() and not (out/'repair_receipt.json').exists():
            (out/'repair_receipt.json').write_text(json.dumps(result,indent=2)+'\n')
        return result

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--reference',type=Path,required=True);p.add_argument('--prior-glb',type=Path,required=True);p.add_argument('--recipe-dir',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True);p.add_argument('--output',type=Path,required=True);p.add_argument('--lod',choices=tuple(BUDGETS),required=True);p.add_argument('--reason',default='AUTO_MEASURED');p.add_argument('--attempts',type=int,default=0);a=p.parse_args()
    r=run(a.reference.resolve(),a.prior_glb.resolve(),a.recipe_dir.resolve(),a.evidence.resolve(),a.output.resolve(),a.lod,a.reason,a.attempts)
    print(json.dumps(r,indent=2));raise SystemExit(0 if r['status']=='MEASURED_IMPROVEMENT_HOLD' else 2)
if __name__=='__main__':main()
