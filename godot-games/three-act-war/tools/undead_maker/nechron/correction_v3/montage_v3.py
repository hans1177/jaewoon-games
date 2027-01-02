from PIL import Image,ImageDraw
from pathlib import Path
def compare(src,folder,out,head=False):
 source=Image.open(src).convert('RGB');o=Image.new('RGB',(1536,1100),(213,213,213));d=ImageDraw.Draw(o)
 for i,v in enumerate(['front','side','rear']):
  a=source.crop((512*i,0,512*(i+1),1024));a.thumbnail((512,530));o.paste(a,(512*i+(512-a.width)//2,18));d.text((512*i+12,2),'SOURCE '+v,fill='black')
  fn=Path(folder)/('nechron_head_rest_' if head else 'nechron_rest_');a=Image.open(str(fn)+v+'.png').convert('RGB');a=a.crop((0,0,540,640 if head else 425));a.thumbnail((512,530));o.paste(a,(512*i+(512-a.width)//2,565));d.text((512*i+12,548),'ACTUAL V3b '+v,fill='black')
 o.save(out,quality=92)
compare('input/nechron.png','output/rest_v3b','output/nechron_vs_art.jpg')
compare('input/nechron_face.png','output/head_v3b','output/nechron_head_vs_art.jpg',True)
o=Image.new('RGB',(2160,680),(211,211,211));d=ImageDraw.Draw(o)
for i,v in enumerate(['front','side','rear','threequarter']):
 a=Image.open('output/head_v3b/nechron_head_rest_'+v+'.png').convert('RGB');o.paste(a,(i*540,25));d.text((i*540+12,5),v,fill='black')
o.save('output/nechron_head_views.jpg',quality=91)
o=Image.new('RGB',(2160,480),(211,211,211));d=ImageDraw.Draw(o)
for i,v in enumerate(['front','side','rear','threequarter']):
 a=Image.open('output/rest_v3b/nechron_rest_'+v+'.png').convert('RGB').crop((0,0,540,425));o.paste(a,(i*540,25));d.text((i*540+12,5),v,fill='black')
o.save('output/nechron_views.jpg',quality=91)
o=Image.new('RGB',(1620,1310),(211,211,211));d=ImageDraw.Draw(o)
for i,ver in enumerate(['output_v3a/head','output/head_v3b']):
 for j,v in enumerate(['front','side','rear']):
  a=Image.open(ver+'/nechron_head_rest_'+v+'.png').convert('RGB');o.paste(a,(j*540,i*655+15));d.text((j*540+15,i*655+2),'V3a' if i==0 else 'V3b',fill='black')
o.save('output/nechron_head_fit_before_after.jpg',quality=90)
o=Image.new('RGB',(1260,2160),(211,211,211));d=ImageDraw.Draw(o)
for i,k in enumerate(['idle','walk','run','attack','hit','death']):
 for j,v in enumerate(['front','side','threequarter']):
  a=Image.open('output/motions_v3b/nechron_'+k+'_'+v+'.png').convert('RGB').crop((0,0,540,425));a.thumbnail((420,340));o.paste(a,(j*420,i*360+20));d.text((j*420+10,i*360+3),k+' '+v,fill='black')
o.save('output/nechron_motions.jpg',quality=90)
