"""Proof adapter for static component GLB; xref preserves all original geometry attributes.
Rigged integration must additionally remap JOINTS/WEIGHTS and preserve animations.
No output produced on unsupported node transforms or malformed data."""
import argparse,json,struct,hashlib,subprocess,shutil
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import distance_transform_edt,map_coordinates
def glb_read(path):
 b=Path(path).read_bytes();magic,ver,length=struct.unpack_from('<4sII',b)
 if magic!=b'glTF' or ver!=2 or length!=len(b):raise ValueError('not valid GLB2')
 n,tag=struct.unpack_from('<I4s',b,12);j=json.loads(b[20:20+n]);bn,bt=struct.unpack_from('<I4s',b,20+n)
 if tag!=b'JSON' or bt!=b'BIN\0' or 28+n+bn!=len(b):raise ValueError('unsupported chunks')
 raw=b[28+n:]
 def acc(k):
  a=j['accessors'][k];v=j['bufferViews'][a['bufferView']];o=v.get('byteOffset',0)+a.get('byteOffset',0)
  dt={5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4'}[a['componentType']];m={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']];ct=np.dtype(dt).itemsize
  if a.get('sparse') or v.get('buffer',0)!=0:raise ValueError('unsupported accessor')
  return np.ndarray((a['count'],m),dtype=dt,buffer=raw,offset=o,strides=(v.get('byteStride',ct*m),ct)).copy()
 for node in j['nodes']:
  if any(k in node for k in ('matrix','translation','rotation','scale','skin','children')):raise ValueError('adapter only supports exact static identity nodes')
 pos=[];normal=[];idx=[];mat=[];count=0
 for mesh in j['meshes']:
  for p in mesh['primitives']:
   if p.get('mode',4)!=4 or any(k in p['attributes'] for k in ('JOINTS_0','WEIGHTS_0')):raise ValueError('unsupported nontriangle/rigged primitive')
   P=acc(p['attributes']['POSITION']);N=acc(p['attributes']['NORMAL']);I=acc(p['indices']).astype('uint32').reshape(-1,3)
   pos.append(P);normal.append(N);idx.append(I+count);mat.append(np.full(len(I),p['material'],dtype='<u4'));count+=len(P)
 return b,j,np.concatenate(pos).astype('<f4'),np.concatenate(normal).astype('<f4'),np.concatenate(idx).astype('<u4'),np.concatenate(mat)
def write_glb(path,P,N,uv,idx,mat,mats,texture):
 raw=bytearray();views=[];access=[]
 def append(a,target=None):
  while len(raw)%4:raw.append(0)
  off=len(raw);raw.extend(a);d={'buffer':0,'byteOffset':off,'byteLength':len(a)}
  if target:d['target']=target
  views.append(d);return len(views)-1
 def accessor(a,typ,ct,target=None,bounds=False):
  a=np.asarray(a);view=append(a.tobytes(),target);q={'bufferView':view,'componentType':ct,'count':len(a),'type':typ}
  if bounds:q.update(min=a.min(0).tolist(),max=a.max(0).tolist())
  access.append(q);return len(access)-1
 pi=accessor(P,'VEC3',5126,34962,True);ni=accessor(N,'VEC3',5126,34962);ui=accessor(uv,'VEC2',5126,34962)
 prim=[]
 for i in sorted(set(mat.tolist())):
  I=np.ascontiguousarray(idx[mat==i].reshape(-1).astype('<u4'));ii=accessor(I,'SCALAR',5125,34963)
  prim.append({'attributes':{'POSITION':pi,'NORMAL':ni,'TEXCOORD_0':ui},'indices':ii,'material':int(i),'mode':4})
 for m in mats:
  p=m.setdefault('pbrMetallicRoughness',{});p['baseColorFactor']=[1,1,1,1];p['baseColorTexture']={'index':0}
 iv=append(Path(texture).read_bytes());J={'asset':{'version':'2.0','generator':'Pinned MIT xatlas source-supported proof'},'scene':0,'scenes':[{'nodes':[0]}],'nodes':[{'mesh':0,'name':'Helmet exact geometry atlas proof'}],'meshes':[{'primitives':prim}],'materials':mats,'textures':[{'source':0,'sampler':0}],'samplers':[{'magFilter':9729,'minFilter':9729,'wrapS':33071,'wrapT':33071}],'images':[{'bufferView':iv,'mimeType':'image/png'}],'buffers':[{'byteLength':len(raw)}],'bufferViews':views,'accessors':access}
 while len(raw)%4:raw.append(0)
 J['buffers'][0]['byteLength']=len(raw);jb=json.dumps(J,separators=(',',':')).encode();jb+=b' '*((-len(jb))%4)
 out=struct.pack('<4sII',b'glTF',2,12+8+len(jb)+8+len(raw))+struct.pack('<I4s',len(jb),b'JSON')+jb+struct.pack('<I4s',len(raw),b'BIN\0')+raw
 Path(path).write_bytes(out)
def main():
 a=argparse.ArgumentParser();a.add_argument('--glb',required=True);a.add_argument('--source',required=True);a.add_argument('--masks',required=True);a.add_argument('--tool',required=True);a.add_argument('--out',required=True);a.add_argument('--layout',action='store_true');a.add_argument('--reuse-xat');a.add_argument('--reuse-input');args=a.parse_args();out=Path(args.out);out.mkdir(parents=True,exist_ok=True)
 srcbytes,j,P,N,I,M=glb_read(args.glb);print('original',len(P),len(I),flush=True)
 with open(out/'input.uvat','wb') as f:f.write(struct.pack('<4sII',b'UVAT',len(P),len(I)));f.write(P.tobytes());f.write(N.tobytes());f.write(I.tobytes());f.write(M.tobytes())
 if args.reuse_xat:
  if not args.reuse_input or Path(args.reuse_input).read_bytes()!=(out/'input.uvat').read_bytes():raise ValueError('UV reuse requires byte-identical source mesh input')
  shutil.copyfile(args.reuse_xat,out/'output.xat')
 else:subprocess.run([str(Path(args.tool).resolve()),str(out/'input.uvat'),str(out/'output.xat')],check=True)
 b=(out/'output.xat').read_bytes();magic,w,h,ch,nv,ni,ac,util=struct.unpack_from('<4s6If',b);assert magic==b'XAT1' and ac==1
 R=np.frombuffer(b,dtype=np.dtype([('xref','<u4'),('atlas','<i4'),('chart','<i4'),('uv','<f4',(2,))]),count=nv,offset=32);off=32+20*nv
 O=np.frombuffer(b,dtype='<u4',count=ni,offset=off).reshape(-1,3);off+=ni*4
 packed=np.frombuffer(b,dtype='<u4',count=w*h,offset=off).reshape(h,w)
 X=R['xref'];UV=R['uv'];NP=P[X];NN=N[X]
 if not np.array_equal(X[O],I):raise ValueError('xref triangle order or original geometry changed')
 if not np.isfinite(UV).all() or UV.min()<0 or UV.max()>1:raise ValueError('bad UV')
 # Source exact mask polygons, existing source trace. GLTF Y-up, +Z front, original view mapping:
 # front x=302+317X; rear x=1232-317X; side x=780+317Z; image y=817-317Y.
 masks=json.load(open(args.masks))['source_polygons'];im=Image.open(args.source).convert('RGB');s=np.asarray(im).astype('float32')
 def mask(poly):
  m=Image.new('1',im.size);ImageDraw.Draw(m).polygon(poly,fill=1);return np.asarray(m)
 FM=mask(masks['front_outer'])&~mask(masks['front_aperture']);SM=mask(masks['side_outer']);RM=mask(masks['rear_outer'])
 palette=np.array([[66,64,71],[108,97,100],[40,38,41]],dtype='float32')
 canvas=np.zeros((h,w,3),dtype='float32');owner=np.full((h,w),-1,dtype='int32');faceowner=np.full((h,w),-1,dtype='int32');hit=np.zeros((h,w),dtype='uint16');sourcemap=np.zeros((h,w),dtype='uint8');chart_conflicts=0;zero_area=0
 def color(pts,norm,m):
  base=palette[m];z=norm[:,2];xs=norm[:,0];px=[302+317*pts[:,0],780+317*pts[:,2],1232-317*pts[:,0]];py=817-317*pts[:,1]
  weights=[np.maximum(z,0)**4,np.abs(xs)**4,np.maximum(-z,0)**4]
  sumc=np.zeros((len(pts),3),'float32');sw=np.zeros(len(pts),'float32')
  if m==2:return np.repeat(base[None,:],len(pts),axis=0),np.zeros(len(pts),bool)
  for xx,ww,maskarr in zip(px,weights,[FM,SM,RM]):
   ix=np.clip(np.rint(xx).astype(int),0,s.shape[1]-1);iy=np.clip(np.rint(py).astype(int),0,s.shape[0]-1)
   rgb=np.stack([map_coordinates(s[:,:,c],[py,xx],order=1,mode='nearest') for c in range(3)],1)
   valid=maskarr[iy,ix]&(rgb.mean(1)<165)&(np.max(rgb,1)-np.min(rgb,1)<45)&(ww>.015)
   wt=ww*valid;sumc+=rgb*wt[:,None];sw+=wt
  ok=sw>1e-6;answer=np.repeat(base[None,:],len(pts),axis=0);answer[ok]=.55*base+.45*(sumc[ok]/sw[ok,None])
  return answer,ok
 px=UV*np.array([w,h],dtype=np.float32)
 for fi,t in enumerate(O):
  tri=px[t];x0=max(0,int(np.floor(tri[:,0].min())));x1=min(w-1,int(np.ceil(tri[:,0].max())));y0=max(0,int(np.floor(tri[:,1].min())));y1=min(h-1,int(np.ceil(tri[:,1].max())))
  if x1<x0 or y1<y0:continue
  yy,xx=np.mgrid[y0:y1+1,x0:x1+1];a0=tri[0];d1=tri[1]-a0;d2=tri[2]-a0;den=d1[0]*d2[1]-d1[1]*d2[0]
  if abs(den)<1e-10:zero_area+=1;continue
  qx=xx+.5-a0[0];qy=yy+.5-a0[1];u=(qx*d2[1]-qy*d2[0])/den;v=(d1[0]*qy-d1[1]*qx)/den;t0=1-u-v
  inside=(u>1e-6)&(v>1e-6)&(t0>1e-6)
  if not inside.any():continue
  yy=yy[inside];xx=xx[inside];uvweights=np.stack([t0[inside],u[inside],v[inside]],1).astype('float32')
  cid=int(R['chart'][t[0]])
  if not np.all(R['chart'][t]==cid):raise ValueError('triangle split among charts')
  chart_conflicts+=int(((owner[yy,xx]>=0)&(owner[yy,xx]!=cid)).sum())
  hit[yy,xx]+=1
  pts=uvweights@NP[t];norm=uvweights@NN[t];norm/=np.maximum(np.linalg.norm(norm,axis=1,keepdims=True),1e-9)
  co,sup=color(pts,norm,int(M[fi]));canvas[yy,xx]=co;owner[yy,xx]=cid;faceowner[yy,xx]=fi;sourcemap[yy,xx]=sup
 occupied=owner>=0
 if chart_conflicts:raise ValueError('raster chart overlap')
 overlap=int((hit>1).sum())
 # Fill only xatlas-owned padding texels belonging to the same chart and bounded distance.
 dist,nearest=distance_transform_edt(~occupied,return_indices=True);nn=tuple(nearest)
 chartid=(packed&0x1fffffff).astype('int32');has=(packed&0x80000000)!=0
 fill=(~occupied)&has&(dist<=5)&(chartid==owner[nn])
 canvas[fill]=canvas[nn][fill];canvas[(~occupied)&(~fill)]=palette[0]
 texture=out/'helmet_source_atlas.png';Image.fromarray(np.clip(canvas,0,255).astype('uint8')).save(texture)
 if args.layout:
  materialmap=np.full((h,w),-1,dtype='int16');materialmap[occupied]=M[faceowner[occupied]]
  materialmap[fill]=materialmap[nn][fill]
  finalchart=owner.copy();finalchart[fill]=owner[nn][fill]
  finalsupport=sourcemap.copy();finalsupport[fill]=sourcemap[nn][fill]
  np.savez_compressed(out/'texel_layout.npz',chart_id=finalchart,material_id=materialmap,source_supported=finalsupport,occupied=occupied,valid=(occupied|fill))

 # Technical chart occupancy image, not an art asset.
 debug=np.zeros((h,w,3),dtype='uint8');ids=np.arange(ch,dtype=np.uint32);rng=np.random.default_rng(7);colors=rng.integers(32,250,size=(ch,3),dtype=np.uint8);debug[occupied]=colors[owner[occupied]];Image.fromarray(debug).save(out/'atlas_charts.png')
 write_glb(out/'helmet_atlas_exact_geometry.glb',NP,NN,UV,O,M,j['materials'],texture)
 # Adjacent chart vertex duplicate seam metric: nearest atlas colors at exact same original xref vertices.
 ix=np.clip(np.rint(px[:,0]-.5).astype(int),0,w-1);iy=np.clip(np.rint(px[:,1]-.5).astype(int),0,h-1)
 samples=canvas[iy,ix];groups={};seam=[]
 for vi,ref in enumerate(X):groups.setdefault(int(ref),[]).append(vi)
 for group in groups.values():
  if len(group)>1 and len(set(R['chart'][group].tolist()))>1:
   a=samples[group];seam.append(float(np.max(np.ptp(a,axis=0))))
 report={'input_glb_sha256':hashlib.sha256(srcbytes).hexdigest(),'source_sha256':hashlib.sha256(Path(args.source).read_bytes()).hexdigest(),'geometry_positions_normals_through_xref_exact':True,'triangle_indices_through_xref_exact_order':True,'input_vertices':len(P),'output_vertices':len(NP),'triangles':len(I),'charts':ch,'atlas_width':w,'atlas_height':h,'xatlas_utilization':util,'raster_strict_interior_overlapping_pixels':overlap,'cross_chart_conflicts':chart_conflicts,'degenerate_uv_triangles':zero_area,'occupied_texels':int(occupied.sum()),'source_supported_visible_texels':int(sourcemap.sum()),'source_support_ratio':float(sourcemap.sum()/max(1,occupied.sum())),'padding_filled_same_chart':int(fill.sum()),'seam_shared_xref_vertices':len(seam),'seam_rgb_max_channel_median':float(np.median(seam)) if seam else None,'seam_rgb_max_channel_p95':float(np.percentile(seam,95)) if seam else None,'output_glb_sha256':hashlib.sha256((out/'helmet_atlas_exact_geometry.glb').read_bytes()).hexdigest(),'limits':'Static component only; source color projection and physical fallback, not proof of final commercial appearance or skin/animation integration.'}
 (out/'proof.json').write_text(json.dumps(report,indent=2));print(json.dumps(report,indent=2))
if __name__=='__main__':main()
