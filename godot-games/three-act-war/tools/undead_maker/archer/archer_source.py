from undead_maker import *
import art_projection
GIT_ARCHER={'bone_archer.png':'fca4641e915365c48f5ad18241bb5c8f82baf696','bone_archer_face.png':'d650ca76b72927e4ffcea22917fa50f3fd694bef','bow.png':'d9fa7859082aeb98ad09577d15e03e3f6922da27','arrow.png':'3ec903951e98ee04ed46ab3d19497026724eb1e8','quiver.png':'9230a9065a01ee90a421118b0ea9e06286075e4c','undead_source.receipt.json':'36eb8052df9dfdbaa9308c89cb4b9fee21dbd4b9',**{k:v for k,v in GIT.items() if k not in ['bones.png','bones_face.png']}}
def exact_archer(p):
 b=p.read_bytes();assert sha_git(b)==GIT_ARCHER[p.name],p.name;return b
# Measured source-specific front, side and rear landmarks; skeleton archer does not use swordsman's UVs.
REGIONS={
'helmet':((219,20,384,112),(219,20,384,112),(674,22,855,130),(1145,20,1325,130),(1145,20,1325,130)),
'brim':((219,80,384,137),(219,80,384,137),(675,89,857,155),(1145,90,1325,165),(1145,90,1325,165)),
'crest':((282,22,318,110),(282,22,318,110),(689,23,845,110),(1210,22,1250,125),(1210,22,1250,125)),
'cheek':((219,115,253,177),(351,115,384,177),(755,110,815,185),(1149,115,1190,180),(1271,115,1320,180)),
'chest':((222,240,382,370),(222,240,382,370),(755,240,855,370),(1150,240,1320,370),(1150,240,1320,370)),
'scarf':((230,190,374,294),(230,190,374,294),(675,190,850,294),(1174,190,1310,294),(1174,190,1310,294)),
'belt':((234,390,371,460),(234,390,371,460),(730,390,850,460),(1155,390,1311,460),(1155,390,1311,460)),
'buckle':((279,404,350,465),(279,404,350,465),(805,400,850,455),(1208,397,1250,450),(1208,397,1250,450)),
'shoulder':((155,196,251,301),(350,196,448,301),(675,196,850,301),(1090,196,1190,301),(1270,196,1385,301)),
'bracer':((85,359,166,483),(439,359,520,483),(685,359,815,483),(1000,359,1090,483),(1387,359,1485,483)),
'tasset':((198,446,270,606),(333,446,408,606),(775,446,845,606),(1115,446,1202,606),(1290,446,1361,606)),
'cloth':((273,450,336,694),(273,450,336,694),(675,450,755,694),(1180,450,1290,694),(1180,450,1290,694)),
'knee':((197,681,271,752),(330,681,408,752),(704,681,835,752),(1104,681,1194,752),(1275,681,1355,752)),
'shin':((203,738,261,845),(340,738,399,845),(705,738,810,845),(1119,738,1189,845),(1291,738,1355,845)),
'ankle':((197,820,261,875),(340,820,408,875),(695,820,807,875),(1105,820,1190,875),(1283,820,1369,875)),
'boot':((188,865,271,945),(330,865,415,945),(696,865,871,945),(1073,865,1177,945),(1290,865,1411,945))}
class ArcherAtlas(Atlas):
 def __init__(self,inp,baseline):
  bj,bb=read_glb(baseline);v=bj['bufferViews'][bj['images'][0]['bufferView']];self.img=Image.open(io.BytesIO(bb[v['byteOffset']:v['byteOffset']+v['byteLength']])).convert('RGB')
  self.art=np.array(Image.open(io.BytesIO(exact_archer(inp/'bone_archer.png'))).convert('RGB'));self.face=np.array(Image.open(io.BytesIO(exact_archer(inp/'bone_archer_face.png'))).convert('RGB'));self.patches={}
  for k,r in [('face_front',(1516,8,524,412)),('face_rear',(1516,428,524,404)),('pirate',(8,1004,1024,1024))]:self.patches[k]=r
  for i,k in enumerate(['metal','metal2','trim','cloth','leather','bone','joint','dark','eye','teeth','limb_bone','limb_joint']):self.patches[k]=(8+i*156,844,148,148)
  art_projection.VIEW_BOX={'front':(0,0,580,960),'side':(595,0,935,960),'rear':(960,0,1536,960)}
  for key,r in [('front',(8,8,568,824)),('side',(584,8,340,824)),('rear',(932,8,576,824))]:
   X,Y,W,H=r;box=art_projection.VIEW_BOX[key];self.img.paste(remove_backdrop(Image.fromarray(self.art).crop(box)).resize((W,H),Image.Resampling.LANCZOS),(X,Y))
  self.projector=SurfaceProjector(self,REGIONS)
  receipt=json.loads(exact_archer(inp/'undead_source.receipt.json'))
  X=1040
  for rec,ws in zip(receipt['files'],[(185,80),(100,60),(200,120)]):
   name=rec['name'].split('.')[0];img=Image.open(io.BytesIO(exact_archer(inp/rec['name']))).convert('RGB')
   for i,(box,W) in enumerate(zip(rec['boxes'],ws)):
    crop=img.crop(box);r=(X,1004,W,308);self.img.paste(remove_backdrop(crop).resize((W,308),Image.Resampling.LANCZOS),(X,1004));self.patches[name+str(i)]=r;X+=W+5
