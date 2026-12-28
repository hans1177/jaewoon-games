#!/usr/bin/env python3
"""Private exact-source candidate build. No network/registration/game writes."""
import argparse, ast, hashlib, json, os, shutil, stat, subprocess, tempfile
from pathlib import Path
HERE=Path(__file__).resolve().parent
EXPECTED_GLB='dac6ebccf982b46d6663edcf92bc6552b61be2552e636f674b3e43571fed8ede'
def pinned_sources():
 for n in ast.parse((HERE/'build_coif_v9.py').read_text()).body:
  if isinstance(n,ast.Assign) and any(isinstance(t,ast.Name) and t.id=='EXPECTED' for t in n.targets):
   return ast.literal_eval(n.value)
 raise RuntimeError('missing pinned sources')
def read_pinned(p,want):
 fd=os.open(p,os.O_RDONLY|getattr(os,'O_NOFOLLOW',0))
 try:
  s=os.fstat(fd)
  if not stat.S_ISREG(s.st_mode) or not 0<s.st_size<8_000_000:raise ValueError('bad input size or nonregular file: '+str(p))
  with os.fdopen(fd,'rb',closefd=False) as f: b=f.read(8_000_000)
  if hashlib.sha256(b).hexdigest()!=want:raise ValueError('source hash mismatch: '+p.name)
  return b
 finally:os.close(fd)
def verify_metrics(m):
 if m['triangles']!=4588 or m['vertices']!=2304 or len(m['metrics'])!=7:raise ValueError('unexpected fit counts')
 for i in m['metrics']:
  if i['head_overlap'] or i['eyes_overlap'] or i['brows_overlap'] or i['eye_rays_blocked'] or any(i['body_overlap'].values()) or i['min_signed_mm']<1.75:raise ValueError('fit failed: '+str(i))
def main():
 p=argparse.ArgumentParser();p.add_argument('--source',type=Path,required=True);p.add_argument('--output',type=Path,required=True);p.add_argument('--blender',type=Path,default=Path('/usr/bin/blender'));a=p.parse_args()
 src=a.source.absolute();out=a.output.absolute()
 if src.resolve()!=src or not src.is_dir():raise ValueError('authorized regular source dir required')
 if out.parent.resolve()!=out.parent or not out.parent.is_dir() or out.exists() or out.is_symlink():raise ValueError('fresh output in existing regular parent required')
 snapshots={f:read_pinned(src/f,h) for f,h in pinned_sources().items()}
 if out.is_relative_to(src):raise ValueError('must not write into source')
 ver=subprocess.check_output([str(a.blender),'--version'],text=True).splitlines()[0]
 if 'Blender 4.3.2' not in ver:raise RuntimeError('exact tested Blender required')
 with tempfile.TemporaryDirectory(prefix='.coif-stage-',dir=out.parent) as tmp:
  d=Path(tmp);(d/'source').mkdir();(d/'config').mkdir();(d/'cache').mkdir();(d/'tmp').mkdir()
  for f,b in snapshots.items():(d/'source'/f).write_bytes(b)
  env=os.environ.copy();env.update(XDG_CONFIG_HOME=str(d/'config'),XDG_CACHE_HOME=str(d/'cache'),TMPDIR=str(d/'tmp'),COIF_STAGE=str(d))
  log=d/'build.log'
  with log.open('wb') as l:subprocess.run([str(a.blender),'-b','-t','4','--factory-startup','--disable-autoexec','--python-exit-code','1','--python',str(HERE/'build_coif_v9.py')],cwd=d,env=env,stdout=l,stderr=subprocess.STDOUT,check=True)
  glb=d/'lisbon_coif_v9_HOLD.glb'
  if hashlib.sha256(glb.read_bytes()).hexdigest()!=EXPECTED_GLB:raise ValueError('unexpected deterministic GLB hash; HOLD')
  verify_metrics(json.loads((d/'motion_metrics_v9.json').read_text()))
  with (d/'roundtrip.log').open('wb') as l:r=subprocess.run([str(a.blender),'-b','-t','2','--factory-startup','--disable-autoexec','--python-exit-code','1','--python',str(HERE/'glb_roundtrip_v9.py')],cwd=d,env=env,stdout=l,stderr=subprocess.STDOUT)
  if r.returncode!=0:raise RuntimeError('roundtrip failed: '+(d/'roundtrip.log').read_text(errors='replace')[-3000:])
  fit=json.loads((d/'glb_roundtrip_metrics.json').read_text())
  if fit['triangles']!=4588 or fit['max_bidirectional_vertex_to_surface_m']>0.000001 or any(fit['contacts'].values()):raise ValueError('GLB roundtrip fit failed')
  with (d/'relaxed.log').open('wb') as l:r=subprocess.run([str(a.blender),'-b','-t','4','--factory-startup','--disable-autoexec','--python-exit-code','1','--python',str(HERE/'render_relaxed_v9.py')],cwd=d,env=env,stdout=l,stderr=subprocess.STDOUT)
  if r.returncode!=0:raise RuntimeError('relaxed failed: '+(d/'relaxed.log').read_text(errors='replace')[-3000:])
  if any(json.loads((d/'relaxed_metrics.json').read_text())['contacts'].values()):raise ValueError('relaxed contact')
  # Output only verified generated assets: no raw source files/temporary config.
  names=['lisbon_coif_v9_HOLD.glb','lisbon_coif_v9_HOLD.blend','motion_metrics_v9.json','glb_roundtrip_metrics.json','relaxed_metrics.json','build.log','roundtrip.log','relaxed.log']+[f'coif_v9_{pose}{view}.png' for pose in ('','relaxed_') for view in ('front','three_quarter','back')]
  if any(not (d/name).is_file() or (d/name).stat().st_size<=0 for name in names):raise ValueError('incomplete generated proof')
  out.mkdir(exist_ok=False)
  for name in names:shutil.copyfile(d/name,out/name)
  receipt={'status':'PRIVATE_HOLD','scope':'exact private Blender diagnostic; no game wiring or commercial approval','sha256':{name:hashlib.sha256((out/name).read_bytes()).hexdigest() for name in names}}
  (out/'manifest.json').write_text(json.dumps(receipt,indent=2)+'\n')
  print('PRIVATE_HOLD',EXPECTED_GLB)
if __name__=='__main__':main()
