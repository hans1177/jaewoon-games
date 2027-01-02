from PIL import Image,ImageDraw,ImageFont
from pathlib import Path
import json,hashlib
R=Path(__file__).resolve().parent;font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',18);W=400;H=400;hdr=30
rows=[('walk','.35','before_walk','after_walk'),('walk','.816667','before_walk_worst','after_walk_worst'),('attack','.45','before_attack','after_attack'),('attack','.416667','before_attack_worst','after_attack_worst')]
c=Image.new('RGB',(4*W,4*(H+hdr)),(218,218,218));d=ImageDraw.Draw(c);proof={}
for y,(clip,frac,b,a)in enumerate(rows):
 for i,(folder,view)in enumerate([(b,'side'),(a,'side'),(b,'rearquarter'),(a,'rearquarter')]):
  im=Image.open(R/folder/f'zombie_{clip}_{view}.png').convert('RGB').resize((W,H));c.paste(im,(i*W,y*(H+hdr)+hdr));d.text((i*W+4,y*(H+hdr)+4),clip+' '+frac+' '+('before' if i%2==0 else 'after')+' '+view,fill=(5,5,5),font=font)
 for f in [b,a]:proof[f]=json.loads((R/f/'zombie_native_blender.json').read_text())
c.save(R/'weight_before_after.jpg',quality=90,optimize=True)
(R/'native_blender.json').write_text(json.dumps({'source_sha256':hashlib.sha256((R/'zombie_main.glb').read_bytes()).hexdigest(),'candidate_sha256':hashlib.sha256((R/'zombie_back_weights.glb').read_bytes()).hexdigest(),'native_actual_views':16,'renders':proof},indent=2))
