"""Exact approved death knight source pixels and prior shared face atlas."""
from undead_maker import *
import art_projection
K_GIT={'knight.png':'a32b6e42fb35416ae8fee748d0ec02cb569cab41','knight_face.png':'d650ca76b72927e4ffcea22917fa50f3fd694bef','knight_prop.png':'140a2301fc717e6f707de4732eacb11cf4c0fa43','knight.webp':'6a6234baf29b13dbcae52c02c02c2b68df87d467','knight_horse.png':'0364a4b26fcb3d8e018713dfcb7ac36b6ae4b2d6','knight_horse_tack.png':'79985f5a9d5829143d06fbfaca44823490384fcc','undead_source.receipt.json':'e4e32a871bf6b427e763ac6fd67e90572f4ba388','knight_mount.glb':'80caef33a741f186118b11bcd21ea6d0aaea23e2','bones_structural.glb':'72ae5536de0bacb9677acbac3c987055018bcf50','bone_archer_structural.glb':'965882a547b18089ac161af750f45ee27c23a4f0',**{k:v for k,v in GIT.items() if k not in ['bones.png','bones_face.png']}}
def kexact(p):
 b=p.read_bytes();assert sha_git(b)==K_GIT[p.name],p.name;return b
REGIONS={
'helmet':((245,77,338,139),(245,77,338,139),(721,76,850,144),(1188,76,1300,145),(1188,76,1300,145)),
'brim':((239,107,340,150),(239,107,340,150),(713,110,847,152),(1193,110,1298,154),(1193,110,1298,154)),
'crest':((279,81,312,136),(279,81,312,136),(750,80,840,135),(1240,80,1258,136),(1240,80,1258,136)),
'cheek':((225,123,271,199),(315,123,350,199),(737,119,824,195),(1165,123,1212,197),(1280,123,1326,197)),
'chest':((208,239,382,377),(208,239,382,377),(736,236,855,378),(1134,236,1362,377),(1134,236,1362,377)),
'scarf':((222,195,360,255),(222,195,360,255),(677,183,852,302),(1157,195,1334,254),(1157,195,1334,254)),
'belt':((227,371,359,428),(227,371,359,428),(726,377,842,428),(1151,371,1348,428),(1151,371,1348,428)),
'buckle':((271,371,325,423),(271,371,325,423),(815,377,841,420),(1224,374,1270,421),(1224,374,1270,421)),
'shoulder':((128,185,242,335),(343,185,454,335),(693,187,851,346),(1050,185,1196,335),(1298,185,1443,335)),
'bracer':((70,352,157,504),(420,352,514,504),(721,350,817,503),(1018,350,1118,505),(1386,350,1480,505)),
'tasset':((154,414,278,653),(315,414,432,653),(680,414,845,658),(1090,414,1219,657),(1284,414,1412,657)),
'cloth':((250,462,337,838),(250,462,337,838),(643,462,850,838),(1183,462,1322,838),(1183,462,1322,838)),
'knee':((156,652,270,751),(317,652,430,751),(710,652,810,759),(1100,652,1212,750),(1291,652,1401,750)),
'shin':((163,721,269,850),(323,721,430,850),(698,721,811,852),(1113,721,1205,850),(1294,721,1398,850)),
'ankle':((153,815,279,886),(321,815,443,886),(685,815,821,889),(1098,815,1211,886),(1290,815,1421,886)),
'boot':((150,862,279,943),(322,862,444,943),(668,863,857,943),(1093,863,1221,943),(1282,863,1424,943)),
'horn':((200,10,282,151),(298,10,380,151),(691,9,798,153),(1154,10,1243,151),(1263,10,1331,151))}
class KnightAtlas(Atlas):
 def __init__(self,inp):
  bj,bb=read_glb(kexact(inp/'bones_structural.glb'));v=bj['bufferViews'][bj['images'][0]['bufferView']];self.img=Image.open(io.BytesIO(bb[v['byteOffset']:v['byteOffset']+v['byteLength']])).convert('RGB')
  self.art=np.array(Image.open(io.BytesIO(kexact(inp/'knight.png'))).convert('RGB'));self.face=np.array(Image.open(io.BytesIO(kexact(inp/'knight_face.png'))).convert('RGB'));self.patches={}
  for k,r in [('face_front',(1516,8,524,412)),('face_rear',(1516,428,524,404)),('pirate',(8,1004,1024,1024))]:self.patches[k]=r
  for i,k in enumerate(['metal','metal2','trim','cloth','leather','bone','joint','dark','eye','teeth','limb_bone','limb_joint']):self.patches[k]=(8+i*156,844,148,148)
  art_projection.VIEW_BOX={'front':(0,0,600,950),'side':(620,0,920,950),'rear':(1000,0,1536,950)}
  self.projector=SurfaceProjector(self,REGIONS)
  source=Image.open(io.BytesIO(kexact(inp/'knight_prop.png'))).convert('RGB');receipt=json.loads(kexact(inp/'undead_source.receipt.json'));assert receipt['files'][0]['actual_views']==2
  for n,box,rect in zip(['lance_front','lance_side'],receipt['files'][0]['boxes'],[(8,8,250,824),(270,8,145,824)]):
   X,Y,W,H=rect;self.img.paste(remove_backdrop(source.crop(box)).resize((W,H),Image.Resampling.LANCZOS),(X,Y));self.patches[n]=rect
