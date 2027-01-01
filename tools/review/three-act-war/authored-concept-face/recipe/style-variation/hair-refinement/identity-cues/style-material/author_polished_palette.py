"""Optional analytic source-swatch material comparison. Never modifies the owner baseline."""
import hashlib,json,struct,io
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt
P=Path(__file__).parent;src=P.parent/'identity_cues_review.glb';raw=src.read_bytes();sha=lambda x:hashlib.sha256(x).hexdigest()
assert sha(raw)=='3a3f314ff521d5a4f9086a27e2218f090298f838c36a17f9e5c57663d7c772cd'
art=P.parents[4]/'side-material-source'/'방패병_중립얼굴_고해상도원화.png';assert sha(art.read_bytes())=='92b1b9d8d768269bf1f5ca1abe4abd64afcc21c41dfdff54ed468737e22eb4cd'
source=np.asarray(Image.open(art).convert('RGB'),float)
def sw(rect):
 a,b,c,d=rect;return np.median(source[b:d,a:c].reshape(-1,3),axis=0)
cheek=(sw([248,321,281,354])+sw([480,321,510,354]))/2;forehead=sw([338,189,369,218]);lip=sw([369,414,395,424])
mixed=.45*cheek+.55*forehead;luma=np.dot(mixed,[.2126,.7152,.0722]);base=.82*mixed+.18*luma
brown=np.percentile(source[50:130,300:400].reshape(-1,3),60,axis=0)
n=struct.unpack_from('<I',raw,12)[0];j=json.loads(raw[20:20+n]);off=28+n;length=j['buffers'][0]['byteLength'];buf=bytearray(raw[off:off+length]);original=bytes(buf)
def acc(i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];d=np.dtype({5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1'}[a['componentType']]);cols={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
 return np.ndarray((a['count'],cols),dtype=d,buffer=original,offset=v.get('byteOffset',0)+a.get('byteOffset',0),strides=(v.get('byteStride',cols*d.itemsize),d.itemsize)).copy()
def primitive(name):
 node=next(x for x in j['nodes'] if x['name']==name);return j['meshes'][node['mesh']]['primitives'][0]
p=primitive('SuperHero_Male');v=acc(p['attributes']['POSITION']);f=acc(p['indices']).reshape(-1,3);uv=acc(p['attributes']['TEXCOORD_0']);assert uv.min()>=0 and uv.max()<=1
S=133/(2*.0337761)
def s(a):a=np.clip(a,0,1);return a*a*(3-2*a)
def ga(v,mean,sigma):return np.exp(-.5*((v-mean)/sigma)**2)
def color(q):
 x,y,z=q.T;row=289-S*(y-1.69857204);front=s((z+.012)/.075);X=np.abs(x)
 # Analytic low-amplitude fields on actual geometry. No photograph lookup or binary mask.
 cheek_w=ga(X,.046,.023)*ga(row,355,52)*front
 nose_w=ga(X,0,.018)*ga(row,373,20)*s((z-.045)/.05)
 ear_w=ga(X,.086,.014)*ga(row,332,50)
 jaw_w=ga(X,.025,.045)*ga(row,497,45)*front
 # Current modeled mouth seam around row435, not source photo row419. Very subtle blush only,
 # no hard rectangular mask or lipstick boundary.
 lip_w=ga(x,0,.024)*ga(row,438,6.8)*s((z-.050)/.035)
 lip_delta=np.clip((lip-base)*.28,[-12,-12,-12],[8,8,8])
 return np.clip(base+cheek_w[:,None]*[5,-5,-3]+nose_w[:,None]*[3,-4,-2]+ear_w[:,None]*[4,-6,-5]+jaw_w[:,None]*[-4,-1,2]+lip_w[:,None]*lip_delta,0,255)
N=1024;atlas=np.zeros((N,N,3),np.uint8);occ=np.zeros((N,N),bool);strict=np.zeros_like(occ);overlap=deg=0
for ids in f:
 a=uv[ids].astype(float)*N;mn=np.maximum(np.floor(a.min(0)).astype(int),0);mx=np.minimum(np.ceil(a.max(0)).astype(int),N-1);M=np.column_stack([a[1]-a[0],a[2]-a[0]])
 if abs(np.linalg.det(M))<1e-10:deg+=1;continue
 Y,X=np.mgrid[mn[1]:mx[1]+1,mn[0]:mx[0]+1];xy=np.column_stack([X.ravel()+.5,Y.ravel()+.5]);q=(xy-a[0])@np.linalg.inv(M).T;w=np.column_stack([1-q.sum(1),q]);ok=np.all(w>=-1e-7,axis=1)
 if not ok.any():continue
 w=w[ok];px=X.ravel()[ok];py=Y.ravel()[ok];inner=np.all(w>1e-5,axis=1);overlap+=int(np.count_nonzero(inner&strict[py,px]));strict[py,px]|=inner;atlas[py,px]=np.uint8(color(w@v[ids]));occ[py,px]=True
assert overlap==0 and deg==0,(overlap,deg)
_,ix=distance_transform_edt(~occ,return_indices=True);atlas[~occ]=atlas[ix[0][~occ],ix[1][~occ]]
image=Image.fromarray(atlas);image.save(P/'analytic_skin_albedo.png');png=(P/'analytic_skin_albedo.png').read_bytes()
# Hair UV flow not assumed; smooth continuous mass color in geometric crown/root coordinate,
# no fake photo fibers. Original UV retained. GLTF color attribute is linear.
h=primitive('Hair_SimpleParted');hv=acc(h['attributes']['POSITION']);x,y,z=hv.T;top=s((y-1.69)/.13);crest=ga(x,-.012,.075)*ga(y,1.818,.035)
hair_base=brown*(.86+.22*top[:,None])+crest[:,None]*[7,4,2];hair_base=np.clip(hair_base,0,255)
def linear(c):
 c=c/255;return np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
hair_color=linear(hair_base).astype('<f4')
def append(data,target=None):
 while len(buf)%4:buf.append(0)
 v={'buffer':0,'byteOffset':len(buf),'byteLength':len(data)}
 if target:v['target']=target
 j['bufferViews'].append(v);buf.extend(data);return len(j['bufferViews'])-1
iv=append(png);j.setdefault('images',[]).append({'bufferView':iv,'mimeType':'image/png','name':'AnalyticSkin_ContinuousSourceSwatches'})
j.setdefault('samplers',[]).append({'magFilter':9729,'minFilter':9987,'wrapS':33071,'wrapT':33071})
j.setdefault('textures',[]).append({'source':len(j['images'])-1,'sampler':len(j['samplers'])-1});t=len(j['textures'])-1
mat=j['materials'][p['material']];mat['pbrMetallicRoughness'].update({'baseColorFactor':[1,1,1,1],'baseColorTexture':{'index':t},'roughnessFactor':.71});mat.setdefault('extensions',{})['KHR_materials_specular']={'specularFactor':.72}
c=append(hair_color.tobytes(),34962);j['accessors'].append({'bufferView':c,'componentType':5126,'count':len(hv),'type':'VEC3'});assert 'COLOR_0' not in h['attributes'];h['attributes']['COLOR_0']=len(j['accessors'])-1
hm=j['materials'][h['material']];hm['pbrMetallicRoughness'].update({'baseColorFactor':[1,1,1,1],'roughnessFactor':.60});hm.setdefault('extensions',{})['KHR_materials_specular']={'specularFactor':.70}
if 'KHR_materials_specular' not in j.setdefault('extensionsUsed',[]):j['extensionsUsed'].append('KHR_materials_specular')
assert bytes(buf[:length])==original
while len(buf)%4:buf.append(0)
j['buffers'][0]['byteLength']=len(buf);js=json.dumps(j,separators=(',',':'),ensure_ascii=False).encode();js+=b' '*((-len(js))%4)
out=struct.pack('<4sII',b'glTF',2,28+len(js)+len(buf))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(buf),b'BIN\0')+buf
(P/'polished_palette_review.glb').write_bytes(out)
rec={'status':'OPTIONAL_MATERIAL_COMPARISON_REVIEW_HOLD','base_glb_sha256':sha(raw),'source_art_sha256':sha(art.read_bytes()),'output_glb_sha256':sha(out),'all_original_buffer_bytes_exact':True,'analytic_skin_atlas_sha256':sha(png),'uv_overlap_pixels':overlap,'degenerate_uv_triangles':deg,'skin_occupied_pixels':int(occ.sum()),'base_skin_srgb':base.tolist(),'source_cheek_srgb':cheek.tolist(),'source_forehead_srgb':forehead.tolist(),'source_lip_srgb':lip.tolist(),'hair_source_swatch_srgb':brown.tolist(),'hair_vertex_color_count':len(hv),'skin_specular':.72,'skin_roughness':.71,'hair_specular':.70,'hair_roughness':.60,'limits':'Entirely authored analytic color fields, source swatches only; no pixel projection, no geometry/normal/UV/index changes. Existing eye and brow unchanged. Optional comparison only, owner-approved provisional baseline retained.'}
(P/'material_receipt.json').write_text(json.dumps(rec,indent=2)+'\n');print(rec)
