"""Local review only. Validate exact alpha/state dimensions and fixed 48px corners."""
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
import numpy as np,json,hashlib
root=Path('assets/ui/frame');proof=Path('proof');proof.mkdir(exist_ok=True)
def git(b):return hashlib.sha1(b'blob '+str(len(b)).encode()+b'\0'+b).hexdigest()
def rgba(p):return np.array(Image.open(p).convert('RGBA'))
def nine(img,w,h,c=48):
    assert w>=2*c and h>=2*c
    out=Image.new('RGBA',(w,h));sx=[0,c,img.width-c,img.width];sy=[0,c,img.height-c,img.height];dx=[0,c,w-c,w];dy=[0,c,h-c,h]
    for j in range(3):
        for i in range(3):
            src=img.crop((sx[i],sy[j],sx[i+1],sy[j+1]));target=(dx[i+1]-dx[i],dy[j+1]-dy[j])
            if src.size!=target:src=src.resize(target,Image.Resampling.BILINEAR)
            out.paste(src,(dx[i],dy[j]))
    for x0,y0,x1,y1,tx,ty in [(0,0,c,c,0,0),(img.width-c,0,img.width,c,w-c,0),(0,img.height-c,c,img.height,0,h-c),(img.width-c,img.height-c,img.width,img.height,w-c,h-c)]:
        assert np.array_equal(np.array(img.crop((x0,y0,x1,y1))),np.array(out.crop((tx,ty,tx+c,ty+c))))
    return out
stats={}
for k in ['main','sub','seal']:
 a=rgba(root/'round'/f'base_{k}_on.png');b=rgba(root/'round'/f'base_{k}_down.png');c=rgba(root/'round'/f'base_{k}_off.png')
 assert a.shape==(512,512,4) and b.shape==a.shape and c.shape==a.shape
 assert np.array_equal(a[:,:,3],b[:,:,3]) and np.array_equal(a[:,:,3],c[:,:,3])
 for z in [a,b,c]:
  assert not np.count_nonzero(z[:41,:,3]) and not np.count_nonzero(z[-41:,:,3]) and not np.count_nonzero(z[:,:41,3]) and not np.count_nonzero(z[:,-41:,3])
 mask=a[:,:,3]>128;stats[k]={'state_alpha_exact':True,'outer_41px_alpha_zero':True,'on_to_down_mean_RGB':float(np.abs(a[:,:,:3].astype(int)-b[:,:,:3].astype(int))[mask].mean()),'on_to_off_mean_RGB':float(np.abs(a[:,:,:3].astype(int)-c[:,:,:3].astype(int))[mask].mean())}
sheet=Image.new('RGB',(1000,765),(31,35,34));d=ImageDraw.Draw(sheet);font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',18);label=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',28)
barstats={}
for row,(k,s) in enumerate([('gold','on'),('gold','down'),('ink','on'),('ink','down')]):
 im=Image.open(root/'bar'/f'{k}_{s}.png');assert im.size==(384,128) and im.mode=='RGBA'
 one=nine(im,620,128);two=nine(im,220,104)
 y=row*185;d.text((10,y+4),f'{k} {s} | 620×128 9-slice',font=font,fill=(239,234,219));sheet.paste(one,(10,y+30),one)
 d.text((660,y+4),'220×104',font=font,fill=(239,234,219));sheet.paste(two,(660,y+30),two)
 # Actual pixels plus temporary sample text only on evidence, asset blank remains.
 d.text((320,y+93),'Continue Voyage',font=label,anchor='mm',fill=(246,232,192),stroke_width=1,stroke_fill=(26,21,15))
 d.text((770,y+82),'Trade',font=label,anchor='mm',fill=(246,232,192),stroke_width=1,stroke_fill=(26,21,15))
 barstats[k+'_'+s]={'size':[384,128],'fixed_corners_exact_at_620x128_and_220x104':8,'samples':2}
sheet.save(proof/'nine_slice_actual_samples.png')
files={}
for p in sorted(root.rglob('*.png')):
 b=p.read_bytes();im=Image.open(p);files[str(p)]={'git_blob':git(b),'sha256':hashlib.sha256(b).hexdigest(),'size':list(im.size),'mode':im.mode,'bytes':len(b)}
assert len(files)==17
out={'scope':'Original code-native procedural 13 frames extending exact existing ui_kit.py design workflow (new namespace), four actual built-in ImageGen transparent decorative action reliefs technical crop/scale/pad. No old asset, live UI/rules, known game imitation, paid CLI or merge. Contact is actual asset composite at 88px; 9-slice technical samples with temporary labels only, not live game/device.','frame_states':stats,'bar_samples':barstats,'icon_export':json.loads((proof/'icon_receipt.json').read_text()),'assets':files}
(proof/'first_frame_kit_receipt.json').write_text(json.dumps(out,indent=2));print(json.dumps({'rounds':stats,'bars':barstats,'files':len(files),'total_bytes':sum(x['bytes'] for x in files.values())},indent=2))
