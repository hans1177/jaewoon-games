#!/usr/bin/env python3
"""Compose actual face-only review stages; never mark visual/game approval."""
import argparse, hashlib, json, os, subprocess, sys, tempfile, struct
from pathlib import Path

def sha(p):
    with open(p,'rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()
def load(p):return json.loads(p.read_text())
def baseline_content_sha(p):
    b=p.read_bytes();n=struct.unpack_from('<I',b,12)[0];j=json.loads(b[20:20+n]);
    for mesh in j['meshes']:mesh.get('extras',{}).pop('file_path',None)
    return hashlib.sha256(json.dumps(j,sort_keys=True,separators=(',',':')).encode()+b[20+n:]).hexdigest()
def write(p,obj):
    tmp=p.with_suffix('.tmp');tmp.write_text(json.dumps(obj,indent=2)+'\n');os.replace(tmp,p)
def require(test,msg):
    if not test:raise ValueError(msg)
def run(*args):subprocess.run([sys.executable,*map(str,args)],check=True)

def main():
    p=argparse.ArgumentParser();p.add_argument('--profile',required=True,type=Path);p.add_argument('--source',required=True,type=Path);p.add_argument('--upstream',required=True,type=Path);p.add_argument('--weights',required=True,type=Path);p.add_argument('--out',required=True,type=Path);p.add_argument('--bake-stage',required=True,type=Path);p.add_argument('--bake-stage-sha',required=True);a=p.parse_args()
    base=Path(__file__).resolve().parent;profile=load(a.profile);out=a.out.resolve();out.mkdir(parents=True,exist_ok=True)
    a.source=a.source.resolve();a.upstream=a.upstream.resolve();a.weights=a.weights.resolve();stage=a.bake_stage.resolve()
    require(profile.get('kind')=='face','not a face profile');require(sha(a.source)==profile['source_sha256'],'source SHA mismatch');require(sha(stage)==a.bake_stage_sha,'bake stage SHA mismatch')
    g=out/'geometry';f=out/'front_final';b=out/'bake';state=out/'pipeline-receipt.json';completed=[]
    identity={'profile_sha':sha(a.profile),'source_sha':sha(a.source),'geometry_entry_sha':sha(base/'reconstruct_face.py'),'front_entry_sha':sha(base/'front_landmarks.py'),'bake_entry_sha':sha(stage),'bake_sibling_sha':{p.name:sha(p) for p in sorted(stage.parent.iterdir()) if p.is_file() and p.suffix in {'.py','.cpp'}},'pipeline_entry_sha':sha(Path(__file__))}
    # Existing output is only reusable with exact stage and source identities and artifact hashes.
    if not state.exists() and (b/'receipt.json').exists():raise ValueError('unbound prior bake; use fresh output directory')
    if state.exists():
        r=load(state)
        require(r['identity']==identity,'pipeline identity changed; use a different output dir')
        if r['status']=='REVIEW_CANDIDATE_READY':
            for n,h in r['artifacts'].items():require(sha(out/n)==h,'artifact changed: '+n)
            print('PIPELINE_CACHE_HIT',b/'candidate.glb');return
    def save(status,error=None,artifacts=None):write(state,{'identity':identity,'status':status,'completed_stages':completed,'artifacts':artifacts or {},'visual_approval':False,'game_activation':False,'error':error})
    save('RUNNING')
    try:
        run(base/'reconstruct_face.py','--source',a.source,'--source-sha',profile['source_sha256'],'--crop',*profile['front_crop'],'--upstream',a.upstream,'--weights',a.weights,'--out',g,'--resolution',profile['resolution'])
        gr=load(g/'receipt.json');require(gr['glb_sha']==sha(g/'candidate.glb'),'geometry artifact mismatch');require(gr['watertight'] and not gr['visual_approval'] and not gr['game_activation'],'geometry receipt scope invalid');completed.append('geometry')
        import trimesh,numpy as np
        trimesh.util.allclose=lambda a,b,atol=1e-8:float(np.ptp(a-b))<atol
        geom=trimesh.load(g/'candidate.glb',force='mesh',process=False);ply=g/'face_triposr_256.ply';temp=g/'candidate-reexport.ply';geom.export(temp)
        require(sha(temp)==profile['expected_ply_sha256'],'unverified shape identity for this face profile')
        if ply.exists():require(sha(ply)==sha(temp),'cached PLY differs');temp.unlink()
        else:os.replace(temp,ply)
        completed.append('geometry_format')
        if (f/'receipt.json').exists():
            fr=load(f/'receipt.json');require(fr['mesh_original_sha256']==sha(ply),'front cache source mismatch');require(sha(f/'receipt.json')==profile['expected_front_receipt_sha256'],'front landmark receipt mismatch')
        else:run(base/'front_landmarks.py','--mesh-ply',ply,'--source',a.source,'--output-dir',f)
        require(sha(f/'receipt.json')==profile['expected_front_receipt_sha256'],'front landmark proof mismatch');require(baseline_content_sha(f/'front_preview.glb')==profile['expected_front_content_sha256'],'front visual baseline mismatch');completed.append('semantic_front_landmarks')
        # The multiview stage itself owns UV generation, overlap checks, visibility and feature protection.
        if not (b/'receipt.json').exists():run(stage,'--mesh-ply',ply,'--source',a.source,'--front-receipt',f/'receipt.json','--output-dir',b,'--render','--baseline-glb',f/'front_preview.glb')
        br=load(b/'receipt.json');require(br['original_geometry_sha256']==sha(ply) and br['source_sha256']==sha(a.source),'bake receipt input mismatch');require(br['output_sha256']==sha(b/'candidate.glb'),'bake candidate hash mismatch');require(br['triangles']==gr['triangles'],'bake changed triangles');require(br['raster_stats']['atlas']==0 and br['chart_match_fraction']==1.0,'bake UV validation failed')
        require(br.get('stage_source_sha256')=={k:v for k,v in identity['bake_sibling_sha'].items() if k!=stage.name},'bake stage source identity mismatch');require(br.get('visual_approval') is False and br.get('game_registration') is False,'bake cannot approve itself');require('actual_render_sha256' in br and len(br['actual_render_sha256'])>=8,'actual render proof missing');completed.append('multiview_bake')
        artifacts={str(x.relative_to(out)):sha(x) for x in [g/'candidate.glb',g/'receipt.json',ply,f/'receipt.json',f/'front_preview.glb',b/'candidate.glb',b/'receipt.json',b/'atlas.png']};artifacts.update({str((b/name).relative_to(out)):h for name,h in br['actual_render_sha256'].items() if sha(b/name)==h});require(len(artifacts)>=16,'actual render output hash mismatch');save('REVIEW_CANDIDATE_READY',artifacts=artifacts);print('REVIEW_CANDIDATE_READY',b/'candidate.glb')
    except Exception as e:save('HOLD',str(e));raise
if __name__=='__main__':main()
