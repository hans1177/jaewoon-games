"""Compare exact source and brighter same-camera V7/V8 native render; plot measured contour."""
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
import json,numpy as np
ROOT=Path(__file__).resolve().parent;out=ROOT/'output';src=ROOT/'input';font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',19);small=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',15)
def grid(w,h,c,r,items,name):
 im=Image.new('RGB',(w*c,(h+29)*r),(29,33,40));d=ImageDraw.Draw(im)
 for i,(label,asset) in enumerate(items):
  x=i%c*w;y=i//c*(h+29);d.text((x+10,y+4),label,font=font,fill=(240,240,240));a=Image.open(asset).convert('RGB') if isinstance(asset,Path) else asset.convert('RGB');a.thumbnail((w,h),Image.Resampling.LANCZOS);im.paste(a,(x+(w-a.width)//2,y+29+(h-a.height)//2))
 im.save(out/name,quality=94,subsampling=0)
art=Image.open(src/'cavalry_horse.png').convert('RGB').crop((748,64,1230,540)).transpose(Image.Transpose.FLIP_LEFT_RIGHT)
grid(480,400,3,2,[('SOURCE | SIDE',art),('V7 | BULGE',out/'v7_idle_neck_side.png'),('V8 | SMOOTH',out/'v8_idle_neck_side.png'),('SOURCE | FRONT',Image.open(src/'cavalry_horse.png').crop((15,60,290,540))),('V7 | 45 DEG',out/'v7_idle_neck_threequarter.png'),('V8 | 45 DEG',out/'v8_idle_neck_threequarter.png')],'cavalry_neck_smooth_comparison.jpg')
grid(480,400,4,2,[(f'{v.upper()} | {m.upper()} {k}',out/f'{v}_{m}_neck_{k}.png')for v in ['v7','v8']for m in ['walk','run']for k in ['side','threequarter']],'cavalry_neck_smooth_motion.jpg')
grid(540,420,3,3,[(m.upper()+' | '+v.upper(),out/f'cavalry_{m}_{v}.png')for m in ['idle','walk','run']for v in ['front','side','threequarter']],'cavalry_motion_contact.jpg')
r=json.load(open(out/'neck_smooth.json'));ts=np.array(r['station_t']);v7=np.array(r['v7_profile']);v8=np.array(r['v8_profile']);im=Image.new('RGB',(1000,450),(29,33,40));d=ImageDraw.Draw(im);d.text((20,10),'Measured rest cross-section contours | V7 orange, V8 cyan',font=font,fill='white')
for i,b in enumerate(['crest','throat']):
 x0=i*500+55;y0=75;W=420;H=300;lo=min(v7[:,i].min(),v8[:,i].min())-.02;hi=max(v7[:,i].max(),v8[:,i].max())+.02
 def pos(t,r):return (x0+W*(t-ts.min())/(ts.max()-ts.min()),y0+H*(hi-r)/(hi-lo))
 for t in np.linspace(ts.min(),ts.max(),5):
  x,y=pos(t,lo);d.line((x,y0,x,y0+H),fill='#545962');d.text((x-10,y+5),f'{t:.1f}',font=small,fill='white')
 for v in np.linspace(lo,hi,5):
  x,y=pos(ts.min(),v);d.line((x0,y,x0+W,y),fill='#545962');d.text((5+i*500,y-8),f'{v:.2f}',font=small,fill='white')
 for q,color in [(v7,'#edac55'),(v8,'#36d4d8')]:d.line([pos(t,v)for t,v in zip(ts,q[:,i])],fill=color,width=4)
 d.text((x0,48),b.upper()+' / meters',font=font,fill='white')
d.text((20,420),'Neck sagittal area +2.05%; transverse width unchanged; throat curvature RMS -75.4%',font=small,fill='white');im.save(out/'cavalry_neck_contour_plot.png')
im=Image.new('RGB',(1620,1190),(29,33,40));d=ImageDraw.Draw(im);d.text((14,6),'CAVALRY SOURCE + TACK | ACTUAL V8 IDLE BELOW',font=font,fill=(240,240,240))
for i,n in enumerate(['cavalry_horse.png','cavalry_horse_tack.png']):
 a=Image.open(src/n).convert('RGB');a.thumbnail((810,670),Image.Resampling.LANCZOS);im.paste(a,(i*810+(810-a.width)//2,44+(670-a.height)//2))
for i,v in enumerate(['front','side','threequarter']):
 d.text((i*540+12,744),v.upper(),font=font,fill=(240,240,240));im.paste(Image.open(out/f'cavalry_idle_{v}.png').convert('RGB'),(i*540,770))
im.save(out/'cavalry_source_vs_actual.jpg',quality=94,subsampling=0)
