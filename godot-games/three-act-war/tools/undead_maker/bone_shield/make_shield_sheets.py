from pathlib import Path
from PIL import Image,ImageDraw
import numpy as np,json
R=Path(__file__).resolve().parent;d=R/'renders-final';o=R/'output';W,H=480,580
def sheet(rows,name,w=W,h=H):
 im=Image.new('RGB',(w*len(rows[0]),(h+30)*len(rows)),(225,225,225));dr=ImageDraw.Draw(im)
 for y,row in enumerate(rows):
  for x,(image,label) in enumerate(row):
   image=image.convert('RGB');image.thumbnail((w,h));im.paste(image,(x*w+(w-image.width)//2,y*(h+30)+(h-image.height)//2));dr.text((x*w+8,y*(h+30)+h+6),label,fill='black')
 im.save(o/name,quality=90,optimize=True)
def render(m,v):return Image.open(d/f'shield_{m}_{v}.png')
views=['front','side','threequarter'];sheet([[(render(m,v),m+' / '+v) for v in views] for m in ['idle','walk','run','block','attack']],'bone_shield_views.jpg')
sheet([[(render('face',v),v) for v in ['front','threequarter','side']]],'bone_shield_face_views.jpg')
art=Image.open(R/'input/bone_shield.png');boxes=[(0,0,600,980),(625,0,920,980),(965,0,1536,980)]
# Actual body render has crown-to-sole approximate 442px; source 945px.
def source_panel(box):
 im=art.crop(box).convert('RGB');im=im.resize((round(im.width*442/945),round(im.height*442/945)),Image.Resampling.LANCZOS);canvas=Image.new('RGB',(W,H),(165,165,165));canvas.paste(im,((W-im.width)//2,55));return canvas
sheet([[(source_panel(box),'approved source '+v+' (matched height)') for box,v in zip(boxes,['front','side','rear'])],[(render('body',v).transpose(Image.Transpose.FLIP_LEFT_RIGHT) if v=='side' else render('body',v),'actual rest / '+v+' (separate shield hidden)') for v in ['front','side','rear']]],'bone_shield_vs_art.jpg')
card=Image.open(R/'input/bone_shield.webp');sheet([[(card,'approved card'),(render('idle','threequarter'),'actual armed GLB')]],'bone_shield_card_compare.jpg')
# Actual frontal shoulder silhouette normalized by model height; transparent metric, not visual approval.
def row_width(img,x0,x1,y0,y1,crown,sole):
 a=np.asarray(img.convert('RGB')).astype(float);hh=sole-crown;vals=[]
 for y in range(int(crown+hh*y0),int(crown+hh*y1)):
  r=a[y,x0:x1];bg=np.median(np.r_[r[:8],r[-8:]],0);q=np.flatnonzero(np.linalg.norm(r-bg,axis=1)>27)
  if len(q)>4:vals.append(q[-1]-q[0]+1)
 return max(vals)/hh
s=row_width(art,0,600,.16,.34,20,965);m=row_width(render('body','front'),0,480,.16,.34,63,506)
(o/'bone_shield_silhouette.json').write_text(json.dumps({'source_shoulder_width_per_height':s,'actual_shoulder_width_per_height':m,'ratio':m/s,'method':'max frontal foreground width in normalized height .16–.34; approximate source/model bounding height measured in actual screenshots; no pose/source equality claim'},indent=2))
