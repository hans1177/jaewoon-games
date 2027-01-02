from PIL import Image,ImageDraw,ImageFont,ImageOps
from pathlib import Path
import json,hashlib
R=Path(__file__).resolve().parent;P=R/'output';V=R/'renders_final';font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',19)
views=['front','side','threequarter'];clips=['idle','walk','run','attack','hit','death'];W=460;H=460;header=30
sheet=Image.new('RGB',(W*3,(H+header)*6),(218,218,218));d=ImageDraw.Draw(sheet)
for y,k in enumerate(clips):
 for x,v in enumerate(views):
  im=Image.open(V/f'ghoul_{k}_{v}.png').convert('RGB').resize((W,H));sheet.paste(im,(W*x,(H+header)*y+header));d.text((W*x+8,(H+header)*y+5),f'{k} / {v}',font=font,fill=(22,22,22))
sheet.save(P/'ghoul_views.jpg',quality=88,optimize=True)
def row(name,source,files):
 canvas=Image.new('RGB',(1536,1032),(224,224,224));dr=ImageDraw.Draw(canvas);im=ImageOps.contain(Image.open(source).convert('RGB'),(1520,496));canvas.paste(im,((1536-im.width)//2,28));dr.text((10,4),'Approved source / unchanged',font=font,fill=(22,22,22))
 for i,(f,cap) in enumerate(files):
  p=ImageOps.contain(Image.open(f).convert('RGB'),(500,480));canvas.paste(p,(i*512+(512-p.width)//2,550));dr.text((i*512+8,526),cap,font=font,fill=(22,22,22))
 canvas.save(P/name,quality=88,optimize=True)
row('ghoul_vs_art.jpg',R/'input/ghoul.png',[(R/'renders_rest/ghoul_rest_front.png','Actual rest / front'),(R/'renders_rest/ghoul_rest_side.png','Actual rest / side'),(R/'renders_rear/ghoul_rest_rear.png','Actual rest / rear')])
row('ghoul_face_vs_art.jpg',R/'input/ghoul_face.png',[(R/'renders_face'/f'ghoul_face_rest_{v}.png','Actual face / '+v)for v in views])
p=P/'ghoul_native_blender.json';r=json.loads((V/'ghoul_native_blender.json').read_text());r['glb_sha256']=hashlib.sha256((P/'ghoul.glb').read_bytes()).hexdigest();r['actual_main_view_count']=sum(len(x['views']) for x in r['frames'].values());assert r['actual_main_view_count']==18;r['supplementary_views']=['3 face closeups','4 bind/rest'];p.write_text(json.dumps(r,indent=2))
