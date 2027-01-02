"""Remove unused source accessor data only; verify all active horse geometry/texture/rig bytes."""
from knight_maker import *
P=ROOT/'output';p=P/'knight.glb';j,b=read_glb(p.read_bytes());o=copy.deepcopy(j);old=copy.deepcopy(j);active=set()
for m in o['meshes']:
 for x in m['primitives']:active.update(x['attributes'].values());active.add(x['indices'])
for s in o['skins']:active.add(s['inverseBindMatrices'])
for z in o['animations']:
 ids=sorted({c['sampler'] for c in z['channels']});sm={s:i for i,s in enumerate(ids)};z['samplers']=[z['samplers'][i] for i in ids]
 for c in z['channels']:c['sampler']=sm[c['sampler']]
 for s in z['samplers']:active.update([s['input'],s['output']])
aa={k:i for i,k in enumerate(sorted(active))};views={j['accessors'][i]['bufferView'] for i in aa};views.update(i['bufferView'] for i in j['images']);vv={k:i for i,k in enumerate(sorted(views))}
o['accessors']=[o['accessors'][k] for k in aa]
for a in o['accessors']:a['bufferView']=vv[a['bufferView']]
nb=bytearray();nv=[]
for k in vv:
 v=copy.deepcopy(j['bufferViews'][k]);start=v.get('byteOffset',0);raw=b[start:start+v['byteLength']];nb.extend(b'\0'*((-len(nb))%4));v['byteOffset']=len(nb);nb.extend(raw);nv.append(v)
o['bufferViews']=nv
for m in o['meshes']:
 for x in m['primitives']:x['attributes']={k:aa[i] for k,i in x['attributes'].items()};x['indices']=aa[x['indices']]
for s in o['skins']:s['inverseBindMatrices']=aa[s['inverseBindMatrices']]
for z in o['animations']:
 for s in z['samplers']:
  for k in ['input','output']:s[k]=aa[s[k]]
for im in o['images']:im['bufferView']=vv[im['bufferView']]
w=Writer(o,nb);w.save(p);c,cb=read_glb(p.read_bytes());h,hb=read_glb((ROOT/'input/knight_mount.glb').read_bytes())
def eq(a,ab,i,c,cb,k):return access(a,ab,i).tobytes()==access(c,cb,k).tobytes()
def img(a,ab,i):
 v=a['bufferViews'][a['images'][i]['bufferView']];return ab[v.get('byteOffset',0):v.get('byteOffset',0)+v['byteLength']]
checks={}
for i,m in enumerate(h['meshes']):
 for l,x in enumerate(m['primitives']):
  y=c['meshes'][i]['primitives'][l];assert x['material']==y['material']
  if i==4:
   ov=access(h,hb,x['attributes']['POSITION']);of=access(h,hb,x['indices']).reshape(-1,3);nv=access(c,cb,y['attributes']['POSITION']);nf=access(c,cb,y['indices']).reshape(-1,3)
   for k,v in x['attributes'].items():
    arr=access(h,hb,v);cmp=access(c,cb,y['attributes'][k]);assert arr.tobytes()==cmp[:len(arr)].tobytes(),k
   source_faces={tuple(t) for t in of};retained=[tuple(t) for t in nf if np.max(t)<len(ov)];assert len(retained)==len(of)-248 and set(retained)<=source_faces
   checks['tack_original_vertex_attribute_prefix_exact']=True;checks['tack_only_248_source_faces_replaced']=True
  else:
   assert eq(h,hb,x['indices'],c,cb,y['indices'])
   for k,v in x['attributes'].items():assert eq(h,hb,v,c,cb,y['attributes'][k]),k
checks['horse_untouched_mesh_attribute_index_bytes_exact']=True
assert eq(h,hb,h['skins'][0]['inverseBindMatrices'],c,cb,c['skins'][0]['inverseBindMatrices']);assert h['skins'][0]['joints']==c['skins'][0]['joints'];assert img(h,hb,0)==img(c,cb,0);assert h['materials'][0]==c['materials'][0]
checks.update(horse_inverse_bind_bytes_exact=True,horse_joint_ids_exact=True,horse_texture_bytes_exact=True,horse_material_exact=True)
for clip,orig in HORSE.items():
 if clip=='attack':continue
 a=next(x for x in h['animations'] if x['name']==orig);z=next(x for x in c['animations'] if x['name']==clip);u={tuple(x['target'][k] for k in ['node','path']):z['samplers'][x['sampler']] for x in z['channels']}
 for x in a['channels']:
  key=tuple(x['target'][k] for k in ['node','path']);s=a['samplers'][x['sampler']];t=u[key]
  for k in ['input','output']:assert eq(h,hb,s[k],c,cb,t[k]),(clip,key,k)
 checks[clip+'_exact_horse_full_source_channel_bytes']=True
d=p.read_bytes();q=P/'knight_receipt.json';r=json.loads(q.read_text());r['sha256']=hashlib.sha256(d).hexdigest();r['git_blob']=sha_git(d);r['compaction']={'removed_unused_buffer_views':len(j['bufferViews'])-len(nv),'before_bin_bytes':len(b),'after_bin_bytes':len(cb),'note':'Original inactive data removed to fit transport. Five tack components repaired in composite only; all other source meshes, original tack vertex attributes and 5 full source animation channel arrays exact. Original horse file untouched.',**checks};q.write_text(json.dumps(r,indent=2));print('COMPACT',len(d),r['sha256'],checks)
