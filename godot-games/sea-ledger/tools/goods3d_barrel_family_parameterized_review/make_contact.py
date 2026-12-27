from PIL import Image,ImageDraw,ImageFont
from pathlib import Path
import numpy as np,json,hashlib
p=Path(__file__).resolve().parent
def crop(im):
 im=im.convert('RGBA');bb=im.getchannel('A').point(lambda a:255 if a>8 else 0).getbbox();x0,y0,x1,y1=bb;side=int(max(x1-x0,y1-y0)*1.08);cx,cy=(x0+x1)//2,(y0+y1)//2
 c=Image.new('RGBA',(side,side));c.paste(im.crop((cx-side//2,cy-side//2,cx-side//2+side,cy-side//2+side)),(0,0));return c.resize((192,192),Image.Resampling.LANCZOS)
views=['front','left','rear','right'];w=330;h=355
c=Image.new('RGBA',(w*4,h*2+230),(37,39,43,255));d=ImageDraw.Draw(c);font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',19)
for i,name in enumerate(['Old wine model','New wine family']):
 for j,v in enumerate(views):
  im=Image.open(p/'actual_family'/f'{i:04d}_{v}.png').convert('RGBA').resize((w,w),Image.Resampling.LANCZOS);c.alpha_composite(im,(j*w,i*h+22));d.text((j*w+8,i*h+3),name+' '+v,font=font,fill=(245,245,245))
src=Image.open(p/'source_wine.png').convert('RGBA').resize((192,192),Image.Resampling.LANCZOS);old=crop(Image.open(p/'actual_family/0000_front.png'));new=crop(Image.open(p/'actual_family/0001_front.png'))
for i,(label,im) in enumerate([('New approved RGB art',src),('Old native 192',old),('New native 192',new)]):
 x=i*330+60;c.alpha_composite(im,(x,h*2+25));d.text((x,h*2+4),label,font=font,fill=(245,245,245));im.save(p/['source_art_192.png','old_icon_192.png','new_icon_192.png'][i])
c.convert('RGB').save(p/'wine_comparison_contact.png')
a=np.asarray(old.getchannel('A'))>8;b=np.asarray(new.getchannel('A'))>8
r={'old_vs_new_native_192_alpha_iou':float((a&b).sum()/(a|b).sum()),'source_alpha_iou':'NOT_MEASURED: source is approved opaque RGB white-background art, no fake mask','beer_default_native_pngs_byte_identical':all(hashlib.sha256((p/'../goods_barrel_review_20261227/actual_final'/f'0001_{v}.png').read_bytes()).digest()==hashlib.sha256((p/'actual_family'/f'0002_{v}.png').read_bytes()).digest() for v in views),'camera':'same source relative view angles and bbox framing rule; not identical absolute camera position'}
(p/'comparison.json').write_text(json.dumps(r,indent=2));print(r)
