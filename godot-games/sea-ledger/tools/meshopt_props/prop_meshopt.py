#!/usr/bin/env python3
"""Optional offline static GLB lossless authoring; never modify source or activate runtime."""
import argparse,collections,copy,ctypes as C,hashlib,json,struct,time
from pathlib import Path
SIZE={5120:1,5121:1,5122:2,5123:2,5125:4,5126:4}
NCOMP={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}
INDEX={5121:'B',5123:'H',5125:'I'}
def sha(b):return hashlib.sha256(b).hexdigest()
def glb(path):
 b=path.read_bytes(); magic,ver,length=struct.unpack_from('<4sII',b)
 if magic!=b'glTF' or ver!=2 or length!=len(b):raise ValueError('Not GLB2')
 off=12; chunks={}
 while off<len(b):
  n,t=struct.unpack_from('<I4s',b,off);off+=8
  if t in chunks or n%4 or off+n>len(b):raise ValueError('Invalid GLB chunk')
  chunks[t]=b[off:off+n];off+=n
 if set(chunks)!={b'JSON',b'BIN\x00'}:raise ValueError('Only JSON/BIN static GLB supported')
 return b,json.loads(chunks[b'JSON']),chunks[b'BIN\x00']
def encode(j,b):
 p=json.dumps(j,separators=(',',':'),ensure_ascii=False).encode();p+=b' '*(-len(p)%4);b+=b'\0'*(-len(b)%4)
 return struct.pack('<4sII',b'glTF',2,12+8+len(p)+8+len(b))+struct.pack('<I4s',len(p),b'JSON')+p+struct.pack('<I4s',len(b),b'BIN\0')+b
def view_data(j,b,i):
 v=j['bufferViews'][i];o=v.get('byteOffset',0);return b[o:o+v['byteLength']]
def accessor_data(j,b,i):
 a=j['accessors'][i]
 if 'sparse' in a or a['type'] not in NCOMP:raise ValueError('Sparse or matrix accessor unsupported')
 v=j['bufferViews'][a['bufferView']];sz=SIZE[a['componentType']]*NCOMP[a['type']];stride=v.get('byteStride',sz);off=a.get('byteOffset',0);raw=view_data(j,b,a['bufferView'])
 if stride<sz or off+(a['count']-1)*stride+sz>len(raw):raise ValueError('Malformed accessor')
 return [raw[off+x*stride:off+x*stride+sz] for x in range(a['count'])]
def idx_data(j,b,p):
 if 'indices' not in p: return list(range(j['accessors'][p['attributes']['POSITION']]['count']))
 a=j['accessors'][p['indices']]
 if a['componentType'] not in INDEX or a['type']!='SCALAR':raise ValueError('Invalid index accessor')
 return [struct.unpack('<'+INDEX[a['componentType']],x)[0] for x in accessor_data(j,b,p['indices'])]
def payload(j):
 return sum(a['count']*SIZE[a['componentType']]*NCOMP[a['type']] for a in j['accessors'])
def optimize(src,dst,lib):
 start=time.perf_counter();raw,doc,bin=glb(src);j=copy.deepcopy(doc)
 # Restrict to unskinned independent triangle GLBs, one local BIN, no unknown extensions.
 if len(j['buffers'])!=1 or j['buffers'][0].get('uri') or j.get('skins') or j.get('animations') or any('skin' in n for n in j.get('nodes',[])):raise ValueError('Not a static local GLB')
 # Material extensions (e.g. transmission) are preserved verbatim; geometry-level extensions are refused.
 if j.get('extensions') or any('extensions' in v for v in j['bufferViews']) or any('extensions' in a for a in j['accessors']):raise ValueError('Geometry/top-level extensions unsupported')
 for img in j.get('images',[]):
  if 'bufferView' not in img:raise ValueError('External images unsupported')
 view_refs=collections.Counter(a['bufferView'] for a in j['accessors']);view_refs.update(x['bufferView'] for x in j.get('images',[]))
 accessor_refs=collections.Counter()
 for m in j['meshes']:
  for p in m['primitives']:
   if p.get('mode',4)!=4 or p.get('targets') or p.get('extensions') or 'POSITION' not in p['attributes'] or any(k.startswith(('JOINTS','WEIGHTS')) for k in p['attributes']):raise ValueError('Unsupported primitive')
   if 'indices' not in p:raise ValueError('Only indexed GLB benchmark supported')
   accessor_refs.update(p['attributes'].values());accessor_refs.update([p['indices']])
 # Keep unshared vertex accessors and uniquely owned views only. A shared index accessor is permitted only if all uses produce byte-identical output.
 if any(accessor_refs[i]<1 for i in range(len(j['accessors']))) or any(view_refs[a['bufferView']]!=1 for a in j['accessors']):raise ValueError('Shared view or unused accessor: HOLD')
 if any(v.get('buffer')!=0 or v.get('byteStride') for v in j['bufferViews']):raise ValueError('Interleaved/multiple buffers HOLD')
 replacements={};receipts=[]
 for mi,m in enumerate(j['meshes']):
  for pi,p in enumerate(m['primitives']):
   attrs=sorted(p['attributes']);ids=[p['attributes'][k] for k in attrs]
   if any(accessor_refs[i]!=1 for i in ids):raise ValueError('Shared vertex accessor HOLD')
   arr=[accessor_data(doc,bin,i) for i in ids]
   n=len(arr[0]);assert all(len(x)==n for x in arr)
   widths=[len(a[0]) for a in arr];stride=sum(widths);pad=(-stride)%4;stride+=pad
   source=[b''.join(a[i] for a in arr)+b'\0'*pad for i in range(n)]
   idx=idx_data(doc,bin,p);assert all(0<=i<n for i in idx) and len(idx)%3==0
   # Unreferenced input vertices could change encoded bounds; hold instead.
   if len(set(idx))!=n:raise ValueError('Unreferenced vertices HOLD')
   cidx=(C.c_uint*len(idx))(*idx);csource=(C.c_ubyte*(n*stride)).from_buffer_copy(b''.join(source))
   newidx=(C.c_uint*len(idx))();newbytes=(C.c_ubyte*(n*stride))();metrics=(C.c_float*8)()
   t=time.perf_counter();nv=lib.prop_opt(cidx,len(idx),csource,n,stride,newidx,newbytes,metrics);ms=(time.perf_counter()-t)*1000
   assert 0<nv<=n;newdata=bytes(newbytes)[:nv*stride];newverts=[newdata[i*stride:(i+1)*stride] for i in range(nv)]
   # Exact oriented triangle multiset, all bytes of all attributes, not merely positions.
   def tris(v,ind):return collections.Counter(tuple(v[ind[i+k]] for k in range(3)) for i in range(0,len(ind),3))
   assert tris(source,idx)==tris(newverts,newidx)
   off=0
   for aid,w in zip(ids,widths):
    a=j['accessors'][aid];v=a['bufferView'];a['count']=nv;a['byteOffset']=0
    replacements[v]=b''.join(x[off:off+w] for x in newverts);off+=w
   a=j['accessors'][p['indices']];fmt=INDEX[a['componentType']];a['byteOffset']=0
   if 'min' in a:a['min']=[min(newidx)]
   if 'max' in a:a['max']=[max(newidx)]
   ixbytes=struct.pack('<'+fmt*len(newidx),*newidx)
   if a['bufferView'] in replacements and replacements[a['bufferView']]!=ixbytes:raise ValueError('Shared index accessor needs divergent layout HOLD')
   replacements[a['bufferView']]=ixbytes
   receipts.append({'mesh':mi,'primitive':pi,'material':p.get('material'),'attributes':attrs,'triangles':len(idx)//3,'vertices_before':n,'vertices_after':nv,'milliseconds':ms,'acmr_before':metrics[0],'acmr_after':metrics[2],'overfetch_before':metrics[1],'overfetch_after':metrics[3],'remap_only_acmr':metrics[4],'remap_only_overfetch':metrics[5],'cache_only_acmr':metrics[6],'cache_only_overfetch':metrics[7],'exact_oriented_attribute_triangles':True})
 outbin=bytearray()
 for i,v in enumerate(j['bufferViews']):
  outbin+=b'\0'*(-len(outbin)%4);v['byteOffset']=len(outbin)
  data=replacements.get(i,view_data(doc,bin,i));v['byteLength']=len(data);outbin+=data
 j['buffers'][0]['byteLength']=len(outbin)
 # Only accessor metadata and buffer layout may change; unchanged materials, textures, node transforms, names, extensions and images.
 for k in doc:
  if k not in ('accessors','bufferViews','buffers'):assert j[k]==doc[k]
 image_hashes=[]
 for img in doc.get('images',[]):
  old=view_data(doc,bin,img['bufferView']);new=view_data(j,outbin,img['bufferView']);assert old==new;image_hashes.append(sha(old))
 candidate=encode(j,bytes(outbin));dst.write_bytes(candidate)
 # Candidate is not promoted until exact native visual checks; little/no improvement remains HOLD.
 result={'source_sha256':sha(raw),'candidate_sha256':sha(candidate),'source_bytes':len(raw),'candidate_bytes':len(candidate),'source_array_bytes':payload(doc),'candidate_array_bytes':payload(j),'embedded_images':image_hashes,'material_slots':len(doc.get('materials',[])),'meshes':len(doc['meshes']),'exact_metadata_preserved':True,'exact_oriented_attribute_triangles':True,'triangles':sum(r['triangles'] for r in receipts),'vertices_before':sum(r['vertices_before'] for r in receipts),'vertices_after':sum(r['vertices_after'] for r in receipts),'total_ms':(time.perf_counter()-start)*1000,'primitives':receipts,'status':'NO_CHANGE_HOLD' if len(candidate)>=len(raw) and payload(j)>=payload(doc) else 'OFFLINE_REVIEW_ONLY; NO_LIVE_REPLACEMENT','native_visual_status':'REVIEW_REQUIRED; native fixture not automatically run or promoted'}
 return result
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('source',type=Path);p.add_argument('output',type=Path);p.add_argument('--lib',required=True);a=p.parse_args()
 if a.output.exists():raise SystemExit('Output exists; refuse overwrite')
 a.output.mkdir(parents=False)
 lib=C.CDLL(a.lib);lib.prop_opt.argtypes=[C.POINTER(C.c_uint),C.c_size_t,C.POINTER(C.c_ubyte),C.c_size_t,C.c_size_t,C.POINTER(C.c_uint),C.POINTER(C.c_ubyte),C.POINTER(C.c_float)];lib.prop_opt.restype=C.c_size_t
 try:r=optimize(a.source,a.output/'candidate.glb',lib)
 except ValueError as e:r={'status':'HOLD','reason':str(e),'source_sha256':sha(a.source.read_bytes())}
 (a.output/'receipt.json').write_text(json.dumps(r,indent=2));print(json.dumps(r,indent=2))
