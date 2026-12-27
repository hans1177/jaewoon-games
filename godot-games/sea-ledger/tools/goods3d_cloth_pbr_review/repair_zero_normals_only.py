#!/usr/bin/env python3
"""Exact source-approved cloth normal-only alternative. No size increase; writes a new candidate only."""
import sys,struct,json,hashlib
from pathlib import Path
import numpy as np
src,out=map(Path,sys.argv[1:3]);assert src.resolve()!=out.resolve()
old=src.read_bytes();assert hashlib.sha256(old).hexdigest()=='5940a04ab1f2bf9c447ca905b9d3f0be9ecc8e1a31acd4ab970c338304a6725e'
jl=struct.unpack_from('<I',old,12)[0];g=json.loads(old[20:20+jl]);base=28+jl;p=g['meshes'][0]['primitives'][0]
def access(i):
 a=g['accessors'][i];v=g['bufferViews'][a['bufferView']];assert not v.get('byteStride')
 return np.frombuffer(old,{5126:'<f4',5125:'<u4'}[a['componentType']],count=a['count']*{'SCALAR':1,'VEC3':3}[a['type']],offset=base+v['byteOffset']+a.get('byteOffset',0))
f=access(p['indices']).reshape(-1,3);n=access(p['attributes']['NORMAL']).reshape(-1,3).copy()
bad=np.linalg.norm(n,axis=1)<.9;assert bad.sum()==6
a=g['accessors'][p['attributes']['NORMAL']];v=g['bufferViews'][a['bufferView']];off=base+v['byteOffset']+a.get('byteOffset',0)
new=bytearray(old);allowed=set()
for k in np.flatnonzero(bad):
 neighbors=np.unique(f[np.any(f==k,axis=1)].ravel());neighbors=neighbors[~bad[neighbors]]
 assert len(neighbors)>=2
 val=n[neighbors].astype('float64').sum(axis=0);val/=np.linalg.norm(val)
 start=off+int(k)*12;new[start:start+12]=val.astype('<f4').tobytes();allowed.update(range(start,start+12))
changed={i for i,(a,b) in enumerate(zip(old,new)) if a!=b};assert changed<=allowed and len(new)==len(old)
out.write_bytes(new)
print(json.dumps({'source_sha256':hashlib.sha256(old).hexdigest(),'candidate_sha256':hashlib.sha256(new).hexdigest(),'source_bytes':len(old),'candidate_bytes':len(new),'repaired_vertices':np.flatnonzero(bad).tolist(),'changed_bytes':len(changed),'allowed_byte_count':len(allowed),'outside_bytes_changed':0,'source_file_preserved':True,'pbr_maps_added':False},indent=2))
