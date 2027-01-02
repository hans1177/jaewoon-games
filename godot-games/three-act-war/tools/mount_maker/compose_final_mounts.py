"""Repository-only contact grids from actual native captures, approved source comparison."""
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
import argparse
ROOT=Path(__file__).resolve().parent;out=ROOT/'output';font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',20)
p=argparse.ArgumentParser();p.add_argument('--baseline',type=Path,default=ROOT/'../mount-maker-hindleg/output');a=p.parse_args()
def grid(w,h,c,r,items,name):
 im=Image.new('RGB',(w*c,(h+29)*r),(29,33,40));d=ImageDraw.Draw(im)
 for i,(label,asset) in enumerate(items):
  x=i%c*w;y=i//c*(h+29);d.text((x+10,y+4),label,font=font,fill=(240,240,240));v=Image.open(asset).convert('RGB') if isinstance(asset,Path) else asset.convert('RGB');v.thumbnail((w,h),Image.Resampling.LANCZOS);im.paste(v,(x+(w-v.width)//2,y+29+(h-v.height)//2))
 im.save(out/name,quality=94,subsampling=0)
for role in ['cavalry','knight']:
 grid(540,420,3,3,[(f'{role.upper()} | {m.upper()} {v.upper()}',out/f'{role}_{m}_{v}.png')for m in ['idle','walk','run']for v in ['front','side','threequarter']],f'{role}_motion_contact.jpg')
 src=Image.open(ROOT/'input'/f'{role}_horse.png').convert('RGB');tack=Image.open(ROOT/'input'/f'{role}_horse_tack.png').convert('RGB')
 # Exact approved source side and tack art, previous real side/45 and final real views.
 if role=='knight':
  base=Image.open(a.baseline/'knight_motion_contact.jpg').convert('RGB');bside=base.crop((540,29,1080,449));b45=base.crop((1080,29,1620,449))
 else:bside=Image.open(a.baseline/'cavalry_idle_side.png');b45=Image.open(a.baseline/'cavalry_idle_threequarter.png')
 grid(540,420,3,2,[('APPROVED SOURCE',src.crop((300,50,1225,908)).transpose(Image.Transpose.FLIP_LEFT_RIGHT)),('BASE | SIDE',bside),('FINAL | SIDE',out/f'{role}_idle_side.png'),('APPROVED TACK',tack),('BASE | 45',b45),('FINAL | 45',out/f'{role}_idle_threequarter.png')],f'{role}_final_review.jpg')
