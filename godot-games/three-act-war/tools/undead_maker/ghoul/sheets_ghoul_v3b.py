from PIL import Image,ImageDraw,ImageFont
from pathlib import Path
import json,hashlib
R=Path(__file__).resolve().parent;P=R/'output';font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',18);W=460;H=460;header=30;views=['front','side','threequarter'];rows=[('attack','v2_attack_compare','V2 attack 0.2708s'),('attack','v3b_attack','V3b attack 0.2708s'),('death','v2_death_compare','V2 death final'),('death','v3b_death','V3b death final')]
sheet=Image.new('RGB',(W*3,(H+header)*len(rows)),(218,218,218));d=ImageDraw.Draw(sheet);proof={}
for y,(clip,folder,caption) in enumerate(rows):
 V=R/('renders_'+folder);proof[folder]=json.loads((V/'ghoul_native_blender.json').read_text())
 for x,view in enumerate(views):
  im=Image.open(V/f'ghoul_{clip}_{view}.png').convert('RGB').resize((W,H));sheet.paste(im,(W*x,(H+header)*y+header));d.text((W*x+8,(H+header)*y+5),caption+' / '+view,font=font,fill=(22,22,22))
sheet.save(P/'ghoul_v3b_contact_compare.jpg',quality=90,optimize=True)
proof['v2_sha256']=hashlib.sha256((P/'ghoul.glb').read_bytes()).hexdigest();proof['v3b_sha256']=hashlib.sha256((P/'ghoul_v3b.glb').read_bytes()).hexdigest();proof['actual_views']=12;proof['active_morphs']={'attack':'attack_tabard_2=.16665, attack_tabard_3=.83335','death':'death_underbody_5=1.0'}
(P/'ghoul_v3b_native_blender.json').write_text(json.dumps(proof,indent=2))
