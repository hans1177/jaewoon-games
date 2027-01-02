from PIL import Image,ImageDraw
from pathlib import Path
def comparison(root,out):
 r=Path(root);src=Image.open('input/vermos.png').convert('RGB');o=Image.new('RGB',(1536,1080),(210,210,210));d=ImageDraw.Draw(o)
 for i,v in enumerate(['front','side','rear']):
  a=src.crop((512*i,0,512*(i+1),1024));a.thumbnail((512,502));o.paste(a,(512*i+(512-a.width)//2,20));d.text((512*i+15,3),'SOURCE '+v,fill='black')
  a=Image.open(r/f'vermos_rest_{v}.png').convert('RGB').crop((0,0,540,425));a.thumbnail((512,510));o.paste(a,(512*i+(512-a.width)//2,550));d.text((512*i+15,530),'ACTUAL '+v,fill='black')
 o.save(out,quality=92)
def views(root,out):
 r=Path(root);o=Image.new('RGB',(2160,480),(210,210,210));d=ImageDraw.Draw(o)
 for i,v in enumerate(['front','side','rear','threequarter']):
  a=Image.open(r/f'vermos_rest_{v}.png').convert('RGB').crop((0,0,540,425));o.paste(a,(540*i,25));d.text((540*i+15,5),v,fill='black')
 o.save(out,quality=90)
def motion(root,out):
 r=Path(root);o=Image.new('RGB',(1260,2160),(210,210,210));d=ImageDraw.Draw(o)
 for i,k in enumerate(['idle','walk','run','attack','hit','death']):
  for j,v in enumerate(['front','side','threequarter']):
   a=Image.open(r/f'vermos_{k}_{v}.png').convert('RGB').crop((0,0,540,425));a.thumbnail((420,340));o.paste(a,(j*420,i*360+20));d.text((j*420+10,i*360+3),k+' '+v,fill='black')
 o.save(out,quality=90)
comparison('output_v1/rest','output_v1/vermos_vs_art.jpg');views('output_v1/rest','output_v1/vermos_views.jpg');motion('output_v1/motions','output_v1/vermos_motions.jpg')
if Path('output/rest_v2/vermos_rest_rear.png').exists() and Path('output/motions_v2/vermos_death_threequarter.png').exists():comparison('output/rest_v2','output/vermos_vs_art.jpg');views('output/rest_v2','output/vermos_views.jpg');motion('output/motions_v2','output/vermos_motions.jpg')
