"""Compose actual Blender frame captures alongside exact source images."""
from PIL import Image,ImageDraw,ImageFont
from pathlib import Path
root=Path(__file__).resolve().parent;out=root/'output';inputs=root/'input'
font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',21)
small=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',15)
def paste_fit(dst,src,box):
 im=Image.open(src).convert('RGB');im.thumbnail((box[2],box[3]),Image.Resampling.LANCZOS);dst.paste(im,(box[0]+(box[2]-im.width)//2,box[1]+(box[3]-im.height)//2))
for role in ['cavalry','knight']:
 grid=Image.new('RGB',(1620,1350),(25,29,37));d=ImageDraw.Draw(grid)
 for j,m in enumerate(['idle','walk','run']):
  for i,v in enumerate(['front','side','threequarter']):
   x=i*540;y=j*450
   d.text((x+12,y+4),f'{role.upper()} | {m.upper()} / {["FRONT","SIDE","45°"][i]}',font=font,fill=(225,229,236))
   paste_fit(grid,out/f'{role}_{m}_{v}.png',(x,y+30,540,420))
 grid.save(out/f'{role}_motion_contact.jpg',quality=94,subsampling=0)
 comp=Image.new('RGB',(1620,1190),(25,29,37));d=ImageDraw.Draw(comp)
 d.text((14,6),f'{role.upper()} | ORIGINAL HORSE REFERENCE (LEFT) + ORIGINAL TACK (RIGHT)',font=font,fill=(225,229,236))
 paste_fit(comp,inputs/f'{role}_horse.png',(0,44,810,670))
 paste_fit(comp,inputs/f'{role}_horse_tack.png',(810,44,810,670))
 d.text((14,716),'ACTUAL GLB / BLENDER 4.3.2 / IDLE',font=font,fill=(225,229,236))
 for i,v in enumerate(['front','side','threequarter']):
  x=i*540
  d.text((x+12,744),['FRONT','SIDE','45°'][i],font=small,fill=(225,229,236))
  paste_fit(comp,out/f'{role}_idle_{v}.png',(x,770,540,420))
 comp.save(out/f'{role}_source_vs_actual.jpg',quality=94,subsampling=0)
