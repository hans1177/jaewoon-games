import pathlib,sys,json,struct,hashlib,copy
import numpy as np
sha=lambda b:hashlib.sha256(b).hexdigest()
mode=sys.argv[1];inp,out=map(pathlib.Path,sys.argv[2:4]);raw=inp.read_bytes();assert mode in ('near','far') and sha(raw)=="cbc9b5b14059bd1d34ab3bbb154f101e1ed5bb2714e9774cbf4587279d1390a8" and not out.exists()
gp=pathlib.Path(mode+'-head-geometry.json');pins={'near':'943be5f70008a0bb845cd2175a20fe677a3e4ea6f4ad7112d4719282efdb0792','far':'64783967381511678741c51f4ad702dc4b44f20db733a2be264789cba79adb4b'};assert sha(gp.read_bytes())==pins[mode];G=json.loads(gp.read_text())
n,_=struct.unpack_from('<II',raw,12);j=json.loads(raw[20:20+n]);b=raw[28+n:];orig=copy.deepcopy(j);B=bytearray(b);p=j['meshes'][6]['primitives'][0];assert j['meshes'][6]['name']=='CC0 fitted head'
def acc(i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];dt={5126:'<f4',5123:'<u2',5125:'<u4',5121:'u1'}[a['componentType']];c={'VEC3':3,'SCALAR':1,'VEC4':4,'VEC2':2}[a['type']]
 return np.frombuffer(b,dt,count=a['count']*c,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,c)
old=copy.deepcopy(p['attributes']);joints=acc(old['JOINTS_0']);weights=acc(old['WEIGHTS_0']);assert np.array_equal(np.unique(joints,axis=0),[[4,0,0,0]]) and np.array_equal(np.unique(weights,axis=0),[[1,0,0,0]])
coords=np.asarray(G['vertices'],dtype='<f4');coord=coords[:,[0,2,1]]*np.array([1,1,-1],dtype='<f4');uvs=np.asarray(G['loop_uv'],dtype='<f4');uvs[:,1]=1-uvs[:,1];norm=np.asarray(G['loop_normals'],dtype='<f4')[:,[0,2,1]]*np.array([1,1,-1],dtype='<f4')
lut={};pos=[];uv=[];normal=[];idx=[];posmap=[]
for f,ls in zip(G['triangles'],G['loops']):
 for i,l in zip(f,ls):
  key=(i,tuple(uvs[l]),tuple(norm[l]))
  if key not in lut:
   lut[key]=len(pos);pos.append(coord[i]);uv.append(uvs[l]);normal.append(norm[l]);posmap.append(i)
  idx.append(lut[key])
pos=np.asarray(pos,dtype='<f4');uv=np.asarray(uv,dtype='<f4');normal=np.asarray(normal,dtype='<f4');idx=np.asarray(idx,dtype='<u2').reshape(-1,1)
assert len(pos)<65536 and len(idx)==({'near':9056,'far':7158}[mode])*3 and np.isfinite(normal).all() and np.max(np.abs(np.linalg.norm(normal,axis=1)-1))<.01
def append(data,target):
 while len(B)%4:B.append(0)
 j['bufferViews'].append({'buffer':0,'byteOffset':len(B),'byteLength':data.nbytes,'target':target});B.extend(data.tobytes());return len(j['bufferViews'])-1
def replace(old,data,target):
 a=copy.deepcopy(j['accessors'][old]);a['bufferView']=append(data,target);a.pop('byteOffset',None);a['count']=len(data)
 if 'min' in a:a['min']=data.min(0).tolist()
 if 'max' in a:a['max']=data.max(0).tolist()
 j['accessors'].append(a);return len(j['accessors'])-1
arrays={'POSITION':pos,'NORMAL':normal,'TEXCOORD_0':uv,'JOINTS_0':np.tile(joints[0],(len(pos),1)),'WEIGHTS_0':np.tile(weights[0],(len(pos),1))}
for k,x in arrays.items():p['attributes'][k]=replace(old[k],x,34962)
assert j['accessors'][p['indices']]['componentType']==5123;p['indices']=replace(p['indices'],idx,34963)
assert bytes(B[:len(b)])==b and j['nodes']==orig['nodes'] and j['skins']==orig['skins'] and j['animations']==orig['animations'] and j['materials']==orig['materials'] and j['images']==orig['images'] and all(a==c for i,(a,c) in enumerate(zip(j['meshes'],orig['meshes'])) if i!=6)
while len(B)%4:B.append(0)
j['buffers'][0]['byteLength']=len(B);js=json.dumps(j,separators=(',',':'),ensure_ascii=False).encode();js+=b' '*((-len(js))%4)
out.write_bytes(struct.pack('<4sII',b'glTF',2,28+len(js)+len(B))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(B),b'BIN\x00')+B)
r={'status':'HOLD_SOURCE_NEUTRAL_LOD_TECHNICAL_ONLY','mode':mode,'input_sha256':sha(raw),'output_sha256':sha(out.read_bytes()),'head_unique_vertices':len(coords),'head_uv_export_vertices':len(pos),'head_triangles':len(idx)//3,'total_model_triangles':12278-3621+len(idx)//3,'original_binary_prefix_exact':True,'nonhead_meshes_exact':30,'original_material_texture_bytes_exact':True,'original_nodes_skin_animation_exact':True,'head_rigid_joint':4,'morph_targets':0,'visual_approval':False,'game_registration':False}
pathlib.Path(mode+'-export-receipt.json').write_text(json.dumps(r,indent=2));pathlib.Path(mode+'-uv-export-lineage.json').write_text(json.dumps({'mode':mode,'glb_sha256':r['output_sha256'],'export_vertex_to_geometry_vertex':posmap}));print(r)

