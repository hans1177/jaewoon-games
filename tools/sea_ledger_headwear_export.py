"""Restore only descriptive 1517 guidance from the exact NationAttire module.
This never transfers asset IDs, approves models or infers identity.
"""
import argparse,hashlib,json,shutil,subprocess,tempfile
from pathlib import Path
SHA='7bcea7bdab0e6f27b473a092fcd19933a73fe0e07e442c3482f0dbc999a88a96'
BLOB='ffa1e0abfb033198d10a399bd0af9f968c61167e'
p=argparse.ArgumentParser()
p.add_argument('--luau',type=Path,required=True);p.add_argument('--source',type=Path,required=True);p.add_argument('--output',type=Path,required=True)
a=p.parse_args()
raw=a.source.read_bytes()
if hashlib.sha256(raw).hexdigest()!=SHA:raise SystemExit('Original source changed; no output.')
if a.output.exists():raise SystemExit('Output exists; no overwrite.')
with tempfile.TemporaryDirectory() as tmp:
 d=Path(tmp);(d/'NationAttire.luau').write_bytes(raw);shutil.copy(Path(__file__).with_name('sea_ledger_headwear_export.luau'),d/'export.luau')
 out=subprocess.run([str(a.luau.resolve()),str(d/'export.luau')],cwd=d,check=True,capture_output=True,text=True,timeout=45)
d=json.loads(out.stdout)
if len(d['countries'])!=15 or any(len(x)!=24 for x in d['countries'].values()):raise SystemExit('Source output incomplete.')
r={'schemaVersion':1,'sourceGitBlob':BLOB,'sourceSHA256':SHA,'referenceYear':1517,'status':'GUIDANCE_ONLY','policy':{'purpose':'Exact original code output descriptors, not approved meshes or validated historical evidence for every port. 1517 game start; user-customizable choices compatible with proven 1517 source, no auto identity inference. No source asset IDs in this export.', 'explicitContext':'Religion, marital status, warrior role and season never inferred from port or player appearance; scenario is guidance only after relevant context explicitly set. No child customization in this adult preset data.', 'havana':'Configured new_spain effective Havana 1517 synthetic anchorage; source labels include Nahua styles from another geographic community. HOLD all new_spain style rows for local Caribbean/actual origin research, do not auto apply.', 'hairHat':'Hat shape and hairstyle compatibility require actual 3D front/side/back, pose and collision/occlusion proof. Never hide head/face; mask only authored compatible hair regions. Unknown combination HOLD.', 'skinTone':'Independent user choice with approved skin material; no forced skin tone from nationality.', 'faceMorph':'Only approved existing morph-target controls or actual face presets; no invented morph parameters.', 'beardJewelry':'Independent approved era-appropriate accessory asset with head/face attachment and style compatibility; ancestry or religion not inferred.'},'scenarios':d['scenarios'],'countries':{k:{'localStatus':'HOLD_GEOGRAPHY' if k=='new_spain' else 'REFERENCE_ONLY','rows':v} for k,v in d['countries'].items()}}
with a.output.open('x',encoding='utf-8') as f:f.write(json.dumps(r,ensure_ascii=False,separators=(',',':')).replace('},{','},\n{')+'\n')
print('15 countries × 12 explicit adult scenarios × 2 sexes; 360 guidance-only rows.')
