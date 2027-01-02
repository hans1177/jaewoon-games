from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
R=Path(__file__).resolve().parent;P=R/'output';S=R/'input';F='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
font=lambda n:ImageFont.truetype(F,n)
def paste(im,src,box):
 z=Image.open(src).convert('RGB');z.thumbnail((box[2],box[3]),Image.Resampling.LANCZOS);im.paste(z,(box[0]+(box[2]-z.width)//2,box[1]+(box[3]-z.height)//2))
def label(d,x,y,s):d.text((x,y),s,font=font(20),fill=(215,220,222))
c=Image.new('RGB',(1720,1490),(35,41,44));d=ImageDraw.Draw(c);d.text((32,20),'SOUL COLLECTOR | existing source / actual native model',font=font(32),fill='white')
paste(c,S/'soul.png',(20,72,1250,720));paste(c,S/'soul.webp',(1290,80,400,370));paste(c,S/'soul_lantern.png',(1280,460,420,310));label(d,40,790,'Approved character three-view');label(d,1300,445,'Existing card');label(d,1300,775,'Approved lantern')
for i,v in enumerate(['front','side','rear','threequarter']):
 x=i*420+20;paste(c,P/'renders_rest'/f'soul_rest_{v}.png',(x,850,415,610));label(d,x+10,824,v)
c.save(P/'soul_source_vs_model.jpg',quality=91,subsampling=0,optimize=True)
vlist=['front','side','threequarter'];modes=['idle','walk','run','attack','hit','death']
w,h=1220,6*452+84;im=Image.new('RGB',(w,h),(35,41,44));d=ImageDraw.Draw(im);d.text((28,14),'SOUL | six actual source-derived game clips, native Blender',font=font(25),fill='white')
for i,m in enumerate(modes):
 y=70+i*452
 for j,v in enumerate(vlist):
  x=8+j*404;label(d,x+5,y,m+' / '+v);paste(im,P/'renders_motion'/f'soul_{m}_{v}.png',(x,y+28,400,420))
im.save(P/'soul_motion_views.jpg',quality=88,optimize=True)
if (P/'test_render/soul_rest_front.png').exists():
 im=Image.new('RGB',(1260,742),(35,41,44));d=ImageDraw.Draw(im);d.text((25,12),'Bounded source-color correction | actual native rest',font=font(28),fill='white')
 for i,(f,t) in enumerate([(P/'test_render/soul_rest_front.png','V1 actual'),(P/'renders_rest/soul_rest_front.png','V2 gold rim / UV chart isolation'),(P/'renders_rest/soul_rest_threequarter.png','V2 45-degree')]):
  x=i*420;label(d,x+8,58,t);paste(im,f,(x,88,415,650))
 im.save(P/'soul_v2_visual_compare.jpg',quality=90,optimize=True)
