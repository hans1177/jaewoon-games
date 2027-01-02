"""Export the producer's closed body core as a separate static identity GLB for optional geometric review.
This is NOT the full animal assembly or a printing certificate; articulated feathers and hidden anatomy remain unverified.
"""
import argparse,json,struct,hashlib
from pathlib import Path
import numpy as np
p=argparse.ArgumentParser(description=__doc__);p.add_argument('core_obj',type=Path);p.add_argument('--species',choices=['wildduck','duck','goose'],required=True);p.add_argument('--out',type=Path,required=True);a=p.parse_args()
V=[];F=[]
for line in a.core_obj.read_text().splitlines():
 if line.startswith('v '):V.append([float(x) for x in line.split()[1:]])
 elif line.startswith('f '):F.append([int(x)-1 for x in line.split()[1:]])
 elif line.strip() and not line.startswith('#'):raise SystemExit('HOLD unsupported OBJ row')
scale={'wildduck':.432,'duck':.468,'goose':.64}[a.species]
ratio=np.ones(3,dtype='f4');source_receipt=a.core_obj.with_name(a.core_obj.name.replace('.core_review.obj','.receipt.json'));ratio_source='No matching emitted-model receipt; normalized core coordinates only'
if source_receipt!=a.core_obj and source_receipt.is_file():
 data=json.loads(source_receipt.read_text());shape=data.get('shape_ratio',{})
 if data.get('species')!=a.species or not all(isinstance(shape.get(k),(int,float)) and .5<=shape[k]<=1.5 for k in ['lateral','length']):raise SystemExit('HOLD mismatching core model shape receipt')
 ratio=np.array([shape['lateral'],1.,shape['length']],dtype='f4');ratio_source=hashlib.sha256(source_receipt.read_bytes()).hexdigest()
v=np.asarray(V,dtype='f4')*scale*ratio;f=np.asarray(F,dtype='u4')
if len(v)<4 or f.ndim!=2 or f.shape[1]!=3 or not np.isfinite(v).all():raise SystemExit('HOLD invalid emitted core geometry')
n=np.zeros_like(v);fn=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]])
for i in range(3):np.add.at(n,f[:,i],fn)
length=np.linalg.norm(n,axis=1)
if not np.isfinite(length).all() or np.any(length<1e-12):raise SystemExit('HOLD undefined static core normals')
n/=length[:,None]
b=bytearray();views=[];acc=[]
def add(x,ty,c,tgt):
 b.extend(b'\0'*(-len(b)%4));x=np.ascontiguousarray(x);views.append({'buffer':0,'byteOffset':len(b),'byteLength':x.nbytes,'target':tgt});b.extend(x.tobytes())
 d={'bufferView':len(views)-1,'componentType':c,'count':len(x),'type':ty}
 if ty=='VEC3':d.update(min=x.min(0).tolist(),max=x.max(0).tolist())
 acc.append(d);return len(acc)-1
pa=add(v,'VEC3',5126,34962);na=add(n.astype('<f4'),'VEC3',5126,34962);ix=add(f.reshape(-1).astype('<u4'),'SCALAR',5125,34963)
j={'asset':{'version':'2.0','generator':'Sea Ledger actual emitted original SDF core review'},'scene':0,'scenes':[{'nodes':[0]}],'nodes':[{'mesh':0}],'meshes':[{'name':'Closed continuous body core only','primitives':[{'attributes':{'POSITION':pa,'NORMAL':na},'indices':ix,'mode':4}]}],'bufferViews':views,'accessors':acc,'buffers':[{'byteLength':len(b)}]}
s=json.dumps(j,separators=(',',':')).encode();s+=b' '*(-len(s)%4);b.extend(b'\0'*(-len(b)%4));a.out.write_bytes(struct.pack('<III',0x46546c67,2,28+len(s)+len(b))+struct.pack('<II',len(s),0x4e4f534a)+s+struct.pack('<II',len(b),0x4e4942)+b)
receipt={'status':'STATIC_CORE_REVIEW_ONLY','species':a.species,'source_obj_sha256':hashlib.sha256(a.core_obj.read_bytes()).hexdigest(),'sha256':hashlib.sha256(a.out.read_bytes()).hexdigest(),'triangle_count':len(f),'physical_scale_authoring':scale,'shape_ratio':ratio.tolist(),'shape_ratio_receipt_sha256_or_reason':ratio_source,'assembly_printability':'NOT ASSESSED; body core only, hidden surfaces may be inferred, not a printable full bird'}
a.out.with_suffix('.core_receipt.json').write_text(json.dumps(receipt,indent=2));print(receipt)
