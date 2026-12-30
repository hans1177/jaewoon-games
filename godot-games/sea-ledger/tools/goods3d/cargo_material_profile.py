"""Bounded material-only candidate from exact existing original Godot cargo GLB; no geometry change."""
import io,json,struct,hashlib,copy,argparse
from pathlib import Path
import numpy as np
from PIL import Image
p=argparse.ArgumentParser(description=__doc__)
p.add_argument("--profile",choices=["gum_arabic_original_v2"],required=True)
p.add_argument("--source",type=Path,required=True,help="exact original existing cargo GLB, never modified")
p.add_argument("--out",type=Path,required=True,help="new external review directory")
a=p.parse_args();src=a.source.resolve();d=a.out.resolve();raw=src.read_bytes()
if d.exists():raise SystemExit("HOLD: new review directory required")
if "godot-games" in Path(__file__).resolve().parts and d.is_relative_to(Path(__file__).resolve().parents[4]):raise SystemExit("HOLD: external review directory required")
if hashlib.sha256(raw).hexdigest()!="fe3fad97557ed2948b232cc8b85454ffa2d265487f9b19a9edf9e6e6eb715d0b":raise SystemExit("HOLD: exact original source hash required; no blanket recolor")
d.mkdir(parents=True)
n=struct.unpack_from('<I',raw,12)[0];j=json.loads(raw[20:20+n]);b=bytearray(raw[28+n:]);orig=copy.deepcopy(j);oldb=bytes(b)
# Existing texture data is canonical and remains intact. Correct only resin base color, preserving
# actual local tonal texture and four authored tear variants. No replacement geometry or UV.
report=[]
for i in (2,3,4,5):
 mat=j['materials'][i];assert mat['name']==f'Acacia dry tear shade {i-2}';texidx=mat['pbrMetallicRoughness']['baseColorTexture']['index'];tex=j['textures'][texidx];image=j['images'][tex['source']]
 view=j['bufferViews'][image['bufferView']];off=view.get('byteOffset',0);rgb=np.asarray(Image.open(io.BytesIO(b[off:off+view['byteLength']])).convert('RGB'),dtype=float)/255.
 # Preserve brightness structure, reduce saturated orange pigment; varied natural warm amber pale and deep tear colors.
 y=.2126*rgb[...,0]+.7152*rgb[...,1]+.0722*rgb[...,2]
 shade=(y-y.mean())*.83
 palettes=np.array([[.56,.39,.21],[.63,.48,.28],[.48,.32,.17],[.66,.54,.36]])
 color=palettes[i-2]+shade[...,None]*np.array([1.,1.10,1.14])+(rgb-rgb.mean((0,1)))*.18
 color=np.clip(color,0,1);im=Image.fromarray(np.uint8(np.rint(color*255)),mode='RGB')
 q=io.BytesIO();im.save(q,format='PNG',optimize=True);img=q.getvalue();b.extend(b'\x00'*((-len(b))%4));o=len(b);b.extend(img)
 vi=len(j['bufferViews']);j['bufferViews'].append({'buffer':0,'byteOffset':o,'byteLength':len(img)})
 ii=len(j['images']);j['images'].append({'bufferView':vi,'mimeType':'image/png','name':image['name']+'_natural_amber_review'})
 ti=len(j['textures']);newtex=copy.deepcopy(tex);newtex['source']=ii;j['textures'].append(newtex)
 mat['pbrMetallicRoughness']['baseColorTexture']['index']=ti
 report.append({'material':mat['name'],'original_image':image['name'],'new_image_sha256':hashlib.sha256(img).hexdigest(),'mean_rgb_before':rgb.mean((0,1)).tolist(),'mean_rgb_after':color.mean((0,1)).tolist()})
b.extend(b'\x00'*((-len(b))%4));j['buffers'][0]['byteLength']=len(b)
for k in ('meshes','nodes','skins','animations','accessors','scenes'):
 assert j.get(k)==orig.get(k)
assert bytes(b[:len(oldb)])==oldb
for i,m in enumerate(orig['materials']):
 assert j['materials'][i]==m or i in (2,3,4,5)
payload=json.dumps(j,separators=(',',':')).encode();payload+=b' '*((-len(payload))%4)
out=struct.pack('<4sII',b'glTF',2,28+len(payload)+len(b))+struct.pack('<I4s',len(payload),b'JSON')+payload+struct.pack('<I4s',len(b),b'BIN\0')+b
(d/'gum_arabic_amber_REVIEW.glb').write_bytes(out)
(d/'gum_material_receipt.json').write_text(json.dumps({'source_sha256':hashlib.sha256(raw).hexdigest(),'output_sha256':hashlib.sha256(out).hexdigest(),'source_bytes':len(raw),'output_bytes':len(out),'original_geometry_uv_normals_all_binary_preserved':True,'material_changes':report,'profile':a.profile,'status':'REVIEW_ONLY_HOLD','production_activation':False,'visual_approval':False,'review_caveat':'Faceted basic geometry remains; no commercial quality claim; exact isolated native ModelView comparison, not main play capture.'},indent=2))
