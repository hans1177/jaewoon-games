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
# Compare same bright source camera V6 original model contact sheet with V7.
prior=root/'baseline'/'bones_views.jpg';items=[]
if prior.is_file():
 old=Image.open(prior).convert('RGB')
 for i,(v,box) in enumerate(zip(views[:3],[(0,0,580,826),(595,0,935,826),(960,0,1536,826)])):
  art=a.crop(box);art=art.resize((round(art.width*500/art.height),500),Image.Resampling.LANCZOS)
  x=12+i*552;y=42
  v6=old.crop((x+80,y+67,x+460,y+570));v6=v6.resize((round(v6.width*500/v6.height),500),Image.Resampling.LANCZOS)
  v7=Image.open(o/f'bones_idle_{v}.png').convert('RGB').crop((80,67,460,570));v7=v7.resize((round(v7.width*500/v7.height),500),Image.Resampling.LANCZOS)
  items.extend([(f'ART | {v.upper()}',art),(f'V6 | {v.upper()}',v6),(f'V7 | {v.upper()}',v7)])
 sheet(items,3,'bones_before_after.jpg',w=420,h=500)
# Closeups come from actual Blender source-motion camera poses, not illustrative composites.
for label,pairs in [('neck',['neck_walk','neck_attack']),('limbs',['forearm_walk','thigh_walk']),('shoulder',['shoulder_walk','shoulder_attack'])]:
 items=[]
 for q in pairs:
  prev=root/'baseline'/'closeups'/f'repair_{q}.png';now=root/'final-closeups'/f'repair_{q}.png'
  if prev.is_file() and now.is_file():
   items.extend([(f'V6 | {q.upper()}',Image.open(prev)),(f'V7 | {q.upper()}',Image.open(now))])
 if len(items)==4:sheet(items,2,'bones_repair_'+label+'.jpg',w=600,h=600)
