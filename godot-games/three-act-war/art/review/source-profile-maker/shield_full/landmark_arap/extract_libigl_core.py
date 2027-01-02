#!/usr/bin/env python3
"""Extract ONLY the public MPL libigl core from the exact official wheel. No network."""
import argparse,hashlib,pathlib,zipfile
WHEEL_SHA="4a1d28aebfeb8b232a58943b1af318ec61a1fff7650a9d25a1396ba8fa1ef6d6"
FILES={
 "igl/__init__.py":"a7b3c75c4c68adea69e637ac1649a80a17cf3012e87cc31a9ee0978a15065e90",
 "igl/pyigl_core.abi3.so":"9ea8002055d490a125652091a7391cbe1f22b642798ab1bb966ee4e4f5a73387",
 "igl/pyigl_core.pyi":"dfd64b33a4e12f7316539b37ffa1574112ce3b792b9e7c86f2f956b4b3800404",
 "libigl-2.6.3.dist-info/licenses/LICENSE.MPL2":"fab3dd6bdab226f1c08630b1dd917e11fcb4ec5e1e020e2c16f83a0a13863e85"}
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument("wheel",type=pathlib.Path);p.add_argument("out",type=pathlib.Path);a=p.parse_args()
 if hashlib.sha256(a.wheel.read_bytes()).hexdigest()!=WHEEL_SHA:raise SystemExit("wheel SHA mismatch")
 if a.out.exists():raise SystemExit("refuse existing output")
 with zipfile.ZipFile(a.wheel) as z:
  data={k:z.read(k) for k in FILES}
  if any(hashlib.sha256(v).hexdigest()!=FILES[k] for k,v in data.items()):raise SystemExit("core member SHA mismatch")
  a.out.mkdir(parents=True)
  for k,v in data.items():
   p=a.out/k;p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(v)
 print("CORE_ONLY_OK; GPL/restricted/CGAL modules not extracted")
if __name__=="__main__": main()

