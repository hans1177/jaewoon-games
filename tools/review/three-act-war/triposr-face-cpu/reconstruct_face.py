#!/usr/bin/env python3
"""Review-only CPU image-to-mesh adapter for pinned MIT TripoSR.
Never registers, rigs, or upgrades a game asset. Source artwork stays local.
"""
import argparse, hashlib, json, os, shutil, sys, tempfile, time, types
from pathlib import Path

UPSTREAM='107cefdc244c39106fa830359024f6a2f1c78871'
REVISION='5b521936b01fbe1890f6f9baed0254ab6351c04a'
PINS={
 'model.ckpt':'429e2c6b22a0923967459de24d67f05962b235f79cde6b032aa7ed2ffcd970ee',
 'config.yaml':'74ca708ce086bf68e97709ea6b3d91f14717921c04691e84043f0eb8fcc68e62',
 'dino_config.json':'b87c0270b97db085fd82cf114a761fd0f62ae7914fbd407c752a2260646b689c'}
UPSTREAM_PY_PINS={'tsr/bake_texture.py': '931d066c25d5943dc7b71469b63c308df3f37b8e7f6df558ee5e348d7936d5b7', 'tsr/models/isosurface.py': '94c9a2ec27f8fe3c2fb57558ef28be253eb77074d2c171d49a41cf73d95d6f5e', 'tsr/models/nerf_renderer.py': 'afe8c12c964078b2c6bb3922d2e30969aa59f7edbacb8cb73d2c3df839dc785f', 'tsr/models/network_utils.py': 'b3d48e86be9ca3f3abc1bfd774f640fd350e4365843d804e2a3145e7692e1419', 'tsr/models/tokenizers/image.py': 'f6da23124dfabe6a1f8d0d27693d0cece6574de68be15487a77781b6a9d73195', 'tsr/models/tokenizers/triplane.py': '44811fbd53013d6f49e229ecfd0717f89dd8ebeb71608aeb1f8e5ed1d5e8e378', 'tsr/models/transformer/attention.py': '347c1a707257cb4eb664ebe9ecd16db7b6006131e74925c049245d2c0101ba7e', 'tsr/models/transformer/basic_transformer_block.py': 'ced8ce4c5c5bbc13368130bc15dee1717cc6bc7f35699f64d03aeec185b1198e', 'tsr/models/transformer/transformer_1d.py': 'fd83a71d59d04ef0a45dbadcc63f9d56d354ebc011a40f5589eb1786a1dd15f4', 'tsr/system.py': '7aec93e421394ad7c746b6d63a0189532b57b26af9a199fc75ac3bb7c993c94f', 'tsr/utils.py': 'd9d1a645fef7ea489615bff3471fd01a4941a2c0e138c5dff5daae619563279b'}

def sha(path):
    with open(path,'rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()
def require(path,expected):
    if sha(path)!=expected: raise ValueError(f'hash mismatch: {path.name}')

def prepare(src,crop,out):
    import numpy as np
    from PIL import Image
    from scipy.ndimage import binary_fill_holes,label
    im=Image.open(src).convert('RGB'); x,y,w,h=crop
    if min(x,y)<0 or w<64 or h<64 or x+w>im.width or y+h>im.height: raise ValueError('invalid crop')
    a=np.array(im.crop((x,y,x+w,y+h))).astype(np.int16)
    # Restrict this automated intake to a neutral gray studio background. Do not invent missing silhouette.
    bg=(a.max(2)-a.min(2)<18)&(a.mean(2)>100)&(a.mean(2)<200)
    if np.mean(np.r_[bg[0],bg[-1],bg[:,0],bg[:,-1]])<.90: raise ValueError('non-neutral or clipped source: HOLD')
    lab,n=label(bg); border=set(np.r_[lab[0],lab[-1],lab[:,0],lab[:,-1]])-{0}
    fg=binary_fill_holes(~np.isin(lab,list(border)));lab,n=label(fg);counts=np.bincount(lab.ravel());counts[0]=0;mask=lab==counts.argmax()
    ys,xs=np.where(mask); box=[int(xs.min()),int(ys.min()),int(xs.max()+1),int(ys.max()+1)]
    if min(box[0],box[1],w-box[2],h-box[3])<8: raise ValueError('clipped silhouette or insufficient margin: HOLD')
    cut=np.where(mask[:,:,None],a,128).astype('uint8')[box[1]:box[3],box[0]:box[2]]
    h,w=cut.shape[:2]; size=int(np.ceil(max(w,h)/.85)); canvas=np.full((size,size,3),128,dtype='uint8'); dy=(size-h)//2; dx=(size-w)//2; canvas[dy:dy+h,dx:dx+w]=cut
    Image.fromarray(canvas).resize((512,512),Image.Resampling.LANCZOS).save(out)
    return box

def main():
    p=argparse.ArgumentParser();p.add_argument('--source',type=Path,required=True);p.add_argument('--source-sha',required=True);p.add_argument('--crop',type=int,nargs=4,required=True);p.add_argument('--upstream',type=Path,required=True);p.add_argument('--weights',type=Path,required=True);p.add_argument('--out',type=Path,required=True);p.add_argument('--resolution',type=int,choices=[128,256],default=128);p.add_argument('--threads',type=int,choices=range(1,9),default=5);a=p.parse_args()
    for k,v in PINS.items():require(a.weights/k,v)
    require(a.source,a.source_sha)
    actual={str(x.relative_to(a.upstream)) for x in (a.upstream/'tsr').rglob('*.py')}
    if actual!=set(UPSTREAM_PY_PINS):raise ValueError('upstream source file list mismatch')
    for k,v in UPSTREAM_PY_PINS.items():require(a.upstream/k,v)
    out=a.out.resolve();out.mkdir(parents=True,exist_ok=True)
    key={'source_sha':a.source_sha,'crop':a.crop,'weights':PINS,'upstream':UPSTREAM,'resolution':a.resolution,'adapter_sha':sha(Path(__file__))}
    receipt=out/'receipt.json'; meshpath=out/'candidate.glb';inputpath=out/'input.png'
    if receipt.exists():
        prev=json.loads(receipt.read_text())
        if prev['key']==key and meshpath.exists() and sha(meshpath)==prev['glb_sha'] and inputpath.exists() and sha(inputpath)==prev['input_sha']: print('CACHE_HIT',meshpath);return
        raise ValueError('existing receipt does not match; use a new directory')
    if meshpath.exists():raise ValueError('unreceipted candidate exists; HOLD')
    box=prepare(a.source,a.crop,inputpath)
    os.environ.update(TORCH_FORCE_WEIGHTS_ONLY_LOAD='1',HF_HUB_OFFLINE='1',HF_HOME=str(out/'hf_cache'),TRANSFORMERS_CACHE=str(out/'hf_cache'),TOKENIZERS_PARALLELISM='false')
    import torch,numpy as np,trimesh
    from PIL import Image
    from skimage.measure import marching_cubes
    # Preserve upstream source tree; adapt only CPU marching cubes axis convention and lazy unused background-removal import.
    t=time.monotonic(); torch.set_num_threads(a.threads);torch.set_num_interop_threads(1);torch.manual_seed(0)
    with tempfile.TemporaryDirectory(dir=out) as td:
        copy=Path(td)/'tsr';shutil.copytree(a.upstream/'tsr',copy,ignore=shutil.ignore_patterns('__pycache__','*.pyc'))
        path=copy/'utils.py'; source=path.read_text();assert '\nimport rembg\n' in source
        path.write_text(source.replace('\nimport rembg\n','\n').replace('        image = rembg.remove(image, session=rembg_session, **rembg_kwargs)','        import rembg\n        image = rembg.remove(image, session=rembg_session, **rembg_kwargs)'))
        mod=types.ModuleType('torchmcubes')
        def cpu_mc(volume,level):
            verts,faces,_,_=marching_cubes(volume.detach().cpu().numpy(),level=level,allow_degenerate=False,gradient_direction='descent');return torch.from_numpy(np.ascontiguousarray(verts[:,::-1])),torch.from_numpy(np.ascontiguousarray(faces.astype(np.int64)))
        mod.marching_cubes=cpu_mc;sys.modules['torchmcubes']=mod;sys.path.insert(0,td)
        from tsr.system import TSR
        import tsr.models.tokenizers.image as tokenizer
        def config_only(**kw):
            if kw!={'repo_id':'facebook/dino-vitb16','filename':'config.json'}:raise RuntimeError('unexpected network request')
            return str((a.weights/'dino_config.json').resolve())
        tokenizer.hf_hub_download=config_only
        from omegaconf import OmegaConf
        cfg=OmegaConf.load(a.weights/'config.yaml');OmegaConf.resolve(cfg);model=TSR(cfg);model.load_state_dict(torch.load(a.weights/'model.ckpt',map_location='cpu',weights_only=True,mmap=True),strict=True,assign=True);model.eval();model.renderer.set_chunk_size(4096)
        with torch.inference_mode():
            scene=model([Image.open(inputpath).convert('RGB')],device='cpu');print('ENCODED',list(scene.shape),flush=True);mesh=model.extract_mesh(scene,True,resolution=a.resolution)[0]
        if mesh.volume<0:mesh.invert()
        if not mesh.is_watertight:raise ValueError('mesh not watertight: HOLD')
        # trimesh 4.0.5 ndarray.ptp compatibility for NumPy 2.x, scoped to exporter.
        trimesh.util.allclose=lambda a,b,atol=1e-8:float(np.ptp(a-b))<atol
        mesh.export(meshpath)
        r={'key':key,'input_sha':sha(inputpath),'glb_sha':sha(meshpath),'foreground_bbox':box,'vertices':len(mesh.vertices),'triangles':len(mesh.faces),'watertight':bool(mesh.is_watertight),'duration_seconds':time.monotonic()-t,'visual_approval':False,'game_activation':False,'status':'REVIEW_ONLY'}
        receipt.write_text(json.dumps(r,indent=2)+'\n');print(json.dumps(r))
if __name__=='__main__':main()
