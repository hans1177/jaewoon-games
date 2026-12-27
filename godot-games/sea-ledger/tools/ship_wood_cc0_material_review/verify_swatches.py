from PIL import Image,ImageDraw,ImageFont
import pathlib,json,hashlib,numpy as np
p=pathlib.Path(__file__).resolve().parent
r=json.loads((p/'pack_receipt.json').read_text())
# Exact map sizes/hashes; all near/mid/far files verified.
for q in r['rows']:
 for x in q['files'].values():
  f=p/'pack'/x['file'];assert hashlib.sha256(f.read_bytes()).hexdigest()==x['sha256'];assert list(Image.open(f).size)==x['dimensions']
out={'actual_ship':False,'native_localized_damp':{},'map_edge_measurement':{},'swatch_native_version':'4.3.stable.official.77dcf97d8'}
for k in ['fine','rough']:
 a=np.asarray(Image.open(p/'actual'/f'{k}_dry.png')).astype(float);b=np.asarray(Image.open(p/'actual'/f'{k}_wet_lower.png')).astype(float)
 d=abs(a-b);mask=a[:,:,3]>0;ys=np.where(mask.any(1))[0];y0,y1=ys[0],ys[-1]+1;h=y1-y0
 top=slice(y0,y0+int(h*.45));bot=slice(y0+int(h*.82),y1)
 row={'upper45_rgb_changed_pixels':int(np.count_nonzero(np.any(d[top,:,:3],2))), 'alpha_changed_pixels':int(np.count_nonzero(d[:,:,3])),'lower18_mean_RGB_dry':float(a[bot,:,:3].mean()),'lower18_mean_RGB_damp':float(b[bot,:,:3].mean()),'overall_rgb_changed_pixels':int(np.count_nonzero(np.any(d[:,:,:3],2))),'max_delta':float(d.max())}
 assert row['upper45_rgb_changed_pixels']==row['alpha_changed_pixels']==0
 assert row['lower18_mean_RGB_damp']<row['lower18_mean_RGB_dry']
 out['native_localized_damp'][k]=row
for asset in ['fine_grained_wood','rough_wood']:
 x=np.asarray(Image.open(p/'pack'/f'{asset}_near_albedo.webp')).astype(float)
 e=(abs(x[:,0]-x[:,-1]).mean(),abs(x[0]-x[-1]).mean());a=(abs(np.diff(x,axis=1)).mean(),abs(np.diff(x,axis=0)).mean())
 out['map_edge_measurement'][asset]={'edge_jump_x':float(e[0]),'adjacent_gradient_x':float(a[0]),'edge_adjacent_ratio_x':float(e[0]/a[0]),'edge_jump_y':float(e[1]),'adjacent_gradient_y':float(a[1]),'edge_adjacent_ratio_y':float(e[1]/a[1]),'repeat_note':'not proven seamless; rough crop clamp'}
(p/'swatch_receipt.json').write_text(json.dumps(out,indent=2))
names=[('legacy_plank_wall','Current wall-plank source'),('fine_dry','Fine grain / dry'),('fine_wet_lower','Fine grain / damp lower only'),('fine_vertical','Fine grain / vertical direction'),('rough_dry','Rough patch / dry'),('rough_wet_lower','Rough patch / damp lower only')]
w,h=480,390;c=Image.new('RGB',(w*3,h*2),(32,35,39));d=ImageDraw.Draw(c);font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',20)
for i,(file,label) in enumerate(names):
 x=i%3*w;y=i//3*h;im=Image.open(p/'actual'/f'{file}.png').convert('RGBA').resize((w,360),Image.Resampling.LANCZOS)
 c.paste(im.convert('RGB'),(x,y+26),im.getchannel('A'));d.text((x+10,y+3),label,fill=(245,245,245),font=font)
c.save(p/'wood_material_swatch_contact.png');print(out)
