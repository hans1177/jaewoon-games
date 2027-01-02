from PIL import Image,ImageDraw,ImageFont,ImageOps
from pathlib import Path
import json,hashlib
P=Path('output');R=P/'attached_renders';font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',20)
def sheet(path,rows,w=420,h=480):
 img=Image.new('RGB',(w*len(rows[0]),(h+34)*len(rows)),(216,216,216));d=ImageDraw.Draw(img)
 for y,rr in enumerate(rows):
  for x,(file,crop,label)in enumerate(rr):
   p=Image.open(file).convert('RGB')
   if crop:p=p.crop(crop)
   p=ImageOps.contain(p,(w-6,h));img.paste(p,(x*w+(w-p.width)//2,y*(h+34)+34+(h-p.height)//2));d.text((x*w+6,y*(h+34)+6),label,font=font,fill=(20,20,20))
 img.save(path,quality=90,optimize=True)
source=Path('input/morden.png')
sheet(P/'morden_visual_compare.jpg',[
 [(source,(67,0,492,699),'Approved source / front'),(source,(620,0,855,699),'Approved source / side'),(source,(1021,0,1430,699),'Approved source / rear'),(Path('input/morden.webp'),None,'Approved card / identity')],
 [(R/'morden_rest_front.png',None,'Actual GLB / front'),(R/'morden_rest_side.png',None,'Actual GLB / side'),(R/'morden_rest_rear.png',None,'Actual GLB / rear'),(R/'morden_rest_threequarter.png',None,'Actual GLB / 45 degrees')]])
sheet(P/'morden_motion_compare.jpg',[
 [(R/f'morden_idle_{v}.png',None,'Source idle_pole / '+v) for v in ['front','side','threequarter']],
 [(R/f'morden_attack_{v}.png',None,'Source taunt gesture / '+v) for v in ['front','side','threequarter']],
 [(R/'morden_walk_side.png',None,'Source walk_pole / side'),(R/'morden_death_side.png',None,'Source die_back / side'),(Path('input/staff.png'),None,'Approved staff / 2 views')]])
r=json.loads((R/'morden_native_blender.json').read_text());r['glb_sha256']=hashlib.sha256((P/'morden_attached.glb').read_bytes()).hexdigest();r['actual_views_count']=12;r['visual_review']='Actual four rest views + idle/attack 3 views each + walk/death side. Not supervisor visual approval; appearance, crown, fur shape and LOD warning remain HOLD.';(P/'morden_final_blender.json').write_text(json.dumps(r,indent=2))
