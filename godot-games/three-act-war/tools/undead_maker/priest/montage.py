from PIL import Image,ImageDraw
from pathlib import Path
R=Path(__file__).parent;O=R/'output'
def grid(items,cols,cell,out):
 W,H=cell;im=Image.new('RGB',(cols*W,((len(items)+cols-1)//cols)*H),(210,210,210));d=ImageDraw.Draw(im)
 for i,(name,path,box)in enumerate(items):
  x=(i%cols)*W;y=(i//cols)*H;q=Image.open(path).convert('RGB');q=q.crop(box) if box else q;q.thumbnail((W-8,H-28),Image.Resampling.LANCZOS);im.paste(q,(x+(W-q.width)//2,y+(H-28-q.height)//2));d.text((x+10,y+H-22),name,fill=(15,15,20))
 im.save(O/out,quality=87,optimize=True)
grid([(v,O/'body_v2'/f'priest_rest_{v}.png',None)for v in ('front','side','rear','threequarter')],4,(400,500),'priest_body_views.jpg')
grid([(f'{m} / {v}',O/'motions_v2'/f'priest_{m}_{v}.png',None)for m in ('idle','walk','run','attack','block','hit','death')for v in ('front','side','threequarter')],3,(330,390),'priest_motions.jpg')
grid([('approved source front',R/'input/priest_body_side_clear_v2.png',(80,25,520,980)),('actual V2 rest front',O/'body_v2/priest_rest_front.png',None),('approved source side',R/'input/priest_body_side_clear_v2.png',(659,25,852,980)),('actual V2 rest side',O/'body_v2/priest_rest_side.png',None)],4,(420,550),'priest_vs_art.jpg')
grid([('V1 rest - pants piercing',R/'v1/first/priest_rest_front.png',None),('V2 rest - widened closed skirt',O/'body_v2/priest_rest_front.png',None),('V1 idle - pants piercing',R/'v1/first/priest_idle_front.png',None),('V2 idle - cleared front',O/'motions_v2/priest_idle_front.png',None)],4,(380,500),'priest_skirt_before_after.jpg')
