import pathlib,json,hashlib,numpy as np
from PIL import Image
p=pathlib.Path(__file__).resolve().parent
receipt=json.loads((p/'source_receipt.json').read_text())
for row in receipt['files']:
 b=(p/row['file']).read_bytes();assert hashlib.md5(b).hexdigest()==row['official_md5'] and hashlib.sha256(b).hexdigest()==row['sha256']
out=p/'pack';out.mkdir(exist_ok=True);rows=[]
def resize_scalar(x,size):
 return np.asarray(Image.fromarray(x.astype('float32'),mode='F').resize((size,size),Image.Resampling.LANCZOS)).copy()
def resize_channels(x,n):
 return np.stack([resize_scalar(x[:,:,i],n) for i in range(x.shape[2])],2)
def safe_norm(x):
 return x/np.maximum(np.linalg.norm(x,axis=2,keepdims=True),1e-6)
def to_srgb(x):return np.where(x<=.0031308,x*12.92,1.055*np.power(np.clip(x,0,1),1/2.4)-.055)
def to_linear(x):return np.where(x<=.04045,x/12.92,np.power((x+.055)/1.055,2.4))
for asset,crop,near,phys,repeat in [('fine_grained_wood',(0,0,1024,1024),1024,.6,True),('rough_wood',(480,120,864,504),512,.5*384/1024,False)]:
 x0,y0,x1,y1=crop
 # All maps use same coordinate crop and 90-degree CCW rotation, so grain now horizontal (U).
 d=np.asarray(Image.open(p/f'{asset}_diffuse_1k.jpg').convert('RGB').crop(crop)).astype(float)/255
 d=np.rot90(d)
 n=np.asarray(Image.open(p/f'{asset}_nor_gl_1k.png').convert('RGB').crop(crop)).astype(float)/127.5-1
 n=np.rot90(n);n=np.stack([-n[:,:,1],n[:,:,0],n[:,:,2]],2);n=safe_norm(n)
 rr=Image.open(p/f'{asset}_rough_1k.png').crop(crop)
 if rr.mode=='LA':r=np.asarray(rr.getchannel('L')).astype(float)/255
 elif rr.mode.startswith('I;16') or rr.mode=='I':r=np.asarray(rr).astype(float)/65535
 else:r=np.asarray(rr.convert('L')).astype(float)/255
 r=np.rot90(r)
 for tier,size in [('near',near),('mid',256),('far',128)]:
  dd=np.clip(to_srgb(np.clip(resize_channels(to_linear(d),size),0,1)),0,1)
  nn=safe_norm(resize_channels(n,size));rv=np.clip(resize_scalar(r,size),0,1)
  # Source diffuse stored lossless WebP; normal PNG and grayscale roughness PNG are linear data.
  files={}
  for kind,arr,ext in [('albedo',np.round(dd*255).astype('uint8'),'webp'),('normal_gl',np.round((nn*.5+.5)*255).astype('uint8'),'png'),('roughness',np.round(rv*255).astype('uint8'),'png')]:
   name=f'{asset}_{tier}_{kind}.{ext}';dest=out/name
   im=Image.fromarray(arr)
   if ext=='webp':im.save(dest,lossless=True,method=4)
   else:im.save(dest,optimize=True)
   b=dest.read_bytes();files[kind]={'file':name,'bytes':len(b),'sha256':hashlib.sha256(b).hexdigest(),'dimensions':[size,size]}
  lum=(dd[:,:,0]*.2126+dd[:,:,1]*.7152+dd[:,:,2]*.0722)
  # directional variation measured on diffuse; horizontal grain implies across-grain vertical gradients stronger.
  gx=float(np.abs(np.diff(lum,axis=1)).mean());gy=float(np.abs(np.diff(lum,axis=0)).mean())
  rows.append({'asset':asset,'tier':tier,'crop_xyxy':list(crop),'effective_source_pixels':x1-x0,'physical_patch_width_m':phys,'rotation':'CCW90; normal xy (-ny,nx) then renormalize','repeat_candidate':repeat,'files':files,'roughness':{'min':float(rv.min()),'median':float(np.median(rv)),'max':float(rv.max())},'encoded_median_luminance':float(np.median(lum)),'vertical_horizontal_gradient_ratio':gy/max(gx,1e-8),'normal_unit_max_error_before_quantization':float(np.max(np.abs(np.linalg.norm(nn,axis=2)-1)))})
(p/'pack_receipt.json').write_text(json.dumps({'source_receipt':'source_receipt.json','rows':rows,'note':'Rough crop is 384px source enlarged to512 near for engine texture sizing, no claimed new detail; cropped patch must not repeat. No baked wet/dirt alteration.'},indent=2))
print(json.dumps(rows,indent=2))
