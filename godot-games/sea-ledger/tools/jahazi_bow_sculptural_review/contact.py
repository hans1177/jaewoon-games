from PIL import Image,ImageDraw
from pathlib import Path
import hashlib,json,numpy as np
p=Path.home()/'.local/share/godot/app_userdata/Jahazi bow taper private review'
R=Path(__file__).parent; canvas=Image.new('RGB',(1800,1920),(28,31,36));d=ImageDraw.Draw(canvas); rec={}
for j,v in enumerate(('full','bow','opp')):
 a=p/f'sculpture_before_{v}.png';b=p/f'sculpture_after_{v}.png'; A=Image.open(a).convert('RGB');B=Image.open(b).convert('RGB')
 d.text((12,j*640+13),f'EXACT #22441 JOIN | {v} | Godot 4.3',fill='white');d.text((912,j*640+13),f'OPTIONAL SCULPTURAL RELIEF | {v} | same camera/material',fill='white')
 canvas.paste(A,(0,j*640+40));canvas.paste(B,(900,j*640+40))
 delta=np.max(np.abs(np.asarray(A,dtype=int)-np.asarray(B,dtype=int)),axis=2);rec[v]={'before_sha256':hashlib.sha256(a.read_bytes()).hexdigest(),'after_sha256':hashlib.sha256(b.read_bytes()).hexdigest(),'pixels_changed_gt4':int((delta>4).sum())}
canvas.save(R/'jahazi_sculpture_contact.jpg',quality=92)
(R/'visual_receipt.json').write_text(json.dumps({'godot':'4.3.stable.official.77dcf97d8','native_frames':6,'exit':0,'views':rec,'review':'Visible rounded scroll and physical flank raised leaves. Same solid bright material remains toy-like, opposite shade reduces readability. HOLD active commercial adoption pending director wood finish and historical/style/mobile acceptance. Not a figurehead reconstruction or gameplay proof.'},indent=2)+'\n')
