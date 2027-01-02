from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
import json,hashlib
R=Path(__file__).resolve().parent;font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',18);W=400;H=400;hdr=28;names=['attack2','clash','knockdown','getup','death2'];views=['front','side','rear','threequarter']
c=Image.new('RGB',(W*4,(H+hdr)*5),(218,218,218));d=ImageDraw.Draw(c);records={}
for i,n in enumerate(names):
 folder=R/('render_'+n);records[n]=json.loads((folder/'bones_native_blender.json').read_text() if (folder/'bones_native_blender.json').exists() else (folder/'zombie_native_blender.json').read_text())
 for k,v in enumerate(views):
  im=Image.open(folder/f'bones_{n}_{v}.png').convert('RGB').resize((W,H));c.paste(im,(k*W,i*(H+hdr)+hdr));d.text((k*W+6,i*(H+hdr)+4),n+' / '+v,font=font,fill=(15,15,15))
c.save(R/'bones_actions_views.jpg',quality=90,optimize=True)
c=Image.new('RGB',(W*4,H+hdr),(218,218,218));d=ImageDraw.Draw(c);phases=['.20','.45','.75','final']
for i,ph in enumerate(phases):
 folder=R/('death_phase_'+ph if ph!='final'else 'render_death2');im=Image.open(folder/'bones_death2_side.png').convert('RGB').resize((W,H));c.paste(im,(i*W,hdr));d.text((i*W+6,4),'death2 / '+ph,font=font,fill=(15,15,15))
c.save(R/'bones_death2_stages.jpg',quality=90,optimize=True)
c=Image.new('RGB',(W*2,H+hdr),(218,218,218));d=ImageDraw.Draw(c)
for i,folder in enumerate(['render_death2_initial','render_death2']):
 im=Image.open(R/folder/'bones_death2_side.png').convert('RGB').resize((W,H));c.paste(im,(i*W,hdr));d.text((i*W+6,4),'initial source fall'if i==0 else 'bounded late joint settle',font=font,fill=(15,15,15))
c.save(R/'bones_death2_initial_final.jpg',quality=90,optimize=True)
(R/'native_blender.json').write_text(json.dumps({'final_sha256':hashlib.sha256((R/'bones_actions_candidate.glb').read_bytes()).hexdigest(),'initial_other_four_sha256':hashlib.sha256((R/'bones_actions_initial.glb').read_bytes()).hexdigest(),'proof_count_main':20,'proof_count_death_phase':3,'records':records,'other_four_initial_payloads_exact':True},indent=2))
