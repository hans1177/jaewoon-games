from PIL import Image, ImageDraw, ImageFont
from pathlib import Path
import numpy as np,json,hashlib
p=Path(__file__).resolve().parent
def crop(im):
    im=im.convert('RGBA');bb=im.getchannel('A').point(lambda a:255 if a>8 else 0).getbbox()
    x0,y0,x1,y1=bb;side=int(max(x1-x0,y1-y0)*1.08);cx,cy=(x0+x1)//2,(y0+y1)//2
    c=Image.new('RGBA',(side,side));c.paste(im.crop((cx-side//2,cy-side//2,cx-side//2+side,cy-side//2+side)),(0,0))
    return c.resize((192,192),Image.Resampling.LANCZOS)
def composite(dst,im,xy):dst.alpha_composite(im,xy)
views=['front','left','rear','right'];w=330;h=355
c=Image.new('RGBA',(w*4,h*2+230),(37,39,43,255));d=ImageDraw.Draw(c)
font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',20)
for row,name in enumerate(['Original active GLB','V4 separate model']):
    for col,v in enumerate(views):
        im=Image.open(p/'actual_v4'/f'{row:04d}_{v}.png').convert('RGBA').resize((w,w),Image.Resampling.LANCZOS)
        composite(c,im,(col*w,row*h+22));d.text((col*w+8,row*h+3),name+' '+v,font=font,fill=(245,245,245))
src=crop(Image.open(p/'cinnamon.png'));old=crop(Image.open(p/'actual_v4/0000_front.png'));new=crop(Image.open(p/'actual_v4/0001_front.png'))
icons=[('Original art',src),('Original native 192',old),('V4 native 192',new)]
for i,(label,im) in enumerate(icons):
    x=i*330+60;composite(c,im,(x,h*2+25));d.text((x,h*2+4),label,font=font,fill=(245,245,245))
    im.save(p/['source_icon_192.png','baseline_icon_192.png','candidate_icon_192.png'][i])
c.convert('RGB').save(p/'cinnamon_comparison_contact.png')
def mask(im):return np.asarray(im.getchannel('A'))>8
def iou(a,b):
    a,b=mask(a),mask(b);return float(np.logical_and(a,b).sum()/np.logical_or(a,b).sum())
r={'source_icon_iou_original':iou(src,old),'source_icon_iou_candidate':iou(src,new),'same_crop_old_candidate_iou':iou(old,new),'note':'shape-only IoU, not commercial-quality score; source-relative camera angles and same bounding-box formula, not identical absolute position','baseline_render_sha_same_v3_v4':all(hashlib.sha256((p/'actual_v3'/f'0000_{v}.png').read_bytes()).digest()==hashlib.sha256((p/'actual_v4'/f'0000_{v}.png').read_bytes()).digest() for v in views)}
(p/'comparison.json').write_text(json.dumps(r,indent=2));print(r)
