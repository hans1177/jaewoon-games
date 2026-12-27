from PIL import Image, ImageDraw, ImageFont
from pathlib import Path
import json
P=Path(__file__).parent
F='/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc'
L={
'ko':{'title':'내 집 꾸미기','exit':'닫기','tabs':['집','시설','벽','선반','탁자'],'panel':'벽 장식','items':['물고기 판','압화 액자','사슴뿔','깃털 액자'],'reason':'동물학 카드 3종 필요','place':'배치','remove':'제거','state':'잠금 예시','caption':'설계안 · 실제 게임 화면 아님'},
'en':{'title':'Decorate home','exit':'Close','tabs':['Home','Facilities','Wall','Shelf','Table'],'panel':'Wall decor','items':['Fish board','Flowers','Antlers','Feather frame'],'reason':'Requires 3 zoology cards','place':'Place','remove':'Remove','state':'Locked sample','caption':'DESIGN MOCKUP · NOT GAMEPLAY'},
'ja':{'title':'自宅の装飾','exit':'閉じる','tabs':['自宅','施設','壁','棚','卓'],'panel':'壁の装飾','items':['魚の飾り板','押し花額','鹿の角','羽根の額'],'reason':'動物学カード3種が必要','place':'配置','remove':'外す','state':'ロック例','caption':'設計案 · 実際のゲーム画面ではない'},
'zh_CN':{'title':'装饰自宅','exit':'关闭','tabs':['家','设施','墙','架','桌'],'panel':'墙面装饰','items':['鱼类标本板','压花相框','鹿角','羽毛相框'],'reason':'需要3种动物学卡片','place':'放置','remove':'移除','state':'锁定示例','caption':'设计示意 · 非实际游戏画面'}}
# 800x360 exact physical coordinate plan: left room 560x308, right drawer 240x308, tabs 800x52.
def font(n):return ImageFont.truetype(F,n,index=1)
def box(d,r,fill,edge='#9a8056',radius=5,width=2):d.rounded_rectangle(r,radius,fill=fill,outline=edge,width=width)
def text(d,r,s,n=16,col='#24170d',align='center'):
 f=font(n); b=d.textbbox((0,0),s,font=f); w=b[2]-b[0];h=b[3]-b[1]
 if w>r[2]-r[0]-8: raise ValueError((s,w,r))
 x=(r[0]+r[2]-w)/2-b[0] if align=='center' else r[0]+5-b[0]
 y=(r[1]+r[3]-h)/2-b[1]
 d.text((x,y),s,font=f,fill=col)
 return [w,h]
def icon(d,x,y,kind):
 col='#785737';edge='#e0c79c'
 d.rounded_rectangle((x-22,y-10,x+22,y+10),3,fill='#b59463',outline=edge,width=1)
 if kind==0:
  d.ellipse((x-12,y-5,x+7,y+5),fill=col);d.polygon([(x+5,y),(x+15,y-7),(x+15,y+7)],fill=col);d.ellipse((x-9,y-2,x-6,y+1),fill='#e3d7be')
 elif kind==1:
  d.line((x,y+7,x,y-7),fill='#526148',width=2);d.ellipse((x-8,y-6,x,y+1),fill='#b86c5b');d.ellipse((x,y-8,x+8,y-1),fill='#d0a35e')
 elif kind==2:
  d.line((x,y+7,x-8,y-6,x-15,y-9),fill=col,width=2);d.line((x,y+7,x+8,y-6,x+15,y-9),fill=col,width=2)
 else:
  d.ellipse((x-12,y-8,x+12,y+6),fill='#576e70');d.line((x-12,y+7,x+11,y-7),fill='#ddc99b',width=2)
receipts=[]
for lang,loc in L.items():
 im=Image.new('RGB',(800,360),'#392d22');d=ImageDraw.Draw(im)
 # Nonruntime schematic of source room: actual front-open room orientation, no simulated game screenshot.
 d.polygon([(0,0),(560,0),(467,57),(92,57)],fill='#5c4432')
 d.polygon([(0,308),(560,308),(466,185),(95,185)],fill='#ad8060')
 d.rectangle((95,57,466,185),fill='#c6b596',outline='#6e5842',width=3)
 d.polygon([(0,0),(95,57),(95,185),(0,308)],fill='#ab9980');d.polygon([(560,0),(466,57),(466,185),(560,308)],fill='#9e8c74')
 # visible reference room objects
 d.rectangle((329,143,444,220),fill='#64472e',outline='#3f2c1d',width=3);d.rectangle((339,139,433,176),fill='#e2d2b8');d.rectangle((339,175,433,213),fill='#626c78')
 d.rectangle((192,146,285,165),fill='#755033',outline='#402a1a',width=2)
 for xx in [198,272]:d.rectangle((xx,165,xx+6,192),fill='#4b321e')
 d.rectangle((120,76,176,185),fill='#6b4d35',outline='#40301d',width=3)
 for yy in [102,129,156]:d.line((124,yy,172,yy),fill='#b09368',width=2)
 d.rectangle((235,84,293,121),fill='#b5cbd0',outline='#65462d',width=5);d.line((264,85,264,121),fill='#735036',width=3)
 d.rectangle((0,0,560,307),outline='#765a3b',width=2)
 box(d,(10,8,233,56),'#32251a','#b89a65',6);text(d,(10,8,233,56),loc['title'],19,'#f6e7bf')
 box(d,(454,8,550,56),'#e4cb98','#805c34',6);text(d,(454,8,550,56),loc['exit'],17)
 # nonoverlapping fixed drawer
 d.rectangle((560,0,800,308),fill='#e5d2ac',outline='#8f734f',width=2)
 text(d,(567,3,793,31),loc['panel'],20)
 rects=[];bounds=[]
 for i,name in enumerate(loc['items']):
  x=568+(i%2)*112;y=36+(i//2)*65;r=(x,y,x+104,y+58)
  box(d,r,'#d8c39c' if i else '#8f733f','#6c4c28' if i else '#f1d58b',5,2)
  icon(d,x+52,y+17,i)
  bounds.append((name,text(d,(x+2,y+30,x+102,y+57),name,13,'#2c1e13' if i else '#fff2cf')))
  rects.append(('item'+str(i),r))
 text(d,(568,166,792,192),loc['state'],14,'#7b4a25')
 text(d,(568,193,792,222),loc['reason'],14,'#6b3b22')
 # both disabled: illustrative locked choice, no claimed actual unlock or placement
 for label,x in [(loc['place'],568),(loc['remove'],680)]:
  r=(x,239,x+104,291);box(d,r,'#8f8679','#6f604e',5);text(d,r,label,17,'#f2e8d5');rects.append((label,r))
 # bottom tabs cover only dedicated control area, 48px target height
 for i,label in enumerate(loc['tabs']):
  r=(4+i*159,309,157+i*159,357);box(d,r,'#253b4d' if i==2 else '#dcc396','#b79a66',5)
  text(d,r,label,17,'#fff0c9' if i==2 else '#372417');rects.append(('tab'+str(i),r))
 text(d,(16,266,548,297),loc['caption'],13,'#fff5e0')
 rects.append(('close',(454,8,550,56)))
 for name,r in rects:
  assert r[2]-r[0]>=44 and r[3]-r[1]>=44,(name,r)
  assert 0<=r[0]<r[2]<=800 and 0<=r[1]<r[3]<=360
 for i,(a,r) in enumerate(rects):
  for b,q in rects[i+1:]:
   assert max(r[0],q[0])>=min(r[2],q[2]) or max(r[1],q[1])>=min(r[3],q[3]),(a,b)
 im.save(P/f'decor_{lang}_800x360.png')
 receipts.append({'lang':lang,'physical_screen':[800,360],'room_preview':[0,0,560,308],'touch_min_px':min(min(r[2]-r[0],r[3]-r[1]) for _,r in rects),'touch_overlap_count':0,'rectangles':rects,'item_text_bbox':bounds})
json.dump({'type':'measured 2D wireframe, no engine runtime or actual user state','data_blob':'5135813f790c9103e0a4c0051ac2018b23bf903b','room_source_blob':'b750c095123edc77a6b31ea6a38bbb11ae1e9b84','skin_blob':'e932180f43dea53eccc37e51e3b463e7e7815675','layouts':receipts},open(P/'layout_receipt.json','w'),ensure_ascii=False,indent=2)
print('4 languages; min physical touch',receipts[0]['touch_min_px'],'px, overlap0')
