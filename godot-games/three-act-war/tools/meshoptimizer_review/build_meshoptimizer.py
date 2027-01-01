#!/usr/bin/env python3
"""Build verified official meshoptimizer MIT subset for optional CPU review processing."""
import argparse,hashlib,json,pathlib,subprocess
r=pathlib.Path(__file__).resolve().parent
def git_blob(b):return hashlib.sha1(b"blob "+str(len(b)).encode()+b"\0"+b).hexdigest()
def sha(b):return hashlib.sha256(b).hexdigest()
p=argparse.ArgumentParser(description=__doc__);p.add_argument("--output",type=pathlib.Path,required=True);p.add_argument("--compiler",default="c++");a=p.parse_args()
out=a.output.resolve();receipt=out.with_name(out.name+".build.json")
if out.exists() or receipt.exists():raise ValueError("choose a new build output")
pin=json.loads((r/"upstream_pin.json").read_text())
for name,expected in pin["source_git_blobs"].items():
 data=(r/"upstream"/name).read_bytes()
 if git_blob(data)!=expected:raise ValueError("pinned upstream Git blob mismatch: "+name)
files=["allocator.cpp","indexgenerator.cpp","vcacheoptimizer.cpp","vfetchoptimizer.cpp"]
subprocess.run([a.compiler,"-O2","-DNDEBUG","-std=c++11","-fPIC","-shared","-Wl,--no-undefined","-I"+str(r/"upstream/src"),*[str(r/"upstream/src"/f) for f in files],"-o",str(out)],check=True)
version=subprocess.run([a.compiler,"--version"],check=True,capture_output=True,text=True).stdout.splitlines()[0]
data={"repository":pin["repository"],"tag":pin["tag"],"commit":pin["commit"],"license":pin["license"],"source_git_blobs":pin["source_git_blobs"],"library_sha256":sha(out.read_bytes()),"compiler":version}
receipt.write_text(json.dumps(data,indent=2)+"\n");print(json.dumps(data,indent=2))
