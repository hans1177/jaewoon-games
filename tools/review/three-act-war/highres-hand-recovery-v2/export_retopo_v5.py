"""Source-backed skin/nail material, exact neutral rig/body preservation. Independent review only."""
import pathlib,json,hashlib,struct,copy,subprocess,math
import numpy as np
from scipy.spatial.transform import Rotation as R
from scipy.ndimage import label,binary_fill_holes,binary_erosion,distance_transform_edt,map_coordinates
from PIL import Image,ImageDraw,ImageFilter
P=pathlib.Path(__file__).parent;ROOT=P.parent;sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest();SRC=P/'shield_hands_neutral_reference.png';BASE=ROOT/'finger-native-review/finger_native_scaffold.glb';XAT=ROOT/'shield-highres-recovery/xatlas_stage';assert sha(BASE)=='2fe26ab324f2b39f9033ae5241b48d2b5d5e15d4072ab9b4982c6a18e01a2753' and sha(SRC)=='73d20b5a4e5526074e775e3e5ff4e2c5ac423a791ef1367a10ddc1aa4557b527' and sha(XAT)=='7b0f2cdad457321b6a622eaf86bfa00b09b096b206f3c183611597290bac45eb';d=json.loads((P/'fit_v5.json').read_text());I=np.array(Image.open(SRC).convert('RGB'));raw=BASE.read_bytes();n=struct.unpack_from('<I',raw,12)[0];j=json.loads(raw[20:20+n]);B=raw[28+n:];orig=copy.deepcopy(j);buf=bytearray(B)
def acc(i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];dt={5126:'<f4',5123:'<u2',5125:'<u4',5121:'u1'}[a['componentType']];c={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']];return np.frombuffer(buf,dt,count=a['count']*c,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,c).copy()
def view(data,target=None):
 buf.extend(b'\0'*(-len(buf)%4));i=len(j['bufferViews']);v={'buffer':0,'byteOffset':len(buf),'byteLength':len(data)}
 if target:v['target']=target
 j['bufferViews'].append(v);buf.extend(data);return i
def put(a,ty,ct,target=None,lim=False):
 a=np.ascontiguousarray(a);i=len(j['accessors']);v={'bufferView':view(a.tobytes(),target),'componentType':ct,'count':len(a),'type':ty}
 if lim:v.update(min=a.min(0).tolist(),max=a.max(0).tolist())
 j['accessors'].append(v);return i
parents={k:i for i,n in enumerate(j['nodes']) for k in n.get('children',[])};names={n['name']:i for i,n in enumerate(j['nodes'])};joints=j['skins'][1]['joints'];digits=joints[17:];skin_index={j['nodes'][i]['name']:k for k,i in enumerate(joints)}
def matrix(n):
 if 'matrix' in n:return np.array(n['matrix']).reshape(4,4).T
 m=np.eye(4);m[:3,:3]=R.from_quat(n.get('rotation',[0,0,0,1])).as_matrix()@np.diag(n.get('scale',[1,1,1]));m[:3,3]=n.get('translation',[0,0,0]);return m
def world(doc,i):return world(doc,parents[i])@matrix(doc['nodes'][i]) if i in parents else matrix(doc['nodes'][i])
def y_up(v):return np.asarray(v)[...,[0,2,1]]*np.array([1,1,-1])
def align(a,b):
 a=a/np.linalg.norm(a);b=b/np.linalg.norm(b);v=np.cross(a,b);c=np.clip(a@b,-1,1);return R.identity() if np.linalg.norm(v)<1e-8 else R.from_rotvec(v/np.linalg.norm(v)*np.arccos(c))
old_data=json.loads((ROOT/'finger-rig-review/neutral_finger_authoring.json').read_text());old_world={i:world(orig,i) for i in digits};old_q={i:np.array(j['nodes'][i]['rotation']) for i in digits};new_q={}
for s,hd in d.items():
 for name,rec in hd['bones'].items():
  i=names[name];a=old_data[s]['bones'][name];o=y_up(np.array(a['tail'])-a['head']);v=y_up(np.array(rec['tail'])-rec['head']);rot=align(o,v);oldm=old_world[i];W=np.eye(4);W[:3,:3]=rot.as_matrix()@oldm[:3,:3];W[:3,3]=y_up(rec['head']);L=np.linalg.inv(world(j,parents[i]))@W;U,ss,Vt=np.linalg.svd(L[:3,:3]);rotL=U@Vt;scale=np.diag(rotL.T@L[:3,:3]);assert np.linalg.det(rotL)>.999 and np.max(abs(L[:3,:3]-rotL@np.diag(scale)))<1e-5
  j['nodes'][i].update(translation=L[:3,3].tolist(),rotation=R.from_matrix(rotL).as_quat().tolist(),scale=scale.tolist());new_q[i]=np.array(j['nodes'][i]['rotation']);assert np.max(np.abs(world(j,i)-W))<1e-5
old_ib=acc(j['skins'][1]['inverseBindMatrices']);new_ib=np.vstack([old_ib[:17],np.array([np.linalg.inv(world(j,i)).T.flatten() for i in digits],'<f4')]);j['skins'][1]['inverseBindMatrices']=put(new_ib,'MAT4',5126)
for a in j['animations'][5:]:
 for c in a['channels']:
  i=c['target']['node'];assert i in digits;sm=a['samplers'][c['sampler']];q=acc(sm['output']);Q=(R.from_quat(new_q[i])*R.from_quat(old_q[i]).inv()*R.from_quat(q)).as_quat()
  for k in range(1,len(Q)):
   if Q[k-1]@Q[k]<0:Q[k]*=-1
  sm['output']=put(Q.astype('<f4'),'VEC4',5126)
# Visible dorsal nail footprints manually bounded to source; estimated roughness class only, no new pigment or geometry imagined.
nails={'L':[(702,43,725,68),(761,18,786,43),(823,51,847,74),(876,108,896,128),(616,180,638,200)],'R':[(699,543,722,570),(762,513,786,537),(822,539,845,565),(648,601,664,620),(903,676,925,697)]}
def smooth(x):t=np.clip(x,0,1);return t*t*(3-2*t)
report={};sampler=len(j.get('samplers',[]));j.setdefault('samplers',[]).append({'magFilter':9729,'minFilter':9987,'wrapS':33071,'wrapT':33071})
for s,hd in d.items():
 V=y_up(hd['vertices']).astype('<f4');local=np.array(hd['local_vertices'],float);A=np.array(hd['basis']);F=np.array([(f[0],f[k],f[k+1]) for f in hd['faces'] for k in range(1,len(f)-1)],'<u4');tri=V[F];cross=np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]);N=np.zeros_like(V)
 for k in range(3):np.add.at(N,F[:,k],cross)
 N/=np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-10);areas=np.linalg.norm(cross,axis=1)*.5;assert np.isfinite(N).all() and areas.min()>1e-14
 u=P/(s+'_v5.uvat');x=P/(s+'_v5.xat');u.write_bytes(b'UVAT'+struct.pack('<II',len(V),len(F))+(V*1000).astype('<f4').tobytes()+N.astype('<f4').tobytes()+F.tobytes()+np.zeros(len(F),'<u4').tobytes());subprocess.run([str(XAT.resolve()),str(u.resolve()),str(x.resolve())],check=True)
 r=x.read_bytes();assert r[:4]==b'XAT1';W,H,charts,nv,ni,ac=struct.unpack_from('<6I',r,4);a=np.frombuffer(r,dtype=np.dtype([('xref','<u4'),('atlas','<u4'),('chart','<u4'),('uv','<f4',(2,))]),count=nv,offset=32);xr=a['xref'];uv=a['uv'];idx=np.frombuffer(r,'<u4',count=ni,offset=32+20*nv).reshape(-1,3);assert np.array_equal(xr[idx],F) and ac==1;W=int(W);H=int(H)
 keys=[s+'_palm',s+'_dorsal'];views={};nailimg=Image.new('L',(1536,1024));dr=ImageDraw.Draw(nailimg)
 for box in nails[s]:dr.rounded_rectangle(box,radius=5,fill=255)
 nailimg=np.array(nailimg.filter(ImageFilter.GaussianBlur(1.6)),dtype=float)/255.
 for k in keys:
  o=hd['view_parameters'][k];x0,x1,y0,y1=o['bounds'];rgb=I[y0:y1,x0:x1].astype(float);mask=(rgb[:,:,0]-rgb[:,:,1]>20)&(rgb[:,:,1]-rgb[:,:,2]>12)&(rgb[:,:,0]-rgb[:,:,2]>36);lab,n=label(mask);counts=np.bincount(lab.ravel());counts[0]=0;mask=binary_erosion(lab==counts.argmax(),iterations=2);dist,ix=distance_transform_edt(~mask,return_indices=True);color=I[y0:y1,x0:x1][ix[0],ix[1]];nmap=nailimg[y0:y1,x0:x1] if k==keys[1] else np.zeros_like(dist);views[k]=(o,dist,color,nmap)
  if k==keys[0]:pigment=np.median(rgb[mask],axis=0)
 def sample(Q,k):
  o,dist,color,nmap=views[k];scale=hd['length']/(o['anchor'][1]-o['tip'][1]);xx=o['anchor'][0]+Q[:,1]/scale*o['sign']-o['bounds'][0];yy=o['anchor'][1]-(Q[:,0]-hd['lo'])/scale-o['bounds'][2];pix=np.stack([yy,xx]);C=np.stack([map_coordinates(color[:,:,c].astype(float),pix,order=1,mode='nearest',prefilter=False) for c in range(3)],1);z=map_coordinates(dist,pix,order=1,mode='constant',cval=100);nail=map_coordinates(nmap,pix,order=1,mode='constant',cval=0);return C,z,nail
 localN=(N[:,[0,2,1]]*[1,-1,1])@A;atlas=np.zeros((H,W,3),np.uint8);rough=np.full((H,W),184,np.uint8);filled=np.zeros((H,W),bool);supported=np.zeros((H,W),bool);owner=np.full((H,W),-1,np.int32);strict=0;edge=0
 for t in idx:
  pix=uv[t]*[W,H];mn=np.maximum(np.floor(pix.min(0)).astype(int),0);mx=np.minimum(np.ceil(pix.max(0)).astype(int),[W-1,H-1]);Y,X=np.mgrid[mn[1]:mx[1]+1,mn[0]:mx[0]+1];pts=np.column_stack([X.ravel()+.5,Y.ravel()+.5]);M=np.column_stack([pix[1]-pix[0],pix[2]-pix[0]])
  if abs(np.linalg.det(M))<1e-9:continue
  u=(pts-pix[0])@np.linalg.inv(M).T;w=np.column_stack([1-u.sum(1),u]);ok=np.all(w>=-1e-6,axis=1)
  if not ok.any():continue
  w=w[ok];q=pts[ok].astype(int);Q=w@local[xr[t]];n0=w@localN[xr[t]];C0,D0,_=sample(Q,keys[0]);C1,D1,N1=sample(Q,keys[1]);
  # Body-side facing is physically corrected using exact source handedness. Blend over wide side zone, taper source support continuously instead of a hard 5px threshold.
  side=n0[:,2]*hd['palm_facing_sign'];a0=smooth((side+.2)/.4);conf0=1-smooth((D0-1)/7);conf1=1-smooth((D1-1)/7);w0=a0*conf0;w1=(1-a0)*conf1;total=w0+w1;good=total>1e-8;C=np.tile(pigment,(len(Q),1));C[good]=(C0[good]*w0[good,None]+C1[good]*w1[good,None])/total[good,None];blend=smooth(total/.28)*smooth((np.abs(side)-.16)/.62);C=C*blend[:,None]+pigment*(1-blend[:,None]);nail=np.where(good,N1*w1/np.maximum(total,1e-8),0)*blend;Rough=np.clip(184-67*nail,0,255).astype(np.uint8)
  chart=int(a['chart'][t[0]]);assert np.all(a['chart'][t]==chart);previous=owner[q[:,1],q[:,0]];strict+=int(((previous>=0)&(previous!=chart)&(w.min(1)>.00001)).sum());edge+=int((previous>=0).sum());atlas[q[:,1],q[:,0]]=np.uint8(np.clip(C,0,255));rough[q[:,1],q[:,0]]=Rough;filled[q[:,1],q[:,0]]=True;supported[q[:,1],q[:,0]]=(D0<=5)|(D1<=5);owner[q[:,1],q[:,0]]=chart
 assert strict==0
 dist,ix=distance_transform_edt(~filled,return_indices=True);pad=dist<=8;atlas[pad]=atlas[ix[0][pad],ix[1][pad]];rough[pad]=rough[ix[0][pad],ix[1][pad]];png=P/(s+'_color_v5.png');mr=P/(s+'_rough_v5.png');Image.fromarray(atlas).save(png);MR=np.zeros((H,W,3),np.uint8);MR[:,:,0]=255;MR[:,:,1]=rough;Image.fromarray(MR).save(mr)
 jo=np.zeros((len(V),4),'<u2');we=np.zeros((len(V),4),'<f4')
 for i,z in enumerate(hd['weights']):
  for k,(name,value) in enumerate(z.items()):jo[i,k]=skin_index[name];we[i,k]=value
 assert np.max(abs(we.sum(1)-1))<2e-7;at={'POSITION':put(V[xr],'VEC3',5126,34962,True),'NORMAL':put(N[xr].astype('<f4'),'VEC3',5126,34962),'TEXCOORD_0':put(uv.astype('<f4'),'VEC2',5126,34962),'JOINTS_0':put(jo[xr],'VEC4',5123,34962),'WEIGHTS_0':put(we[xr],'VEC4',5126,34962)}
 def tex(p,name):
  i=len(j['images']);j['images'].append({'name':name,'mimeType':'image/png','bufferView':view(p.read_bytes())});t=len(j['textures']);j['textures'].append({'source':i,'sampler':sampler});return t
 ti=tex(png,'source_hand_'+s);rt=tex(mr,'source_nail_roughness_'+s);mi=len(j['materials']);j['materials'].append({'name':'Source skin and nail estimate '+s,'pbrMetallicRoughness':{'baseColorTexture':{'index':ti},'metallicRoughnessTexture':{'index':rt},'metallicFactor':0.0,'roughnessFactor':1.0},'doubleSided':True});j['meshes'][31 if s=='L' else 32]['primitives']=[{'attributes':at,'indices':put(idx.reshape(-1,1),'SCALAR',5125,34963),'material':mi}]
 report[s]={'unique_vertices':len(V),'triangles':len(F),'uv_vertices':nv,'unwrap_scale_m_to_mm':1000,'unwrap_geometry_unchanged':True,'atlas':[W,H],'charts':charts,'source_supported_texels':int(supported.sum()),'occupied_texels':int(filled.sum()),'strict_cross_chart_overlap_pixels':strict,'shared_edge_raster_pixels':edge,'nail_roughness_texels':int(((rough<178)&filled).sum()),'roughness_estimate_not_measured':[.72,.46],'source_texture_sha':sha(png),'roughness_sha':sha(mr),'source_side':'strict eroded skin pigment mask, facing-constrained source blend, neutral source median side fallback; no ambiguous side detail'}
assert bytes(buf[:len(B)])==B and j['meshes'][:31]==orig['meshes'][:31] and j['skins'][0]==orig['skins'][0] and j['animations'][:5]==orig['animations'][:5] and all(j['nodes'][i]==orig['nodes'][i] for i in range(len(j['nodes'])) if i not in digits)
j['buffers'][0]['byteLength']=len(buf);js=json.dumps(j,separators=(',',':')).encode();js+=b' '*(-len(js)%4);out=P/'hand_source_gap_retopo_v5.glb';out.write_bytes(struct.pack('<4sII',b'glTF',2,28+len(js)+len(buf))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(buf),b'BIN\0')+buf);report.update(status='HIGH_RES_NEUTRAL_HAND_REVIEW_HOLD',source_sha=sha(SRC),input_sha=sha(BASE),output_sha=sha(out),xatlas_binary_sha=sha(XAT),original_body_meshes_skin_nodes_five_clips_exact=True,technical_digit_clips_rebased_rest_delta=True,new_digit_joint_count=32,original_bin_prefix_exact=True,weapon_grip='HOLD neutral source not equipment seating',visual_approval=False,game_registration=False);(P/'export_receipt_v5.json').write_text(json.dumps(report,indent=2));print(report)
