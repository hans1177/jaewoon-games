from PIL import Image,ImageDraw
from pathlib import Path
R=Path(__file__).parent;O=R/'output'
def grid(items,cols,cell,out):
 W,H=cell;im=Image.new('RGB',(cols*W,((len(items)+cols-1)//cols)*H),(210,210,210));d=ImageDraw.Draw(im)
 for i,(name,path,box) in enumerate(items):
  x=(i%cols)*W;y=(i//cols)*H;q=Image.open(path).convert('RGB');q=q.crop(box) if box else q;q.thumbnail((W-8,H-28),Image.Resampling.LANCZOS);im.paste(q,(x+(W-q.width)//2,y+(H-28-q.height)//2));d.text((x+10,y+H-22),name,fill=(15,15,20))
 im.save(O/out,quality=87,optimize=True)
grid([(v,O/'motions'/f'cavalry_idle_{v}.png',None)for v in ('front','side','threequarter')]+[('rear',O/'rear'/'cavalry_idle_rear.png',None)],4,(420,440),'cavalry_views.jpg')
grid([(f'{m} / {v}',O/'motions'/f'cavalry_{m}_{v}.png',None)for m in ('idle','walk','run','attack','hit','death')for v in ('front','side','threequarter')],3,(400,420),'cavalry_motions.jpg')
grid([(v,O/'death_final'/f'cavalry_death_{v}.png',None)for v in ('front','left_side','left_threequarter')],3,(460,480),'cavalry_death_final.jpg')
grid([(v,O/'head_final'/f'cavalry_idle_{v}.png',None)for v in ('front','side','threequarter')],3,(430,450),'cavalry_head_placeholder.jpg')
grid([('approved body source',R/'input/cavalry.png',(77,12,500,955)),('actual 3Q mounted',O/'motions/cavalry_idle_threequarter.png',None),('approved horse source',R/'input/cavalry_horse.png',None),('actual side mounted',O/'motions/cavalry_idle_side.png',None)],2,(650,580),'cavalry_vs_art.jpg')
