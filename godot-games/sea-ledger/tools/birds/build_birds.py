"""Image-only bird producer dispatcher and bounded measured retries. No auto activation."""
from pathlib import Path
import argparse,hashlib,json,subprocess,sys,shutil
p=argparse.ArgumentParser(description=__doc__)
p.add_argument('reference',type=Path)
p.add_argument('--species',default='auto',choices=['auto','wildduck','duck','goose'])
p.add_argument('--lod',choices=['pc','mobile','both','master','all'],default='all')
p.add_argument('--hidden-reference',type=Path,default=None)
p.add_argument('--volume-checker',type=Path,default=None,help='Optional existing static core geometric checker; never a release gate')
p.add_argument('--output-dir',type=Path,default=Path('bird-candidates'))
args=p.parse_args();root=Path(__file__).resolve().parent
ref=args.reference.resolve();out=args.output_dir.resolve();out.mkdir(parents=True,exist_ok=True)
sha=hashlib.sha256(ref.read_bytes()).hexdigest()
known={'b95cffdafa0e2233d82f7e7122766ab9aeb74a715f65d1617c42bb35fd99d571':'wildduck','0dbf151bfd6b31a31aaa902e52d7c04edf4a0575bc1515091be33a0adc690a9d':'duck','1d3c3328fdad0b980674ce077970d8eba13ebf7e11e3a5862d98ea8630625ff7':'goose'}
species=known.get(sha) if args.species=='auto' else args.species
if args.species!='auto' and sha in known and known[sha]!=args.species:species=None
# Never overwrite an earlier run; a caller may choose a fresh directory or use the returned run path.
if any(out.glob('*_attempt*_HOLD.glb')) or any(out.glob('*_production_HOLD.json')):
 base=out;run_id=1
 while (base/f'run_{run_id:03d}').exists():run_id+=1
 out=base/f'run_{run_id:03d}';out.mkdir()
index={'reference_sha256':sha,'hidden_reference_sha256':hashlib.sha256(args.hidden_reference.read_bytes()).hexdigest() if args.hidden_reference else None,'species':species,'approved':False,'status':'HOLD','outputs':[]}
if not species:
 index['failure_reason']='Unknown image species profile; exact side/front/dorsal input cannot establish species identity without a known reference or explicit species metadata. No invented identity.'
 (out/'intake_HOLD.json').write_text(json.dumps(index,indent=2));raise SystemExit(index['failure_reason'])
master_core=None;master_sha=None
for lod in (['master','pc','mobile'] if args.lod=='all' else (['pc','mobile'] if args.lod=='both' else [args.lod])):
 if args.lod=='all' and lod!='master' and not master_core:
  index['outputs'].append({'lod':lod,'status':'HOLD_MASTER_CORE_NOT_AVAILABLE','attempts':[],'best_candidate':None})
  continue

 attempts=[];reason='initial';repair_reasons=set()
 for i in range(3):
  path=out/f'{species}_{lod}_attempt{i}_HOLD.glb'
  receipt=path.with_suffix('.receipt.json')
  cmd=[sys.executable,str(root/'native_avian.py'),'--reference',str(ref),'--output',str(path),'--species',species,'--lod',lod,'--repair-pass',str(i),'--repair-reason',reason]
  if args.hidden_reference:cmd.extend(['--hidden-reference',str(args.hidden_reference.resolve())])
  if master_core and lod!='master':cmd.extend(['--core-master',str(master_core),'--core-master-sha256',master_sha,'--master-source-sha256',sha])
  proc=subprocess.run(cmd,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True)
  path.with_suffix('.log').write_text(proc.stdout)
  if proc.returncode!=0 or not receipt.is_file():
   final='HOLD_PRODUCER_FAILURE';text=proc.stdout[-1600:];attempts.append({'attempt':i,'status':final,'reason':text})
   # Only retry a known numerical/artwork extraction failure; new invalid panel layout must be fixed at reference stage.
   if 'bill region' in text or 'bill length' in text:repair_reasons.add('bill silhouette');reason='; '.join(sorted(repair_reasons));continue
   break
  result=json.loads(receipt.read_text());issues=result.get('measured_retry_reasons',[])
  attempts.append({'attempt':i,'status':'MEASURED_PASS_VISUAL_HOLD' if not issues else 'MEASURED_HOLD','issues':issues,'file':path.name,'sha256':result['sha256'],'metrics':result['quality_metrics'],'hidden_surface_review':result.get('hidden_surface_review',{})})
  if not issues:break
  repair_reasons.update(issues);reason='; '.join(sorted(repair_reasons))
 best=min((x for x in attempts if 'sha256' in x),key=lambda x:(len(x['issues']),-x['attempt']),default=None)
 entry={'lod':lod,'attempts':attempts,'best_candidate':best,'status':'READY_FOR_NATIVE_VISUAL_REVIEW' if best and not best['issues'] else 'HOLD_MEASURED_OR_PRODUCER_FAILURE'}
 if lod=='master' and best:
  source=(out/best['file']).with_suffix('.core_review.obj')
  static=out/f'{species}_static_core_HOLD.glb'
  if source.is_file():
   if not best['issues']:
    master_core=source;master_sha=hashlib.sha256(source.read_bytes()).hexdigest();entry['core_master_sha256']=master_sha
   cp=subprocess.run([sys.executable,str(root/'core_review_export.py'),str(source),'--species',species,'--out',str(static)],stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True)
   (out/'core_export.log').write_text(cp.stdout)
   if cp.returncode==0:
    entry['static_core_review']=json.loads(static.with_suffix('.core_receipt.json').read_text())
    if args.volume_checker:
     check=out/'optional_volume_review.json';cc=subprocess.run([sys.executable,str(args.volume_checker.resolve()),'--asset',str(static),'--domain','avian','--expected-sha256',entry['static_core_review']['sha256'],'--out',str(check)],stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True)
     (out/'optional_volume_review.log').write_text(cc.stdout)
     entry['optional_volume_review']=json.loads(check.read_text()) if check.is_file() else {'status':'HOLD','reason':'Optional checker did not produce receipt'}
   else:entry['static_core_review']={'status':'HOLD','reason':cp.stdout[-1000:]}
 index['outputs'].append(entry)
index['status']='READY_FOR_NATIVE_VISUAL_REVIEW' if all(x['status']=='READY_FOR_NATIVE_VISUAL_REVIEW' for x in index['outputs']) else 'HOLD'
(out/f'{species}_production_HOLD.json').write_text(json.dumps(index,indent=2));print(json.dumps({'species':species,'status':index['status'],'receipt':str(out/f'{species}_production_HOLD.json'),'outputs':[(o['lod'],o['status'],len(o['attempts'])) for o in index['outputs']]},indent=2))
