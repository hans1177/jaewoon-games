#!/usr/bin/env python3
"""One exact-profile face maker entrypoint: one content-addressed geometry, latest 4-view lane only."""
import argparse,contextlib,fcntl,hashlib,json,os,shutil,subprocess,sys
from pathlib import Path
RAW='43860d098fc5b9215eeae39b7c2b6149f269e1ede89023a4fa52efd04fed8f38'
PRIMARY='92b1b9d8d768269bf1f5ca1abe4abd64afcc21c41dfdff54ed468737e22eb4cd'
OPPOSITE='37d3eff986a6b8f531e7193e6a55f484e0380ddaabc624c809c1e1291c43ea68'
FOUR='e5a19c644b0c051aa622ce3db5f3ab43381eee66aabf64c82af57c6fbf3ff05e'
EAR='9462a00e33353ef14f6e84bbcff0566fc0644fa5cda204f01399b075eb744342'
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
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--source',type=Path);p.add_argument('--opposite-source',type=Path,required=True);p.add_argument('--cache-root',type=Path,required=True);p.add_argument('--upstream',type=Path);p.add_argument('--weights',type=Path);p.add_argument('--adopt-raw',type=Path);p.add_argument('--adopt-fourview',type=Path);p.add_argument('--no-render',action='store_true');a=p.parse_args()
    base=Path(__file__).resolve().parent;prior=base/'run_face_fourview.py';op=a.opposite_source.resolve();require(sha(op)==OPPOSITE,'wrong opposite source; HOLD')
    if a.source:require(sha(a.source)==PRIMARY,'wrong primary source; HOLD')
    root=a.cache_root.resolve()/('shield-'+PRIMARY[:16]+'-r256');root.mkdir(parents=True,exist_ok=True)
    with lock(root/'maker.lock'):
        raw=root/'shared'/'raw.glb';four=root/'shared'/'fourview.glb';adopt(a.adopt_raw,raw,RAW);adopt(a.adopt_fourview,four,FOUR)
        # Stage fingerprints depend on artifact contents, never the execution cwd. Superseded 3-view lane is not run.
        stage=base/'fourview_ear';source_hashes={str(x.relative_to(base)):sha(x) for x in sorted(stage.iterdir()) if x.suffix in ('.py','.cpp','.json') and x.name in {'auto_fourview_ear.py','multiview_bake.py','patch_ear_texture.py','raster.cpp','render_compare.py','fourview-receipt.json'}}
        require(len(source_hashes)==6,'missing four-view source code')
        identity={'primary':PRIMARY,'opposite':OPPOSITE,'geometry':RAW,'fourview':FOUR,'final':EAR,'maker':sha(Path(__file__)),'route':sha(prior),'fourview_sources':source_hashes,'render':not a.no_render}
        key=hashlib.sha256(json.dumps(identity,sort_keys=True,separators=(',',':')).encode()).hexdigest();run=root/'runs'/key;run.mkdir(parents=True,exist_ok=True);result=run/'maker-receipt.json'
        if result.exists():
            r=json.loads(result.read_text());require(r['identity']==identity,'maker identity mismatch')
            if r['status']=='REVIEW_CANDIDATE_READY':
                for name,h in r['artifacts'].items():require(sha(run/name)==h,'corrupt cache: '+name)
                print('MAKER_CACHE_HIT',run/'fourview'/'bake'/'candidate.glb');return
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
            write(result,{'identity':identity,'status':'REVIEW_CANDIDATE_READY','mode':mode,'artifacts':artifacts,'visual_approval':False,'game_registration':False,'stages':r['completed_stages']});print('REVIEW_CANDIDATE_READY',run/'fourview'/'bake'/'candidate.glb')
        except Exception as e:write(result,{'identity':identity,'status':'HOLD','error':str(e),'visual_approval':False,'game_registration':False});raise
if __name__=='__main__':main()
