"""Same physical scale side silhouette reference comparison; raw rest meshes.
Manual anatomical anchors from the source PNG stated explicitly, not learned pose.
Mesh silhouette includes tack so IoU is descriptive, not a visual quality gate.
"""
from pathlib import Path
import json,math,numpy as np
from PIL import Image,ImageDraw,ImageFont
from scipy.ndimage import binary_fill_holes,binary_closing
from mount_maker import read_glb,access,get_global
root=Path(__file__).resolve().parent
font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',17)
anchors={'cavalry':{'hip':(527,430),'shoulder':(914,436),'poll':(1085,182),'sole':886},'knight':{'hip':(528,410),'shoulder':(920,411),'poll':(1084,173),'sole':886}}
def mask_glb(path,scale,origin,size):
 j,b=read_glb(path.read_bytes());im=Image.new('1',size,0);d=ImageDraw.Draw(im)
 for mesh in j['meshes']:
  for p in mesh['primitives']:
   P=access(j,b,p['attributes']['POSITION']);F=access(j,b,p['indices']).reshape(-1,3);xy=np.c_[origin[0]+P[:,2]*scale,origin[1]-P[:,1]*scale]
   for f in F:d.polygon([tuple(x) for x in xy[f]],fill=1)
 return np.asarray(im,dtype=bool),j
def bbox(m):
 y,x=np.where(m);return [int(x.min()),int(y.min()),int(x.max()),int(y.max())]
report={}
for role,marks in anchors.items():
 src=Image.open(root/'input'/f'{role}_horse.png').convert('RGB').crop((305,54,1225,908));A=np.array(src).astype(float);base=np.median(A[:,[0,-1],:],axis=1)
 mask=np.linalg.norm(A-base[:,None,:],axis=2)>18;mask=binary_closing(mask,iterations=2)
 if role=='cavalry':mask=binary_fill_holes(mask)
 p0=root/'previous'/f'{role}_mount.glb';p1=root/'output'/f'{role}_mount.glb';j,b=read_glb(p0.read_bytes());G=get_global(j)
 hip=G[17];shoulder=G[23];scale=(marks['shoulder'][0]-marks['hip'][0])/(shoulder[2]-hip[2]);origin=(marks['hip'][0]-305-hip[2]*scale,marks['sole']-54)
 old,jold=mask_glb(p0,scale,origin,src.size);new,jnew=mask_glb(p1,scale,origin,src.size);out=Image.new('RGB',(src.width*3,src.height+48),(32,36,45));d=ImageDraw.Draw(out)
 out.paste(src,(0,48))
 for k,m,label in [(1,old,'PREVIOUS / SAME SCALE'),(2,new,'V3 / SAME SCALE')]:
  pic=np.zeros((src.height,src.width,3),np.uint8);pic[:]=[32,36,45];pic[mask]=[92,105,124];pic[m]=[214,157,78];pic[mask&m]=[209,216,220];out.paste(Image.fromarray(pic),(k*src.width,48));d.text((k*src.width+12,12),label,font=font,fill=(240,240,240))
 d.text((12,12),'SOURCE SIDE / ORIGINAL',font=font,fill=(240,240,240))
 out.resize((1840,601),Image.Resampling.LANCZOS).save(root/'output'/f'{role}_silhouette_same_scale.jpg',quality=95)
 iou=lambda a,b:float((a&b).sum()/(a|b).sum())
 oldg=get_global(jold);newg=get_global(jnew)
 angle=lambda G:math.degrees(math.atan2(G[8][1]-G[5][1],G[8][2]-G[5][2]))
 report[role]={'manual_source_anchors_px':marks,'pixels_per_meter_same_all':scale,'floor_and_hip_alignment_origin_px':origin,'source_bbox_px':bbox(mask),'previous_bbox_px':bbox(old),'revised_bbox_px':bbox(new),'previous_mask_iou':iou(mask,old),'revised_mask_iou':iou(mask,new),'previous_neck_bone_angle_deg':angle(oldg),'revised_neck_bone_angle_deg':angle(newg),'source_manual_shoulder_poll_angle_deg':math.degrees(math.atan2(marks['shoulder'][1]-marks['poll'][1],marks['poll'][0]-marks['shoulder'][0])),'note':'Reference image approximate handpicked landmarks; projected bind meshes include tack and may clip near source panel borders. IoU is descriptive only.'}
(root/'output/silhouette_metrics.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report))
