#!/usr/bin/env python3
"""Optional exact-asset Sea Ledger UI design generator. Static design fixture.
Produces PC/phone templates with measured text/touch regions in four languages.
No runtime caller, economic/quest rules, device claim or CI.
"""
import argparse,json,hashlib
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont,ImageOps
from fontTools.ttLib import TTFont
from functools import lru_cache
P=Path(__file__).parent
PROFILE=json.loads((P/'ui_layout_profile.json').read_text())
STR={
'ko':{'trade':'교역 장부','quest':'의뢰 장부','place':'리스본 · 항구','balance':'보유 금화  1,250','trade_list':'교역품','quest_list':'진행 가능한 의뢰','details':'상세 정보','price':'가격','stock':'재고','qty':'수량','total':'합계','reward':'보상','progress':'진행','buy':'구매','sell':'판매','accept':'수락','close':'닫기','trade_rows':[('후추','48','12'),('소금','19','36'),('아마포','26','18')],'quest_rows':[('시장에 소금 공급','120','0/5'),('항구 탐험','90','0/1'),('선원에게 물자 전달','80','0/3')],'trade_desc':'항구의 교역품 · 예시 가격','quest_desc':'소금 5개를 교역소에 전달','sample':'디자인 예시'},
'en':{'trade':'Trade Ledger','quest':'Quest Ledger','place':'Lisbon · Harbor','balance':'Gold  1,250','trade_list':'Trade Goods','quest_list':'Available Quests','details':'Details','price':'Price','stock':'Stock','qty':'Quantity','total':'Total','reward':'Reward','progress':'Progress','buy':'Buy','sell':'Sell','accept':'Accept','close':'Close','trade_rows':[('Pepper','48','12'),('Salt','19','36'),('Linen','26','18')],'quest_rows':[('Salt for the market','120','0/5'),('Explore the harbor','90','0/1'),('Supplies for the crew','80','0/3')],'trade_desc':'Harbor goods · Sample price','quest_desc':'Deliver 5 salt to the market','sample':'DESIGN SAMPLE'},
'ja':{'trade':'交易帳簿','quest':'依頼帳簿','place':'リスボン・港','balance':'所持金  1,250','trade_list':'交易品','quest_list':'受注可能な依頼','details':'詳細','price':'価格','stock':'在庫','qty':'数量','total':'合計','reward':'報酬','progress':'進行','buy':'購入','sell':'売却','accept':'受注','close':'閉じる','trade_rows':[('胡椒','48','12'),('塩','19','36'),('麻布','26','18')],'quest_rows':[('市場に塩を届ける','120','0/5'),('港を探索する','90','0/1'),('船員に物資を届ける','80','0/3')],'trade_desc':'港の交易品・価格例','quest_desc':'塩を5個市場に届ける','sample':'デザイン例'},
'zh_CN':{'trade':'交易账簿','quest':'任务账簿','place':'里斯本 · 港口','balance':'金币  1,250','trade_list':'交易品','quest_list':'可接任务','details':'详细信息','price':'价格','stock':'库存','qty':'数量','total':'合计','reward':'奖励','progress':'进度','buy':'购买','sell':'出售','accept':'接受','close':'关闭','trade_rows':[('胡椒','48','12'),('盐','19','36'),('亚麻布','26','18')],'quest_rows':[('向市场供应食盐','120','0/5'),('探索港口','90','0/1'),('给船员送物资','80','0/3')],'trade_desc':'港口交易品 · 示例价格','quest_desc':'向市场交付5份盐','sample':'设计示例'}}
def git_blob(p):
 b=p.read_bytes();return hashlib.sha1(b'blob '+str(len(b)).encode()+b'\0'+b).hexdigest()
@lru_cache(None)
def cmap(path):
 f=TTFont(path); out=set()
 for t in f['cmap'].tables:out.update(t.cmap)
 return out
@lru_cache(None)
def font(path,size):return ImageFont.truetype(path,size)
class Design:
 def __init__(self,root,mode,lang,screen):
  self.root=root;self.mode=mode;self.lang=lang;self.f=PROFILE['breakpoints'][screen];self.w=self.f['w'];self.h=self.f['h'];self.phone=screen=='phone';self.s=STR[lang];self.p=PROFILE['palette'];self.hit=[];self.text_checks=[];self.missing=set()
  bg=Image.open(root/'assets/ui/frame'/f'bg_{mode}.webp').convert('RGBA')
  self.im=ImageOps.fit(bg,(self.w,self.h),Image.Resampling.LANCZOS,centering=(.5,.5))
  # Transparent darkening only as a separate UI wash; source art unchanged.
  self.im.alpha_composite(Image.new('RGBA',self.im.size,(7,11,13,63)))
  self.d=ImageDraw.Draw(self.im)
 def paths(self,title=False):
  t=PROFILE['typography'];order=(t['title'] if title and self.lang in ('ko','en') else [t['body'][self.lang]])+[t['body'][self.lang]]+t['fallback']
  return list(dict.fromkeys(str(self.root/'assets/fonts'/x) for x in order))
 def runs(self,txt,size,title=False):
  paths=self.paths(title);out=[]
  for ch in txt:
   p=next((p for p in paths if ord(ch) in cmap(p)),None)
   if p is None:self.missing.add(ch);p=paths[0]
   if out and out[-1][0]==p:out[-1][1]+=ch
   else:out.append([p,ch])
  return [(font(p,size),s) for p,s in out]
 def measure(self,txt,size,title=False):
  runs=self.runs(txt,size,title);w=sum(float(self.d.textlength(s,font=f)) for f,s in runs)
  b=[f.getbbox(s,anchor='ls') for f,s in runs];top=min(v[1] for v in b);bottom=max(v[3] for v in b)
  return runs,w,top,bottom
 def txt(self,txt,rect,size=None,color='text',align='left',title=False):
  x,y,w,h=rect;size=size or self.f['body_font'];minimum=max(12,size-4)
  while True:
   runs,tw,top,bottom=self.measure(txt,size,title)
   if tw<=w-2 and bottom-top<=h-2:break
   size-=1
   if size<minimum:raise ValueError(f'Text clipping {self.lang} {txt} box={rect}, measured={tw},{bottom-top}')
  if align=='center':sx=x+(w-tw)/2
  elif align=='right':sx=x+w-tw-1
  else:sx=x+1
  baseline=y+(h-(bottom-top))/2-top
  rendered=(sx,baseline+top,sx+tw,baseline+bottom)
  assert rendered[0]>=x-0.01 and rendered[1]>=y-0.01 and rendered[2]<=x+w+0.01 and rendered[3]<=y+h+0.01
  for f,s in runs:self.d.text((sx,baseline),s,font=f,anchor='ls',fill=tuple(self.p[color]));sx+=float(self.d.textlength(s,font=f))
  self.text_checks.append({'text':txt,'box':list(rect),'font_px':size,'measured_bounds':[round(v,2) for v in rendered]})
 def panel(self,rect):
  x,y,w,h=rect
  o=Image.new('RGBA',self.im.size);d=ImageDraw.Draw(o);d.rounded_rectangle((x,y,x+w-1,y+h-1),radius=9 if self.phone else 14,fill=tuple(self.p['panel']),outline=tuple(self.p['border']),width=1)
  self.im.alpha_composite(o);self.d=ImageDraw.Draw(self.im)
 def line(self,xy):self.d.line(xy,fill=tuple(self.p['divider']),width=1)
 def touch(self,role,rect):
  x,y,w,h=rect;assert min(w,h)>=PROFILE['minimum_physical_touch_px'] and x>=0 and y>=0 and x+w<=self.w and y+h<=self.h
  for q in self.hit:
   a,b,c,d=q['rect'];assert x+w<=a or a+c<=x or y+h<=b or b+d<=y, (role,q)
  self.hit.append({'role':role,'rect':list(rect)})
 def bar(self,role,rect,text,state='on',primary=True):
  x,y,w,h=rect;key='bar_primary' if primary else 'bar_secondary';path=PROFILE['states'][key][state];assert path is not None;src=Image.open(self.root/'assets/ui/frame'/path).convert('RGBA')
  sh=min(128,h);sw=round(384*sh/128);src=src.resize((sw,sh),Image.Resampling.LANCZOS);c=round(48*sh/128)
  assert w>=2*c and h>=2*c
  sx=[0,c,sw-c,sw];sy=[0,c,sh-c,sh];dx=[0,c,w-c,w];dy=[0,c,h-c,h];out=Image.new('RGBA',(w,h))
  for j in range(3):
   for i in range(3):
    patch=src.crop((sx[i],sy[j],sx[i+1],sy[j+1]));size=(dx[i+1]-dx[i],dy[j+1]-dy[j]);out.paste(patch if patch.size==size else patch.resize(size,Image.Resampling.BILINEAR),(dx[i],dy[j]))
  self.im.alpha_composite(out,(x,y));self.d=ImageDraw.Draw(self.im);self.txt(text,(x+c,y+3,w-2*c,h-6),self.f['button_font'],align='center');self.touch(role,rect)
 def round_button(self,role,rect,text,state='on',kind='sub'):
  x,y,w,h=rect;assert w==h
  path=PROFILE['states']['round_'+kind][state]
  src=Image.open(self.root/'assets/ui/frame'/path).convert('RGBA').resize((w,h),Image.Resampling.LANCZOS)
  self.im.alpha_composite(src,(x,y));self.d=ImageDraw.Draw(self.im)
  self.txt(text,(x+8,y+5,w-16,h-10),self.f['button_font']+2,align='center')
  self.touch(role,rect)
  self.hit[-1]['enabled']=(state!='off')
 def draw(self):
  f=self.f;m=f['margin'];g=f['gap'];w=self.w;h=self.h;s=self.s;head=f['header'];foot=f['footer'];p=self.phone
  # Stable header hierarchy and balance; compact mobile keeps 4 localized text runs.
  self.panel((m,m,w-2*m,head))
  self.txt(s[self.mode],(m+14,m+3,int(w*.42),head-4),f['title_font'],title=True)
  self.txt(s['place'],(int(w*.46),m+5,int(w*.26),head-8),f['sub_font'],'muted',align='center')
  self.txt(s['balance'],(int(w*.74),m+4,w-int(w*.74)-m-12,head-8),f['body_font'],'accent',align='right')
  sy=m+head+g;bottom=h-m-foot;bodyh=bottom-sy-g;leftw=round((w-2*m-g)*.57);rightx=m+leftw+g;rightw=w-m-rightx
  self.panel((m,sy,leftw,bodyh));self.panel((rightx,sy,rightw,bodyh))
  titleh=30 if p else 52
  self.txt(s['trade_list' if self.mode=='trade' else 'quest_list'],(m+12,sy+3,leftw-24,titleh-4),f['body_font'],'accent',title=True)
  self.txt(s['details'],(rightx+12,sy+3,rightw-24,titleh-4),f['body_font'],'accent',title=True)
  self.line((m+12,sy+titleh,m+leftw-12,sy+titleh));self.line((rightx+12,sy+titleh,rightx+rightw-12,sy+titleh))
  rows=s[self.mode+'_rows'];rh=f['row'];ry=sy+titleh+8
  labels=(s['price'],s['stock']) if self.mode=='trade' else (s['reward'],s['progress'])
  # Header and rows with numeric columns; selected state, actual physical hitbox.
  col1=int(leftw*.60);col2=int(leftw*.20)
  self.txt(labels[0],(m+col1,ry,col2,20),f['sub_font'],'muted',align='center')
  self.txt(labels[1],(m+col1+col2,ry,leftw-col1-col2-10,20),f['sub_font'],'muted',align='center')
  ry+=22
  for i,(name,a,b) in enumerate(rows):
   r=(m+8,ry,leftw-16,rh);assert ry+rh<=sy+bodyh-4
   if i==0:
    overlay=Image.new('RGBA',self.im.size);od=ImageDraw.Draw(overlay);od.rounded_rectangle((r[0],r[1],r[0]+r[2]-1,r[1]+r[3]-1),radius=6,fill=tuple(self.p['selection']),outline=tuple(self.p['border']),width=1);self.im.alpha_composite(overlay);self.d=ImageDraw.Draw(self.im)
    self.d.rectangle((m+8,ry+7,m+11,ry+rh-7),fill=tuple(self.p['accent']))
   self.txt(name,(m+18,ry+3,col1-23,rh-6),f['body_font'])
   self.txt(a,(m+col1,ry,col2,rh),f['body_font'],'accent' if i==0 else 'text',align='center')
   self.txt(b,(m+col1+col2,ry,leftw-col1-col2-10,rh),f['body_font'],'muted',align='center')
   self.touch('row_'+str(i),r);ry+=rh+3
  tx=rightx+12;tw=rightw-24;ty=sy+titleh+8
  self.txt(rows[0][0],(tx,ty,tw,30 if p else 44),f['body_font']+3,'text',title=True)
  ty+=32 if p else 48
  self.txt(s[self.mode+'_desc'],(tx,ty,tw,24 if p else 38),f['sub_font'],'muted')
  ty+=29 if p else 44;self.line((tx,ty,tx+tw,ty));ty+=9
  self.txt(s['price' if self.mode=='trade' else 'reward'],(tx,ty,tw*.51,24 if p else 35),f['sub_font'],'muted')
  self.txt(rows[0][1],(tx+int(tw*.51),ty,tw-int(tw*.51),24 if p else 35),f['body_font'],'accent',align='right')
  ty+=27 if p else 40
  self.txt(s['stock' if self.mode=='trade' else 'progress'],(tx,ty,tw*.51,24 if p else 35),f['sub_font'],'muted')
  self.txt(rows[0][2],(tx+int(tw*.51),ty,tw-int(tw*.51),24 if p else 35),f['body_font'],align='right')
  ty+=27 if p else 42
  if self.mode=='trade':
   side=44 if p else 56
   gap=5 if p else 10
   qx=tx+tw-2*side-2*gap-(30 if p else 48)
   assert ty+side<=sy+bodyh-2
   self.txt(s['qty'],(tx,ty,max(40,qx-tx-5),side),f['sub_font'],'muted')
   self.round_button('quantity_minus',(qx,ty,side,side),'-')
   valw=30 if p else 48
   self.txt('3',(qx+side+gap,ty,valw,side),f['body_font'],'accent',align='center')
   self.round_button('quantity_plus',(qx+side+gap+valw+gap,ty,side,side),'+')
   # Pure fixture total from example price 48 × example quantity 3, no economy rules.
   if not p:
    ty+=side+18;self.line((tx,ty,tx+tw,ty));ty+=10
    self.txt(s['total'],(tx,ty,tw//2,40),f['body_font'],'muted')
    self.txt('144',(tx+tw//2,ty,tw-tw//2,40),f['title_font']-6,'accent',align='right',title=True)
  else:
   # Example quest progress is zero; an empty track never pretends completion.
   track_y=ty+5;track_h=8 if p else 12
   assert track_y+track_h<sy+bodyh
   self.d.rounded_rectangle((tx,track_y,tx+tw-1,track_y+track_h-1),radius=track_h//2,fill=(39,35,27,255),outline=tuple(self.p['border']),width=1)
  # Footer action roles, separate CTA, large physical hitboxes.
  fy=h-m-foot+4;bh=44 if p else 56
  self.bar('close',(m,fy,144 if p else 200,bh),s['close'],primary=False)
  if self.mode=='trade':
   self.bar('sell',(w-m-(150 if p else 250)-(150 if p else 250)-g,fy,150 if p else 250,bh),s['sell'],primary=False)
   self.bar('buy',(w-m-(150 if p else 250),fy,150 if p else 250,bh),s['buy'],primary=True)
  else:self.bar('accept',(w-m-(180 if p else 270),fy,180 if p else 270,bh),s['accept'],primary=True)
  self.txt(s['sample'],(m+(158 if p else 220),fy,140 if p else 240,bh),f['sub_font'],'muted',align='center')
  if p and self.mode=='trade':self.txt(s['total']+' 144',(m+308,fy,146,bh),f['sub_font'],'accent',align='center')
  assert not self.missing, (self.lang,self.missing)
  return self.im,{'touch_regions':self.hit,'text_bounds':self.text_checks,'missing_glyphs':[]}
def main():
 a=argparse.ArgumentParser();a.add_argument('--root',type=Path,default=P.parent);a.add_argument('--out',type=Path,required=True);args=a.parse_args();args.out.mkdir(parents=True,exist_ok=True)
 for rel,pin in PROFILE['pinned_assets'].items():
  src=args.root/rel
  if not src.exists() or git_blob(src)!=pin:raise RuntimeError('HOLD missing or different exact source asset '+rel)
 report={}
 for mode in ('trade','quest'):
  for lang in STR:
   for screen in ('desktop','phone'):
    designer=Design(args.root,mode,lang,screen);im,receipt=designer.draw();file=f'{mode}_{lang}_{screen}.png';im.convert('RGB').save(args.out/file,compress_level=2);report[file]=receipt
 (args.out/'layout_receipt.json').write_text(json.dumps(report,ensure_ascii=False,indent=2))
 print(f'{len(report)} templates, {sum(len(v["touch_regions"]) for v in report.values())} measured physical targets, {sum(len(v["text_bounds"]) for v in report.values())} text bounds, glyph failures0')
if __name__=='__main__':main()
