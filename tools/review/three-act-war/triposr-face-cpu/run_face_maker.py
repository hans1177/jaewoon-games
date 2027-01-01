#!/usr/bin/env python3
"""One exact-profile face maker entrypoint: one content-addressed geometry, latest 4-view lane only."""
import argparse,contextlib,fcntl,hashlib,json,os,shutil,subprocess,sys
from pathlib import Path
RAW='43860d098fc5b9215eeae39b7c2b6149f269e1ede89023a4fa52efd04fed8f38'
PRIMARY='92b1b9d8d768269bf1f5ca1abe4abd64afcc21c41dfdff54ed468737e22eb4cd'
OPPOSITE='37d3eff986a6b8f531e7193e6a55f484e0380ddaabc624c809c1e1291c43ea68'
FOUR='e5a19c644b0c051aa622ce3db5f3ab43381eee66aabf64c82af57c6fbf3ff05e'
EAR='9462a00e33353ef14f6e84bbcff0566fc0644fa5cda204f01399b075eb744342'
SKIN='6e8290d0981003072d38993a43c8cd97203dc1202f9a18b458fa12ffa63224e1'
COVER='0c5865b0112ec3b1fa98d1bc72f3dcea120d6dc35024f2bd1902da4414a099ce'
def sha(p):
    with Path(p).open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()
def require(condition,detail):
    if not condition:raise ValueError(detail)
def write(path,data):
    tmp=path.with_suffix('.tmp');tmp.write_text(json.dumps(data,indent=2)+'\n');os.replace(tmp,path)
def adopt(src,dest,digest):
    if src is not None:require(sha(src)==digest,'wrong cache asset SHA')
    if dest.exists():require(sha(dest)==digest,'damaged cache asset: '+dest.name);return
    if src is None:return
    dest.parent.mkdir(parents=True,exist_ok=True)
    # Link if on the same filesystem: no extra physical payload. Otherwise copy once under exact hash.
    try:os.link(src,dest)
    except OSError:shutil.copyfile(src,dest)
    require(sha(dest)==digest,'cache adoption failed')
@contextlib.contextmanager
def lock(p):
    with p.open('a+') as f:
        fcntl.flock(f.fileno(),fcntl.LOCK_EX)
        try:yield
        finally:fcntl.flock(f.fileno(),fcntl.LOCK_UN)
def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--source',type=Path);p.add_argument('--opposite-source',type=Path);p.add_argument('--source-root',type=Path);p.add_argument('--discover-only',action='store_true');p.add_argument('--cache-root',type=Path);p.add_argument('--upstream',type=Path);p.add_argument('--weights',type=Path);p.add_argument('--adopt-raw',type=Path);p.add_argument('--adopt-fourview',type=Path);p.add_argument('--no-render',action='store_true');p.add_argument('--cleanup',action='store_true');p.add_argument('--adopt-ear',type=Path);p.add_argument('--adopt-skin',type=Path);p.add_argument('--adopt-coverage',type=Path);a=p.parse_args()
    base=Path(__file__).resolve().parent;prior=base/'run_face_fourview.py'
    if a.source_root:
        from discover_face_sources import discover
        d=discover(a.source_root)
        if a.discover_only:print(json.dumps(d,indent=2));return
        require(d['status']=='READY_REQUIRED_SOURCES','source folder not ready; '+str(d['status']))
        discovered_primary=Path(d['sources']['primary']['path']);discovered_opposite=Path(d['sources']['opposite']['path'])
        if a.source:require(a.source.resolve()==discovered_primary,'conflicting primary source')
        if a.opposite_source:require(a.opposite_source.resolve()==discovered_opposite,'conflicting opposite source')
        a.source=discovered_primary;a.opposite_source=discovered_opposite
        if not a.cache_root and os.environ.get('VIBE_FACE_CACHE_ROOT'):a.cache_root=Path(os.environ['VIBE_FACE_CACHE_ROOT'])
    else:require(not a.discover_only,'--discover-only needs --source-root')
    require(a.opposite_source is not None and a.cache_root is not None,'source inputs and cache root required');op=a.opposite_source.resolve();require(sha(op)==OPPOSITE,'wrong opposite source; HOLD')
    if a.source:require(sha(a.source)==PRIMARY,'wrong primary source; HOLD')
    root=a.cache_root.resolve()/('shield-'+PRIMARY[:16]+'-r256');root.mkdir(parents=True,exist_ok=True)
    with lock(root/'maker.lock'):
        raw=root/'shared'/'raw.glb';four=root/'shared'/'fourview.glb';ear=root/'shared'/'ear.glb';skin=root/'shared'/'skin.glb';coverage=root/'shared'/'coverage.glb';adopt(a.adopt_raw,raw,RAW);adopt(a.adopt_fourview,four,FOUR);adopt(a.adopt_ear,ear,EAR);adopt(a.adopt_skin,skin,SKIN);adopt(a.adopt_coverage,coverage,COVER)
        # Recover a previously completed exact ear candidate from an older maker run without redoing it.
        if not ear.exists():
            for old in sorted(root.glob('runs/*/fourview/bake/candidate.glb')):
                pr=old.parents[1]/'fourview-pipeline-receipt.json'
                if pr.is_file() and json.loads(pr.read_text()).get('status')=='REVIEW_CANDIDATE_READY' and sha(old)==EAR:adopt(old,ear,EAR);break
        def cleanup_route():
            need_src=a.source;require(need_src is not None and sha(need_src)==PRIMARY,'primary source required for cleanup')
            cleanup=base/'run_face_cleanup.py';st=base/'fourview_ear';cleanup_files=['smooth_visible_skin.py','repair_uv_coverage.py','raster.cpp','chart_coverage.cpp','skin-surface-receipt.json','coverage-receipt.json'];fp={'entry':sha(cleanup),'stages':{f:sha(st/f) for f in cleanup_files},'ear':EAR,'raw':RAW,'source':PRIMARY,'opposite':OPPOSITE};key=hashlib.sha256(json.dumps(fp,sort_keys=True,separators=(',',':')).encode()).hexdigest();dest=root/'cleanup'/key
            args=[sys.executable,str(cleanup),'--ear',str(ear),'--raw',str(raw),'--source',str(a.source.resolve()),'--opposite',str(op),'--out',str(dest)]
            if skin.exists():args+=['--adopt-skin',str(skin)]
            if coverage.exists():args+=['--adopt-coverage',str(coverage)]
            subprocess.run(args,check=True);r=json.loads((dest/'cleanup-receipt.json').read_text());require(r['status']=='REVIEW_CANDIDATE_READY' and not r['visual_approval'] and not r['game_registration'],'cleanup gate failed');require(sha(dest/'candidate.glb')==COVER,'coverage output wrong');adopt(dest/'skin.glb',skin,SKIN);adopt(dest/'candidate.glb',coverage,COVER);print('MAKER_CLEANUP_READY',dest/'candidate.glb')
        if a.cleanup and raw.exists() and ear.exists():cleanup_route();return
        # Stage fingerprints depend on artifact contents, never the execution cwd. Superseded 3-view lane is not run.
        stage=base/'fourview_ear';source_hashes={str(x.relative_to(base)):sha(x) for x in sorted(stage.iterdir()) if x.suffix in ('.py','.cpp','.json') and x.name in {'auto_fourview_ear.py','multiview_bake.py','patch_ear_texture.py','raster.cpp','render_compare.py','fourview-receipt.json'}}
        require(len(source_hashes)==6,'missing four-view source code')
        identity={'primary':PRIMARY,'opposite':OPPOSITE,'geometry':RAW,'fourview':FOUR,'final':EAR,'maker':sha(Path(__file__)),'route':sha(prior),'fourview_sources':source_hashes,'render':not a.no_render}
        key=hashlib.sha256(json.dumps(identity,sort_keys=True,separators=(',',':')).encode()).hexdigest();run=root/'runs'/key;run.mkdir(parents=True,exist_ok=True);result=run/'maker-receipt.json'
        if result.exists():
            r=json.loads(result.read_text());require(r['identity']==identity,'maker identity mismatch')
            if r['status']=='REVIEW_CANDIDATE_READY':
                for name,h in r['artifacts'].items():require(sha(run/name)==h,'corrupt cache: '+name)
                print('MAKER_CACHE_HIT',run/'fourview'/'bake'/'candidate.glb');adopt(run/'fourview'/'bake'/'candidate.glb',ear,EAR)
                if a.cleanup:cleanup_route()
                return
        elif (run/'fourview').exists():raise ValueError('unbound previous output; HOLD')
        args=[sys.executable,str(prior),'--opposite-source',str(op),'--out',str(run/'fourview')]
        if a.no_render:args.append('--no-render')
        # If a previously generated 4-view artifact exists, never reconstruct the head or UV again.
        if raw.exists() and four.exists():args+=['--raw-mesh-glb',str(raw),'--existing-fourview',str(four)];mode='existing_fourview'
        else:
            require(a.source is not None,'primary source required for initial bake');args+=['--source',str(a.source.resolve())];mode='fresh_without_duplicate_geometry'
            if raw.exists():args+=['--raw-mesh-glb',str(raw)]
            else:
                require(a.upstream and a.weights,'pinned upstream and weights required only for first geometry');args+=['--upstream',str(a.upstream.resolve()),'--weights',str(a.weights.resolve())]
        write(result,{'identity':identity,'status':'RUNNING','mode':mode,'visual_approval':False,'game_registration':False})
        try:
            subprocess.run(args,check=True)
            r=json.loads((run/'fourview'/'fourview-pipeline-receipt.json').read_text());require(r['status']=='REVIEW_CANDIDATE_READY' and not r['visual_approval'] and not r['game_registration'],'route failed')
            # Preserve completed intermediate stages for future correction revisions, only once.
            if (run/'fourview'/'geometry'/'candidate.glb').exists():adopt(run/'fourview'/'geometry'/'candidate.glb',raw,RAW)
            if (run/'fourview'/'bake'/'fourview.glb').exists():adopt(run/'fourview'/'bake'/'fourview.glb',four,FOUR)
            artifacts={f'fourview/{k}':v for k,v in r['artifacts'].items()};require(sha(run/'fourview'/'bake'/'candidate.glb')==EAR,'wrong final candidate')
            write(result,{'identity':identity,'status':'REVIEW_CANDIDATE_READY','mode':mode,'artifacts':artifacts,'visual_approval':False,'game_registration':False,'stages':r['completed_stages']});print('REVIEW_CANDIDATE_READY',run/'fourview'/'bake'/'candidate.glb');adopt(run/'fourview'/'bake'/'candidate.glb',ear,EAR)
            if a.cleanup:cleanup_route()
        except Exception as e:write(result,{'identity':identity,'status':'HOLD','error':str(e),'visual_approval':False,'game_registration':False});raise
if __name__=='__main__':main()

