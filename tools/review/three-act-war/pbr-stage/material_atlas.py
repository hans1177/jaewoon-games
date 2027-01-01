"""Reusable source pigment and declared material-class PBR approximation.
No normal/roughness/metalness measurement is claimed. Unsupported texels get class
fallback; height detail is original estimate derived only from source pigment variation."""
import argparse,json,struct,hashlib
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
CLASSES={
 'steel':(.49,.82,.22),'worn_steel_edge':(.38,.91,.12),'inner_steel':(.78,.35,.06),
 'leather':(.83,0,.25),'bone':(.66,0,.12),'cloth':(.91,0,.30)}
def generate(basefile,layoutfile,classes,out):
 out=Path(out);out.mkdir(parents=True,exist_ok=True)
 rgba=np.asarray(Image.open(basefile).convert('RGB'),dtype=np.float32)/255
 layout=np.load(layoutfile);chart=layout['chart_id'];mat=layout['material_id'];support=layout['source_supported'].astype(bool);valid=layout['valid'].astype(bool);occupied=layout['occupied'].astype(bool)
 if rgba.shape[:2]!=chart.shape or any(a.shape!=chart.shape for a in (mat,support,valid,occupied)):raise ValueError('atlas/layout mismatch')
 if np.any(support&~occupied) or np.any(occupied&~valid):raise ValueError('inconsistent source coverage masks')
 # Source pigment high-pass is a declared relief estimate, not photometric normal recovery.
 luma=rgba@np.array([.2126,.7152,.0722],np.float32)
 smooth=luma.copy()
 # High-pass neighborhoods must stay within the same chart and measured-source mask.
 for cid in np.unique(chart[support]):
  yy,xx=np.nonzero((chart==cid)&support)
  if not len(yy):continue
  y0,y1=max(0,yy.min()-5),min(chart.shape[0],yy.max()+6);x0,x1=max(0,xx.min()-5),min(chart.shape[1],xx.max()+6)
  sl=np.s_[y0:y1,x0:x1];local=(chart[sl]==cid)&support[sl];lum=luma[sl];weight=gaussian_filter(local.astype(np.float32),1.25)
  smooth[sl][local]=(gaussian_filter(lum*local,1.25)/np.maximum(weight,1e-6))[local]
 bump=(luma-smooth)*support
 # same-chart finite differences prevent sampling across seams; source support required on both
 # neighbors. Unknown/hidden base texture produces a neutral flat normal rather than fabricated detail.
 dx=np.zeros_like(bump);dy=np.zeros_like(bump)
 good=(chart[:,2:]==chart[:,:-2])&(chart[:,2:]==chart[:,1:-1])&support[:,2:]&support[:,:-2]&support[:,1:-1]
 dx[:,1:-1]=(bump[:,2:]-bump[:,:-2])*.5*good
 good=(chart[2:]==chart[:-2])&(chart[2:]==chart[1:-1])&support[2:]&support[:-2]&support[1:-1]
 dy[1:-1]=(bump[2:]-bump[:-2])*.5*good
 rough=np.full(chart.shape,.72,np.float32);metal=np.zeros_like(rough);strength=np.zeros_like(rough);counts={}
 for ident,kind in classes.items():
  ident=int(ident)
  if kind not in CLASSES:raise ValueError(f'unknown material class {kind}')
  r,m,s=CLASSES[kind];mask=(mat==ident)&valid
  rough[mask]=np.clip(r-np.clip(bump[mask]*.20,-.035,.035),.05,1)
  metal[mask]=m;strength[mask]=s
  counts[str(ident)]={'class':kind,'roughness_estimate':r,'metalness_estimate':m,'pigment_relief_estimate_strength':s,'occupied_texels':int((mask&occupied).sum()),'source_supported_occupied_texels':int((mask&occupied&support).sum())}
 # Atlas-space derivative to tangent-space normal, glTF +Y convention relative to UV coordinates.
 N=np.stack([-dx*strength*12,-dy*strength*12,np.ones_like(dx)],2);N/=np.maximum(np.linalg.norm(N,axis=2,keepdims=True),1e-8)
 normal=np.clip(np.rint((N*.5+.5)*255),0,255).astype('uint8')
 mr=np.stack([np.ones_like(rough),rough,metal],2);mr=np.clip(np.rint(mr*255),0,255).astype('uint8')
 normalpath=out/'normal_estimated.png';mrpath=out/'metallic_roughness_estimated.png'
 Image.fromarray(normal).save(normalpath);Image.fromarray(mr).save(mrpath)
 report={'material_class_estimates':counts,'normal_source':'estimated tangent-space low-amplitude relief from source-supported pigment high-pass only; not measured','roughness_metalness_source':'declared material class estimates; not physically measured from source image','same_chart_gradients_only':True,'unsupported_normal_flat':True,'normal_sha256':hashlib.sha256(normalpath.read_bytes()).hexdigest(),'metallic_roughness_sha256':hashlib.sha256(mrpath.read_bytes()).hexdigest(),'baseColor_unchanged_sha256':hashlib.sha256(Path(basefile).read_bytes()).hexdigest(),'occupied_texels':int(occupied.sum()),'source_supported_texels':int((occupied&support).sum()),'normal_nonflat_visible_texels':int(np.count_nonzero(np.any(normal[:,:,:2]!=128,axis=2)&occupied))}
 (out/'pbr_receipt.json').write_text(json.dumps(report,indent=2));return report
def append_pbr(src,out,normal,mr):
 b=Path(src).read_bytes();magic,ver,length=struct.unpack_from('<4sII',b)
 if magic!=b'glTF' or ver!=2 or length!=len(b):raise ValueError('invalid GLB')
 n,tag=struct.unpack_from('<I4s',b,12);j=json.loads(b[20:20+n]);bn,bt=struct.unpack_from('<I4s',b,20+n)
 if tag!=b'JSON' or bt!=b'BIN\0':raise ValueError('invalid GLB chunks')
 raw=bytearray(b[28+n:]);orig=bytes(raw)
 def add_texture(path):
  while len(raw)%4:raw.append(0)
  data=Path(path).read_bytes();off=len(raw);raw.extend(data);j['bufferViews'].append({'buffer':0,'byteOffset':off,'byteLength':len(data)})
  j.setdefault('images',[]).append({'bufferView':len(j['bufferViews'])-1,'mimeType':'image/png'})
  j.setdefault('textures',[]).append({'source':len(j['images'])-1})
  return len(j['textures'])-1
 if len(j.get('materials',[]))!=1:raise ValueError('single source-atlas material required; multi-atlas input unsupported')
 if any('normalTexture' in m or 'metallicRoughnessTexture' in m.get('pbrMetallicRoughness',{}) for m in j['materials']):raise ValueError('input already has PBR maps; do not replace authored material')
 ni=add_texture(normal);mi=add_texture(mr)
 for m in j['materials']:
  m['normalTexture']={'index':ni,'scale':.65};p=m.setdefault('pbrMetallicRoughness',{})
  p['metallicRoughnessTexture']={'index':mi};p['metallicFactor']=1;p['roughnessFactor']=1
 while len(raw)%4:raw.append(0)
 j['buffers'][0]['byteLength']=len(raw);jb=json.dumps(j,separators=(',',':')).encode();jb+=b' '*((-len(jb))%4)
 outbytes=struct.pack('<4sII',b'glTF',2,12+8+len(jb)+8+len(raw))+struct.pack('<I4s',len(jb),b'JSON')+jb+struct.pack('<I4s',len(raw),b'BIN\0')+raw
 assert raw[:len(orig)]==orig
 Path(out).write_bytes(outbytes);return {'input_glb_sha256':hashlib.sha256(b).hexdigest(),'output_glb_sha256':hashlib.sha256(outbytes).hexdigest(),'original_binary_prefix_byte_identical':True}
if __name__=='__main__':
 a=argparse.ArgumentParser();a.add_argument('--base-color',required=True);a.add_argument('--layout',required=True);a.add_argument('--classes',required=True);a.add_argument('--out',required=True);a.add_argument('--glb');args=a.parse_args();out=Path(args.out)
 report=generate(args.base_color,args.layout,json.load(open(args.classes)),out)
 if args.glb:report.update(append_pbr(args.glb,out/'helmet_pbr_exact_geometry.glb',out/'normal_estimated.png',out/'metallic_roughness_estimated.png'))
 (out/'pbr_receipt.json').write_text(json.dumps(report,indent=2));print(json.dumps(report,indent=2))

