"""Assemble only actual native renders and unchanged existing source art crops."""
from PIL import Image,ImageDraw,ImageFont
from pathlib import Path
o=Path(__file__).resolve().parent/'output'; root=o.parent
font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',18)
def sheet(items,cols,name,w=540,h=640):
 rows=(len(items)+cols-1)//cols; img=Image.new('RGB',(cols*(w+12)+12,rows*(h+42)+12),'#e6e7e9'); d=ImageDraw.Draw(img)
 for i,(label,im) in enumerate(items):
  x=12+i%cols*(w+12); y=12+i//cols*(h+42); im=im.convert('RGB');im.thumbnail((w,h));img.paste(im,(x+(w-im.width)//2,y+30+(h-im.height)//2));d.text((x+4,y+3),label,font=font,fill='#202328')
 img.save(o/name,quality=91,subsampling=0)
views=['front','side','rear','threequarter']
sheet([(f'{m.upper()} | {v.upper()}',Image.open(o/f'bones_{m}_{v}.png')) for m in ['idle','walk','attack'] for v in views],4,'bones_views.jpg')
sheet([(v.upper(),Image.open(o/f'bones_face_{v}.png')) for v in ['front','threequarter','side']],3,'bones_face_views.jpg')
a=Image.open(root/'input/bones.png').convert('RGB')
items=[]
for v,box in zip(views[:3],[(0,0,580,826),(595,0,935,826),(960,0,1536,826)]):
 art=a.crop(box); art=art.resize((round(art.width*500/art.height),500),Image.Resampling.LANCZOS)
 # Render framing kept fixed across views; crop only neutral background.  Model approximately 480px tall.
 p=Image.open(o/f'bones_idle_{v}.png').convert('RGB').crop((80,67,460,570))
 p=p.resize((round(p.width*500/p.height),500),Image.Resampling.LANCZOS)
 items += [(f'ART | {v.upper()}',art),(f'3D IDLE | {v.upper()}',p)]
sheet(items,2,'bones_vs_art.jpg',w=420,h=500)
# Same bright native camera, same two 3D candidates; use existing source unchanged.
prior=root/'baseline'/'bright';items=[]
if (prior/'bones_idle_front.png').is_file():
 for i,(v,box) in enumerate(zip(views[:3],[(0,0,580,826),(595,0,935,826),(960,0,1536,826)])):
  art=a.crop(box);art=art.resize((round(art.width*500/art.height),500),Image.Resampling.LANCZOS)
  v5=Image.open(prior/f'bones_idle_{v}.png').convert('RGB').crop((80,67,460,570));v5=v5.resize((round(v5.width*500/v5.height),500),Image.Resampling.LANCZOS)
  v6=Image.open(o/f'bones_idle_{v}.png').convert('RGB').crop((80,67,460,570));v6=v6.resize((round(v6.width*500/v6.height),500),Image.Resampling.LANCZOS)
  items.extend([(f'ART | {v.upper()}',art),(f'V5 | {v.upper()}',v5),(f'V6 | {v.upper()}',v6)])
 sheet(items,3,'bones_before_after.jpg',w=420,h=500)
if (o/'supplied_head_front.png').is_file():
 sheet([(f'SUPPLIED 480F | {v.upper()}',Image.open(o/f'supplied_head_{v}.png')) for v in ['front','threequarter','side']],3,'bones_supplied_head_review.jpg',420,420)
