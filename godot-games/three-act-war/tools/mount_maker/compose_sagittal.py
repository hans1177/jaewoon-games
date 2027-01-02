"""Compose only actual native captures and exact approved source artwork."""
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
import json,numpy as np
ROOT=Path(__file__).resolve().parent;out=ROOT/'output';src=ROOT/'input';font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',19);small=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',15)
def grid(w,h,c,r,items,name):
 im=Image.new('RGB',(w*c,(h+29)*r),(29,33,40));d=ImageDraw.Draw(im)
 for i,(label,asset) in enumerate(items):
  x=i%c*w;y=i//c*(h+29);d.text((x+10,y+4),label,font=font,fill=(240,240,240));a=Image.open(asset).convert('RGB') if isinstance(asset,Path) else asset.convert('RGB');a.thumbnail((w,h),Image.Resampling.LANCZOS);im.paste(a,(x+(w-a.width)//2,y+29+(h-a.height)//2))
 im.save(out/name,quality=94,subsampling=0)
art=Image.open(src/'cavalry_horse.png').convert('RGB');r=json.loads((out/'neck_sagittal.json').read_text());A=art.copy();d=ImageDraw.Draw(A)
for t,q in r['source_profile']['sections'].items():
 a=np.array(q['center_px']);n=np.array(q['normal_px']);p=a+q['mane_outer_px']*n;b=a+q['body_crest_manual_px']*n;c=a+q['throat_px']*n
 d.line([tuple(p),tuple(b)],fill=(240,183,75),width=3);d.line([tuple(b),tuple(c)],fill=(24,228,230),width=4);d.ellipse((a[0]-4,a[1]-4,a[0]+4,a[1]+4),fill=(240,40,70))
A=A.crop((748,64,1230,540)).transpose(Image.Transpose.FLIP_LEFT_RIGHT);d=ImageDraw.Draw(A);
for t,q in r['source_profile']['sections'].items():
 c=np.array(q['center_px'])+q['throat_px']*np.array(q['normal_px']);d.text((1230-c[0]-38,c[1]-64-14),str(int(float(t)*100))+'%',font=small,fill=(15,20,25))
grid(480,400,3,1,[('SOURCE | SIDE PROFILE',A),('V6 | ACTUAL',out/'v6_idle_neck_side.png'),('V7 | ACTUAL',out/'v7_idle_neck_side.png')],'cavalry_sagittal_comparison.jpg')
grid(480,400,3,2,[(v.upper()+' | '+m.upper(),out/f'{v}_{m}_neck_side.png')for v in ['v6','v7']for m in ['idle','walk','run']],'cavalry_sagittal_motion.jpg')
grid(540,420,3,3,[(m.upper()+' | '+v.upper(),out/f'cavalry_{m}_{v}.png')for m in ['idle','walk','run']for v in ['front','side','threequarter']],'cavalry_motion_contact.jpg')
grid(480,400,3,3,[('SOURCE | FRONT',art.crop((50,650,270,915))),('SOURCE | SIDE',art.crop((360,650,960,915))),('SOURCE | REAR',art.crop((1240,650,1505,915)))]+[(v.upper()+' | '+k.upper(),Image.open(out/f'{v}_idle_hoof_{k}.png').crop((35,110,445,280)))for v in ['v6','v7']for k in ['front','side','rear']],'cavalry_hoof_comparison.jpg')
grid(480,400,3,2,[(v.upper()+' | '+m.upper(),out/f'{v}_{m}_hoof_side.png') for v in ['v6','v7'] for m in ['idle','walk','run']],'cavalry_hoof_motion.jpg')
im=Image.new('RGB',(1620,1190),(29,33,40));d=ImageDraw.Draw(im);d.text((14,6),'CAVALRY SOURCE + TACK | ACTUAL V7 IDLE BELOW',font=font,fill=(240,240,240))
for i,n in enumerate(['cavalry_horse.png','cavalry_horse_tack.png']):
 a=Image.open(src/n).convert('RGB');a.thumbnail((810,670),Image.Resampling.LANCZOS);im.paste(a,(i*810+(810-a.width)//2,44+(670-a.height)//2))
for i,v in enumerate(['front','side','threequarter']):
 d.text((i*540+12,744),v.upper(),font=font,fill=(240,240,240));im.paste(Image.open(out/f'cavalry_idle_{v}.png').convert('RGB'),(i*540,770))
im.save(out/'cavalry_source_vs_actual.jpg',quality=94,subsampling=0)
