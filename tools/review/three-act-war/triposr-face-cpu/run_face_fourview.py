#!/usr/bin/env python3
"""Optional exact-profile four-view + local ear correction pipeline. Review only."""
import argparse, hashlib, json, os, subprocess, sys
from pathlib import Path
RAW='43860d098fc5b9215eeae39b7c2b6149f269e1ede89023a4fa52efd04fed8f38'
PLY='5956e2bdc5abc3ee5e6a1f62b0140bf35501f9715b89e257ed0dd2b8c21a629c'
PRIMARY='92b1b9d8d768269bf1f5ca1abe4abd64afcc21c41dfdff54ed468737e22eb4cd'
OPPOSITE='37d3eff986a6b8f531e7193e6a55f484e0380ddaabc624c809c1e1291c43ea68'
FRONT='d156c6a3e62c024fc6f961fd185087e16de8c890bfc7ff4faac84aa1b24f10e2'
FOUR='e5a19c644b0c051aa622ce3db5f3ab43381eee66aabf64c82af57c6fbf3ff05e'
EAR='9462a00e33353ef14f6e84bbcff0566fc0644fa5cda204f01399b075eb744342'
STAGE_FILES=('auto_fourview_ear.py','multiview_bake.py','patch_ear_texture.py','raster.cpp','render_compare.py','fourview-receipt.json')
UV_FILES=('prepare_uv.py','blender_exact_uv.py','repair_tiny_uv.py','repair_uv_overlap.py','raster.cpp')
def sha(p):
    with Path(p).open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()
def load(p):return json.loads(Path(p).read_text())
def require(ok,msg):
    if not ok:raise ValueError(msg)
def write(path,obj):
    tmp=path.with_suffix('.tmp');tmp.write_text(json.dumps(obj,indent=2)+'\n');os.replace(tmp,path)
def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--opposite-source',type=Path,required=True);p.add_argument('--out',type=Path,required=True)
    p.add_argument('--raw-mesh-glb',type=Path);p.add_argument('--existing-fourview',type=Path);p.add_argument('--source',type=Path);p.add_argument('--upstream',type=Path);p.add_argument('--weights',type=Path)
    p.add_argument('--blender',default='blender');p.add_argument('--cxx',default='g++');p.add_argument('--no-render',action='store_true');a=p.parse_args()
    base=Path(__file__).resolve().parent;stage=base/'fourview_ear';out=a.out.resolve();out.mkdir(parents=True,exist_ok=True);op=a.opposite_source.resolve();require(sha(op)==OPPOSITE,'wrong opposite source')
    cached=bool(a.existing_fourview);require(not cached or a.raw_mesh_glb,'cache mode requires raw mesh'),require(cached or (a.source and (a.raw_mesh_glb or (a.upstream and a.weights))),'fresh mode requires primary image and exact raw mesh or upstream+weights')
    if cached:require(sha(a.raw_mesh_glb)==RAW and sha(a.existing_fourview)==FOUR,'wrong cache assets')
    else:
        require(sha(a.source)==PRIMARY,'wrong primary source')
        if a.raw_mesh_glb:require(sha(a.raw_mesh_glb)==RAW,'wrong recovered mesh')
    require(all((stage/f).is_file() for f in STAGE_FILES),'missing 4-view stage')
    identity={'mode':'cached_fourview' if cached else 'fresh_full','opposite_sha':OPPOSITE,'raw_sha':RAW,'fourview_expected_sha':FOUR,'renderer':not a.no_render,'pipeline_sha':sha(Path(__file__)),'stage_source_sha':{f:sha(stage/f) for f in STAGE_FILES}}
    if not cached:identity.update({'primary_sha':PRIMARY,'geometry_script_sha':sha(base/'reconstruct_face.py'),'front_script_sha':sha(base/'front_landmarks.py'),'uv_stage_sha':{f:sha(base/'multiview_stage'/f) for f in UV_FILES}})
    state=out/'fourview-pipeline-receipt.json';dest=out/'bake';done=[]
    if state.exists():
        old=load(state);require(old['identity']==identity,'inputs changed; new directory required')
        if old['status']=='REVIEW_CANDIDATE_READY':
            for f,d in old['artifacts'].items():require(sha(out/f)==d,'modified cached output: '+f)
            print('FOURVIEW_PIPELINE_CACHE_HIT',dest/'candidate.glb');return
    elif dest.exists():raise ValueError('unbound bake directory')
    def save(status,error=None,artifacts=None):write(state,{'identity':identity,'status':status,'completed_stages':done,'error':error,'artifacts':artifacts or {},'visual_approval':False,'game_registration':False})
    def run(tag,cmd,cwd=out):
        with (out/(tag+'.log')).open('w') as f:subprocess.run(list(map(str,cmd)),cwd=cwd,stdout=f,stderr=subprocess.STDOUT,check=True)
    save('RUNNING')
    try:
        if cached:
            raw=a.raw_mesh_glb.resolve();extra=['--existing-fourview',a.existing_fourview.resolve()];done.append('exact_fourview_cache')
        else:
            # Every prior stage performs the same exact-source proof used by the existing CPU maker.
            g=out/'geometry';f=out/'front';uv=out/'uv';uv.mkdir(exist_ok=True);g.mkdir(exist_ok=True)
            if a.raw_mesh_glb:raw=a.raw_mesh_glb.resolve();done.append('exact_raw_cache')
            else:
                run('geometry',[sys.executable,base/'reconstruct_face.py','--source',a.source.resolve(),'--source-sha',PRIMARY,'--crop','0','0','724','724','--upstream',a.upstream.resolve(),'--weights',a.weights.resolve(),'--out',g,'--resolution','256']);raw=g/'candidate.glb';done.append('geometry')
            require(sha(raw)==RAW,'geometry identity changed')
            import trimesh,numpy as np
            trimesh.util.allclose=lambda a,b,atol=1e-8:float(np.ptp(a-b))<atol
            m=trimesh.load(raw,force='mesh',process=False);ply=g/'face_triposr_256.ply'
            if not ply.exists():m.export(ply)
            require(sha(ply)==PLY,'PLY identity mismatch');done.append('geometry_format')
            if not (f/'receipt.json').exists():run('front',[sys.executable,base/'front_landmarks.py','--mesh-ply',ply,'--source',a.source.resolve(),'--output-dir',f])
            require(sha(f/'receipt.json')==FRONT,'front landmark identity mismatch');done.append('front_landmarks')
            # No obsolete 3-view texture bake is repeated; only proven UV preparation and raster checks.
            require(subprocess.check_output([a.blender,'--version'],text=True).splitlines()[0]=='Blender 4.3.2','native UV version mismatch')
            uvstage=base/'multiview_stage';run('uv_raster',[a.cxx,'-std=c++17','-O2','-o',uv/'raster',uvstage/'raster.cpp'],uv);run('uv_prepare',[sys.executable,uvstage/'prepare_uv.py',ply],uv);run('uv_blender',[a.blender,'-b','-t','6','--python',uvstage/'blender_exact_uv.py'],uv);run('uv_tiny',[sys.executable,uvstage/'repair_tiny_uv.py'],uv);run('uv_overlap',[sys.executable,uvstage/'repair_uv_overlap.py'],uv)
            require((uv/'head_nonoverlap.buv').is_file(),'validated UV missing');done.append('uv')
            extra=['--mesh-ply',ply,'--source',a.source.resolve(),'--front-receipt',f/'receipt.json','--validated-buv',uv/'head_nonoverlap.buv']
        if not (dest/'receipt.json').exists():run('fourview_ear',[sys.executable,stage/'auto_fourview_ear.py','--raw-mesh-glb',raw,'--opposite-source',op,'--output-dir',dest,'--blender',a.blender,'--cxx',a.cxx,*extra,*([] if a.no_render else ['--render'])])
        r=load(dest/'receipt.json');require(r['output_sha256']==sha(dest/'candidate.glb')==EAR and r['fourview_pre_patch_sha256']==FOUR,'candidate mismatch');require(r['source_sha256']==PRIMARY and r['opposite_source_sha256']==OPPOSITE and len(r['source_projection_views'])==4,'source proof mismatch');require(r['raster_stats']['atlas']==0 and r['chart_match_fraction']==1 and r['ear_patch']['unchanged_geometry_uv_normal_index_binary_prefix'],'geometry/UV proof mismatch');require(not r['visual_approval'] and not r['game_registration'],'invalid approval');require(r['actual_source_stage_sha256']=={name:identity['stage_source_sha'][name] for name in ('multiview_bake.py','patch_ear_texture.py','raster.cpp','render_compare.py')},'stage source proof mismatch')
        files=[dest/'candidate.glb',dest/'receipt.json',dest/'atlas.png'];require(sha(files[-1])==r['atlas_sha256'],'atlas mismatch')
        if not a.no_render:
            require(len(r['actual_render_sha256'])==3,'missing actual views')
            for name,h in r['actual_render_sha256'].items():require(sha(dest/name)==h,'render mismatch');files.append(dest/name)
        done.extend(['fourview_atlas','local_ear_correction']);save('REVIEW_CANDIDATE_READY',artifacts={str(p.relative_to(out)):sha(p) for p in files});print('REVIEW_CANDIDATE_READY',dest/'candidate.glb')
    except Exception as e:save('HOLD',str(e));raise
if __name__=='__main__':main()
