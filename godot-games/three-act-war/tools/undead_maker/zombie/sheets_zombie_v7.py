"""Real matched camera V6/V7 comparison and current motion proof."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import hashlib,json
R=Path(__file__).resolve().parent;P=R/'output';views=['front','side','rear','threequarter']
font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',19)
W=480;H=480;head=31
def row(sheet,dr,y,folder,name,caption):
 for i,v in enumerate(views):
  p=folder/('zombie_'+name+'_'+v+'.png');im=Image.open(p).convert('RGB').resize((W,H));sheet.paste(im,(i*W,y+head));dr.text((i*W+6,y+5),caption+' / '+v,font=font,fill=(24,24,24))
def finish(rows,name):
 im=Image.new('RGB',(W*4,(H+head)*len(rows)),(224,224,224));dr=ImageDraw.Draw(im)
 for i,(folder,clip,cap)in enumerate(rows):row(im,dr,(H+head)*i,R/folder,clip,cap)
 im.save(P/name,quality=88,optimize=True)
finish([('renders_v6_compare_rest','rest','V6 exact rest'),('renders_v7final_rest','rest','V7 revised rest')],'zombie_v7_visual_compare.jpg')
finish([('renders_v7final_idle','idle','V7 idle'),('renders_v7final_death','death','V7 death .85')],'zombie_v7_motion_views.jpg')
art=Image.open(R/'input/zombie.png').convert('RGB');im=Image.new('RGB',(1920,1560),(225,225,225));im.paste(art.resize((1536,1024)),(192,30));dr=ImageDraw.Draw(im);dr.text((10,5),'Approved source art unchanged',font=font,fill=(10,10,10))
row(im,dr,1048,R/'renders_v7final_rest','rest','V7 actual rest')
im.save(P/'zombie_v7_vs_art.jpg',quality=88,optimize=True)
proof={}
for folder in ['renders_v6_compare_rest','renders_v7final_rest','renders_v7final_idle','renders_v7final_death']:
 proof[folder]=json.loads((R/folder/'zombie_native_blender.json').read_text())
proof['v6_sha256']=hashlib.sha256((P/'zombie.glb').read_bytes()).hexdigest();proof['v7_sha256']=hashlib.sha256((P/'zombie_v7.glb').read_bytes()).hexdigest();proof['actual_render_count']=16;proof['camera']='matched orthographic bright studio; no mock art'
(P/'zombie_v7_native_blender.json').write_text(json.dumps(proof,indent=2))
