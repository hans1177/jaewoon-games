"""Approved source body/face/three-view shield atlas. Shared sword already approved in bones."""
from undead_maker import *
import art_projection
GIT_SHIELD={'bone_shield.png':'f5e97f7922e7a09f5407833f9efd8ed96f1f0268','bone_shield_face.png':'d650ca76b72927e4ffcea22917fa50f3fd694bef','shield_prop.png':'b1f75baef3129dd0196bee3082de52cd32381773','undead_source.receipt.json':'a36e6574ca94ee353e800debe79494b3ad327f2c','bone_shield.webp':'675b899f6ffbdcb185bd3f73e230a23ef6f7ef84','arm_shield.glb':'0f7852740dffa059fbeb501cc4a050b4ddb58400','bones_structural.glb':'72ae5536de0bacb9677acbac3c987055018bcf50','bone_archer_structural.glb':'965882a547b18089ac161af750f45ee27c23a4f0',**{k:v for k,v in GIT.items() if k not in ['bones.png','bones_face.png']}}
def exact_shield(p):
 b=p.read_bytes();assert sha_git(b)==GIT_SHIELD[p.name],p.name;return b
REGION_BOX_SHIELD={
 'helmet':((215,20,402,126),(215,20,402,126),(677,20,882,154),(1144,20,1343,148),(1144,20,1343,148)),
 'brim':((215,94,402,155),(215,94,402,155),(677,87,881,166),(1144,94,1343,157),(1144,94,1343,157)),
 'crest':((292,20,325,106),(292,20,325,106),(702,22,863,103),(1227,20,1260,106),(1227,20,1260,106)),
 'cheek':((237,128,280,194),(333,128,381,194),(758,123,820,190),(1167,134,1212,185),(1282,134,1324,185)),
 'chest':((213,250,420,389),(213,250,420,389),(784,249,901,390),(1133,242,1354,389),(1133,242,1354,389)),
 'scarf':((197,176,415,391),(197,176,415,391),(641,171,891,375),(1155,175,1342,326),(1155,175,1342,326)),
 'belt':((200,395,427,478),(200,395,427,478),(681,394,882,476),(1134,396,1353,477),(1134,396,1353,477)),
 'buckle':((284,397,340,471),(284,397,340,471),(848,397,879,473),(1190,407,1298,463),(1190,407,1298,463)),
 'shoulder':((85,165,249,384),(374,165,534,384),(653,170,865,380),(1020,165,1194,384),(1300,165,1467,384)),
 'bracer':((30,387,152,562),(464,387,581,562),(685,383,826,558),(975,387,1090,562),(1391,387,1520,562)),
 'tasset':((146,475,291,681),(339,475,467,681),(652,474,873,685),(1076,474,1218,681),(1294,474,1417,681)),
 'cloth':((264,477,351,769),(264,477,351,769),(640,474,887,769),(1173,477,1315,770),(1173,477,1315,770)),
 'knee':((141,665,283,779),(334,665,472,779),(679,661,837,779),(1082,666,1209,778),(1284,666,1412,778)),
 'shin':((151,744,273,852),(342,744,466,852),(686,747,820,855),(1086,744,1200,850),(1296,744,1412,850)),
 'ankle':((130,828,271,902),(342,828,485,902),(670,824,814,906),(1072,824,1210,902),(1292,824,1424,902)),
 'boot':((124,873,267,969),(339,873,493,969),(668,865,889,969),(1068,865,1222,969),(1280,865,1430,969))}
class ShieldAtlas(Atlas):
 def __init__(self,inp):
  base=exact_shield(inp/'bones_structural.glb');bj,bb=read_glb(base);v=bj['bufferViews'][bj['images'][0]['bufferView']];self.img=Image.open(io.BytesIO(bb[v['byteOffset']:v['byteOffset']+v['byteLength']])).convert('RGB')
  self.art=np.array(Image.open(io.BytesIO(exact_shield(inp/'bone_shield.png'))).convert('RGB'));self.face=np.array(Image.open(io.BytesIO(exact_shield(inp/'bone_shield_face.png'))).convert('RGB'));self.patches={}
  for k,r in [('face_front',(1516,8,524,412)),('face_rear',(1516,428,524,404)),('pirate',(8,1004,1024,1024)),('sword',(1040,1004,1000,308))]:self.patches[k]=r
  for i,k in enumerate(['metal','metal2','trim','cloth','leather','bone','joint','dark','eye','teeth','limb_bone','limb_joint']):self.patches[k]=(8+i*156,844,148,148)
  art_projection.VIEW_BOX={'front':(0,0,600,980),'side':(625,0,920,980),'rear':(965,0,1536,980)}
  self.projector=SurfaceProjector(self,REGION_BOX_SHIELD)
  source=Image.open(io.BytesIO(exact_shield(inp/'shield_prop.png'))).convert('RGB')
  receipt=json.loads(exact_shield(inp/'undead_source.receipt.json'));assert receipt['files'][0]['actual_views']==3
  for name,box,rect in zip(['shield_front','shield_side','shield_rear'],receipt['files'][0]['boxes'],[(8,8,620,640),(1264,8,240,640),(636,8,620,640)]):
   X,Y,W,H=rect;self.img.paste(remove_backdrop(source.crop(box)).resize((W,H),Image.Resampling.LANCZOS),(X,Y));self.patches[name]=rect
