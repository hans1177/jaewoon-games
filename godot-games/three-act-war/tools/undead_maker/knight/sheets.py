from PIL import Image,ImageDraw,ImageFont,ImageOps
from pathlib import Path
R=Path(__file__).resolve().parent;P=R/'output';V=R/'renders'
font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',19)
views=['front','side','threequarter'];clips=['idle','walk','run','attack','hit','death'];W=480;H=480;header=32
sheet=Image.new('RGB',(W*3,(H+header)*6),(222,222,222));d=ImageDraw.Draw(sheet)
for y,k in enumerate(clips):
 for x,v in enumerate(views):
  im=Image.open(V/f'knight_{k}_{v}.png').convert('RGB').resize((W,H));sheet.paste(im,(W*x,(H+header)*y+header));d.text((W*x+10,(H+header)*y+6),f'{k} / {v}'+(' — REVIEW' if k=='death' else ''),font=font,fill=(20,20,20))
sheet.save(P/'knight_views.jpg',quality=88,optimize=True)
compare=Image.new('RGB',(1600,1040),(230,230,230));dd=ImageDraw.Draw(compare)
for pos,sz,fn,caption in [((0,0),(800,510),R/'input/knight.png','Approved production source / rider'),((800,0),(800,510),R/'input/knight.webp','Approved existing mounted card'),((0,520),(800,510),V/'knight_idle_front.png','Actual GLB / native Blender front'),((800,520),(800,510),V/'knight_idle_threequarter.png','Actual GLB / native Blender 3/4')]:
 im=ImageOps.contain(Image.open(fn).convert('RGB'),(sz[0]-16,sz[1]-38));compare.paste(im,(pos[0]+(sz[0]-im.width)//2,pos[1]+35+(sz[1]-38-im.height)//2));dd.text((pos[0]+12,pos[1]+7),caption,font=font,fill=(20,20,20))
compare.save(P/'knight_vs_art.jpg',quality=88,optimize=True)
