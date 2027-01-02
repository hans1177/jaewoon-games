"""Actual user pinpointed .35 walk side/45 comparison and native temporal sheets."""
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
import argparse
ROOT=Path(__file__).resolve().parent;out=ROOT/'output';font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',19)
p=argparse.ArgumentParser();p.add_argument('--baseline-images',type=Path,default=ROOT/'../mount-v9-repo/godot-games/three-act-war/tools/mount_maker/output');p.add_argument('--identified-only',action='store_true');a=p.parse_args()
def grid(w,h,c,r,items,name):
 im=Image.new('RGB',(w*c,(h+29)*r),(29,33,40));d=ImageDraw.Draw(im)
 for i,(label,asset) in enumerate(items):
  x=i%c*w;y=i//c*(h+29);d.text((x+10,y+4),label,font=font,fill=(240,240,240));v=Image.open(asset).convert('RGB') if isinstance(asset,Path) else asset.convert('RGB');v.thumbnail((w,h),Image.Resampling.LANCZOS);im.paste(v,(x+(w-v.width)//2,y+29+(h-v.height)//2))
 im.save(out/name,quality=94,subsampling=0)
items=[]
for view,oldbox,newbox in [('side',(356,312,392,352),(340,310,376,350)),('threequarter',(305,307,343,344),(294,307,331,345))]:
 for role,path,box in [('V8',a.baseline_images,oldbox),('V9',out,newbox)]:
  x=Image.open(path/f'cavalry_walk_{view}.png').convert('RGB');d=ImageDraw.Draw(x);d.ellipse(box,outline='#ffc14a',width=3);items.append((f'{role} | WALK .35 {view.upper()}',x))
grid(540,420,2,2,items,'cavalry_hindleg_identified.jpg')
grid(480,400,3,2,[(r.upper()+' | WALK .35 '+v.upper(),out/f'{r}_walk_0350_hind_{v}.png')for r in ['v8','v9']for v in ['side','rear','threequarter']],'cavalry_hindleg_closeup.jpg')
if a.identified_only:raise SystemExit()
grid(400,333,7,2,[(f'{r.upper()} | {k/10:g}%',out/f'{r}_walk_{k:04d}_hind_side.png')for r in ['v8','v9']for k in [125,250,350,500,625,750,875]],'cavalry_hindleg_walk_temporal.jpg')
grid(400,333,5,2,[(f'{r.upper()} | {k/10:g}%',out/f'{r}_run_{k:04d}_hind_side.png')for r in ['v8','v9']for k in [125,230,375,625,875]],'cavalry_hindleg_run_temporal.jpg')
grid(540,420,3,3,[(m.upper()+' | '+v.upper(),out/f'cavalry_{m}_{v}.png')for m in ['idle','walk','run']for v in ['front','side','threequarter']],'cavalry_motion_contact.jpg')
