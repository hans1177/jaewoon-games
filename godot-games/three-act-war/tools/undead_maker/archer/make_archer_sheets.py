from pathlib import Path
from PIL import Image,ImageDraw
R=Path(__file__).resolve().parent;d=R/'renders-final';o=R/'output'
def sheet(rows,name,dim=(420,500)):
 W,H=dim;out=Image.new('RGB',(W*len(rows[0]),(H+30)*len(rows)),(225,225,225));dr=ImageDraw.Draw(out)
 for y,row in enumerate(rows):
  for x,(im,label) in enumerate(row):
   im=im.convert('RGB');im.thumbnail((W,H));out.paste(im,(x*W+(W-im.width)//2,y*(H+30)+(H-im.height)//2));dr.text((x*W+10,y*(H+30)+H+6),label,fill='black')
 out.save(o/name,quality=90,optimize=True)
def render(m,v):return Image.open(d/f'archer_{m}_{v}.png')
views=['front','side','rear','threequarter'];sheet([[(render(m,v),m+' / '+v) for v in views] for m in ['idle','walk','fire']],'bone_archer_views.jpg')
sheet([[(render('face',v),v) for v in ['front','threequarter','side']]],'bone_archer_face_views.jpg')
# Match projected height without resculpting or changing source/model. Actual preview front
# is 374px from crown to sole; source crop front has 925px from crown to sole.
art=Image.open(R/'input/bone_archer.png')
def source_panel(box):
 im=art.crop(box).convert('RGB');im=im.resize((round(im.width*374/925),round(im.height*374/925)),Image.Resampling.LANCZOS);canvas=Image.new('RGB',(420,500),(168,168,168));canvas.paste(im,((420-im.width)//2,55));return canvas
sheet([[(source_panel(box),'approved source (matched height) '+v) for v,box in [('front',(0,0,580,960)),('side',(595,0,935,960)),('rear',(960,0,1536,960))]],[(render('idle',v).transpose(Image.Transpose.FLIP_LEFT_RIGHT) if v=='side' else render('idle',v),'actual GLB '+v+(' (mirrored for comparison)' if v=='side' else '')) for v in ['front','side','rear']]],'bone_archer_vs_art.jpg')
