from pathlib import Path
from PIL import Image,ImageDraw
import json
R=Path(__file__).resolve().parent;d=R/'renders';receipts={}
for role in ['bones','bone_archer']:
 a=json.loads((d/(role+'_before_render.json')).read_text());b=json.loads((d/(role+'_after_render.json')).read_text());assert a==b,(role,a,b);receipts[role]=a
 img=Image.new('RGB',(960,510*len(a)),(235,235,235));dr=ImageDraw.Draw(img)
 for y,k in enumerate(a):
  for x,var in enumerate(['before','after']):
   im=Image.open(d/(role+'_'+var+'_'+k+'.png')).convert('RGB');img.paste(im,(x*480,y*510));dr.text((x*480+10,y*510+486),role+' | '+k+' | '+var,fill='black')
 img.save(R/(role+'_structural_compare.jpg'),quality=91,optimize=True)
(R/'structural_render_receipt.json').write_text(json.dumps({'same_frame_camera_and_pose':True,'actual_Blend_native_render_count':sum(2*len(x) for x in receipts.values()),'native_render':receipts},indent=2))
