from PIL import Image,ImageDraw,ImageFont
import pathlib,numpy as np,json,hashlib
p=pathlib.Path(__file__).resolve().parent
views=['full','close','top'];w,h=600,400
can=Image.new('RGB',(w*2,(h+30)*3),(31,34,37));d=ImageDraw.Draw(can);font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',19)
rows=[]
for i,v in enumerate(views):
 aa=p/'actual_v2'/f'0_{v}.png';bb=p/'actual_v2'/f'1_{v}.png'
 a=np.asarray(Image.open(aa).convert('RGB')).astype(int);b=np.asarray(Image.open(bb).convert('RGB')).astype(int);delta=abs(a-b);bg=a[0,0];ma=np.any(abs(a-bg)>1,axis=2);mb=np.any(abs(b-bg)>1,axis=2)
 rows.append({'view':v,'baseline_byte_exact_across_v1_v2':hashlib.sha256(aa.read_bytes()).digest()==hashlib.sha256((p/'actual'/f'0_{v}.png').read_bytes()).digest(),'rgb_changed_pixels':int(np.count_nonzero(np.any(delta>0,axis=2))),'rgb_gt4_pixels':int(np.count_nonzero(np.any(delta>4,axis=2))),'silhouette_xor_pixels':int(np.count_nonzero(ma^mb)),'note':'Flat background RGB mask approximate, includes shadows/antialias.'})
 for j,(f,tag) in enumerate([(aa,'Stock'),(bb,'V2 canopy only')]):
  x=j*w;y=i*(h+30);can.paste(Image.open(f).convert('RGB').resize((w,h),Image.Resampling.LANCZOS),(x,y+30));d.text((x+10,y+4),tag+' | '+v,fill=(245,245,245),font=font)
can.save(p/'jahazi_canopy_stock_v2_contact.png')
# actual V1 and V2 top pair useful negative preservation
can=Image.new('RGB',(1200,430),(31,34,37));d=ImageDraw.Draw(can)
for i,(f,s) in enumerate([(p/'actual/1_top.png','V1 rejected: too fine/noisy'),(p/'actual_v2/1_top.png','V2: coarser fibres + course relief')]):
 can.paste(Image.open(f).convert('RGB').resize((600,400),Image.Resampling.LANCZOS),(600*i,30));d.text((600*i+10,4),s,fill=(245,245,245),font=font)
can.save(p/'canopy_v1_negative_v2_contact.png')
(p/'raster_receipt.json').write_text(json.dumps({'views':rows,'same_camera':True,'actual_game':False},indent=2));print(rows)
