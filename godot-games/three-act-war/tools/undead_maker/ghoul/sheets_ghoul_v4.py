from PIL import Image,ImageDraw,ImageFont,ImageOps
from pathlib import Path
import json,hashlib
R=Path(__file__).resolve().parent;P=R/'output';font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',18);W=420;H=420;header=30;views=['front','side','rear','threequarter']
sheet=Image.new('RGB',(W*4,510+(H+header)*2),(216,216,216));d=ImageDraw.Draw(sheet);src=ImageOps.contain(Image.open(R/'input/ghoul.png').convert('RGB'),(W*4,480));sheet.paste(src,((W*4-src.width)//2,28));d.text((8,4),'Approved source artwork / unchanged',font=font,fill=(22,22,22))
for y,name in enumerate(['V3b exact bind exterior','V4 final visual revision']):
 for x,view in enumerate(views):
  V=R/(('renders_rear' if view=='rear' else 'renders_rest') if y==0 else ('renders_v4_last_rear' if view=='rear' else 'renders_v4_last_rest'));im=Image.open(V/f'ghoul_rest_{view}.png').convert('RGB').resize((W,H));off=510+y*(H+header);sheet.paste(im,(W*x,off+header));d.text((W*x+8,off+4),name+' / '+view,font=font,fill=(22,22,22))
sheet.save(P/'ghoul_v4_visual_compare.jpg',quality=90,optimize=True)
sheet=Image.new('RGB',(W*3,(H+header)*2),(216,216,216));d=ImageDraw.Draw(sheet)
for y,folder in enumerate(['renders_v3b_death','renders_v4_last_death']):
 for x,view in enumerate(['front','side','threequarter']):
  im=Image.open(R/folder/f'ghoul_death_{view}.png').convert('RGB').resize((W,H));sheet.paste(im,(W*x,y*(H+header)+header));d.text((W*x+8,y*(H+header)+4),('V3b' if y==0 else 'V4 final')+' death end / '+view,font=font,fill=(22,22,22))
sheet.save(P/'ghoul_v4_death_compare.jpg',quality=90,optimize=True)
r={'candidate_sha256':hashlib.sha256((P/'ghoul_v4_final.glb').read_bytes()).hexdigest(),'previous_geometry_sha256':hashlib.sha256((P/'ghoul_v3b.glb').read_bytes()).hexdigest(),'views':{'rest':json.loads((R/'renders_v4_last_rest/ghoul_native_blender.json').read_text()),'rear':json.loads((R/'renders_v4_last_rear/ghoul_native_blender.json').read_text()),'death':json.loads((R/'renders_v4_last_death/ghoul_native_blender.json').read_text())},'note':'V3b bind exterior exact as V2; rest photographs reused from V2 identical base geometry, no motion/morph in bind.'};(P/'ghoul_v4_native_blender.json').write_text(json.dumps(r,indent=2))
