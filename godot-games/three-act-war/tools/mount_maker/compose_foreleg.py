from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
root=Path(__file__).resolve().parent/'output';font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',20)
def grid(w,h,cols,rows,items,name):
 im=Image.new('RGB',(w*cols,(h+29)*rows),(29,33,40));d=ImageDraw.Draw(im)
 for i,(label,p) in enumerate(items):
  x=i%cols*w;y=i//cols*(h+29);d.text((x+10,y+3),label,font=font,fill=(240,240,240));a=Image.open(root/p).convert('RGB');a=a.resize((w,h),Image.Resampling.LANCZOS);im.paste(a,(x,y+29))
 im.save(root/name,quality=94,subsampling=0)
grid(480,360,3,3,[(r.upper()+' | '+m.upper(),f'{r}_{m}_foreleg_close.png')for r in ['source','v4','v5'] for m in ['idle','walk','run']],'cavalry_foreleg_closeup.jpg')
grid(480,360,4,4,[(r.upper()+f' | RUN {k*12.5:.1f}%',f'{r}_run_phase_{k}.png')for start in [0,4] for r in ['v4','v5'] for k in range(start,start+4)],'cavalry_run_temporal.jpg')
grid(540,420,3,3,[(m.upper()+' | '+v.upper(),f'cavalry_{m}_{v}.png')for m in ['idle','walk','run'] for v in ['front','side','threequarter']],'cavalry_motion_contact.jpg')
# Exact approved source/tack next to actual V5 idle views.
src=root.parent/'input';im=Image.new('RGB',(1620,1190),(29,33,40));d=ImageDraw.Draw(im)
d.text((14,6),'CAVALRY SOURCE + TACK | ACTUAL V5 IDLE BELOW',font=font,fill=(240,240,240))
for i,n in enumerate(['cavalry_horse.png','cavalry_horse_tack.png']):
 a=Image.open(src/n).convert('RGB');a.thumbnail((810,670),Image.Resampling.LANCZOS);im.paste(a,(i*810+(810-a.width)//2,44+(670-a.height)//2))
for i,v in enumerate(['front','side','threequarter']):
 d.text((i*540+12,744),v.upper(),font=font,fill=(240,240,240));a=Image.open(root/f'cavalry_idle_{v}.png').convert('RGB');im.paste(a,(i*540,770))
im.save(root/'cavalry_source_vs_actual.jpg',quality=94,subsampling=0)
