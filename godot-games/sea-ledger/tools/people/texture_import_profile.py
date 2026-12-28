"""Generate isolated review-only import sidecars; no game routing or asset overwrite.
The lossless mipmapped default remains authoritative. VRAM is an optional HOLD
profile until desktop/mobile appearance and hardware compatibility are reviewed.
"""
from pathlib import Path
import argparse, hashlib, json, re
ap=argparse.ArgumentParser(description=__doc__)
ap.add_argument("--imports",type=Path,required=True,help="existing lossless .import sidecar folder")
ap.add_argument("--receipt",type=Path,action="append",required=True,help="one or more generated bake receipts")
ap.add_argument("--output",type=Path,required=True)
ap.add_argument("--profile",choices=("lossless_default","vram_review"),default="lossless_default")
a=ap.parse_args()
if a.imports.resolve()==a.output.resolve():raise SystemExit("Use separate output directory")
names=set()
for path in a.receipt:
 r=json.loads(path.read_text())
 for p in r["pieces"]:
  if p["status"]!="READY_NATIVE_REVIEW":continue
  for q in p["files"]:
   n=q["file"]
   if Path(n).name!=n or not n.endswith(".jpg"):raise ValueError("Unsafe map name")
   names.add(n+".import")
a.output.mkdir(parents=True,exist_ok=True)
rows=[]
for name in sorted(names):
 inp=a.imports/name;out=a.output/name
 if out.exists():raise FileExistsError(out)
 s=inp.read_text()
 if 'compress/mode=0' not in s or 'mipmaps/generate=true' not in s:
  raise ValueError(f"{inp}: expected reviewed lossless mipmapped source")
 if a.profile=="vram_review":
  s,c=re.subn(r"(?m)^compress/mode=0$","compress/mode=2",s)
  if c!=1:raise ValueError(f"{inp}: compression mode missing")
  s,c=re.subn(r"(?m)^compress/normal_map=0$","compress/normal_map="+("1" if name.endswith("_nor.jpg.import") else "2"),s)
  if c!=1:raise ValueError(f"{inp}: normal mode missing")
 out.write_text(s)
 rows.append({"file":name,"source_sha256":hashlib.sha256(inp.read_bytes()).hexdigest(),"output_sha256":hashlib.sha256(out.read_bytes()).hexdigest()})
(a.output/"profile_receipt.json").write_text(json.dumps({"profile":a.profile,"state":"HOLD_REVIEW_ONLY" if a.profile=="vram_review" else "LOSSLESS_REFERENCE","note":"Godot editor reimport must regenerate remap paths and encoded texture files in a disposable project. No runtime configuration changed.","files":rows},indent=2)+"\n")
print("PROFILE",a.profile,len(rows))
