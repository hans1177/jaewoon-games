from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
R=Path(__file__).resolve().parent;P=R/'output';S=R/'input';F='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
def make(w,h,title):
 im=Image.new('RGB',(w,h),(35,41,44));d=ImageDraw.Draw(im);d.text((20,12),title,font=ImageFont.truetype(F,30),fill='white');return im,d
def paste(im,src,x,y,w,h):
 z=Image.open(src).convert('RGB');z.thumbnail((w,h));im.paste(z,(x+(w-z.width)//2,y+(h-z.height)//2))
def label(d,x,y,s):d.text((x,y),s,font=ImageFont.truetype(F,19),fill=(220,223,225))
im,d=make(1720,1440,'ROYAL | exact original source and V2 native model')
paste(im,S/'royal.png',10,60,1240,700);paste(im,S/'royal.webp',1260,60,430,360);paste(im,S/'royal_prop.png',1260,430,430,330)
for i,v in enumerate(['front','side','rear','threequarter']):
 x=15+i*425;label(d,x,780,v);paste(im,P/'final_rest'/f'royal_rest_{v}.png',x,810,415,590)
im.save(P/'royal_source_vs_model.jpg',quality=91,optimize=True)
im,d=make(1620,1180,'ROYAL | exact closed-helmet original and actual 3D closeups')
paste(im,S/'royal_face.png',0,58,1620,560)
for i,v in enumerate(['front','side','threequarter']):
 x=i*540;label(d,x+8,620,v);paste(im,P/'final_head'/f'royal_rest_{v}.png',x,650,540,520)
im.save(P/'royal_helmet_compare.jpg',quality=91,optimize=True)
im,d=make(1220,7*440+75,'ROYAL | seven exact source game clips / actual native renders')
for i,m in enumerate(['idle','walk','run','attack','block','hit','death']):
 for k,v in enumerate(['front','side','threequarter']):
  x=k*405;y=65+i*440;label(d,x+5,y,m+' / '+v);paste(im,P/'final_motion'/f'royal_{m}_{v}.png',x,y+26,400,408)
im.save(P/'royal_motion_views.jpg',quality=87,optimize=True)
im,d=make(1440,650,'V1→V2 bounded source plume / body texture and tabard correction')
for i,(p,label0)in enumerate([(R/'initial/renders_rest/royal_rest_front.png','V1 actual'),(P/'final_rest/royal_rest_front.png','V2 actual'),(P/'final_head/royal_rest_side.png','V2 crest closeup')]):
 x=i*480;label(d,x+8,60,label0);paste(im,p,x,90,480,550)
im.save(P/'royal_v1_v2_compare.jpg',quality=90,optimize=True)
