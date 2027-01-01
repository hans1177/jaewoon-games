#!/usr/bin/env python3
"""Optional reproducible CPU build of the exact reviewed MIT xatlas source.

Receipts are local build evidence, not remote attestation or art approval.
The source+wrapper hash pins are immutable for this version.
"""
import argparse,hashlib,json,os,pathlib,subprocess,tempfile
UPSTREAM='f700c7790aaa030e794b52ba7791a05c085faf0c'
SOURCE_SHA256={
 'xatlas_stage.cpp':'e32f05b63395e9c581a5dd1d4d83504720841d4ba2cc8d3d5e2606ac09c0bb0b',
 'vendor/xatlas/LICENSE':'2c16d5b1c2808277fe975b4f70f0fd9afc9b3bcf04e6c676665a82cb2d5579e3',
 'vendor/xatlas/xatlas.cpp':'0ed0283aad005c94738cb0cc4612dba264379d29dea5b3c9b242f2d4752d5df4',
 'vendor/xatlas/xatlas.h':'e7675335ad8ab1c1cc9060ad153cf6b8ba2ee914282044eb5f02c49590218fbd',
 'vendor/xatlas/xatlas_c.h':'3aef0438ca395a7c4c215de9fe40460a4530d19654bd21a3f849c76775fbc972',
}
def sha(p):return hashlib.sha256(pathlib.Path(p).read_bytes()).hexdigest()
def check_sources(root):
    if any((root/name).is_symlink() or sha(root/name)!=digest for name,digest in SOURCE_SHA256.items()):
        raise ValueError('xatlas pinned source or wrapper mismatch')
    return dict(SOURCE_SHA256)
def verify(tool,root,receipt):
    sources=check_sources(root)
    r=json.loads(receipt.read_text())
    expected={'upstream_commit':UPSTREAM,'license':'MIT','source_sha256':sources,
              'binary_sha256':sha(tool),'builder_sha256':sha(__file__)}
    if any(r.get(k)!=v for k,v in expected.items()) or not isinstance(r.get('compiler'),str):
        raise ValueError('xatlas build receipt does not match exact pinned sources and current executable')
    return {**expected,'build_receipt_sha256':sha(receipt),'compiler':r['compiler']}
def build(root,out):
    root=root.resolve();out=out.resolve();receipt=out.with_name(out.name+'.build.json')
    if out.exists() or receipt.exists():raise ValueError('choose a new build output')
    sources=check_sources(root)
    version=subprocess.run(['c++','--version'],check=True,capture_output=True,text=True).stdout.splitlines()[0]
    with tempfile.TemporaryDirectory(dir=out.parent) as tmp:
        binary=pathlib.Path(tmp)/'xatlas_stage'
        subprocess.run(['c++','-std=c++17','-O2','-pthread','-I'+str(root/'vendor/xatlas'),
            str(root/'xatlas_stage.cpp'),str(root/'vendor/xatlas/xatlas.cpp'),'-o',str(binary)],check=True,timeout=180)
        r={'upstream_commit':UPSTREAM,'license':'MIT','source_sha256':sources,'binary_sha256':sha(binary),
           'builder_sha256':sha(__file__),'compiler':version}
        evidence=pathlib.Path(tmp)/'build.json';evidence.write_text(json.dumps(r,sort_keys=True,indent=2)+'\n')
        # Don't replace an existing build even if a concurrent build raced us.
        os.link(binary,out);os.link(evidence,receipt)
    print(json.dumps(verify(out,root,receipt),indent=2))
if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--source-root',type=pathlib.Path,required=True);p.add_argument('--output',type=pathlib.Path,required=True)
    a=p.parse_args();build(a.source_root,a.output)
