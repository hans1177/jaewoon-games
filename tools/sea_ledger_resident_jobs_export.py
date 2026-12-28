"""Reproduce Sea Ledger visual resident job profiles from the exact original Luau module.
Does not change Roblox game, copy assets, or spawn/economically hire any residents.
"""
import argparse,hashlib,json,shutil,subprocess,tempfile
from pathlib import Path
EXPECTED_SHA='6e5502bec757041e413bb2e97dffa13505bced497785a3152dc016c23d095cc7'
EXPECTED_BLOB='eccef43989845e04e4833ff4458e9c353b7f72d5'
p=argparse.ArgumentParser()
p.add_argument('--luau',type=Path,required=True)
p.add_argument('--source',type=Path,required=True)
p.add_argument('--output',type=Path,required=True)
a=p.parse_args()
raw=a.source.read_bytes()
if hashlib.sha256(raw).hexdigest()!=EXPECTED_SHA:raise SystemExit('Source changed, inspect first; no output.')
if a.output.exists():raise SystemExit('Output exists; refuse overwrite.')
fixture=Path(__file__).with_name('sea_ledger_resident_jobs_export.luau')
with tempfile.TemporaryDirectory() as tmp:
 d=Path(tmp)
 (d/'ResidentLife.luau').write_bytes(raw)
 shutil.copy(fixture,d/'export.luau')
 run=subprocess.run([str(a.luau.resolve()),str(d/'export.luau')],cwd=d,check=True,capture_output=True,text=True,timeout=60)
lines=run.stdout.splitlines()
if not lines or not lines[0].startswith('DATA '):raise SystemExit('Original exporter did not produce data.')
result=json.loads(lines[0][5:])
if result.get('total')!=56 or len(result.get('jobs',{}))!=9 or len(result.get('jobOrder',[]))!=5:raise SystemExit('Unexpected source roles/classes.')
data={'schemaVersion':1,'referenceYear':1517,'sourceGitBlob':EXPECTED_BLOB,'sourceSHA256':EXPECTED_SHA,'scope':'Exact original visual subjob, task phases and profession palette mapping. Economic job counts unchanged; actual historical role, port-specific rights and verified existing worksite and path required before use; generic source role labels not automatic cultural appropriateness. No Roblox model appearance aliases transferred.'}|result
with a.output.open('x',encoding='utf-8') as f:f.write(json.dumps(data,ensure_ascii=False,indent=2)+'\n')
print('56 visual subjobs exported; no economy, assets or runtime mutations.')
