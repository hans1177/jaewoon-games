#!/usr/bin/env python3
"""Exact independent llama source stage. Reuse existing maker then make one
source-supported ear root correction. No registration/placement authority."""
import argparse,json,shutil,subprocess,sys
from pathlib import Path
from importlib.metadata import version,PackageNotFoundError
GAME=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(GAME/'tools'));sys.path.insert(0,str(GAME/'tools/beasts'))
import vibe_native_job as native
from fish import flat_ray_stage as shared
SUPPORTED=frozenset({'llama'})
SOURCE='tools/beasts/references/llama_reference.png'
RECEIPT=SOURCE[:-4]+'.receipt.json'
OBS='tools/beasts/evidence/llama_independent_source_observation.json'
SEAT_OBS='tools/beasts/evidence/llama_ear_seating_observation.json'
SOURCE_BLOB='4a947636cdcd5c279ac49f81ff7dfbd9338d383c'
SOURCE_SHA='60a9f151148d2dc8786c1861ca683740b0346087203f3e988b947f1f9805a5ab'
RECEIPT_BLOB='8c5237f21bf84a926f9083640994998d18179396'
BASE='ad93bb279efabb421a259961ca6b337cd59e6821bbb5bee0ee01ebc6934fa9f9'
CANDIDATE='a5d421f1570fbf5914c041d7d7469eaee8ec2e04cb705de86925eff905069b1f'
SKIN='c3d6ffc4e5258ae25eee92917ef6494fab3ef8fb5d02dd3065b9044c6134203e'
RAW='3b666947d056718c4d5430695f0eee29f929628c91b3686b9e898fbfec791264'
METADATA='c49d117ae061ed95e3911b6cb0b67268206ecbfe89ca0fa0dc7281a547ef6827'
NORMALIZED='a5d99367b21504ced58955c24e5f17ec5122fecc813ee1a43a96837cb92b9b58'
CLIPS=['idle','walk','trot','run','graze','die']
EXTRA_PINS={'fast-simplification':'0.2.0','scikit-image':'0.26.0'}
def sha(p):return native.digest(p)
def asset_key(s):
    if s not in SUPPORTED:raise ValueError('unsupported exact llama producer')
    return 'am_llama'
def source_path(s):
    if s not in SUPPORTED:raise ValueError('unsupported exact llama source')
    return SOURCE
# Standard source receipt suffix, no custom receipt selector.
def identity(job,jobpath,source_commit):
    if job.get('species') not in SUPPORTED or job.get('kind')!='missing_knowledge' or job.get('requested_quality','game_candidate')!='game_candidate':raise ValueError('unsupported exact llama profile')
    ref=native.validate_reference(job,jobpath);src=shared.committed(SOURCE,source_commit);rec=shared.committed(RECEIPT,source_commit)
    d=native.read_json(GAME/RECEIPT)
    if (ref!=(GAME/SOURCE).resolve() or src!={'blob':SOURCE_BLOB,'sha256':SOURCE_SHA} or rec['blob']!=RECEIPT_BLOB
        or d.get('schema')!='sea-ledger-beast-reference-intake-v1' or d.get('platform')!='godot' or d.get('species')!='llama'
        or d.get('canonical_knowledge_card')!='am_llama' or d.get('reference')!='llama_reference.png' or d.get('reference_git_blob')!=SOURCE_BLOB
        or d.get('reference_sha256')!=SOURCE_SHA or d.get('bytes')!=ref.stat().st_size or d.get('image')!={'format':'PNG','width':1536,'height':1024,'mode':'RGB','alpha':False}
        or d.get('reference_origin')!='generated_original' or d.get('layout',{}).get('kind')!='quadruped_side_front_rear'
        or d.get('reference_review')!='SOURCE_AVAILABLE_HOLD' or d.get('status')!='SOURCE_ONLY_HOLD'
        or any(d.get(k) is not False for k in ('source_semantics_verified','geometry_produced','rig_generated','native_render_verified','visual_approval','production_activation'))
        or job.get('reference_receipt_sha256')!=rec['sha256'] or job.get('reference_proof')!='source_receipt_sha256:'+rec['sha256']):
        raise ValueError('exact independent llama source/receipt mismatch')
    for p in ('assets/beasts/llama.glb','assets/animals/llama.glb','assets/animals/am_llama_original.glb','assets/animals/zoo_llama_original.glb','assets/vibe_review/am_llama_review.glb'):
        if (GAME/p).exists() or shared.git('ls-tree',source_commit,'--','godot-games/sea-ledger/'+p):raise ValueError('existing exact llama model preserved')
    k=native.read_json(GAME/'data/knowledge.json')
    if len([r for r in k.get('nodes',[]) if r.get('id')=='am_llama' and r.get('disc')=='zoology'])!=1:raise ValueError('canonical llama knowledge card missing')
    paths=['tools/beasts/llama_camelid_stage.py','tools/beasts/llama_ear_seating.py','tools/beasts/llama_source_probe.py',OBS,SEAT_OBS,
        'tools/beasts/beast.py','tools/beasts/auto.py','tools/beasts/heads.py','tools/beasts/quadruped_family_stage.py','tools/beasts/quadruped_family_profiles.json',
        'tools/beasts/quadruped_family_motion_probe.gd','tools/vibe_native_job.py','tools/vibe_native_batch.py','tools/fish/flat_ray_stage.py','data/knowledge.json']
    bindings={p:shared.committed(p,source_commit) for p in paths}
    return {'recipe_family':'llama_camelid_source','reference_sha256':SOURCE_SHA,'source_receipt_sha256':rec['sha256'],
      'implementation':bindings[paths[0]]['sha256'],'recipe_sources':bindings,'extra_dependencies':EXTRA_PINS,
      'target_43_sha256':shared.TARGET_43_SHA if shared.engine() else None}
def validate_review(candidate,proof):
    if (sha(candidate)!=CANDIDATE or proof.get('schema')!='sea-ledger-llama-ear-root-seating-v1' or proof.get('baseline_sha256')!=BASE or proof.get('candidate_sha256')!=CANDIDATE
        or proof.get('source_sha256')!=SOURCE_SHA or proof.get('root_vertices_changed')!=26 or proof.get('root_position_delta_m')!=.036 or proof.get('root_joint_rebound')!='head'
        or not all(proof.get(k) is True for k in ('all_other_attributes_and_payload_unchanged','ear_indices_unchanged','body_unchanged'))
        or proof.get('rest_root_winding_before_max',1)>.05 or proof.get('rest_root_winding_after_min',0)<.95
        or any(proof.get(k) is not False for k in ('visual_approval','native_render_verified','production_activation'))):
        raise ValueError('exact source ear attachment repair changed')
    s=proof.get('source_support',{});yr=s.get('side_source_y_range_px',[])
    if s.get('side_source_foreground_min_px',0)<1 or s.get('front_source_foreground_min_px',0)<1 or len(yr)!=2 or min(yr)<95 or max(yr)>115:raise ValueError('source ear root support missing')
    rows=proof.get('authored_frame_attachment',[])
    if [r.get('clip') for r in rows]!=CLIPS or any(r.get('sampled_authored_frames')!=5 or r.get('pass') is not True or r.get('root_winding_min',0)<=.95 or r.get('tip_winding_max',1)>=.05 for r in rows):
        raise ValueError('sampled actual ear root attachment not proven')
    a=native.actual_glb(candidate);t=a['topology'];parts=t['primitives']
    if (a['sha256']!=CANDIDATE or a['triangles']!=11616 or a['joints']!=39 or a['clips']!=CLIPS
        or any(t[k] for k in ('welded_boundary_edges','welded_nonmanifold_edges','degenerate_faces','invalid_or_missing_normals'))
        or [(p['mesh'],p['triangles']) for p in parts]!=[('body',10000),('eyes',960),('ears',432),('mouth',224)]
        or any(p[k] for p in parts for k in ('welded_boundary_edges','welded_nonmanifold_edges','degenerate_faces','invalid_or_missing_normals'))):
        raise ValueError('actual closed llama topology/rig/motion inventory changed')
    return a
def produce(source,stage,s):
    from beasts import llama_ear_seating as seating
    if seating.SOURCE!=SOURCE_SHA or seating.BASE!=BASE:raise ValueError('exact source seating constants changed')
    if s not in SUPPORTED or sha(source)!=SOURCE_SHA:raise ValueError('exact source identity changed')
    for k,v in EXTRA_PINS.items():
        try:a=version(k)
        except PackageNotFoundError as e:raise ValueError('existing maker dependency unavailable: '+k) from e
        if a!=v:raise ValueError('existing maker dependency mismatch: '+k)
    stage.mkdir(exist_ok=False);base=stage/'baseline'
    p=subprocess.run([sys.executable,str(GAME/'tools/beasts/llama_source_probe.py'),'--source',str(source),'--output',str(base)],capture_output=True,text=True,timeout=125)
    (stage/'producer.log').write_text(p.stdout+'\n'+p.stderr)
    if p.returncode:raise ValueError('exact llama baseline maker refused')
    old=base/'llama_original.glb';norm=base/'normalized_source.png';raw=base/'legacy/llama.glb';skin=base/'legacy/llama_skin.jpg';meta=base/'legacy/beasts.json'
    if [sha(q) for q in (old,norm,raw,skin,meta)]!=[BASE,NORMALIZED,RAW,SKIN,METADATA]:raise ValueError('exact observed baseline bytes changed; no repeat')
    orig=native.read_json(base/'proof.json')
    if orig.get('body_repair',{}).get('status')!='NO_BODY_REPAIR_NEEDED' or orig.get('hump')!=0 or any(orig.get(k+'_paired_sections')!=9 for k in ('fpaw_l','fpaw_r','hpaw_l','hpaw_r')):raise ValueError('source anatomy or actual body closure evidence changed')
    cand=stage/'llama_original.glb';repair=seating.repair(old,source,meta,cand);rp=stage/'source_ear_seating.json';rp.write_text(json.dumps(repair,indent=2)+'\n')
    a=validate_review(cand,repair)
    technical='HOLD_TARGET43_UNAVAILABLE';motion=None;exe=shared.engine()
    if exe:
        (stage/'project.godot').write_text('config_version=5\n[application]\nconfig/name="Llama source review"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
        log=stage/'native43_motion.log'
        p=subprocess.run([str(exe),'--headless','--audio-driver','Dummy','--path',str(stage),'--script',str(GAME/'tools/beasts/quadruped_family_motion_probe.gd'),'--',str(cand),'39'],capture_output=True,text=True,timeout=30)
        rawlog=p.stdout+'\n'+p.stderr;log.write_text(rawlog);metrics={}
        for line in p.stdout.splitlines():
            if line.startswith('{'):
                try:metrics=json.loads(line)
                except ValueError:pass
        lines=rawlog.splitlines();errors=[i for i,x in enumerate(lines) if 'ERROR:' in x or 'WARNING:' in x]
        dummy_only=bool(errors) and all(lines[i]=='ERROR: Parameter "m" is null.' and i+1<len(lines) and lines[i+1].strip()=='at: mesh_get_surface_count (servers/rendering/dummy/storage/mesh_storage.h:120)' for i in errors)
        good=(p.returncode==0 and metrics.get('engine')=='4.3-stable (official)' and metrics.get('bones')==39 and metrics.get('failures')==0 and len(metrics.get('rows',[]))==4 and all(x.get('pass') is True for x in metrics['rows']) and (not errors or dummy_only))
        technical=('NATIVE43_MOTION_METRICS_PASS_DUMMY_RENDER_HOLD' if dummy_only else 'NATIVE43_MOTION_METRICS_PASS') if good else 'HOLD_NATIVE_MOTION'
        motion={'artifact':log.name,'sha256':sha(log),'metrics':metrics,'exit_code':p.returncode}
    proof={'schema':'sea-ledger-llama-camelid-source-producer-v1','species':'llama','source_sha256':SOURCE_SHA,'baseline_sha256':BASE,
      'rows':[{'lod':'mobile','candidate':cand.name,'candidate_sha256':sha(cand),'triangles':a['triangles'],'joints':a['joints'],'clips':a['clips'],'topology':a['topology']}],
      'source_skin_sha256':SKIN,'source_metadata_sha256':METADATA,'source_ear_seating':repair,'source_ear_seating_sha256':sha(rp),
      'source_texture_embedded':True,'single_all_device_lod':True,'actual_extra_dependencies':EXTRA_PINS,'technical_status':technical,'native_motion_proof':motion,
      'native_runner_sha256':shared.TARGET_43_SHA if exe else None,'status':'REVIEW_HOLD','visual_approval':False,'native_render_verified':False,'production_activation':False}
    (stage/'manifest.json').write_text(json.dumps(proof,indent=2)+'\n')
def run(job,jobpath,out,report,key,timeout):
    s=job['species'];ref=native.validate_reference(job,jobpath);copy=out/'original_reference.png';shutil.copyfile(ref,copy)
    if sha(copy)!=key['reference_sha256']:raise ValueError('copied source changed')
    stage=out/'llama_stage';code=native.call(Path(__file__),['--produce','--reference',copy,'--output',stage,'--species',s],out,timeout,report)
    if code:
        report.update(status='HOLD',reason='exact independent llama source/ear attachment stage refused; no repeat',retry_same_identity=False);return
    mp=stage/'manifest.json';m=native.read_json(mp)
    if (m.get('schema')!='sea-ledger-llama-camelid-source-producer-v1' or m.get('species')!=s or m.get('source_sha256')!=key['reference_sha256'] or len(m.get('rows',[]))!=1
        or any(m.get(k) is not False for k in ('visual_approval','native_render_verified','production_activation'))):raise ValueError('llama stage identity mismatch')
    row=m['rows'][0];candidate=native.within(stage,row['candidate']);rp=native.within(stage,'source_ear_seating.json');proof=native.read_json(rp)
    if row['lod']!='mobile' or sha(candidate)!=row['candidate_sha256'] or sha(rp)!=m['source_ear_seating_sha256'] or proof!=m['source_ear_seating']:raise ValueError('candidate/attachment receipt changed')
    a=validate_review(candidate,proof)
    outputs=[{**a,'lod':'mobile','candidate':candidate.relative_to(out).as_posix(),'technical_status':m['technical_status']}]
    for name in ('manifest.json','source_ear_seating.json','producer.log','baseline/llama_original.glb','baseline/normalized_source.png','baseline/legacy/llama.glb','baseline/legacy/llama_skin.jpg','baseline/legacy/beasts.json','baseline/proof.json'):
        q=native.within(stage,name);outputs.append({'candidate':q.relative_to(out).as_posix(),'sha256':sha(q),'artifact_kind':'proof'})
    motion=m.get('native_motion_proof')
    if m.get('native_runner_sha256')!=key['target_43_sha256']:raise ValueError('native runner identity changed')
    if motion:
        q=native.within(stage,motion['artifact'])
        if sha(q)!=motion['sha256']:raise ValueError('native motion log changed')
        outputs.append({'candidate':q.relative_to(out).as_posix(),'sha256':sha(q),'artifact_kind':'native_motion_proof'})
    report.update(status='REVIEW_HOLD',reason='exact independent llama source/closed topology/ear attachment repair; visual and production remain held',recipe_family='llama_camelid_source',
      reference_sha256=key['reference_sha256'],implementation_sha256=key['implementation'],original_reference_copy=copy.relative_to(out).as_posix(),stage_manifest=mp.relative_to(out).as_posix(),stage_manifest_sha256=sha(mp),outputs=outputs,single_all_device_lod=True,source_texture_embedded=True,
      technical_motion_verified=m['technical_status'] in ('NATIVE43_MOTION_METRICS_PASS','NATIVE43_MOTION_METRICS_PASS_DUMMY_RENDER_HOLD'),native_43_motion_proof={'status':m['technical_status'],'engine_sha256':m['native_runner_sha256']},retry_same_identity=False,native_render_verified=False,visual_approval=False,production_activation=False)
if __name__=='__main__':
    a=argparse.ArgumentParser();a.add_argument('--produce',action='store_true',required=True);a.add_argument('--reference',type=Path,required=True);a.add_argument('--output',type=Path,required=True);a.add_argument('--species',choices=tuple(SUPPORTED),required=True);x=a.parse_args();produce(x.reference,x.output,x.species)
