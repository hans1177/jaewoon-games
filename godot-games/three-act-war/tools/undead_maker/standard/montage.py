from PIL import Image,ImageDraw
from pathlib import Path
R=Path(__file__).parent;O=R/'output'
def grid(items,cols,cell=(420,520),out='review.jpg'):
 W,H=cell;rows=(len(items)+cols-1)//cols;im=Image.new('RGB',(W*cols,H*rows),(210,210,210));d=ImageDraw.Draw(im)
 for i,(name,path,box)in enumerate(items):
  x=(i%cols)*W;y=(i//cols)*H;q=Image.open(path).convert('RGB');q=q.crop(box)if box else q;q.thumbnail((W-12,H-30),Image.Resampling.LANCZOS);im.paste(q,(x+(W-q.width)//2,y+(H-30-q.height)//2));d.text((x+10,y+H-23),name,fill=(20,20,25))
 im.save(O/out,quality=87,optimize=True)
items=[(v,O/'rest_final'/f'standard_rest_{v}.png',None)for v in ('front','side','rear','threequarter')]
grid(items,4,(400,500),'standard_views.jpg')
items=[(v,O/'head_final'/f'standard_idle_{v}.png',None)for v in ('front','side','threequarter')]
grid(items,3,(430,520),'standard_head.jpg')
items=[('source FRONT',R/'input'/'standard_body_side_clear_v2.png',(44,15,520,980)),('actual idle FRONT',O/'motion_final'/'standard_idle_front.png',None),('source SIDE',R/'input'/'standard_body_side_clear_v2.png',(660,15,855,980)),('actual idle SIDE',O/'motion_final'/'standard_idle_side.png',None)]
grid(items,4,(410,560),'standard_vs_art.jpg')
if all((O/'motion_final'/f'standard_{m}_{v}.png').exists()for m in ('idle','walk','run','attack','block','hit','death')for v in ('front','side','threequarter')):
 grid([(f'{m} / {v}',O/'motion_final'/f'standard_{m}_{v}.png',None)for m in ('idle','walk','run','attack','block','hit','death')for v in ('front','side','threequarter')],3,(330,390),'standard_motions.jpg')
