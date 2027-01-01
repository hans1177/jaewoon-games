import sys,pathlib,json,hashlib,struct,copy,io,subprocess
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import label,binary_fill_holes,binary_closing,distance_transform_edt,map_coordinates
sha=lambda b:hashlib.sha256(b).hexdigest()
inp,source,oldsource,xat,out=map(pathlib.Path,sys.argv[1:6]);raw=inp.read_bytes();assert sha(raw)=='cbc9b5b14059bd1d34ab3bbb154f101e1ed5bb2714e9774cbf4587279d1390a8' and sha(source.read_bytes())=='92b1b9d8d768269bf1f5ca1abe4abd64afcc21c41dfdff54ed468737e22eb4cd' and sha(oldsource.read_bytes())=='a664ea43d382de96130c06fcef975fcd5dd842d87d8a211c19726c1d486f45f6' and sha(xat.read_bytes())=='7b0f2cdad457321b6a622eaf86bfa00b09b096b206f3c183611597290bac45eb' and not out.exists()
D=json.load(open('new-fit.json'));assert D['source_sha256']==sha(source.read_bytes());P=np.asarray(D['vertices'],dtype='<f4');F=np.asarray(D['faces'],dtype='<u4');lab=np.asarray(D['component_labels']);body=D['body_component'];eyes=D['eye_components'];assert len(P)==4562 and len(F)==9056
# Geometry-derived smooth normals per exact source vertex.
N=np.zeros_like(P,dtype=float);tri=P[F];cross=np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0])
for k in range(3):np.add.at(N,F[:,k],cross)
N=(N/np.maximum(np.linalg.norm(N,axis=1)[:,None],1e-12)).astype('<f4')
# Official MIT xatlas on exact full source topology, material charts separated by actual component.
assert np.all(lab[F]==lab[F][:,:1])
pathlib.Path('head.uvat').write_bytes(b'UVAT'+struct.pack('<II',len(P),len(F))+(P*333).astype('<f4').tobytes()+N.tobytes()+F.tobytes()+lab[F[:,0]].astype('<u4').tobytes())
print(subprocess.check_output([str(xat.resolve()),'head.uvat','head.xat'],text=True).strip(),flush=True)
r=pathlib.Path('head.xat').read_bytes();assert r[:4]==b'XAT1';W,H,charts,nv,ni,ac=struct.unpack_from('<6I',r,4);assert ac==1 and ni==F.size
rec=np.frombuffer(r,dtype=np.dtype([('xref','<u4'),('atlas','<u4'),('chart','<u4'),('uv','<f4',(2,))]),count=nv,offset=32);xr=rec['xref'];uv=rec['uv'];idx=np.frombuffer(r,'<u4',count=ni,offset=32+20*nv).reshape(-1,3);assert np.array_equal(xr[idx],F)
# Raster source positions and normals at actual xatlas pixels.
pm=np.zeros((H,W,3),np.float32);nm=np.zeros_like(pm);lm=np.full((H,W),-1,np.int16)
for t in idx:
 a=uv[t]*[W,H];lo=np.maximum(np.floor(a.min(0)).astype(int),0);hi=np.minimum(np.ceil(a.max(0)).astype(int),[W-1,H-1]);Y,X=np.mgrid[lo[1]:hi[1]+1,lo[0]:hi[0]+1];pts=np.column_stack([X.ravel()+.5,Y.ravel()+.5]);M=np.column_stack([a[1]-a[0],a[2]-a[0]])
 if abs(np.linalg.det(M))<1e-8:continue
 w=(pts-a[0])@np.linalg.inv(M).T;w=np.column_stack([1-w.sum(1),w]);ok=np.all(w>=-1e-5,axis=1)
 if not ok.any():continue
 q=pts[ok].astype(int);pm[q[:,1],q[:,0]]=w[ok]@P[xr[t]];nm[q[:,1],q[:,0]]=w[ok]@N[xr[t]];lm[q[:,1],q[:,0]]=lab[xr[t[0]]]
filled=lm>=0;assert filled.sum()>10000;pos=pm[filled];normal=nm[filled];normal/=np.maximum(np.linalg.norm(normal,axis=1)[:,None],1e-12);labels=lm[filled]
A=np.asarray(Image.open(source).convert('RGB'),dtype=np.uint8);old=np.asarray(Image.open(oldsource).convert('RGB'),dtype=np.float32);assert A.shape==(724,2172,3)
Y,X=np.mgrid[:724,:724];maps=[];stats=[];fgs=[];eye_maps=[]
def poly_mask(poly):
 im=Image.new('1',(724,724));ImageDraw.Draw(im).polygon(poly,fill=1);return np.array(im,dtype=bool)
def pad_map(a,m):
 assert m.sum()>100;_,ix=distance_transform_edt(~m,return_indices=True);return a[ix[0],ix[1]].astype(np.float32)
for k in range(3):
 a=A[:,k*724:(k+1)*724];R,G,B=a[:,:,0].astype(int),a[:,:,1].astype(int),a[:,:,2].astype(int);l,n=label(a.max(2).astype(int)-a.min(2)>22);fg=binary_fill_holes(l==np.argmax(np.bincount(l.ravel())[1:])+1);fgs.append(fg)
 dark=(R<172)&(R>G+8)&(G>B+4)
 if k==0:area=(Y<210)|(((X<248)|(X>514))&(Y<410))
 elif k==1:area=((X<434)|(Y<185))&(Y<510)
 else:area=Y<512
 hair=binary_fill_holes(binary_closing(dark&fg&area,iterations=2))&fg&area
 skin=fg&~hair&~((B>R+3)&(B>G+3))&(Y<655)
 if k==0:
  for pp in [[(276,287),(287,278),(305,274),(324,276),(339,283),(349,293),(338,303),(316,307),(295,304),(282,299)],[(414,288),(426,278),(449,274),(470,278),(484,286),(489,295),(478,303),(459,307),(438,304),(422,299)]]:
   m=poly_mask(pp)&fg;eye_maps.append(pad_map(a,m));skin&=~m
 elif k==1:
  # Exclude the single supplied side facial eye/brow feature and mouth from skin.
  # Frontal source owns these features, no duplicate eye/mouth painted onto temple.
  ex=poly_mask([(1158-724,202),(1284-724,204),(1291-724,310),(1173-724,318),(1148-724,280)])
  ex|=poly_mask([(1220-724,398),(1301-724,398),(1297-724,440),(1219-724,440)])
  skin&=~ex
 maps.append((pad_map(a,skin),pad_map(a,hair),hair.astype(np.float32)));stats.append({'view':k,'foreground_pixels':int(fg.sum()),'skin_pixels':int(skin.sum()),'hair_pixels':int(hair.sum())})
def samp(a,x,y):
 return np.stack([map_coordinates(a[:,:,c],[y,x],order=1,mode='nearest',prefilter=False) for c in range(3)],1)
def mask_samp(a,x,y):return map_coordinates(a,[y,x],order=1,mode='nearest',prefilter=False)
S=333.;K=5.5;oldy=610-S*pos[:,1];py=11+(oldy-11)*K;px=[381+K*S*pos[:,0],1120-724+K*S*pos[:,2],1800-1448-K*S*pos[:,0]]
wf=np.maximum(normal[:,2],0)**4;ws=np.abs(normal[:,0])**4;wb=np.maximum(-normal[:,2],0)**4
ww=np.column_stack([wf,ws,wb]);ww/=np.maximum(ww.sum(1)[:,None],1e-8)
skin=sum(samp(maps[i][0],px[i],py)*ww[:,i,None] for i in range(3));hair=sum(samp(maps[i][1],px[i],py)*ww[:,i,None] for i in range(3))
hp=sum(mask_samp(maps[i][2],px[i],py)*ww[:,i] for i in range(3));h=np.clip((hp-.30)/.40,0,1);h=h*h*(3-2*h);cols=skin*(1-h[:,None])+hair*h[:,None]
# True physical eye globes use only each front eye opening source; surrounding skin map has no eye interior.
for i,c in enumerate(eyes):
 z=labels==c;cols[z]=samp(eye_maps[i],px[0][z],py[z])
# Preserve existing actual lower-neck source palette at attachment; new collar image not pasted on golden armor.
z=(oldy>112)&(labels==body)
if z.any():
 t=np.clip((oldy[z]-112)/8,0,1);t=t*t*(3-2*t)
 ox=[325+S*pos[z,0],750+S*pos[z,2],1218-S*pos[z,0]]
 oldcol=sum(samp(old,ox[i],oldy[z])*ww[z,i,None] for i in range(3));cols[z]=cols[z]*(1-t[:,None])+oldcol*t[:,None]
atlas=np.zeros((H,W,3),np.uint8);atlas[filled]=np.uint8(np.clip(cols,0,255));dist,ix=distance_transform_edt(~filled,return_indices=True);pad=dist<=5;atlas[pad]=atlas[ix[0][pad],ix[1][pad]]
img=Image.fromarray(atlas);img.save('head-highres-source-atlas.png');mem=io.BytesIO();img.save(mem,format='PNG')
# Actual head primitive replacement only. Body original payload, materials, texture and motion untouched.
n,_=struct.unpack_from('<II',raw,12);j=json.loads(raw[20:20+n]);b=raw[28+n:];orig=copy.deepcopy(j);buf=bytearray(b);mesh=j['meshes'][6];oldp=mesh['primitives'][0];assert mesh['name']=='CC0 fitted head'
def acc(i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];dt={5126:'<f4',5123:'<u2',5125:'<u4',5121:'u1'}[a['componentType']];c={'VEC3':3,'SCALAR':1,'VEC4':4,'VEC2':2}[a['type']]
 return np.frombuffer(b,dt,count=a['count']*c,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,c)
J=acc(oldp['attributes']['JOINTS_0']);Wt=acc(oldp['attributes']['WEIGHTS_0']);assert np.array_equal(np.unique(J,axis=0),[[4,0,0,0]]) and np.array_equal(np.unique(Wt,axis=0),[[1,0,0,0]])
def append(data,target=None):
 while len(buf)%4:buf.append(0)
 v={'buffer':0,'byteOffset':len(buf),'byteLength':len(data)}
 if target:v['target']=target
 j['bufferViews'].append(v);buf.extend(data);return len(j['bufferViews'])-1
def replace(old,a,target):
 x=copy.deepcopy(j['accessors'][old]);x['bufferView']=append(a.tobytes(),target);x.pop('byteOffset',None);x['count']=len(a)
 if 'min' in x:x['min']=a.min(0).tolist()
 if 'max' in x:x['max']=a.max(0).tolist()
 j['accessors'].append(x);return len(j['accessors'])-1
iv=append(mem.getvalue());j['images'].append({'bufferView':iv,'mimeType':'image/png','name':'shield_highres_source_head'});t=copy.deepcopy(j['textures'][0]);t['source']=len(j['images'])-1;j['textures'].append(t);tex=len(j['textures'])-1
parts=[];partstats={};lineage={}
for role,component,rough in [('head_skin_hair',body,.64),('helper_right_eye',eyes[0],.27),('helper_left_eye',eyes[1],.27)]:
 f=idx[lab[xr[idx[:,0]]]==component];ids=np.unique(f);rm=np.full(len(xr),-1,dtype=int);rm[ids]=np.arange(len(ids));ni=rm[f].astype('<u2').reshape(-1,1);assert len(ids)<65536
 mat=copy.deepcopy(j['materials'][0]);mat['name']=role+' high-resolution source REVIEW';mat['pbrMetallicRoughness']['baseColorTexture']['index']=tex;mat['pbrMetallicRoughness']['roughnessFactor']=rough;mat['pbrMetallicRoughness']['metallicFactor']=0.;j['materials'].append(mat)
 ar={'POSITION':P[xr[ids]],'NORMAL':N[xr[ids]],'TEXCOORD_0':uv[ids].astype('<f4'),'JOINTS_0':np.tile(J[0],(len(ids),1)),'WEIGHTS_0':np.tile(Wt[0],(len(ids),1))}
 attrs={k:replace(oldp['attributes'][k],np.ascontiguousarray(a),34962) for k,a in ar.items()}
 parts.append({'attributes':attrs,'indices':replace(oldp['indices'],ni,34963),'material':len(j['materials'])-1,'mode':4});partstats[role]={'vertices':len(ids),'triangles':len(f),'roughness':rough};lineage[role]=[D['source_ids'][i] for i in xr[ids]]
mesh['primitives']=parts
assert bytes(buf[:len(b)])==b and j['nodes']==orig['nodes'] and j['skins']==orig['skins'] and j['animations']==orig['animations'] and j['materials'][0]==orig['materials'][0] and j['images'][0]==orig['images'][0] and all(a==c for i,(a,c) in enumerate(zip(j['meshes'],orig['meshes'])) if i!=6)
while len(buf)%4:buf.append(0)
j['buffers'][0]['byteLength']=len(buf);js=json.dumps(j,separators=(',',':'),ensure_ascii=False).encode();js+=b' '*((-len(js))%4)
out.write_bytes(struct.pack('<4sII',b'glTF',2,28+len(js)+len(buf))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(buf),bytes([66,73,78,0]))+buf)
# Actual projected source mask match, crop head to chin before blue collar.
def project_mask(k):
 x=[381+K*S*P[:,0],1120-724+K*S*P[:,2],1800-1448-K*S*P[:,0]][k];y=11+(610-S*P[:,1]-11)*K;pts=np.column_stack([x,y]);m=Image.new('1',(724,724));dr=ImageDraw.Draw(m)
 for t in F:dr.polygon([tuple(v) for v in pts[t]],fill=1)
 a=np.asarray(m)[:540];b=fgs[k][:540];return float((a&b).sum()/(a|b).sum())
R={'status':'HOLD_HIGHRES_SOURCE_NEUTRAL_REVIEW','source_sha256':D['source_sha256'],'output_sha256':sha(out.read_bytes()),'input_sha256':sha(raw),'source_exact_topology_vertices':len(P),'head_triangles':len(F),'xatlas_charts':charts,'atlas_size':[W,H],'atlas_occupied_pixels':int(filled.sum()),'source_semantic_masks':stats,'source_head_projection_iou':[project_mask(k) for k in range(3)],'geometry_receipt':D['geometry_receipt'],'parts':partstats,'original_body30_meshes_and_skin_animations_exact':True,'original_binary_prefix_exact':True,'eye_source_isolated_from_skin':True,'no_new_painted_detail':True,'visual_approval':False,'game_registration':False}
pathlib.Path('highres-neutral-receipt.json').write_text(json.dumps(R,indent=2));pathlib.Path('head-source-lineage.json').write_text(json.dumps(lineage,separators=(',',':')));print('ACTUAL SOURCE HIGHRES',R['output_sha256'],R['atlas_size'],R['source_head_projection_iou'],partstats)

