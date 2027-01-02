#!/usr/bin/env python3
"""Review-only deterministic skin + UV coverage correction; reuse exact prior outputs."""
import argparse,hashlib,json,os,shutil,subprocess,sys
from pathlib import Path
RAW='43860d098fc5b9215eeae39b7c2b6149f269e1ede89023a4fa52efd04fed8f38';PRIMARY='92b1b9d8d768269bf1f5ca1abe4abd64afcc21c41dfdff54ed468737e22eb4cd';OPP='37d3eff986a6b8f531e7193e6a55f484e0380ddaabc624c809c1e1291c43ea68';EAR='9462a00e33353ef14f6e84bbcff0566fc0644fa5cda204f01399b075eb744342';SKIN='6e8290d0981003072d38993a43c8cd97203dc1202f9a18b458fa12ffa63224e1';COVER='0c5865b0112ec3b1fa98d1bc72f3dcea120d6dc35024f2bd1902da4414a099ce'
PINS={'skin-surface-receipt.json':'c92d67ff2370d6e0ced99af520b2ad778349a4f99118c6a94e46d39f8794cb51','coverage-receipt.json':'708ac97fc8ff32a693ed33b1a31941dda5977ad19f75497dbdbecb49f6cc2e38'}
FILES=['smooth_visible_skin.py','repair_uv_coverage.py','raster.cpp','chart_coverage.cpp','skin-surface-receipt.json','coverage-receipt.json']
def sha(p):
    with Path(p).open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()
def need(ok,s):
    if not ok:raise ValueError(s)
def write(p,j):
    tmp=p.with_suffix('.tmp');tmp.write_text(json.dumps(j,indent=2)+'\n');os.replace(tmp,p)
def link(src,dst,expected):
    need(sha(src)==expected,'bad cache hash');dst.parent.mkdir(parents=True,exist_ok=True)
    if dst.exists():need(sha(dst)==expected,'existing cache modified');return
    try:os.link(src,dst)
    except OSError:shutil.copyfile(src,dst)
    need(sha(dst)==expected,'cache adopt failed')
def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--ear',required=True,type=Path);p.add_argument('--raw',required=True,type=Path);p.add_argument('--source',required=True,type=Path);p.add_argument('--opposite',required=True,type=Path);p.add_argument('--out',required=True,type=Path);p.add_argument('--adopt-skin',type=Path);p.add_argument('--adopt-coverage',type=Path);a=p.parse_args()
    for p,h in [(a.ear,EAR),(a.raw,RAW),(a.source,PRIMARY),(a.opposite,OPP)]:need(sha(p)==h,'input identity mismatch')
    stage=Path(__file__).resolve().parent/'fourview_ear';out=a.out.resolve();out.mkdir(parents=True,exist_ok=True);skin=out/'skin.glb';cover=out/'candidate.glb';state=out/'cleanup-receipt.json';stages=[]
    identity={'ear':EAR,'raw':RAW,'primary':PRIMARY,'opposite':OPP,'stage_files':{f:sha(stage/f) for f in FILES},'entry_sha':sha(Path(__file__))}
    for p,h in PINS.items():need(sha(stage/p)==h,'archived stage receipt changed')
    if state.exists():
        r=json.loads(state.read_text());need(r['identity']==identity,'new stage identity; use fresh output')
        if r['status']=='REVIEW_CANDIDATE_READY':
            for name,h in r['artifacts'].items():need(sha(out/name)==h,'cache corrupt '+name)
            print('CLEANUP_CACHE_HIT',cover);return
    def save(status,error=None,artifacts=None):write(state,{'identity':identity,'status':status,'stages':stages,'artifacts':artifacts or {},'error':error,'visual_approval':False,'game_registration':False})
    def run(tag,cmd):
        with (out/(tag+'.log')).open('w') as f:subprocess.run(list(map(str,cmd)),cwd=out,stdout=f,stderr=subprocess.STDOUT,check=True)
    def original(name):return json.loads((stage/name).read_text())
    def compiled(name):
        if not (out/name).exists():run('compile-'+name,['g++','-std=c++17','-O2','-o',out/name,stage/(name+'.cpp')])
    save('RUNNING')
    try:
        for fname,dst,expected,userin in [('skin-surface-receipt.json',skin,SKIN,a.adopt_skin),('coverage-receipt.json',cover,COVER,a.adopt_coverage)]:
            if userin:link(userin,dst,expected);link(stage/fname,out/fname,PINS[fname])
        if not skin.exists():
            compiled('raster');run('skin',[sys.executable,stage/'smooth_visible_skin.py',a.ear.resolve(),a.raw.resolve(),a.source.resolve(),a.opposite.resolve(),skin])
        need(sha(skin)==SKIN,'skin output differs');sr=json.loads((out/'skin-surface-receipt.json').read_text());need(sr['base_sha256']==EAR and sr['output_sha256']==SKIN and sr['original_uv_index_texture_bytes_exact'] and sr['visual_approval'] is False,'invalid skin receipt');stages.append('skin_geometry')
        if not cover.exists():
            compiled('raster');compiled('chart_coverage');run('coverage',[sys.executable,stage/'repair_uv_coverage.py',skin,a.raw.resolve(),a.source.resolve(),a.opposite.resolve(),cover])
        need(sha(cover)==COVER,'coverage output differs');cr=json.loads((out/'coverage-receipt.json').read_text());need(cr['base_sha256']==SKIN and cr['output_sha256']==COVER and cr['all_faces_conservative_filter_covered'] and cr['strict_bilinear_interchart_conflicts_after']==0 and cr['owned_black_texels']==0 and cr['visual_approval'] is False,'invalid coverage receipt');stages.append('uv_coverage')
        save('REVIEW_CANDIDATE_READY',artifacts={p.name:sha(p) for p in [skin,cover,out/'skin-surface-receipt.json',out/'coverage-receipt.json']});print('REVIEW_CANDIDATE_READY',cover)
    except Exception as e:save('HOLD',str(e));raise
if __name__=='__main__':main()
