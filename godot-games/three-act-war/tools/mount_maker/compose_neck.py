from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
ROOT=Path(__file__).resolve().parent;out=ROOT/'output';src=ROOT/'input';font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',19)
def grid(w,h,cols,rows,items,name):
 im=Image.new('RGB',(w*cols,(h+29)*rows),(29,33,40));d=ImageDraw.Draw(im)
 for i,(label,asset) in enumerate(items):
  x=i%cols*w;y=i//cols*(h+29);d.text((x+10,y+4),label,font=font,fill=(240,240,240))
  a=Image.open(asset).convert('RGB') if isinstance(asset,Path) else asset.convert('RGB')
  a.thumbnail((w,h),Image.Resampling.LANCZOS);im.paste(a,(x+(w-a.width)//2,y+29+(h-a.height)//2))
 im.save(out/name,quality=94,subsampling=0)
art=Image.open(src/'cavalry_horse.png').convert('RGB')
grid(480,400,2,3,[('SOURCE | FRONT',art.crop((16,54,291,540))),('SOURCE | SIDE',art.crop((750,70,1225,555)))]+[(r.upper()+' | '+v.upper(),out/f'{r}_idle_neck_{v}.png')for r in ['v5','v6']for v in ['front','side']],'cavalry_neck_comparison.jpg')
grid(480,400,3,2,[(r.upper()+' | '+m.upper(),out/f'{r}_{m}_neck_side.png')for r in ['v5','v6']for m in ['idle','walk','run']],'cavalry_neck_pose_compare.jpg')
grid(540,420,3,3,[(m.upper()+' | '+v.upper(),out/f'cavalry_{m}_{v}.png')for m in ['idle','walk','run']for v in ['front','side','threequarter']],'cavalry_motion_contact.jpg')

im=Image.new('RGB',(1620,1190),(29,33,40));d=ImageDraw.Draw(im)
d.text((14,6),'CAVALRY SOURCE + TACK | ACTUAL V6 IDLE BELOW',font=font,fill=(240,240,240))
for i,n in enumerate(['cavalry_horse.png','cavalry_horse_tack.png']):
 a=Image.open(src/n).convert('RGB');a.thumbnail((810,670),Image.Resampling.LANCZOS);im.paste(a,(i*810+(810-a.width)//2,44+(670-a.height)//2))
for i,v in enumerate(['front','side','threequarter']):
 d.text((i*540+12,744),v.upper(),font=font,fill=(240,240,240));im.paste(Image.open(out/f'cavalry_idle_{v}.png').convert('RGB'),(i*540,770))
im.save(out/'cavalry_source_vs_actual.jpg',quality=94,subsampling=0)
