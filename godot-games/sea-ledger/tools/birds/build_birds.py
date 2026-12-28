"""Image-only bird producer dispatcher and bounded measured retries. No auto activation."""
from pathlib import Path
import argparse,hashlib,json,subprocess,sys,shutil
p=argparse.ArgumentParser(description=__doc__)
p.add_argument('reference',type=Path)
p.add_argument('--species',default='auto',choices=['auto','wildduck','duck'])
p.add_argument('--lod',choices=['pc','mobile','both'],default='both')
p.add_argument('--output-dir',type=Path,default=Path('bird-candidates'))
args=p.parse_args();root=Path(__file__).resolve().parent
ref=args.reference.resolve();out=args.output_dir.resolve();out.mkdir(parents=True,exist_ok=True)
sha=hashlib.sha256(ref.read_bytes()).hexdigest()
known={'b95cffdafa0e2233d82f7e7122766ab9aeb74a715f65d1617c42bb35fd99d571':'wildduck','0dbf151bfd6b31a31aaa902e52d7c04edf4a0575bc1515091be33a0adc690a9d':'duck'}
species=known.get(sha) if args.species=='auto' else args.species
if args.species!='auto' and sha in known and known[sha]!=args.species:species=None
# Never overwrite an earlier run; a caller may choose a fresh directory or use the returned run path.
if any(out.glob('*_attempt*_HOLD.glb')) or any(out.glob('*_production_HOLD.json')):
 base=out;run_id=1
 while (base/f'run_{run_id:03d}').exists():run_id+=1
 out=base/f'run_{run_id:03d}';out.mkdir()
index={'reference_sha256':sha,'species':species,'approved':False,'status':'HOLD','outputs':[]}
if not species:
 index['failure_reason']='Unknown image species profile; exact side/front/dorsal input cannot establish species identity without a known reference or explicit species metadata. No invented identity.'
 (out/'intake_HOLD.json').write_text(json.dumps(index,indent=2));raise SystemExit(index['failure_reason'])
for lod in (['pc','mobile'] if args.lod=='both' else [args.lod]):
 attempts=[];reason='initial';repair_reasons=set()
 for i in range(3):
  path=out/f'{species}_{lod}_attempt{i}_HOLD.glb'
  receipt=path.with_suffix('.receipt.json')
  cmd=[sys.executable,str(root/'native_avian.py'),'--reference',str(ref),'--output',str(path),'--species',species,'--lod',lod,'--repair-pass',str(i),'--repair-reason',reason]
  proc=subprocess.run(cmd,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True)
  path.with_suffix('.log').write_text(proc.stdout)
  if proc.returncode!=0 or not receipt.is_file():
   final='HOLD_PRODUCER_FAILURE';text=proc.stdout[-1600:];attempts.append({'attempt':i,'status':final,'reason':text})
   # Only retry a known numerical/artwork extraction failure; new invalid panel layout must be fixed at reference stage.
   if 'bill region' in text or 'bill length' in text:repair_reasons.add('bill silhouette');reason='; '.join(sorted(repair_reasons));continue
   break
  result=json.loads(receipt.read_text());issues=result.get('measured_retry_reasons',[])
  attempts.append({'attempt':i,'status':'MEASURED_PASS_VISUAL_HOLD' if not issues else 'MEASURED_HOLD','issues':issues,'file':path.name,'sha256':result['sha256'],'metrics':result['quality_metrics']})
  if not issues:break
  repair_reasons.update(issues);reason='; '.join(sorted(repair_reasons))
 best=min((x for x in attempts if 'sha256' in x),key=lambda x:(len(x['issues']),-x['attempt']),default=None)
 index['outputs'].append({'lod':lod,'attempts':attempts,'best_candidate':best,'status':'READY_FOR_NATIVE_VISUAL_REVIEW' if best and not best['issues'] else 'HOLD_MEASURED_OR_PRODUCER_FAILURE'})
index['status']='READY_FOR_NATIVE_VISUAL_REVIEW' if all(x['status']=='READY_FOR_NATIVE_VISUAL_REVIEW' for x in index['outputs']) else 'HOLD'
(out/f'{species}_production_HOLD.json').write_text(json.dumps(index,indent=2));print(json.dumps({'species':species,'status':index['status'],'receipt':str(out/f'{species}_production_HOLD.json'),'outputs':[(o['lod'],o['status'],len(o['attempts'])) for o in index['outputs']]},indent=2))
