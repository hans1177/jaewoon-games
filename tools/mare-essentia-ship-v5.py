# 파일명: build.py
# 사용처: Mare Essentia 36척 직접 제작·직접 개선 (외부 모델 복제 없음)
# 임포트
import os, math, json, hashlib, random, zipfile, tempfile, shutil
from pathlib import Path
import numpy as np
import trimesh
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT=Path(os.environ.get('MARE_V5_BUILD_DIR',str(Path(tempfile.gettempdir())/'mare-v5-models'))); ROOT.mkdir(parents=True,exist_ok=True)
OLD=json.loads('{"entries":[{"id":"cog","name":"코그선","faction":"europe","stage":1,"targetStuds":{"length":30,"beam":10,"height":21}},{"id":"caravel","name":"캐러벨","faction":"europe","stage":2,"targetStuds":{"length":36,"beam":11,"height":29}},{"id":"carrack","name":"캐랙","faction":"europe","stage":3,"targetStuds":{"length":43,"beam":14,"height":35}},{"id":"galleon","name":"갈레온","faction":"europe","stage":4,"targetStuds":{"length":51,"beam":16.5,"height":40}},{"id":"ship_of_line","name":"전열함","faction":"europe","stage":5,"targetStuds":{"length":54,"beam":17,"height":43}},{"id":"kobaya","name":"고바야","faction":"east_asia","stage":1,"targetStuds":{"length":30,"beam":8.5,"height":14}},{"id":"sekibune","name":"세키부네","faction":"east_asia","stage":2,"targetStuds":{"length":36,"beam":10,"height":19}},{"id":"panokseon","name":"판옥선","faction":"east_asia","stage":3,"targetStuds":{"length":42,"beam":14,"height":25}},{"id":"geobukseon","name":"거북선","faction":"east_asia","stage":4,"targetStuds":{"length":42,"beam":14,"height":21}},{"id":"treasure_ship","name":"명나라 보선","faction":"east_asia","stage":5,"targetStuds":{"length":52,"beam":17,"height":41}},{"id":"bermuda_sloop","name":"버뮤다 슬루프","faction":"new_world","stage":1,"targetStuds":{"length":30,"beam":9.2,"height":25}},{"id":"new_england_ketch","name":"뉴잉글랜드 케치","faction":"new_world","stage":2,"targetStuds":{"length":37,"beam":11.5,"height":28}},{"id":"chesapeake_schooner","name":"체서피크 스쿠너","faction":"new_world","stage":3,"targetStuds":{"length":42,"beam":11.5,"height":34}},{"id":"atlantic_brigantine","name":"아메리카 브리간틴","faction":"new_world","stage":4,"targetStuds":{"length":45,"beam":13,"height":36}},{"id":"manila_galleon","name":"마닐라 갈레온","faction":"new_world","stage":5,"targetStuds":{"length":54,"beam":18,"height":42}},{"id":"zaruk","name":"자루크","faction":"middle_east","stage":1,"targetStuds":{"length":29,"beam":8,"height":17}},{"id":"sambuk","name":"삼부크","faction":"middle_east","stage":2,"targetStuds":{"length":35,"beam":9.5,"height":26}},{"id":"dhow","name":"아라비아 다우선","faction":"middle_east","stage":3,"targetStuds":{"length":40,"beam":12.5,"height":30}},{"id":"baghlah","name":"바글라","faction":"middle_east","stage":4,"targetStuds":{"length":47,"beam":14.5,"height":35}},{"id":"oman_boom","name":"아라비아 붐 상선","faction":"middle_east","stage":5,"targetStuds":{"length":53,"beam":16,"height":40}},{"id":"prau","name":"말레이 프라우","faction":"southeast_asia","stage":1,"targetStuds":{"length":32,"beam":9,"height":20}},{"id":"pattamar","name":"말라바르 쾌속선","faction":"southeast_asia","stage":2,"targetStuds":{"length":37,"beam":10.5,"height":29}},{"id":"coracora","name":"코라코라 전선","faction":"southeast_asia","stage":3,"targetStuds":{"length":41,"beam":13,"height":22}},{"id":"chola_warship","name":"촐라 전함","faction":"southeast_asia","stage":4,"targetStuds":{"length":46,"beam":14,"height":31}},{"id":"javanese_jong","name":"자바 종 대형 교역선","faction":"southeast_asia","stage":5,"targetStuds":{"length":55,"beam":18,"height":43}},{"id":"nile_papyrus","name":"나일 파피루스배","faction":"africa","stage":1,"targetStuds":{"length":27,"beam":8.5,"height":15}},{"id":"pirogue","name":"세네갈 피로그","faction":"africa","stage":2,"targetStuds":{"length":33,"beam":8,"height":15}},{"id":"mtepe","name":"스와힐리 므테페","faction":"africa","stage":3,"targetStuds":{"length":37,"beam":11,"height":26}},{"id":"zanzibar_dhow","name":"잔지바르 다우선","faction":"africa","stage":4,"targetStuds":{"length":44,"beam":13.5,"height":33}},{"id":"zanzibar_jahazi","name":"잔지바르 자하즈","faction":"africa","stage":5,"targetStuds":{"length":52,"beam":16.5,"height":40}},{"id":"mu_voyager","name":"무 대륙 항해선","faction":"lost","stage":1,"targetStuds":{"length":30,"beam":9.5,"height":22}},{"id":"mist_seeker","name":"안개 해도 탐사선","faction":"lost","stage":2,"targetStuds":{"length":38,"beam":11.5,"height":27}},{"id":"lemuria_scout","name":"레무리아 풍향선","faction":"lost","stage":3,"targetStuds":{"length":42,"beam":12.5,"height":35}},{"id":"atlantis_carrier","name":"아틀란티스 탐사 기함","faction":"lost","stage":4,"targetStuds":{"length":50,"beam":16,"height":38}},{"id":"flying_dutchman","name":"플라잉 더치맨","faction":"lost","stage":5,"targetStuds":{"length":46,"beam":14,"height":38}},{"id":"astheria_flagship","name":"아스테리아 해도함","faction":"lost","stage":6,"targetStuds":{"length":56,"beam":17,"height":45}}]}')['entries']
# 메인: 색상 팔레트 (매트 물감 / 광택 금속)
PALETTE={
 'hull':[98,59,36,255], 'hull2':[124,73,43,255], 'darkwood':[62,39,29,255],
 'wood':[162,105,58,255], 'pine':[189,138,81,255], 'pale':[222,181,108,255],
 'deck':[178,124,74,255], 'decklight':[199,150,91,255],
 'seam':[83,55,35,255], 'rope':[110,86,57,255], 'rig':[91,68,48,255],
 'iron':[67,76,81,255], 'black':[31,41,43,255], 'bronze':[168,112,53,255],
 'gold':[223,178,78,255], 'lightgold':[245,211,130,255],
 'sail':[241,220,173,255], 'sail2':[226,193,137,255], 'sailbright':[250,235,200,255],
 'ivory':[241,228,200,255], 'sailshade':[194,169,133,255],
 'red':[146,52,43,255], 'red2':[190,76,51,255], 'vermillion':[179,66,38,255],
 'blue':[56,104,121,255], 'blue2':[85,154,166,255], 'teal':[29,114,126,255],
 'turquoise':[65,171,173,255], 'mint':[122,210,193,255],
 'olive':[80,100,73,255], 'cream':[242,228,183,255],
 'ghost':[97,157,143,255], 'ghostdark':[38,66,72,255],
 'window':[211,173,95,255], 'reed':[179,153,93,255], 'reed2':[208,183,110,255],
 'white':[245,241,224,255], 'silver':[171,187,190,255],
}
STYLES={
 'cog':('cargo','square',1),'caravel':('slim','lateen',3),'carrack':('deep','mixed',3),
 'galleon':('tall','square',3),'ship_of_line':('battleship','square',3),
 'kobaya':('low','oar',1),'sekibune':('war','oar',1),'panokseon':('flat','oar',2),
 'geobukseon':('turtle','oar',1),'treasure_ship':('cargo','junk',4),
 'bermuda_sloop':('slim','gaff',1),'new_england_ketch':('cargo','gaff',2),
 'chesapeake_schooner':('slim','gaff',2),'atlantic_brigantine':('slim','mixed',2),
 'manila_galleon':('tall','square',3),
 'zaruk':('slim','lateen',1),'sambuk':('slim','lateen',2),'dhow':('deep','lateen',2),
 'baghlah':('cargo','lateen',2),'oman_boom':('deep','lateen',2),
 'prau':('outrigger','crab',1),'pattamar':('slim','lateen',2),'coracora':('outrigger','oar',2),
 'chola_warship':('war','mixed',2),'javanese_jong':('cargo','junk',3),
 'nile_papyrus':('reed','oar',1),'pirogue':('slim','oar',1),'mtepe':('slim','lateen',1),
 'zanzibar_dhow':('cargo','lateen',2),'zanzibar_jahazi':('deep','lateen',2),
 'mu_voyager':('slim','junk',2),'mist_seeker':('slim','gaff',2),
 'lemuria_scout':('slim','lateen',3),'atlantis_carrier':('tall','mixed',3),
 'flying_dutchman':('tall','square',3),'astheria_flagship':('deep','mixed',4)
}
EXPECTED_SHIP_HASHES = json.loads('{"cog":{"full":"c4dbed5bbeeb8612431e77dec9c063bf03fc7c1c609936cedc021c3d7e02a03e","mobile":"249df66bc79fd417160fd670cabea7fff513d86a02f705534b8c4ea343103f63"},"caravel":{"full":"0be21269c18d81b7de740acc4fc95d3e541dfaa7d596732a75a369a3cdf8506e","mobile":"c5510c69fb1bd4b5020e1cc268914fab68c69d2d87bf246e836414fecf5425c3"},"carrack":{"full":"54334e879450822c7b329638ecc855db2534810dc4e10e3aa782797d0761985d","mobile":"a43d805a1c4a133c22675e4709f52309fb4466708ca856fdffcdc285775e41ac"},"galleon":{"full":"da8d325f12a68d2f5f7fbb88a63639dda48488e10e00b962bd6b120219b4f1d8","mobile":"b668f6105bd8b348756c3705836416007a05e3987e3321aafe780a4c0987502b"},"ship_of_line":{"full":"5a6f710634421d348e691b4d37060306f0767c77959bade003034c372fe39a10","mobile":"86453f469887360cb8f30b7173a5cb8f9c35a28367f25cdd55365b782dd9f623"},"kobaya":{"full":"5322a127b4d96ab0f0925ff637f344d3442b5cb72780788326e1ae363fd868fc","mobile":"b6253cd72be8f54bb2ffe80848f558d59e0994bf36b76fbd80ba6979addb0627"},"sekibune":{"full":"91cb4da09529ebe128d9e7353f8df1d16f839d277f8e9c11ce13c89ca10947f4","mobile":"d184eeb711edbc27c741a5b964e4a8184ec4bfcaf593b53e80669e28d1d669ed"},"panokseon":{"full":"822626a92b8b2bfce8d8148de1175673fc4171af00cb77f8e1a4c5ebf7d77cb4","mobile":"9964fffb4d0de1fb552c7dc0b6018ce7de5bb9d5d97c206706ac180ce8e4f40e"},"geobukseon":{"full":"a9bf14482f13db3a3c1f4868fb113d38ce1ecba5e8335f8260ce24684542332d","mobile":"b2360a412a50bd3ed38616b11177fd731dfe3f75b735b2a56a608e171fda212f"},"treasure_ship":{"full":"03a2c360a2837fb00eb0b809d8f56b60b524d8e79ab79854b02ee2f5dbfcefc6","mobile":"13604d227705dcc0f8239b7130bf9f5a73854ef71b1ef81cbd72c8b6c8bd14d1"},"bermuda_sloop":{"full":"92b0d474dd61b0b98251ace59f16c611f2a54105d2c11e797897decd42c3c2de","mobile":"5c7b4bebbebdf85c835209e653867ef119b5bc5d678d260a7dfb1e920bc6184c"},"new_england_ketch":{"full":"36e7284e0c56b12f37c7d43544bd7c0413627925d280e1ba5fae65b54833615d","mobile":"9768d327b07e3adfeba580116fc5e70788d2cd956daee03c793e304081ca586b"},"chesapeake_schooner":{"full":"85038905ec043d98b054c47223cc4eb0d4bd785f174fe49475063ce72e3713d1","mobile":"ea2737e4420a5335a3c50edef92543a6608020c5d8b9e6176cf04a2c1c0fe6f1"},"atlantic_brigantine":{"full":"07845aa8fc960990b4b88e41889679f0885b1f97db7db72c281e942adbc11ce3","mobile":"44b29ab07ab6d564f12ad79a3948c9bf79ad9c6ae61cb5d74b25875b04391d2a"},"manila_galleon":{"full":"62efc81d5394e6b9a2839f9edaf101bf4133fc16695141bad507258f068c8be2","mobile":"d346a83b45a014f92adad02404aba72f52de4da3dc7676606a29b68756b8c71d"},"zaruk":{"full":"92098d47f81ae85b4f4f947a5f7126caf3fc4f9b0892985400725e935dbe9af7","mobile":"a374ccccb0d228fe6f7714afb17ab212c4f7641537541947b196cac771d27443"},"sambuk":{"full":"1c15eb50845013439255d572f5e371e8f36bf55dcfe777161900d0b33614dddf","mobile":"5e814e2d6bf853ca2e6e875ba7e1a025fec62e4ec8009cab0bc02c59e26d668c"},"dhow":{"full":"871744c3415f4ce3c9f73bcb399fc190ed1b47823a71c3a35a28d2b7cd72f802","mobile":"4f8c145f3b04efe1281152c872a3ad241a081ede3108ac7a0798dda76dd47d28"},"baghlah":{"full":"61a4873eea0cdf2ceb4f7cd009d91a44c37c3516caadb2f65e61359fb176762f","mobile":"9c676f087262d97f3bb5665c9119c19b1badffc1720d75cdd72218e235839133"},"oman_boom":{"full":"f0780006d5da41936937bdcb7ff84831aa7d178520364a8e7adb31f4dc769ad6","mobile":"dc49a47cf016d366f674fb445c7e48e4537918b1ab1514117c2ce014547bd662"},"prau":{"full":"3492124272462b27c1cbd7b9e4a696044b7f722b1e87920ab1d0e03b1a233a9d","mobile":"1786719da93533c705463b951b72c5f07e00c12862c3b526b4a829bf92057401"},"pattamar":{"full":"d66624b9e7c4e751ba8463c2c21ae5f93d45308f48cf6eb1f636e93b321ff17b","mobile":"2cf60579986ffc4fc3a985a3f95d371210d5933314796b96d01c5044e7b6f19d"},"coracora":{"full":"b09f87da5dffb82626ee8ba226e2016578006a4e69448a39b3fa66cf2ad7154e","mobile":"bded068b2786e2273704e311825a2f028ebf0e45dd52652ae23fd2a141e24599"},"chola_warship":{"full":"d75068012365d16399d1d7cf3cb46b9be209b798f871248a64455128aa615a7c","mobile":"1666878a981f978ac725dbef0bc658895a904d75ffecf62181efa89ec6682f5f"},"javanese_jong":{"full":"ec5790ac96d92bf6cbbb6eb4724bed6005791943bd5bb994bb921c41bae91a17","mobile":"60dca572b796ae0ad49a3bbf9a46b77e885047a4fe14045c88252352d21e29f0"},"nile_papyrus":{"full":"ea10bf2aebe2bce157e000e40e73477d9596bf91454ca0c21bb8bea61af35a9b","mobile":"b84abeb9397eb8d13ec79cf0e20f24e395fe2cfa0388d2799f1a38dad84cb644"},"pirogue":{"full":"1ae96311a9463aa454de8d10ac07fb1e03feefbcfdbdaa275f90207a9751adc1","mobile":"42e0ffaeaaf27304332e5a4003a34f0ad7a4a381241f184a6f87b05e5db10fff"},"mtepe":{"full":"bb59a8ebe0ef55af09357a62869bb54c33e0b0e1094d44346a0c54ee9ba0a191","mobile":"439fd670fe71a964ec8450c92dc7492a27b8dce40b386b68c1397b77532fdea8"},"zanzibar_dhow":{"full":"0d4eece17ff6e8d1dbc033f9558837368e63c6a16ee2f10c299ab1cf604b3213","mobile":"d39f0d081437d103671973639c40628559950480e7f9d6e0b6fbc21e92570121"},"zanzibar_jahazi":{"full":"f3b46f725fed78440d5f88bc650ce512196522a99e7e3630968a595e312918f3","mobile":"a0c598688f87907b509e55902f967649509e1523533fed66a8b90887bc3bdcbd"},"mu_voyager":{"full":"81f38d2fcad21db295b79f30b6e8ac11c5d80ffb97af050c2074620f596386df","mobile":"b22b0ba1d65ef37ea60c225d739d6d32e6e1314902c4f0a6c49d065bb55db94e"},"mist_seeker":{"full":"afa41a254d89de6fe43a1876595d009c10b6c1f32032448b9c62c6c431f3a285","mobile":"c6827bca39bb3d0ac9207683a7916041c652c98f01708dfe51e5093c750a44be"},"lemuria_scout":{"full":"60e3c13c35a9d7ac31a43ba80e731e1035e3d1ac466fa6e04b5e3dcd7e25d276","mobile":"1a6619f9a15ab9e119a10fcebae0f4cd265f0bcdd9808fd6ddebb9b3d6f8bdd4"},"atlantis_carrier":{"full":"86d59b6169c971c2ced5b092d0d335fe73536983e73bc9f0a4fb2638566249e4","mobile":"94e67d8fff8c6918c3f5aca84e8ea252f90fb2d5853e7e43247fefc905c0dfbd"},"flying_dutchman":{"full":"87b0110ae0941e3562cbd65baf0b37c63c853fdcc78669ef6f62afc331c51f81","mobile":"78816be8667fc89bfb96782a4ddfb1535419bb406e231ad241b2a53120142a65"},"astheria_flagship":{"full":"f44b572ad222e11e9319f327c9d477413bed0383d889a09d28f4911060d2901b","mobile":"d8ac56a42ba30266d883ec866302f1450d101410220380695a96b9f9b1f7efce"}}')
class Builder:
 def __init__(self,entry,refit=None,surface_strength=.65,repair_round=0,repair_causes=()):
  # 강화 후보 전용. 기본 승인 V5의 생성값은 유지한다.
  self.refit=refit
  if refit and surface_strength not in (.45,.65,.85,1.):raise ValueError('REFIT_SURFACE_STRENGTH_INVALID')
  self.surface_strength=surface_strength
  self.repair_causes=frozenset(repair_causes)
  if not 0<=repair_round<=3 or not self.repair_causes<=set(('SILHOUETTE_CHANGED','DARK_AREA_INCREASED','BRIGHT_AREA_INCREASED','HARSH_EDGE_INCREASED','COLOR_DRIFT','VIEW_QUALITY_LOSS','LOW_MEAN_GAIN')) or bool(repair_round)!=bool(self.repair_causes) or (repair_round and not refit):raise ValueError('REFIT_REPAIR_SCOPE_INVALID')
  self.repair_round=repair_round
  self.shape_strength=1.-.16*repair_round if 'SILHOUETTE_CHANGED' in self.repair_causes else 1.
  self.relief_strength=1.-.16*repair_round if {'HARSH_EDGE_INCREASED','VIEW_QUALITY_LOSS'} & self.repair_causes else 1.
  self.e=entry;self.id=entry['id'];t=entry['targetStuds']; self.L=float(t['length']);self.B=float(t['beam']);self.H=float(t['height']);self.deck_y=self.B*.11;self.parts={};self.role='hull';self.mobile=False;self.rng=random.Random(self.id)
  self.form,self.rigtype,self.mast_count=STYLES[self.id]
  self.faction=entry['faction']; self.special=self.id in ('astheria_flagship','atlantis_carrier','mu_voyager','mist_seeker','lemuria_scout','flying_dutchman')
  self.mat_override={}
  if self.faction=='east_asia': self.mat_override={'hull':'darkwood','hull2':'hull','gold':'bronze'}
  if self.faction=='lost':self.mat_override={'hull':'ghostdark' if self.id=='flying_dutchman' else 'blue','hull2':'teal','wood':'hull2','deck':'wood','seam':'ghostdark'}
  if self.faction=='middle_east':self.mat_override={'hull':'hull2','hull2':'pine'}
  if self.id=='nile_papyrus':self.mat_override={'hull':'reed','hull2':'reed2','deck':'reed2'}
  if self.id=='ship_of_line':self.mat_override={'hull':'black','hull2':'hull','wood':'darkwood','deck':'decklight'}
  if self.id=='manila_galleon':self.mat_override={'hull':'red','hull2':'hull2'}
  if self.id=='treasure_ship':self.mat_override={'hull':'darkwood','hull2':'red','gold':'bronze'}
  if self.id=='javanese_jong':self.mat_override={'hull':'darkwood','hull2':'wood'}
 def material(self,c): return self.mat_override.get(c,c)
 def add(self,v,f,mat,role=None):
  v=np.asarray(v,dtype=np.float32).reshape(-1,3);f=np.asarray(f,dtype=np.int32).reshape(-1,3)
  if len(v)==0 or len(f)==0:return
  if not np.isfinite(v).all():raise ValueError('NAN:'+self.id)
  if f.max()>=len(v) or f.min()<0:raise ValueError('INDEX:'+self.id)
  key=(role or self.role,self.material(mat));pack=self.parts.setdefault(key,[]);pack.append((v,f))
 def shape(self,mesh,mat):self.add(mesh.vertices,mesh.faces,mat)
 def box(self,x,y,z,dx,dy,dz,mat):
  if min(dx,dy,dz)<=0:return
  self.shape(trimesh.creation.box(extents=[dx,dy,dz],transform=trimesh.transformations.translation_matrix([x,y,z])),mat)
 def beam(self,a,b,r,mat,sections=8,r2=None):
  aa=np.asarray(a,dtype=float);bb=np.asarray(b,dtype=float);d=bb-aa;length=np.linalg.norm(d)
  if length<1e-5:return
  sections=min(sections,5) if self.mobile else sections
  w=d/length;u=np.cross(w,[0,0,1] if abs(w[2])<0.9 else [0,1,0]);u/=np.linalg.norm(u);v=np.cross(w,u);
  verts=[];rr=(r if r2 is None else r2)
  for pos,radius in ((aa,r),(bb,rr)):
   for k in range(sections):
    ang=math.tau*k/sections; verts.append(pos+radius*(math.cos(ang)*u+math.sin(ang)*v))
  faces=[]
  for k in range(sections):
   m=(k+1)%sections;faces.extend(((k,m,sections+k),(m,sections+m,sections+k)))
  faces.extend(tuple((0,k+1,k) for k in range(1,sections-1)))
  faces.extend(tuple((sections,sections+k,sections+k+1) for k in range(1,sections-1)))
  self.add(verts,faces,mat)
 def path(self,pts,r,mat,sections=6):
  # 승인 원본은 기존 분절 출력 그대로 재현한다.
  if not self.refit:
   for a,b in zip(pts[:-1],pts[1:]):self.beam(a,b,r,mat,sections)
   return
  # 기존 밧줄·외판 띠·돛 봉합선을 한 개의 연속 단면 메시로 가공.
  # 각 분절의 내부 마개 및 중복 단면이 만들던 검은 경계와 법선 단절을 제거한다.
  points=[]
  for p in pts:
   p=np.asarray(p,dtype=float)
   if not points or np.linalg.norm(p-points[-1])>=1e-5:points.append(p)
  if len(points)<2:return
  closed=len(points)>3 and np.linalg.norm(points[0]-points[-1])<1e-5
  if closed:points.pop()
  if len(points)==2:
   self.beam(points[0],points[1],r,mat,sections);return
  sections=min(sections,5) if self.mobile else sections
  n=len(points);vertices=[];faces=[];u=None
  for i,p in enumerate(points):
   incoming=p-points[(i-1)%n] if closed or i else points[1]-p
   outgoing=points[(i+1)%n]-p if closed or i<n-1 else incoming
   incoming/=np.linalg.norm(incoming);outgoing/=np.linalg.norm(outgoing)
   w=incoming+outgoing
   w=outgoing if np.linalg.norm(w)<1e-8 else w/np.linalg.norm(w)
   # 회전 최소화 프레임: 기존 중심선/반경을 보존하고 이웃 단면을 같은 정점으로 공유.
   if u is not None:u=u-np.dot(u,w)*w
   if u is None or np.linalg.norm(u)<1e-8:
    u=np.cross(w,[0,0,1] if abs(w[2])<.9 else [0,1,0])
   u/=np.linalg.norm(u);v=np.cross(w,u)
   for k in range(sections):
    ang=math.tau*k/sections
    vertices.append(p+r*(math.cos(ang)*u+math.sin(ang)*v))
  for i in range(n if closed else n-1):
   a=i*sections;b=((i+1)%n)*sections
   for k in range(sections):
    j=(k+1)%sections
    faces.extend(((a+k,a+j,b+k),(a+j,b+j,b+k)))
  if not closed:
   # 열린 경로는 양 끝만 닫는다. 고리형 경로는 끝점 중복 없이 폐곡면을 만든다.
   last=(n-1)*sections
   faces.extend((0,k+1,k) for k in range(1,sections-1))
   faces.extend((last,last+k,last+k+1) for k in range(1,sections-1))
  self.add(vertices,faces,mat)
 def sphere(self,p,scale,mat,subdiv=1):
  m=trimesh.creation.icosphere(subdivisions=0 if self.mobile else subdiv,radius=1);m.apply_scale(scale);m.apply_translation(p);self.shape(m,mat)
 def panel(self,corners,mat):
  a,b,c,d=corners
  if self.refit:
   # PBR 재질 자체가 doubleSided. 서로 반대인 중복 면은 법선을 상쇄하고 면도 겹친다.
   # 기존 네 모서리를 유지하며, 수평 갑판/차양은 위쪽을 앞면으로 설정한다.
   normal=np.cross(np.asarray(b)-np.asarray(a),np.asarray(c)-np.asarray(a))
   faces=[(0,1,2),(0,2,3)]
   if abs(normal[1])>max(abs(normal[0]),abs(normal[2])) and normal[1]<0:
    faces=[(0,2,1),(0,3,2)]
   self.add([a,b,c,d],faces,mat)
  else:self.add([a,b,c,d],[(0,1,2),(0,2,3),(2,1,0),(3,2,0)],mat)
 def arch(self,x,y,z,dx,dy,dz,mat,segments=13):
  # 반원형 장식: 선수·선미 궁륭
  for i in range(segments):
   t=i/segments;u=(i+1)/segments
   p=[x+dx*math.cos(math.pi*t),y+dy*math.sin(math.pi*t),z+dz*t]
   q=[x+dx*math.cos(math.pi*u),y+dy*math.sin(math.pi*u),z+dz*u]
   self.beam(p,q,self.B*.013,mat,6)
 def width(self,q):
  # q=-1(선미), +1(선수)
  if q < -.82:return (.52+(.82+q)*1.3)
  center=1-((q+.12)/1.23)**2
  bulge=max(.035,center)**.55
  if q>0.67:bulge*=max(.18,1-(q-.67)*1.75)
  if self.form in ('flat','turtle','war','low','outrigger'):bulge=.68*bulge+.12
  if self.form in ('slim','reed'):bulge*=.78
  if self.form in ('deep','cargo','battleship'):bulge*=1.06
  return max(.13,bulge)
 def hull_cross(self,q,level):
  # level=0~5: 용골부터 뱃전
  # 함종별 실제 횡단면: 평저 노전·좁은 쾌속선·깊은 원양선이 같은 선체가 되지 않도록 분리.
  ys=[-self.B*.40,-self.B*.34,-self.B*.24,-self.B*.13,self.B*.035,self.deck_y]
  widths=[.085,.46,.80,.94,1.00,.97]
  if self.form in ('flat','turtle','war'):
   ys=[-self.B*.27,-self.B*.265,-self.B*.24,-self.B*.14,self.B*.034,self.deck_y]
   widths=[.40,.72,.88,.98,1.0,.98]
  elif self.form in ('slim','low','outrigger'):
   ys=[-self.B*.28,-self.B*.275,-self.B*.24,-self.B*.12,self.B*.025,self.deck_y]
   widths=[.035,.24,.59,.84,1.0,.94]
  elif self.form in ('deep','tall','battleship'):
   ys=[-self.B*.50,-self.B*.46,-self.B*.32,-self.B*.18,self.B*.025,self.deck_y]
   widths=[.06,.37,.73,.93,1.0,1.0]
  elif self.form=='reed':
   ys=[-self.B*.145,-self.B*.14,-self.B*.12,-self.B*.08,self.B*.03,self.deck_y]
   widths=[.20,.36,.65,.82,1.0,1.0]
  stem_up=math.pow(abs(q),5)*self.B*.055
  if self.refit and level!=int(level):
   # 승인 횡단면 6개 기준점은 유지. 사이 구간만 단조 3차 보간으로 매끄럽게 연결.
   i=min(4,int(level));t=level-i
   d=widths[i+1]-widths[i]
   a=widths[i]-widths[i-1] if i else d
   b=widths[i+2]-widths[i+1] if i<4 else d
   m0=2*a*d/(a+d) if a*d>0 else 0.
   m1=2*b*d/(b+d) if b*d>0 else 0.
   w=(2*t**3-3*t**2+1)*widths[i]+(t**3-2*t*t+t)*m0+(-2*t**3+3*t*t)*widths[i+1]+(t**3-t*t)*m1
   # 평저 전선·갈대배의 선형은 곡면으로 둥글리지 않는다. 승인 절점 사이만 선형 세분한다.
   if self.form in ('flat','turtle','war','reed'):w=widths[i]*(1-t)+widths[i+1]*t
   return (q*self.L*.48,ys[i]*(1-t)+ys[i+1]*t+stem_up,self.B*.5*self.width(q)*w)
  return (q*self.L*.48,ys[int(level)]+stem_up,self.B*.5*self.width(q)*widths[int(level)])
 def hull(self):
  N=36 if self.mobile else 56;Q=np.linspace(-1,1,N+1)
  refined=bool(self.refit)
  for row in range(5):
   v=[];f=[]
   if refined:
    # 원래 판재 경계를 보존하고 횡단면만 세분. 모바일은 낮은 세분 밀도.
    slices=2 if self.mobile else 4
    stride=2*(slices+1)
    for q in Q:
     for side in (-1,1):
      for lev in np.linspace(row,row+1,slices+1):
       x,y,z=self.hull_cross(q,float(lev));v.append((x,y,side*z))
    for k in range(N):
     for side in (0,1):
      for j in range(slices):
       a=k*stride+side*(slices+1)+j;b=a+stride
       faces=[(a,b,b+1),(a,b+1,a+1)]
       f.extend([(x,z,y) for x,y,z in faces] if side==0 else faces)
   else:
    for q in Q:
     for s in (-1,1):
      for i in (row,row+1):
       x,y,z=self.hull_cross(q,i);v.append((x,y,s*z))
    for k in range(N):
     a=4*k;b=a+4
     for side in (0,2):
      faces=[(a+side,b+side,b+side+1),(a+side,b+side+1,a+side+1)]
      # 좌현의 정점 순서를 반전해 후보의 외향 법선을 보존한다. 승인 출력은 불변.
      f.extend([(x,z,y) for x,y,z in faces] if self.refit and side==0 else faces)
   material=['darkwood','hull','hull2','hull','hull2'][row]
   self.add(v,f,material)
  # 유선형 선수/선미 실제 3D 닫힌 면
  for end in (-1,1):
   v=[]
   for s in (-1,1):
    for lev in range(6):v.append(self.hull_cross(end,lev)[:2]+(s*self.hull_cross(end,lev)[2],))
   f=[(i,i+1,6+i) for i in range(5)]+[(i+1,7+i,6+i) for i in range(5)]
   # 선수는 +X, 선미는 -X 방향이 외측이다. 승인 원본의 면 순서는 유지한다.
   if self.refit and end<0:f=[(x,z,y) for x,y,z in f]
   self.add(v,f,'darkwood')
  # [선체 외판] 함종별 선수 곡선을 따라 실제 외판 접합선·리벳·세로 뼈대를 더한다.
  # 입체 선체 위에 배치하므로 단순히 선체 색을 바꾼 장식이 아니다.
  for side in (-1,1):
   # 서로 다른 외판 층의 수직 위치로 선재를 분리해 나무 결구를 드러낸다.
   # 기본형도 개선 후보에 포함: 선형별 기존 외판 접합선을 차별화한다.
   seam_levels=(2,3,4) if self.refit and self.form in ('reed','low','outrigger') else (1,2,3,4)
   seam_offsets=(.24,.53,.78) if self.refit and self.form in ('deep','tall','battleship') else (.22,.64)
   for lev in seam_levels:
    for alpha in seam_offsets:
     line=[]
     for q in np.linspace(-.89,.90,22 if self.refit and self.mobile else 36):
      a=np.array(self.hull_cross(float(q),lev));b=np.array(self.hull_cross(float(q),lev+1))
      c=np.array(self.hull_cross(float(q),lev+alpha)) if refined else a*(1-alpha)+b*alpha
      # 선체 곡률을 따른 가는 압착 판재 이음선. 물체 밖으로 살짝 밀어 낸다.
      # 후보 이음선은 외판 내부에 절반 매입하여 떠 있는 판재선의 그림자를 없앤다.
      c[2]=(abs(c[2])+self.B*(.0012 if self.refit else .007))*side
      line.append(c.tolist())
     self.path(line,self.B*(.0028 if self.refit else .0038),'rope' if self.refit and self.form=='reed' else 'seam',5)
   # 갈대 결구는 금속 못 대신 기존 섬유 재질, 원양선은 조밀한 못 간격.
   fasteners=17 if not self.refit else (11 if self.form in ('reed','low','outrigger') else 21 if self.form in ('deep','tall','battleship') else 17)
   for q in np.linspace(-.79,.76,fasteners):
    x,y,z=self.hull_cross(float(q),4)
    self.sphere([x,y-self.B*.012,side*(z+self.B*.018)],
                [self.B*.010,self.B*.010,self.B*.006],
                'rope' if self.refit and self.form=='reed' else 'bronze' if self.faction in ('europe','new_world','lost') else 'iron',1)
  # 뱃전 구조와 목재 층(평면으로 보이는 반복 줄 삭제)
  for s in (-1,1):
   for lev,mat,r in [(2,'seam',.014),(3,'wood',.022),(4,'gold' if self.special else 'pale',.024),(5,'wood',.045)]:
    pts=[]
    for q in Q:
     x,y,z=self.hull_cross(q,lev);pts.append((x,y+(.03 if lev==5 else 0),s*z))
    self.path(pts,r*self.B,mat,6)
   for q in np.linspace(-.86,.82,27):
    a=self.hull_cross(q,2);b=self.hull_cross(q,5)
    self.beam([a[0],a[1],s*a[2]*1.025],[b[0],b[1],s*b[2]*1.03],self.B*.013,'darkwood',6)
   # 넓은 상단 이중 뱃전과 난간
   self.path([(self.hull_cross(q,5)[0],self.hull_cross(q,5)[1]+self.B*.045,s*self.hull_cross(q,5)[2]) for q in Q],self.B*.025,'pale')
  # 강하게 올라간 선수 용골과 앵커
  self.beam([self.L*.44,-self.B*.2,0],[self.L*.51,self.deck_y+self.B*.30,0],self.B*.075,'wood',10)
  self.beam([-self.L*.47,-self.B*.25,0],[-self.L*.49,self.deck_y+.16*self.B,0],self.B*.07,'wood',10)
  if self.form not in ('reed','low','turtle','outrigger'):
   self.beam([self.L*.41,self.deck_y+self.B*.12,0],[self.L*.60,self.deck_y+self.B*.2,0],self.B*.04,'wood',10)
  # 갑판 상면 실제 나무 표면. 측면에서 외판과 구분
  for k in range(N):
   a=Q[k];b=Q[k+1];wa=self.B*.49*self.width(a);wb=self.B*.49*self.width(b)
   y=self.deck_y+self.B*.006
   col='decklight' if k%6 in (0,1) else 'deck'
   self.panel([[a*self.L*.48,y,-wa],[b*self.L*.48,y,-wb],[b*self.L*.48,y,wb],[a*self.L*.48,y,wa]],col)
  # 가로 갑판 쪽나무·못(조밀하지만 시각적으로 과하지 않게)
  for s in (-1,1):
   for q in np.linspace(-.76,.72,20):
    z=s*self.B*.41*self.width(q)
    self.beam([q*self.L*.48,self.deck_y+.02*self.B,0],[q*self.L*.48,self.deck_y+.02*self.B,z],self.B*.007,'seam',5)
  # [후보 갑판] 길이 방향 판재 이음, 기존 가로 이음과 구별되는 엇갈린 짧은 접합.
  if self.refit and self.form not in ('reed','turtle'):
   lanes=3 if self.mobile else 5
   for lane in range(-lanes,lanes+1):
    if lane==0:continue
    z=self.B*.39*lane/(lanes+1)
    for q0,q1 in ((-.76,-.23),(-.22,.31),(.32,.75)):
     points=[]
     for q in np.linspace(q0,q1,8 if self.mobile else 12):
      if abs(z)<self.B*.44*self.width(float(q)):
       points.append([q*self.L*.48,self.deck_y+self.B*.009,z])
     if len(points)>1:self.path(points,self.B*.0017,'seam',4)
  # 바깥 선체 가로 포인트 금장
  if self.faction in ('europe','lost','new_world'):
   for s in (-1,1):
    pts=[]
    for q in Q:
     x,y,z=self.hull_cross(q,4);pts.append([x,y-s*.005,s*(z+.02*self.B)])
    self.path(pts,self.B*.017,'gold' if self.faction=='lost' else 'bronze')
  if self.form=='reed':self.reed_hull()
  if self.refit and self.refit[1]>0:
   stage=self.refit[1]; B=self.B
   # 소형 노선·갈대배는 기존 선형을 살린 결구 보강.
   if self.form in ('reed','outrigger','low') or stage==1:
    for side in (-1,1):
     for lev in (2,3):
      offset=.005 if self.id=='kobaya' else .015
      gain=(.002*stage+(.002 if stage==3 else 0)) if self.id=='kobaya' else (.004*stage+(.005 if stage==3 else 0))
      self.path([[self.hull_cross(q,lev)[0],self.hull_cross(q,lev)[1],side*(self.hull_cross(q,lev)[2]+B*offset)] for q in Q],B*(.019+gain*self.shape_strength),'rope' if self.form=='reed' else 'darkwood',8)
   else:
    # 곡면 외판: 구리색 선저와 철판 중단부를 구분. 포문은 덮지 않는다.
    self.role='armor'
    steps=12 if self.mobile else 18
    for side in (-1,1):
     for lev in range(0 if stage==2 else 1,3):
      for k in range(steps):
       qa=-.90+1.80*k/steps;qb=-.90+1.80*(k+1)/steps
       corners=[]
       for q,i in ((qa,lev),(qb,lev),(qb,lev+1),(qa,lev+1)):
        x,y,z=self.hull_cross(q,i)
        corners.append([x,y,side*(z+B*.012)])
       mat=('bronze' if (k+lev)%4 else 'olive') if stage==2 else ('iron' if (k+lev)%3 else 'black')
       # 기존 곡면 외판에 실제 두께와 닫힌 측면을 준다. 포문 위치는 보존.
       inner=[[x,y,z-side*B*.010] for x,y,z in corners]
       relief=(.006 if stage==2 else .009) if self.id in ('panokseon','sekibune','javanese_jong') else (.008 if stage==2 else .019)
       outer=[[x,y,z+side*B*relief*self.shape_strength] for x,y,z in corners]
       faces=[(0,2,1),(0,3,2),(4,5,6),(4,6,7)]
       for edge in range(4):
        nxt=(edge+1)%4;faces.extend(((edge,nxt,nxt+4),(edge,nxt+4,edge+4)))
       if side<0:faces=[(a,c,b) for a,b,c in faces]
       if refined:
        # 얇은 장갑판이 선체의 실제 곡률을 따라가도록 외판 내부를 세분한다.
        # 좁은 이음 간격과 닫힌 두께를 유지하며 포문 위치는 변경하지 않는다.
        nu,nv=(2,2) if self.mobile else (4,3)
        gap=(qb-qa)*.012
        grid=[]
        for u in np.linspace(qa+gap,qb-gap,nu+1):
         for t in np.linspace(lev+.012,lev+1-.012,nv+1):
          x,y,z=self.hull_cross(float(u),float(t));grid.append([x,y,side*z])
        m=len(grid)
        inner=[[x,y,z+side*B*.002] for x,y,z in grid]
        outer=[[x,y,z+side*B*(.018 if stage==2 else .027)*self.shape_strength] for x,y,z in grid]
        faces=[]
        for u in range(nu):
         for v in range(nv):
          a=u*(nv+1)+v;b=a+nv+1
          faces.extend(((a,b+1,b),(a,a+1,b+1),(a+m,b+m,b+1+m),(a+m,b+1+m,a+1+m)))
        boundary=[u*(nv+1) for u in range(nu+1)]+[nu*(nv+1)+v for v in range(1,nv+1)]+[u*(nv+1)+nv for u in range(nu-1,-1,-1)]+list(range(nv-1,0,-1))
        for a,b in zip(boundary,boundary[1:]+boundary[:1]):
         faces.extend(((a,b,b+m),(a,b+m,a+m)))
        if side<0:faces=[(a,c,b) for a,b,c in faces]
       self.add(inner+outer,faces,mat)
       if stage==3 and (not self.mobile or k%2==0):
        # 고정못은 장갑판 외측 중앙에 배치해 판 내부로 묻히지 않게 한다.
        if refined:
         x,y,z=self.hull_cross((qa+qb)/2,lev+.5);z=side*(z+B*.027*self.shape_strength)
        else:
         x,y,z=np.mean(outer,axis=0)
        self.sphere([x,y,z+side*B*.005],[B*.010,B*.010,B*.007],'gold' if self.faction=='lost' else 'bronze',0)
    self.role='hull'
 def reed_hull(self):
  for n in range(15):
   z=(n-7)*self.B*.065
   amp=(1-abs(z)/(self.B*.6))
   self.path([(q*self.L*.44,self.deck_y-.07*self.B-(1-q*q)*.16*self.B,z*amp) for q in np.linspace(-1,1,20)],self.B*.035,'reed2' if n%3 else 'reed',7)
  for tip in (-1,1):
   self.path([(tip*self.L*(.32+k*.02),self.deck_y+self.B*(.06+.03*k*k),0) for k in range(9)],self.B*.05,'reed2',9)
   if self.refit:
    # 기존 갈대 선수/선미 결속부에 섬유 감김만 추가한다. 금속/목재 대용 재질 없음.
    for k in (2,4,6):
     xx=tip*self.L*(.32+k*.02);yy=self.deck_y+self.B*(.06+.03*k*k)
     relief=self.relief_strength
     self.path([[xx,yy+self.B*(.05+.001*relief)*math.cos(t),self.B*(.05+.001*relief)*math.sin(t)] for t in np.linspace(0,math.tau,9 if self.mobile else 13)],self.B*.004*relief,'rope',5)
 def railings(self):
  if self.form in ('reed','turtle'):return
  for side in (-1,1):
   loc=np.linspace(-.86,.87,22)
   for q in loc:
    x,y,z=self.hull_cross(q,5)
    top=y+self.B*(.17 if self.form in ('war','flat','battleship') else .12)
    self.beam([x,y,side*z],[x,top,side*z],self.B*.016,'wood',6)
   for lift in (.09,.17 if self.form in ('war','flat','battleship') else .12):
    self.path([[self.hull_cross(q,5)[0],self.hull_cross(q,5)[1]+lift*self.B,side*self.hull_cross(q,5)[2]] for q in loc],self.B*.019,'wood',6)
 def gundeck(self):
  if self.form in ('reed','outrigger','slim','low') and self.id not in ('caravel','bermuda_sloop','atlantic_brigantine'):return
  counts={ 'ship_of_line':10,'galleon':9,'manila_galleon':7,'flying_dutchman':7,
   'atlantis_carrier':9,'astheria_flagship':9,'panokseon':6,'geobukseon':5,'chola_warship':5,'treasure_ship':2}
  n=counts.get(self.id,4 if self.form in ('deep','cargo','war') else 2)
  tiers=3 if self.id=='ship_of_line' else 2 if self.id in ('galleon','flying_dutchman','manila_galleon') else 1
  for side in (-1,1):
   for level in range(tiers):
    for q in np.linspace(-.70,.68,n):
     x,y,z=self.hull_cross(float(q),4)
     y=self.deck_y-self.B*(.13+level*.095)
     z=side*self.B*.51*self.width(float(q))*.99
     width=self.B*.060
     self.box(x,y,z+side*self.B*.016,width*1.1,width*.75,self.B*.035,'black')
     for dy in (-width*.43,width*.43):
      self.box(x,y+dy,z+side*self.B*.030,width*1.25,self.B*.010,self.B*.031,'bronze')
     cannon=self.refit[0] if self.refit else 'basic'
     if cannon=='basic':
      self.beam([x,y,z+side*.015*self.B],[x,y,z+side*.067*self.B],self.B*.014,'iron',8)
     else:
      # 기존 포문 중심과 개수는 그대로 두고 게임용 실루엣만 차별화한다.
      length,radius,tip,metal={
       'culverin':(.115,.016,.011,'iron'),
       'demi':(.081,.022,.017,'iron'),
       'carronade':(.051,.027,.024,'black'),
       'steam_gun':(.090,.020,.016,'bronze'),
      }[cannon]
      if self.id in ('panokseon','sekibune') and cannon=='culverin':length=.095
      if self.shape_strength<1.:
       length=.067+(length-.067)*self.shape_strength;radius=.014+(radius-.014)*self.shape_strength
      B=self.B; start=z+side*.015*B; end=z+side*length*B
      self.beam([x,y,start],[x,y,end],B*radius,metal,10,r2=B*tip)
      self.beam([x,y,end-side*B*.009],[x,y,end],B*(tip+.005),metal,10)
      if cannon=='culverin':
       self.beam([x,y,start+side*B*.014],[x,y,start+side*B*.026],B*.021,metal,8)
      elif cannon=='demi':
       self.box(x,y-B*.025,start,B*.065,B*.020,B*.045,'darkwood')
      elif cannon=='carronade':
       self.box(x,y-B*.029,start,B*.070,B*.018,B*.070,'darkwood')
      elif cannon=='steam_gun':
       for dx in (-B*.035,B*.035):
        self.beam([x+dx,y,start],[x+dx,y,end-side*B*.018],B*.012,'bronze',8)
 def superstructure(self):
  L,B,dy=self.L,self.B,self.deck_y
  if self.form in ('slim','reed','low','outrigger'):return
  height={'cargo':.26,'deep':.34,'tall':.55,'battleship':.46,'war':.18,'flat':.21,'turtle':.14}.get(self.form,.22)*B
  if self.faction in ('middle_east','africa') and self.form in ('cargo','deep','tall') and self.id not in ('nile_papyrus',):
   # 중동·동아프리카 전통 다우선에는 유럽식 2층 선미 성채 대신 개방형 조타 정자
   aft=-L*.32
   self.box(aft,dy+B*.095,0,L*.25,B*.14,B*.56,'decklight')
   for xx in (aft-L*.105,aft+L*.105):
    for side in (-1,1):
     self.beam([xx,dy+B*.12,side*B*.25],[xx,dy+B*.47,side*B*.25],B*.025,'wood',9)
   self.box(aft,dy+B*.50,0,L*.30,B*.035,B*.63,'darkwood')
   for side in (-1,1):
    canopy_rise=.61 if not self.refit else (.63 if self.faction=='middle_east' else .59)
    canopy_trim='gold' if not self.refit else ('bronze' if self.faction=='middle_east' else 'wood')
    self.path([[aft-L*.15,dy+B*.51,side*B*.31],[aft,dy+B*canopy_rise,side*B*.32],[aft+L*.15,dy+B*.51,side*B*.31]],B*.018,canopy_trim,8)
   for q in np.linspace(-.8,.8,5):
    x=aft+q*L*.135
    self.beam([x,dy+B*.48,-B*.32],[x,dy+B*.48,B*.32],B*.017,'pale',7)
   return
  if self.form=='turtle':
   # 거북선 특유 철갑 등껍질, 금속 지붕과 비늘, 용두
   X=np.linspace(-.39*L,.35*L,23);Z=np.linspace(-B*.40,B*.40,17);v=[];f=[]
   for xx in X:
    for zz in Z:
     y=dy+B*.065+B*.27*(1-(zz/(.49*B))**2)**.70
     v.append([xx,y,zz])
   for ix in range(len(X)-1):
    for iz in range(len(Z)-1):
     a=ix*len(Z)+iz;b=a+len(Z);f.extend([(a,a+1,b),(a+1,b+1,b)])
   self.add(v,f,'olive')
   # 육각 철갑을 포개놓은 등판 비늘; 중앙 융기 곡률에 따라 각 타일을 직접 배치
   for xx in np.linspace(-.36*L,.31*L,16):
    for zz in np.linspace(-B*.31,B*.31,9):
     rr=zz/(.49*B);yy=dy+B*.082+B*.27*(1-rr*rr)**.70
     material='olive' if (int((xx+L)*20/L)+int((zz+B)*10/B))%4 else 'bronze'
     if self.refit:
      # 기존 등판의 곡면과 타일 영역을 보존. 날카로운 수직 모서리 대신 낮은 경사 이음.
      # 역사적 철갑 여부를 새롭게 단정하지 않는다.
      outline=[(-.48,-.5),(.48,-.5),(.5,0),(.38,.5),(-.38,.5),(-.5,0)]
      tile=[]
      # 외형 경계 탈락 시 기존 등판의 높이와 비늘 수는 유지하고 이음부 돌출만 낮춘다.
      relief=self.relief_strength
      for inset,lift in ((1.,.067), (1.,.067+.006*relief), (.86,.067+.013*relief)):
       for u,w in outline:
        px=xx+inset*u*L*.038;pz=zz+inset*w*B*.064
        py=dy+B*lift+B*.27*(1-(pz/(.49*B))**2)**.70
        tile.append([px,py,pz])
      faces=[]
      for i in range(1,5):faces.extend(((0,i,i+1),(12,i+13,i+12)))
      for base in (0,6):
       for i in range(6):
        j=(i+1)%6;faces.extend(((base+i,base+i+6,base+j+6),(base+i,base+j+6,base+j)))
      self.add(tile,faces,material)
     else:self.box(xx,yy,zz,L*.038,B*.012,B*.064,material)
   self.path([[xx,dy+B*.37,0] for xx in np.linspace(-.37*L,.33*L,26)],B*.023,'gold',7)
   for xx in X[::2]:
    for zz in Z[2:-2:2]:
     yy=dy+B*.09+B*.27*(1-(zz/(.49*B))**2)**.70
     self.beam([xx,yy,zz],[xx,yy+B*.045,zz],B*.012,'iron',6)
   if self.refit:
    # 용두의 승인 목·뿔 외곽은 그대로 두고 머리 내부 곡면만 조각한다.
    self.beam([L*.39,dy+B*.24,0],[L*.52,dy+B*.29,0],B*.095,'red',12)
    head=trimesh.creation.icosphere(subdivisions=2,radius=1.)
    v=head.vertices.copy();x=v[:,0].copy();h=v[:,1].copy()
    s=self.shape_strength
    v[:,0]=L*.52+B*.11*x
    v[:,1]=dy+B*(.31+.075*h*(1.-.08*s*np.maximum(x,0)))
    v[:,2]*=B*.10*(1.-.12*s*np.maximum(x,0))
    self.add(v,head.faces,'gold')
    # 기존 용두 표면에 밀착한 얕은 입선 및 눈. 추가 주둥이 덩어리로 외곽을 늘리지 않는다.
    for side in (-1,1):
     mouth=[]
     for u in np.linspace(.12,.78,7):
      h=-.26+.06*u
      z=math.sqrt(max(0.,1.-u*u-h*h))*.10*(1.-.12*s*u)
      mouth.append([L*.52+B*.11*u,dy+B*(.31+.075*h*(1.-.08*s*u)),side*B*z])
     self.path(mouth,B*.0035,'darkwood',5)
     self.beam([L*.49,dy+B*.35,side*B*.07],[L*.47,dy+B*.47,side*B*.08],B*.025,'gold')
     self.sphere([L*.55,dy+B*.32,side*B*.06],[B*.02,B*.02,B*.025],'black',1)
   else:
    self.beam([L*.39,dy+B*.24,0],[L*.52,dy+B*.29,0],B*.095,'red',12)
    self.sphere([L*.52,dy+B*.31,0],[B*.11,B*.075,B*.10],'gold',2)
    for side in (-1,1):
     self.beam([L*.49,dy+B*.35,side*B*.07],[L*.47,dy+B*.47,side*B*.08],B*.025,'gold')
    for s in (-1,1):self.sphere([L*.55,dy+B*.32,s*B*.06],[B*.02,B*.02,B*.025],'black',1)
   return
  # 동아시아 전선은 격자형 이중 선루, 유럽은 폭넓은 선미 성채
  sx=-L*.32;sz=B*.36
  self.box(sx,dy+height*.45,0,L*.25,height,B*.68,'hull2')
  # 선미 선실 바깥을 좁히는 사선 페인트 판재와 갑판 발코니
  self.box(sx,dy+height*.91,0,L*.29,B*.055,B*.76,'decklight')
  for side in (-1,1):
   self.path([[-L*.45,dy+height*.98,side*B*.40],[-L*.42,dy+height*1.11,side*B*.40],[-L*.19,dy+height*1.11,side*B*.40],[-L*.18,dy+height*.98,side*B*.40]],B*.017,'gold',7)
   for n in range(7):
    px=-L*.43+n*L*.038
    self.beam([px,dy+height*.95,side*B*.39],[px,dy+height*1.10,side*B*.39],B*.014,'wood',6)
  self.box(sx,dy+height*1.12,0,L*.28,B*.035,B*.78,'darkwood')
  for side in (-1,1):
   for level in range(2 if height>B*.33 else 1):
    yy=dy+height*(.20+level*.43)
    for i in range(5):
     xx=-L*.42+i*L*.05
     # 기존 선미 창틀의 좌표와 개수는 유지. 문화권별 창 비례·금속/목조 창살 구분.
     win_w,win_h,trim=(1.,1.,'gold') if not self.refit else {
      'europe':(.92,1.12,'gold'),'east_asia':(1.12,.82,'wood'),
      'new_world':(1.,.90,'bronze'),'middle_east':(.84,1.12,'pale'),
      'southeast_asia':(1.08,.88,'wood'),'africa':(.90,.92,'wood'),
      'lost':(.86,1.10,'gold'),
     }[self.faction]
     if self.refit and self.e['stage']<=2:trim='wood'
     self.box(xx,yy,side*B*.348,L*.028*win_w,B*.095*win_h,B*.014,'darkwood')
     self.box(xx,yy,side*B*.367,L*.019*win_w,B*.065*win_h,B*.016,'window' if self.faction!='lost' else 'turquoise')
     self.beam([xx,yy-B*.05*win_h,side*B*.381],[xx,yy+B*.05*win_h,side*B*.381],B*.012,trim,6)
  for side in (-1,1):
   self.path([[(-.48+i*.012)*L,dy+height+B*.045,side*B*.39] for i in range(18)],B*.018,'gold',7)
  if self.form in ('tall','battleship'):
   # 선수루
   self.box(L*.33,dy+height*.39,0,L*.20,height*.65,B*.48,'hull2')
   self.box(L*.33,dy+height*.72,0,L*.22,B*.05,B*.53,'deck')
  if self.form=='flat':
   # 판옥선: 2층 화포갑판과 판자 방호벽
   self.box(0,dy+B*.24,0,L*.55,B*.055,B*.74,'decklight')
   for side in (-1,1):
    for q in np.linspace(-.31,.29,15):
     self.box(q*L,dy+B*.35,side*B*.38,L*.018,B*.18,B*.035,'wood')
 def fittings(self):
  L,B,d=self.L,self.B,self.deck_y
  # 화물 선창과 테두리
  # 기존 해치의 길이·폭·격자 간격만 선형에 맞춰 가공한다.
  hatch_scale=(1.,1.) if not self.refit else {
   'cargo':(1.20,1.12),'deep':(1.12,1.06),'tall':(1.08,1.06),
   'battleship':(.86,.82),'war':(.82,.82),'flat':(.84,.86),
   'turtle':(.78,.80),'slim':(.80,.78),'low':(.74,.70),
   'outrigger':(.70,.65),'reed':(.65,.62),
  }[self.form]
  hl,hw=hatch_scale
  for q in (-.05,.16):
   self.box(q*L,d+B*.015,0,L*.095*hl,B*.04,B*.44*hw,'darkwood')
   self.box(q*L,d+B*.043,0,L*.077*hl,B*.022,B*.37*hw,'wood')
   for k in range(5):
    xx=q*L+(-L*.032+k*L*.016)*hl if self.refit else q*L-L*.032+k*L*.016
    self.box(xx,d+B*.06,0,L*.006*hl,B*.012,B*.34*hw,'seam')
  # [갑판 직접 제작] 볼라드와 선박용 로프 감개, 래쉬드 화물 받침.
  # 갑판 위에서 보이는 실제 입체 장비이며 전투/화물 수치는 건드리지 않는다.
  if self.form not in ('reed','low','outrigger'):
   for q in (-.35,.34):
    for side in (-1,1):
     zz=side*B*.32*self.width(float(q)*2)
     xx=q*L
     self.beam([xx,d,zz],[xx,d+B*.11,zz],B*.028,'darkwood',8)
     self.beam([xx-B*.07,d+B*.11,zz],[xx+B*.07,d+B*.11,zz],B*.023,'wood',8)
   for xx in (-L*.075,L*.17):
    for side in (-1,1):
     zz=side*B*.22
     for rr in (B*.12,B*.10,B*.075):
      pts=[[xx+rr*math.cos(t),d+B*.063+B*.005*math.sin(t*3),zz+rr*math.sin(t)] for t in np.linspace(0,math.tau,25)]
      self.path(pts,B*.010,'rope',6)
     if self.refit and not self.mobile:
      # 실제 감개 위의 두 결속 매듭. 먼 거리 모델에는 미세 형상을 추가하지 않는다.
      for sign in (-1,1):
       self.path([[xx+B*.083, d+B*.065, zz+sign*B*.035],[xx+B*.035,d+B*.080,zz+sign*B*.095],[xx-B*.045,d+B*.067,zz+sign*B*.08]],B*.008,'rope',5)
  # 도르래식 닻 권양기 캡스턴
  # 기존 권양기는 원양선과 연안선의 작업 공간에 맞춰 비율만 변경.
  hoist=1. if not self.refit else (1.12 if self.form in ('cargo','deep','tall','battleship') else .72 if self.form in ('reed','low','outrigger','slim') else .92)
  x=L*.26;self.beam([x,d,0],[x,d+B*.25*hoist,0],B*.072*hoist,'darkwood',12)
  for a in range(6):
   th=a*math.tau/6
   self.beam([x,d+B*.20*hoist,0],[x+B*.23*hoist*math.cos(th),d+B*.20*hoist,B*.23*hoist*math.sin(th)],B*.027*hoist,'wood')
  # 닻 고리/사슬
  for side in (-1,1):
   x=L*.36;z=side*B*.39
   self.beam([x,d+B*.02,z],[x+L*.04,d-B*.22,z+side*B*.04],B*.022,'iron',8)
   self.beam([x+L*.025,d-B*.21,z+side*B*.04],[x+L*.08,d-B*.23,z+side*B*.07],B*.05,'iron',8)
  # 배꼬리 랜턴과 깃발은 시대별 색 다르게
  for side in (-1,1):
   if self.form in ('turtle','low','outrigger','reed') and self.faction!='lost':continue
   x=-L*.44;z=side*B*.33
   self.beam([x,d+B*.08,z],[x,d+B*.56,z],B*.019,'iron')
   lantern=(.075,.105,.075) if not self.refit else {
    'europe':(.065,.115,.065),'east_asia':(.090,.082,.075),
    'new_world':(.063,.090,.063),'middle_east':(.055,.115,.055),
    'southeast_asia':(.070,.085,.070),'africa':(.065,.090,.065),
    'lost':(.070,.115,.070),
   }[self.faction]
   self.sphere([x,d+B*.49,z],[B*v for v in lantern],'window' if self.id!='flying_dutchman' else 'ghost',2)
   self.beam([x,d+B*.59,z],[x,d+B*.64,z],B*.026,'bronze' if self.refit and self.e['stage']<=2 else 'gold')
   if self.refit and self.id not in ('mist_seeker','atlantis_carrier'):
    # 기존 등불 유리의 형태를 따라 보호틀과 상단 마감만 가공. 소형선은 목재, 대형선은 청동.
    trim='wood' if self.e['stage']<=2 else 'bronze'
    for a in range(3 if self.mobile else 5):
     th=a*math.tau/(3 if self.mobile else 5)
     xx=x+B*lantern[0]*math.cos(th);zz=z+B*lantern[2]*math.sin(th)
     self.path([[x,d+B*(.49-lantern[1]),z],[xx,d+B*.49,zz],[x,d+B*(.49+lantern[1]),z]],B*.006,trim,5)
   if self.refit and self.id=='mist_seeker':
    # 안개 해도 탐사선: 기존 랜턴의 세로 보호틀과 후방 가로 차양.
    for a in range(4):
     th=a*math.tau/4;xx=x+B*.09*math.cos(th);zz=z+B*.09*math.sin(th)
     self.beam([xx,d+B*.39,zz],[xx,d+B*.59,zz],B*.012,'bronze',6)
    self.path([[x-B*.105,d+B*.59,z],[x,d+B*.67,z],[x+B*.105,d+B*.59,z]],B*.017,'darkwood',7)
   elif self.refit and self.id=='atlantis_carrier':
    # 아틀란티스 기함: 기존 후미 랜턴을 감싸는 청록 수정과 금속 지지대.
    for a in range(4):
     th=a*math.tau/4;xx=x+B*.11*math.cos(th);zz=z+B*.11*math.sin(th)
     self.path([[xx,d+B*.36,zz],[xx,d+B*.50,zz],[x,d+B*.64,z]],B*.017,'gold',7)
    self.sphere([x,d+B*.49,z],[B*.078,B*.105,B*.078],'turquoise',1 if self.mobile else 2)
  # 선수상: 끝에 오목 곡선 + 머리 장식
  if self.form not in ('reed','low','turtle','outrigger'):
   if self.refit:
    # 기존 선수상의 곡선과 머리 비율만 가공하고 소형선의 과한 금장을 줄인다.
    rise,head,trim={
     'europe':(.075,(.065,.090,.045),'gold'),
     'east_asia':(.090,(.085,.050,.055),'red'),
     'new_world':(.045,(.080,.045,.045),'bronze'),
     'middle_east':(.110,(.045,.075,.045),'pale'),
     'southeast_asia':(.065,(.075,.040,.060),'wood'),
     'africa':(.095,(.045,.060,.045),'wood'),
     'lost':(.085,(.055,.085,.055),'gold'),
    }[self.faction]
    if self.e['stage']==1:trim='wood'
    self.path([[L*(.41+i*.015),d+B*(.12+rise*i/7),0] for i in range(8)],B*.032,trim,8)
    self.sphere([L*.515,d+B*(.12+rise),0],[B*v for v in head],trim,2)
    # 기존 선수상과 동일 역할·위치에서 선박별 고유 형태를 가공한다.
    if self.id=='mist_seeker':
     # 둥근 탐사 렌즈와 청동 보호테: 판정이나 광원 추가 없이 외형만.
     xx=L*.50;yy=d+B*.24
     self.path([[xx,yy+B*.10*math.sin(t),B*.10*math.cos(t)] for t in np.linspace(0,math.tau,13 if self.mobile else 21)],B*.014,'bronze',7)
     self.sphere([xx,yy,0],[B*.034,B*.075,B*.075],'ghost',1 if self.mobile else 2)
    elif self.id=='lemuria_scout':
     # 바람을 읽는 쌍날개형 선수 장식. 방향타/돛 판정에는 영향 없음.
     for side in (-1,1):
      self.path([[L*.46,d+B*.18,0],[L*.49,d+B*.29,side*B*.085],[L*.515,d+B*.35,side*B*.14]],B*.024,'gold',8)
      self.path([[L*.47,d+B*.20,side*B*.035],[L*.50,d+B*.26,side*B*.09],[L*.515,d+B*.29,side*B*.14]],B*.014,'turquoise',6)
    elif self.id=='atlantis_carrier':
     # 고대 해양 문명의 삼지형 선수상: 기존 중심부와 금장 측면 지지대.
     for side in (-1,1):
      self.path([[L*.46,d+B*.17,0],[L*.49,d+B*.22,side*B*.085],[L*.515,d+B*.34,side*B*.10]],B*.023,'gold',8)
      self.sphere([L*.515,d+B*.34,side*B*.10],[B*.028,B*.047,B*.026],'turquoise',1)
     self.beam([L*.50,d+B*.22,0],[L*.515,d+B*.39,0],B*.028,'lightgold',8,r2=B*.017)
   else:
    self.path([[L*(.41+i*.015),d+B*(.12+.06*i/5),0] for i in range(8)],B*.032,'gold',8)
    self.sphere([L*.51,d+B*.22,0],[B*.07,B*.065,B*.07],'gold',2)
 def portholes(self):
  # 고급 창문과 명판/페인트 띠
  if self.id in ('flying_dutchman','atlantis_carrier','astheria_flagship','galleon','ship_of_line','carrack','manila_galleon'):
   for side in (-1,1):
    for q in np.linspace(-.44,.32,8):
     x,y,z=self.hull_cross(float(q),4);z=side*z*1.02
     self.sphere([x,y-self.B*.10,z],[self.B*.055,self.B*.055,self.B*.012],'gold' if self.id!='flying_dutchman' else 'silver',1)
 def oars(self):
  if self.rigtype!='oar' and self.form!='outrigger' and self.id not in ('chola_warship','prau'):return
  n=8 if self.id in ('sekibune','geobukseon') else 7 if self.id=='panokseon' else 6 if self.id!='nile_papyrus' else 4
  for s in (-1,1):
   for q in np.linspace(-.73,.72,n):
    x=q*self.L*.43;y=self.deck_y-self.B*.04;z=s*self.B*.46*self.width(float(q))
    # 노의 원래 회전축·개수·끝점은 유지하고 날 폭·두께·손잡이 비율만 변경.
    shaft,blade_l,blade_t,blade_w=(.017,.045,.025,.14)
    if self.refit:
     if self.form in ('reed','outrigger'):shaft,blade_l,blade_t,blade_w=.016,.050,.021,.135
     elif self.id in ('geobukseon','panokseon','sekibune','kobaya'):shaft,blade_l,blade_t,blade_w=.017,.045,.025,.14
     elif self.form in ('war','flat','turtle'):shaft,blade_l,blade_t,blade_w=.018,.0475,.0245,.145
     else:shaft,blade_l,blade_t,blade_w=.0165,.0425,.0225,.13
    self.beam([x,y,z],[x-self.L*.018,y-self.B*.29,z+s*self.B*.49],self.B*shaft,'wood')
    endz=z+s*self.B*.49
    if self.refit and self.id in ('geobukseon','panokseon','sekibune','kobaya') and not (self.id=='geobukseon' and 'SILHOUETTE_CHANGED' in self.repair_causes):
     # 승인 노의 길이·폭·두께 범위 안에서 날 끝을 좁히고 가장자리를 낮춘다.
     center=np.array([x-self.L*.018,y-self.B*.29,endz+self.B*.025*s])
     half=np.array([self.L*blade_l,self.B*blade_t,self.B*blade_w])*.5
     v=[]
     profile=((-1.,.60,.70),(-.32,1.,1.),(.48,.91,.80),(1.,.55,.40)) if self.id=='geobukseon' else ((-1.,.72,.76),(-.40,1.,1.),(.48,.96,.83),(1.,.73,.60))
     if self.id=='sekibune':profile=((-1.,.68,.76),(-.40,1.,1.),(.48,.90,.80),(1.,.62,.58))
     if self.id=='kobaya':profile=((-1.,.74,.72),(-.40,1.,1.),(.48,.92,.84),(1.,.65,.54))
     for z0,w0,h0 in profile:
      for u,h in ((-1,-1),(1,-1),(1,1),(-1,1)):
       v.append(center+half*np.array([u*w0,h*h0,s*z0]))
     last=4*(len(profile)-1)
     f=[(0,3,2),(0,2,1),(last,last+1,last+2),(last,last+2,last+3)]
     for j in range(len(profile)-1):
      for i in range(4):
       a=4*j+i;b=4*j+(i+1)%4
       f.extend(((a,b,b+4),(a,b+4,a+4)))
     if s<0:f=[(a,c,b) for a,b,c in f]
     self.add(v,f,'darkwood')
    else:self.box(x-self.L*.018,y-self.B*.29,endz+self.B*.025*s,self.L*blade_l,self.B*blade_t,self.B*blade_w,'darkwood')
  if self.form=='outrigger':
   for s in (-1,1):
    z=s*self.B*.92
    self.beam([-self.L*.42,-self.B*.18,z],[self.L*.38,-self.B*.18,z],self.B*.078,'wood',12)
    for q in (-.24,.05,.30):
     self.beam([q*self.L,self.deck_y-.02*self.B,s*self.B*.37],[q*self.L,-self.B*.18,z],self.B*.04,'pale')
 def flags(self):
  # 역사지리별 식별 가능한 실크 표식
  L,B,D=self.L,self.B,self.deck_y
  y=D+self.H*.79
  x=-L*.47
  self.beam([x,D+B*.12,0],[x,y,0],B*.018,'wood',8)
  col={'europe':'red','east_asia':'red','new_world':'blue','middle_east':'olive','southeast_asia':'vermillion','africa':'pale','lost':'turquoise'}.get(self.faction,'red')
  if self.id=='flying_dutchman':col='ghost'
  self.panel([[x,y,0],[x+L*.096,y-B*.045,0],[x+L*.018,y-B*.10,0],[x,y-B*.09,0]],col)
  self.beam([x,y,0],[x+L*.10,y-B*.043,0],B*.008,'gold')
 def mast(self,x, top):
  # 돛대: 대형 횡범선만 망루/줄사다리 사용. 연안선·정크·다우에 유럽식 망루를 복제하지 않는다.
  B,D=self.B,self.deck_y
  base=[x,D-B*.015,0];end=[x-B*.025,D+top,0]
  heavy=self.form in ('deep','cargo','tall','battleship') and self.faction in ('europe','new_world','lost')
  # 기존 돛대의 중심선·돛 연결 좌표는 고정하고 굵기·끝단·결속 재질을 범장별로 구분.
  root,tip,band,bandmat=(.067,.025,.061,'bronze') if heavy else (.043,.017,.050,'bronze')
  if self.refit:
   if self.rigtype=='junk':root,tip,band,bandmat=.052,.022,.055,'rope'
   elif self.rigtype in ('lateen','crab'):root,tip,band,bandmat=.038,.015,.043,'rope'
   elif self.rigtype=='gaff':root,tip,band,bandmat=.046,.018,.050,'iron'
   elif self.rigtype=='oar':root,tip,band,bandmat=.036,.014,.040,'rope'
   elif heavy:root,tip,band,bandmat=.070,.023,.073,'iron' if self.form=='battleship' else 'bronze'
  self.beam(base,end,B*root,'darkwood',12,r2=B*tip)
  for h in (.26,.55,.82):
   pos=[x-B*.025*h,D+top*h,0]
   self.beam([pos[0]-B*.014,pos[1],0],[pos[0]+B*.014,pos[1],0],B*band,bandmat,10)
  if heavy:
   # 까마귀 둥지와 선측 슈라우드: 2~4돛대 원양 범선의 입체 장비.
   y=D+top*.63
   # 기존 감시 망루 크기만 전열함·대형 원양선·화물선에 맞춰 가공.
   lookout=1. if not self.refit else (1.06 if self.form=='battleship' else 1.025 if self.form=='tall' else .93)
   self.box(x,y,0,B*.36*lookout,B*.045,B*.44*lookout,'darkwood')
   for side in (-1,1):
    for xx in (x-B*.17*lookout,x+B*.17*lookout):
     self.beam([xx,y,side*B*.21*lookout],[xx,y+B*.17,side*B*.21*lookout],B*.023,'wood')
   for side in (-1,1):
    anchors=[]
    for ax in (-1,1):
     q=(x+ax*self.L*.095)*2/self.L
     anchor=np.array([x+ax*self.L*.095,D-B*.01,side*self.B*.43*self.width(float(q))])
     anchors.append(anchor)
     self.beam([x-B*.017,D+top*.72,0],anchor,B*.007,'rope',6)
    crown=np.array([x-B*.017,D+top*.72,0.]);left,right=anchors
    # 모바일은 기존 줄사다리의 가로삭만 간격을 넓힌다. 양쪽 지지삭과 높이는 유지.
    for step in (range(2,11,2) if self.refit and self.mobile else range(2,11)):
     t=step/12
     a=left*(1-t)+crown*t;b=right*(1-t)+crown*t
     self.beam(a,b,B*.0048,'rig',5)
  else:
   # 지역 범선: 유럽식 감시 망루 대신 좌우 고정삭과 앞뒤 지지삭.
   for side in (-1,1):
    q=x*2/self.L;outer=side*self.B*.40*self.width(float(q))
    self.beam([x-B*.020,D+top*.86,0],[x-self.L*.07,D-B*.01,outer],B*.006,'rope',5)
   self.beam([x,D+top*.84,0],[min(self.L*.44,x+self.L*.18),D+B*.05,0],B*.006,'rig',5)
  # 도르래 블록은 원양선·연안선 모두 별도 구조로 사용.
  for ratio in (.48,.78):
   px=x-B*.025*ratio;yy=D+top*ratio
   for side in (-1,1):
    pulley=(.031,.058,.035) if not self.refit else ((.036,.070,.038) if heavy else (.024,.048,.029))
    self.sphere([px,yy,side*B*.070],[B*v for v in pulley],'darkwood',1)
 def square_sail(self,x,y_top,y_bottom,span,sailmat='sail',torn=False,accent=False):
  # 3D 볼록한 천: 격자 생성 대신 세로 패널과 자연스런 곡면 봉합
  NX,NY=(14,8) if self.mobile else (22,12);v=[];f=[]; L,B=self.L,self.B
  shrink=.18
  refined=bool(self.refit)
  soft_seams=bool(self.refit and self.id in ('galleon','panokseon','sekibune','kobaya'))
  for j in range(NY+1):
   vj=j/NY; yy=y_bottom+(y_top-y_bottom)*vj
   halfspan=span*.5*(1-shrink*(1-vj))
   for i in range(NX+1):
    u=i/NX;zz=(u*2-1)*halfspan
    yy2=yy-(1-vj)*B*.03*math.cos(math.pi*(u-.5)*2)
    xx=x+B*(.26*math.sin(math.pi*u)*math.sin(math.pi*vj)+.07*math.sin(u*math.pi*4+vj*6))* (1 if (int(x*10)%2) else -1)
    if refined:
     # 돛의 기존 상하단·가로폭은 보존. 바람받이 팽창과 가장자리 장력에 따른 주름.
     tension=math.sin(math.pi*u)*math.sin(math.pi*vj)
     edge=math.exp(-8*min(u,1-u))
     folds=.023*math.sin(10*math.pi*u+1.8*vj)+.011*math.sin(18*math.pi*u-2*vj)
     target=x+B*(.29*tension+folds*math.sin(math.pi*vj)*(.45+.55*edge))*(1 if (int(x*10)%2) else -1)
     # 기존 봉합 외곽과 활대 연결은 유지하며 내부 곡률만 변경.
     xx+=(target-xx)*self.shape_strength*tension
    if soft_seams:
     # 공용 곡면의 경계는 보존하고 내부의 잔주름만 줄인다.
     direction=1 if (int(x*10)%2) else -1
     xx-=B*.025*math.sin(u*math.pi*4+vj*6)*math.sin(math.pi*u)*math.sin(math.pi*vj)*direction*self.shape_strength
    if torn and vj<.25 and (i%5 in (0,1)):yy2+=(.25-vj)*B*.35
    v.append([xx,yy2,zz])
  for j in range(NY):
   for i in range(NX):
    a=j*(NX+1)+i;b=a+NX+1;f.extend(((a,b,a+1),(a+1,b,b+1)))
  self.add(v,f,sailmat,'sails')
  # 크고 둥근 통나무 야드, 강풍으로 부푼 조선식 범포면선
  self.beam([x,y_top,-span*.54],[x,y_top,span*.54],B*.026,'wood',10)
  self.beam([x,y_bottom,-span*.38],[x,y_bottom,span*.38],B*.012,'rope',6)
  # 실측 천 표면의 격자 정점에 봉합선을 직접 부착. 공중에 뜨던 직선 줄 제거.
  for i in ([3,6,9,12] if self.mobile else [3,6,9,12,15,18]):
   self.path([np.array(v[j*(NX+1)+i])+[B*(.0015 if soft_seams else .004),0,0] for j in range(1,NY)],B*(.0025 if soft_seams else .004),'sail2' if soft_seams else 'sailshade',4)
  # 폭풍 대비 리프 밧줄: 불필요한 원형 장식 대신 천의 곡면을 따라서 매듭 배치.
  for j in ((3,6) if self.mobile else (4,7)):
   self.path([np.array(v[j*(NX+1)+i])+[B*(.0025 if soft_seams else .007),0,0] for i in range(1,NX)],B*(.0035 if soft_seams else .006),'sail2' if soft_seams else 'sailshade',4)
   for i in ((3,6,9,12) if self.mobile else (4,8,12,16,20)):
    p=np.array(v[j*(NX+1)+i]);p[0]+=B*(.004 if soft_seams else .009)
    self.beam(p,p+[B*(.008 if soft_seams else .02),-B*(.044 if soft_seams else .07),0],B*(.003 if soft_seams else .0045),'rope',5)
  for s in (-1,1):
   self.beam([x,y_top,s*span*.54],[x,self.deck_y,s*min(self.B*.43,span*.52)],B*.006,'rope',5)
  if accent:
   # 미세한 천 중앙의 선명한 가문 문양(비보호 추상문양)
   self.sphere([x+B*.01,(y_top+y_bottom)*.5,0],[B*.018,(y_top-y_bottom)*.12,span*.105],'red' if self.faction=='europe' else 'gold',2)
 def triangular_sail(self,x,mheight,span,mat='sail',reverse=False,crab=False):
  # 세로 방향 삼각범: x-y 평면으로 부푼 실제 천
  B,D,L=self.B,self.deck_y,self.L; flip=-1 if reverse else 1
  if crab:
   points=[[x-L*.15,D+mheight*.77,0],[x+L*.24,D+mheight*.79,0],[x+L*.24,D+mheight*.22,0]]
  else:
   points=[[x-L*.22*flip,D+mheight*.70,0],[x+L*.14*flip,D+mheight*.97,0],[x+L*.17*flip,D+mheight*.20,0]]
  # barycentric finer triangular curved fabric
  N=12 if self.mobile else 19;v=[];idx={};f=[]
  for i in range(N+1):
   for j in range(N+1-i):
    a=i/N;b=j/N;c=1-a-b
    p=np.array(points[0])*c+np.array(points[1])*a+np.array(points[2])*b
    p[2]=B*(.30*math.sin(math.pi*a)*math.sin(math.pi*b)+.02*math.sin(i*.9+j*.5))
    if self.refit:
     # 삼각범·크랩클로의 세 꼭짓점과 외곽선을 보존하며 내부 장력만 개선한다.
     tension=27*a*b*c
     target=B*tension*(.25+.018*math.sin(8*math.pi*a+3*b)+.009*math.sin(14*math.pi*b))
     p[2]+=(target-p[2])*self.shape_strength*tension
    idx[(i,j)]=len(v);v.append(p)
  for i in range(N):
   for j in range(N-i):
    f.append((idx[(i,j)],idx[(i+1,j)],idx[(i,j+1)]))
    if j<N-i-1:f.append((idx[(i+1,j)],idx[(i+1,j+1)],idx[(i,j+1)]))
  self.add(v,f,mat,'sails')
  # V 프레임 선재, 깃발/겹돛
  for a,b in ((0,1),(0,2),(1,2)):
   self.beam(points[a],points[b],B*.023 if (a,b)==(0,1) else B*.010,'wood' if (a,b)==(0,1) else 'rope',8)
  # 보조삭구
  for pt in points:
   self.beam([x,D+B*.05,0],pt,B*.006,'rope',5)
  for k in range(1,7):
   if self.refit:
    # 삼각돛 봉합선은 천을 가로지르는 공중 직선이 아니라 실제 곡면 격자를 따른다.
    row=round(N*k/8);j=N-row
    self.path([np.array(v[idx[(i,j)]])+[0,0,B*.004] for i in range(row+1)],B*.004,'sailshade',4)
   else:
    t=k/8;a=np.array(points[0])*(1-t)+np.array(points[2])*t;b=np.array(points[1])*(1-t)+np.array(points[2])*t
    self.beam(a,b,B*.005,'sailshade',4)
 def gaff_sail(self,x,ht,span,mat='sail'):
  B,D=self.B,self.deck_y;P=[[x-span*.48,D+ht*.22,0],[x-span*.38,D+ht*.82,0],[x+span*.42,D+ht*.72,0],[x+span*.50,D+ht*.2,0]]
  NX,NY=(10,8) if self.mobile else (14,12);v=[];f=[]
  for j in range(NY+1):
   t=j/NY; a=np.array(P[0])*(1-t)+np.array(P[1])*t;b=np.array(P[3])*(1-t)+np.array(P[2])*t
   for i in range(NX+1):
    u=i/NX;p=a*(1-u)+b*u;p[2]=B*.27*math.sin(math.pi*u)*math.sin(math.pi*t)
    if self.refit:
     # 종범 외곽은 고정하고 천 내부에만 비대칭 장력 주름을 더한다.
     p[2]+=B*.021*self.shape_strength*math.sin(math.pi*u)*math.sin(math.pi*t)*math.sin(8*math.pi*u+2.4*t)
    v.append(p)
  for j in range(NY):
   for i in range(NX):
    a=j*(NX+1)+i;b=a+NX+1;f.extend([(a,a+1,b),(b,a+1,b+1)])
  self.add(v,f,mat,'sails')
  self.beam(P[1],P[2],B*.030,'wood',10)
  self.beam(P[0],P[3],B*.024,'wood',9)
  for p in (P[2],P[3]):self.beam([x,self.deck_y,0],p,B*.009,'rope',6)
  # 개프 종범은 실제 휘어진 천을 따라 세로 재봉선과 하단 결속을 표시.
  for i in ((2,5,8) if self.mobile else (3,6,9,12)):
   self.path([np.array(v[j*(NX+1)+i])+[0,0,B*.004] for j in range(1,NY)],B*.004,'sailshade',4)
  for j in ((2,4,6) if self.mobile else (3,6,9)):
   self.path([np.array(v[j*(NX+1)+i])+[0,0,B*.006] for i in range(1,NX)],B*.003,'sailshade',4)
  for i in ((2,5,8) if self.mobile else (2,5,8,11)):
   p=np.array(v[i]);self.beam(p,p+[0,-B*.065,0],B*.005,'rope',5)
 def junk_sail(self,x,top,bottom,width,mat='sail'):
  # 세장형 곡면 누적 돛살이 있는 정크선·동남아 전용 범장
  B=self.B;refined=bool(self.refit and self.id in ('treasure_ship','javanese_jong'))
  # 일반/모바일은 동일 곡면을 중첩 격자로 표본화하고 승인 원본의 최대 팽창 .22B를 유지한다.
  NX,NY=((12,10) if self.mobile else (24,20)) if refined else (18,10)
  v=[];f=[]
  for iy in range(NY+1):
   t=iy/NY
   for ix in range(NX+1):
    u=ix/NX
    xx=x+width*(u-.48)+B*.055*math.sin(math.pi*t)
    yy=bottom+(top-bottom)*t+B*.028*math.sin(math.pi*u)
    zz=B*.22*math.sin(math.pi*u)*math.sin(math.pi*t)
    if refined:
     # 12각도 검사에서 거친 경계/외곽 변형이 관측되어 얕은 장력만 남긴다.
     # 돛살 결속선과 가장자리는 0, 중앙 최대 팽창도 기존 한도를 넘지 않는다.
     tension=math.sin(math.pi*u)*math.sin(math.pi*t)
     bay=math.sin(5*math.pi*t)**2
     amplitude=.009 if self.id=='javanese_jong' else .012
     zz+=B*amplitude*tension*(1.-tension)*bay*self.shape_strength
    elif self.refit:
     zz+=B*.025*self.shape_strength*math.sin(math.pi*u)*math.sin(math.pi*t)*math.sin(5*math.pi*t)**2
    v.append([xx,yy,zz])
  for j in range(NY):
   for i in range(NX):
    a=j*(NX+1)+i;b=a+NX+1;f.extend([(a,b,a+1),(a+1,b,b+1)])
  self.add(v,f,mat,'sails')
  # 동아시아·동남아의 가로 댓살은 돛의 부푼 곡면에 정밀하게 결속한다.
  for j in (range(0,NY+1,NY//5) if refined else (0,2,4,6,8,10)):
   self.path([np.array(v[j*(NX+1)+i])+[0,B*.005,B*(.0075 if refined else .012)] for i in range(NX+1)],B*(.022 if refined else .024),'wood',7)
  for i in ((NX//6,2*NX//6,4*NX//6,5*NX//6) if refined else (3,7,11,15)):
   # 봉합선은 천과 가까운 색/얇은 굵기로 밀착. 불필요하게 튀는 음영을 줄인다.
   self.path([np.array(v[j*(NX+1)+i])+[0,0,B*(.0015 if refined else .014)] for j in range(NY+1)],B*(.0025 if refined else .004),'sail2' if refined else 'sailshade',5)
  for side in (-1,1):
   self.beam([x,self.deck_y,0],[x+width*side*.42,top,0],B*.007,'rope',5)
 def sails(self):
  L,B,H,D=self.L,self.B,self.H,self.deck_y
  m=self.mast_count
  pos=np.linspace(-L*.24,L*.25,m) if m>1 else np.array([-.01*L])
  if m==4:pos=np.array([-.28,-.05,.14,.31])*L
  for k,x in enumerate(pos):
   h=H*(.74 if k==0 else .96 if k==1 else .82 if k==2 else .72)
   if m==1:h=H*.94
   if self.form in ('low','flat','war','turtle','outrigger','reed') and self.rigtype=='oar':h*=.48
   if self.id=='geobukseon':continue
   if self.id=='nile_papyrus':continue
   self.role='masts';self.mast(float(x),h);self.role='rigging'
   ivory='ivory' if self.faction in ('lost','east_asia') else 'sail'
   if self.faction=='lost':ivory='mint' if self.id!='flying_dutchman' else 'ghost'
   if self.id in ('astheria_flagship','atlantis_carrier'):ivory='white'
   if self.id=='mu_voyager':ivory='turquoise'
   if self.id=='flying_dutchman':ivory='ghostdark'
   if (self.id in ('galleon','manila_galleon') and k==m-1):
    # 대항해시대 갈레온은 마지막 돛대에 사각돛이 아닌 후미 삼각 대각돛을 건다.
    self.triangular_sail(float(x),h,L*.21,ivory,reverse=True)
   elif self.rigtype=='square' or (self.rigtype=='mixed' and k<m-1):
    span=B*(1.20 if self.form in ('battleship','tall') else 1.02)*(1-.10*k)
    self.square_sail(x,D+h*.51,D+h*.27,span,ivory,self.id=='flying_dutchman',k==1)
    self.square_sail(x,D+h*.77,D+h*.56,span*.81,ivory,self.id=='flying_dutchman')
    if self.id in ('galleon','ship_of_line','manila_galleon','flying_dutchman','atlantis_carrier','astheria_flagship'):
     self.square_sail(x,D+h*.95,D+h*.80,span*.59,ivory,self.id=='flying_dutchman')
   elif self.rigtype=='junk':
    self.junk_sail(x,D+h*.85,D+h*.18,L*(.36 if m<3 else .24),ivory)
   elif self.rigtype=='gaff' or (self.id=='atlantic_brigantine' and k==m-1):
    # 브리간틴: 앞돛대 사각횡범 / 뒷돛대 개프 종범을 분명히 구분.
    self.gaff_sail(x,h,L*(.29 if m>1 else .50),ivory)
   elif self.rigtype=='lateen' or self.rigtype=='crab' or self.rigtype=='mixed':
    self.triangular_sail(float(x),h,L*(.28 if m>1 else .42),ivory,reverse=(k%2==1),crab=self.rigtype=='crab')
   elif self.rigtype=='oar':
    if self.id not in ('pirogue','kobaya','coracora') or k==0:
     self.square_sail(x,D+h*.74,D+h*.41,B*.75,ivory)
  # 잔잔한 선수 삼각 보조범(돛 방향과 구조 다름)
  if self.rigtype in ('gaff','square','mixed') and self.form not in ('low','flat','war','turtle'):
   x=L*.26
   if pos[-1]<x:
    self.triangular_sail(x,H*.40,L*.22,'sailbright' if self.faction!='lost' else 'mint',reverse=True)
 def signature(self):
  L,B,D=self.L,self.B,self.deck_y
  if self.id=='galleon':
   # 스페인·포르투갈식 높게 올라간 선미 갤러리: 층별 기둥·아치·화려한 금장.
   for side in (-1,1):
    for tier in range(2):
     yy=D+B*(.40+tier*.24)
     for i in range(7):
      xx=-L*.46+i*L*.042
      self.beam([xx,yy,side*B*.41],[xx,yy+B*.18,side*B*.41],B*.012,'gold',8)
     self.beam([-L*.46,yy+B*.18,side*B*.41],[-L*.21,yy+B*.18,side*B*.41],B*.014,'lightgold',8)
     if self.refit:
      # 기존 선미 기둥 사이의 아치형 테두리. 외형 크기와 층수 유지.
      for i in range(6):
       xc=-L*.46+(i+.5)*L*.042
       self.arch(xc,yy+B*.095,side*B*.41,L*.017,B*.077,0,'bronze',6 if self.mobile else 12)
   self.beam([L*.47,D+B*.27,0],[L*.54,D+B*.43,0],B*.042,'gold',11)
   if self.refit:
    # 기존 금장 선수상 머리를 타원형 조각으로 가공하고 장식 받침을 분명하게 한다.
    carving=trimesh.creation.icosphere(subdivisions=2 if self.mobile else 3,radius=1.)
    v=carving.vertices.copy();height=v[:,1].copy();depth=v[:,0].copy()
    v[:,0]=L*.55+B*(.063*depth+.010*height)
    v[:,1]=D+B*(.45+.10*height)
    v[:,2]*=B*(.052+.010*(1-height*height))
    self.add(v,carving.faces,'lightgold')
    for side in (-1,1):
     self.path([[L*.53,D+B*.37,side*B*.031],[L*.54,D+B*.42,side*B*.055],[L*.55,D+B*.49,side*B*.044]],B*.010,'gold',6)
     self.path([[L*.54,D+B*.50,side*B*.031],[L*.55,D+B*.535,side*B*.022],[L*.56,D+B*.53,side*B*.010]],B*.008,'bronze',6)
   else:self.sphere([L*.55,D+B*.45,0],[B*.07,B*.10,B*.064],'lightgold',2)
  elif self.id=='atlantic_brigantine':
   # 앞횡범 뒤종범을 갖춘 카리브해 경무장 교역선 고유 후방 조타부.
   for side in (-1,1):
    for i in range(5):
     xx=-L*.39+i*L*.045
     self.beam([xx,D+B*.08,side*B*.33],[xx,D+B*.29,side*B*.33],B*.018,'wood',8)
   self.beam([-L*.40,D+B*.13,0],[-L*.42,D+B*.34,0],B*.05,'wood',10,r2=B*.036 if self.refit else None)
   self.sphere([-L*.42,D+B*.35,0],[B*.11,B*(.025 if self.refit else .035),B*.11],'bronze',1)
  elif self.id=='zanzibar_jahazi':
   # 자하즈: 후방 격자목공·긴 조타키와 옆판의 봉합못/줄 결구.
   self.beam([-L*.42,D+B*.11,0],[-L*.50,D-B*.35,0],B*(.055 if self.refit else .052),'darkwood',10,r2=B*.045 if self.refit else None)
   for side in (-1,1):
    for j in range(7):
     q=-.36+j*.10
     x,y,z=self.hull_cross(q,4)
     self.beam([x,y-B*.035,side*(z+B*.012)],[x+L*.018,y+B*.023,side*(z+B*.015)],B*.009,'rope',5)
   # 동아프리카 원양선 전용 넓은 지붕, 목재 격자 지붕틀과 적재용 가로빔.
   for x0 in (-L*.32,-L*.15):
    for side in (-1,1):
     self.beam([x0,D+B*.05,side*B*.33],[x0,D+B*.47,side*B*.33],B*.025,'wood',8)
   self.panel([[-L*.37,D+B*.48,-B*.38],[-L*.10,D+B*.49,-B*.38],[-L*.10,D+B*.49,B*.38],[-L*.37,D+B*.48,B*.38]],'sail2')
   for x0 in (-L*.36,-L*.27,-L*.18,-L*.11):
    self.beam([x0,D+B*.50,-B*.39],[x0,D+B*.50,B*.39],B*.018,'darkwood',8)
  elif self.id=='astheria_flagship':
   # 황금 천문환, 파도 무늬, 왕실 기함 후미 갤러리
   for rad in (B*.32,B*.26):
    self.path([[L*.10+rad*math.cos(t),D+B*.42+rad*math.sin(t),0] for t in np.linspace(0,math.tau,29)],B*.017,'lightgold',8)
   for t in np.linspace(0,math.tau,12,endpoint=False):
    self.beam([L*.10,D+B*.42,0],[L*.10+B*.32*math.cos(t),D+B*.42+B*.32*math.sin(t),0],B*.012,'gold')
   for side in (-1,1):
    for k in range(7):
     x=-L*.40+k*L*.105
     self.sphere([x,D+B*.48,side*B*.37],[B*.026,B*.043,B*.026],'turquoise',2)
    if self.refit:
     # 왕실 천문 기함: 기존 보석열을 감싸는 큰 금장 마름모와 물결 연결대.
     for k in range(7):
      x=-L*.40+k*L*.105;z=side*B*.38;y=D+B*.48
      self.path([[x-L*.028,y,z],[x,y+B*.085,z],[x+L*.028,y,z],[x,y-B*.085,z],[x-L*.028,y,z]],B*.014,'lightgold',8)
     self.path([[-L*.43,D+B*.37,z],[0,D+B*.33,z],[L*.27,D+B*.37,z]],B*.018,'gold',8)
  elif self.id=='flying_dutchman':
   for side in (-1,1):
    for i in range(9):
     x=-L*.4+i*L*.09
     self.sphere([x,D+B*.21,side*B*.43],[B*.035,B*.07,B*.025],'ghost',2)
     if self.refit:
      # 유령선의 낡은 선측 갈비 장식: 녹슨 골조와 창백한 중심부를 구분한다.
      z=side*B*.445
      self.path([[x-L*.023,D+B*.10,z],[x-L*.013,D+B*.29,z],[x,D+B*.35,z],[x+L*.013,D+B*.29,z],[x+L*.023,D+B*.10,z]],B*.013,'darkwood',7)
      self.beam([x-L*.019,D+B*.13,z],[x+L*.019,D+B*.13,z],B*.012,'ghost',7)
  elif self.id=='kobaya':
   # 일본 고바야 전용 낮은 방패판과 선수 중앙 감시기.
   for side in (-1,1):
    for q in np.linspace(-.37,.35,9):
     if self.refit:
      # 낮은 방패판 18개의 기존 크기와 배치를 보존하고 목재 수직 모서리를 면취한다.
      center=np.array([q*L,D+B*.09,side*B*.35])
      half=np.array([L*.013,B*.11,B*.019])
      ring=((- .86,-1.),(.86,-1.),(1.,-.86),(1.,.86),(.86,1.),(-.86,1.),(-1.,.86),(-1.,-.86))
      v=[center+half*np.array([u,y,w]) for y in (-1.,1.) for u,w in ring]
      f=[]
      for i in range(1,7):f.extend(((0,i,i+1),(8,i+9,i+8)))
      for i in range(8):
       j=(i+1)%8;f.extend(((i,i+8,j+8),(i,j+8,j)))
      self.add(v,f,'wood')
     else:self.box(q*L,D+B*.09,side*B*.35,L*.026,B*.22,B*.038,'wood')
   if self.refit:
    # 기존 선수 감시기둥은 높이/최대 반경을 유지하고 끝만 가늘게 정리한다.
    self.beam([L*.32,D+B*.02,0],[L*.32,D+B*.45,0],B*.031,'darkwood',8,r2=B*.025)
   else:self.beam([L*.32,D+B*.02,0],[L*.32,D+B*.45,0],B*.031,'darkwood')
  elif self.id=='sekibune':
   # 세키부네는 선수 높은 방패판, 고바야보다 두껍고 높은 상갑판 울타리.
   for side in (-1,1):
    for q in np.linspace(-.32,.33,11):
     if self.refit:
      # 승인 방패판 22개의 높이·위치·최대 두께 보존. 수직 목재 모서리만 면취한다.
      center=np.array([q*L,D+B*.20,side*B*.39])
      half=np.array([L*.0125,B*.175,B*.0275])
      ring=((- .80,-1.),(.80,-1.),(1.,-.80),(1.,.80),(.80,1.),(-.80,1.),(-1.,.80),(-1.,-.80))
      v=[center+half*np.array([u,y,w]) for y in (-1.,1.) for u,w in ring]
      f=[]
      for i in range(1,7):f.extend(((0,i,i+1),(8,i+9,i+8)))
      for i in range(8):
       j=(i+1)%8;f.extend(((i,i+8,j+8),(i,j+8,j)))
      self.add(v,f,'darkwood')
      # 금속 결구는 기존 판 표면 가까이 낮추고 목재 경계의 과도한 명암을 줄인다.
      self.box(q*L,D+B*.32,side*B*.416,L*.012,B*.075,B*.009,'bronze')
     else:
      self.box(q*L,D+B*.20,side*B*.39,L*.025,B*.35,B*.055,'darkwood')
      self.box(q*L,D+B*.32,side*B*.418,L*.014,B*.08,B*.015,'bronze')
  elif self.id=='zaruk':
   # 자루크: 좁은 연안 어선 특유 작은 곡선 선수와 어구 묶음.
   self.path([[L*.35+i*L*.024,D+B*(.07+.02*i*i),0] for i in range(5)],B*.05,'wood',9)
   for side in (-1,1):
    for q in (.12,.20):
     self.sphere([q*L,D+B*.06,side*B*.20],[B*.085,B*.065,B*.11],'reed',1)
  elif self.id=='sambuk':
   # 삼부크: 홍해 연안선의 짧은 후방 차양과 새긴 뱃전.
   for side in (-1,1):
    for x0 in (-L*.35,-L*.16):
     self.beam([x0,D,side*B*.30],[x0,D+B*.41,side*B*.30],B*.02,'wood')
   self.panel([[-L*.37,D+B*.43,-B*.35],[-L*.14,D+B*.43,-B*.35],[-L*.14,D+B*.43,B*.35],[-L*.37,D+B*.43,B*.35]],'sailbright')
  elif self.id=='panokseon':
   for q in np.linspace(-.30,.24,7):
    self.box(q*L,D+B*.48,0,L*.016,B*.20,B*.60,'wood')
    if self.refit:
     # 판옥선: 기존 가로보 끝의 결구를 낮고 둥근 모서리로 정리. 높은 전투 갑판을 보존.
     for side in (-1,1):
      self.box(q*L,D+B*.49,side*B*.306,L*.016,B*.11,B*.034,'red')
      self.beam([q*L,D+B*.405,side*B*.29],[q*L+L*.014,D+B*.49,side*B*.306],B*.008,'wood',7,r2=B*.006)
  elif self.id in ('treasure_ship','javanese_jong'):
   # 다층 격벽·중국 보선과 자바 종을 구분하는 선미루·화물용 가로빔.
   for i in range(9):
    x=-L*.33+i*L*.07
    if self.refit and self.id=='javanese_jong':
     # 기존 격벽 9개의 최대 크기는 유지하고 모서리를 낮게 면취한다.
     center=np.array([x,D+B*.07,0]);half=np.array([L*.0085,B*.06,B*.30])
     ring=((- .82,-1.),(.82,-1.),(1.,-.82),(1.,.82),(.82,1.),(-.82,1.),(-1.,.82),(-1.,-.82))
     v=[center+half*np.array([u,h,w]) for w in (-1.,1.) for u,h in ring]
     f=[]
     for k in range(1,7):f.extend(((0,k+1,k),(8,k+8,k+9)))
     for k in range(8):
      j=(k+1)%8;f.extend(((k,j,j+8),(k,j+8,k+8)))
     self.add(v,f,'darkwood')
    else:self.box(x,D+B*.07,0,L*.017,B*.12,B*.60,'darkwood')
   for side in (-1,1):
    for k in range(7):
     x=-L*.40+k*L*.053
     y=D+B*(.25 if self.id=='javanese_jong' else .43)
     self.beam([x,D+B*.06,side*B*.34],[x,y,side*B*.34],B*.017,'gold' if self.id=='treasure_ship' else 'pine',7)
   if self.id=='treasure_ship':
    for side in (-1,1):
     self.path([[-L*.42,D+B*.53,side*B*.41],[-L*.32,D+B*.67,side*B*.39],[-L*.18,D+B*.53,side*B*.41]],B*.025,'red',8)
     if self.refit:
      # 명나라 보선: 기존 선미루 처마의 이중 곡선과 금장 기둥을 명확히 구분.
      self.path([[-L*.42,D+B*.48,side*B*.43],[-L*.32,D+B*.59,side*B*.43],[-L*.18,D+B*.48,side*B*.43]],B*.018,'lightgold',8)
      for q in (-.39,-.32,-.25,-.20):
       self.beam([L*q,D+B*.26,side*B*.38],[L*q,D+B*.49,side*B*.40],B*.021,'red',8)
   else:
    for x in (-L*.35,-L*.27,-L*.19):
     self.beam([x,D+B*.29,-B*.37],[x,D+B*.29,B*.37],B*.025,'pine',8)
     if self.refit:
      # 자바 종: 기존 적재 가로보에 맞닿는 목재 결구와 낮은 로프 감기. 기존 외곽 안에서 가공.
      for side in (-1,1):
       self.beam([x,D+B*.07,side*B*.34],[x,D+B*.29,side*B*.365],B*.019,'darkwood',8,r2=B*.016)
       for turn in (-1,1):
        px=x+turn*B*.009
        self.path([[px,D+B*.269,side*B*.350],[px,D+B*.285,side*B*.374],[px,D+B*.304,side*B*.350]],B*.006,'rope',6)
  elif self.id in ('coracora','prau'):
   for side in (-1,1):
    for i in range(5):
     x=-L*.30+i*L*.14
     self.sphere([x,D+B*.07,side*B*.47],[B*.035,B*.07,B*.035],'red' if self.faction!='lost' else 'turquoise',1)
  elif self.id in ('baghlah','dhow','oman_boom','zanzibar_dhow'):
   # 완만히 올라오는 전통 인도양식 긴 선미
   self.path([[-L*.35-i*L*.019,D+B*(.12+.02*i*i),0] for i in range(8)],B*.046,'wood',9)
   for i in range(7):
    x=-L*.30-i*L*.02
    self.beam([x,D+B*.09,0],[x,D+B*(.14+i*.025),0],B*.014,'gold',7)
   if self.id=='baghlah':
    # 바글라 상선: 구부러진 높은 선미와 2단 아라비아 목조 아치.
    for side in (-1,1):
     for j in range(6):
      xx=-L*.43+j*L*.042
      self.beam([xx,D+B*.36,side*B*.34],[xx,D+B*.56,side*B*.34],B*.020,'pale',8)
     self.beam([-L*.45,D+B*.57,side*B*.34],[-L*.19,D+B*.57,side*B*.34],B*.020,'bronze',9)
    self.panel([[-L*.43,D+B*.56,-B*.34],[-L*.19,D+B*.56,-B*.34],[-L*.19,D+B*.56,B*.34],[-L*.43,D+B*.56,B*.34]],'sailbright')
   elif self.id=='oman_boom':
    # 아라비아 붐: 길게 돌출한 선수와 전통 상선의 길쭉한 상부 지지대.
    self.beam([L*.45,D+B*.18,0],[L*.63,D+B*.29,0],B*.042,'wood',10)
    for side in (-1,1):
     self.path([[L*.14,D+B*.06,side*B*.36],[L*.35,D+B*.30,side*B*.34],[L*.58,D+B*.29,side*B*.22]],B*.025,'pale',8)
   elif self.id=='zanzibar_dhow':
    # 잔지바르 연안 다우선: 향신료 화물 발코니와 마름모형 장식.
    for x0 in (-L*.10,L*.05,L*.19):
     for side in (-1,1):
      zz=side*B*.26
      self.box(x0,D+B*.16,zz,B*.21,B*.21,B*.20,'wood')
      self.path([[x0-B*.11,D+B*.22,zz],[x0,D+B*.34,zz],[x0+B*.11,D+B*.22,zz]],B*.018,'gold',7)
  elif self.id=='nile_papyrus':
   # 고대 갈대배: 나무 판재가 아니라 갈대 다발을 묶은 두 줄의 곡선 외형.
   for s in (-1,1):
    for zfactor in (.28,.40):
     self.path([[q*L*.43,D-B*.07,s*B*zfactor*math.sqrt(max(0,1-q*q))] for q in np.linspace(-1,1,31)],B*.035,'reed',8)
    for q in np.linspace(-.7,.7,10):
     z=s*B*.40*math.sqrt(max(0,1-q*q))
     self.beam([q*L*.43,D-B*.17,z],[q*L*.43,D+B*.05,z],B*.016,'rope',6)
  elif self.id=='mu_voyager':
   for side in (-1,1):
    for k in range(10):
     q=-.40+k*.08;x,y,z=self.hull_cross(q,4)
     self.sphere([x,y,side*z*1.04],[B*.024,B*.025,B*.016],'lightgold',1)
     if self.refit:
      # 무 대륙 항해선: 기존 선측 보석을 청록 상감과 금속 테두리로 확장.
      zz=side*(z+B*.022)
      self.path([[x-L*.018,y,zz],[x,y+B*.065,zz],[x+L*.018,y,zz],[x,y-B*.065,zz],[x-L*.018,y,zz]],B*.009,'gold',6)
      self.sphere([x,y,zz],[B*.030,B*.036,B*.012],'turquoise',1)
 def export(self):
  # 여러 부품을 재질별 병합: Roblox GLB import 호환을 위해 재질 25개 이하 유지
  scene=trimesh.Scene();info=[];materials={}
  # [전 함종 실물 재질] 등록된 CC0 풍화 판재 원본만 재사용. 승인 기본 출력에는 영향 없음.
  wood_maps={};wood_sources={};external_maps={};external_sources={}
  if self.refit:
   asset_root=Path(__file__).resolve().parents[1]/'roblox-games/mare-essentia'
   registry=json.loads((asset_root/'assets-registered.json').read_text(encoding='utf-8'))['assets']
   for suffix in ('bc','n','r'):
    stem='mat_wood_planks_worn_'+suffix
    path=asset_root/'assets/materials'/(stem+'.jpg')
    row=registry['Materials/'+stem]
    license_data=json.loads(path.with_suffix('.jpg.license.json').read_text(encoding='utf-8'))
    digest=hashlib.sha256(path.read_bytes()).hexdigest()
    if digest!=row['sourceSha256'] or digest!=license_data['sourceSha256'] or row['license']!='CC0-1.0' or license_data['license']!='CC0-1.0' or row.get('usePermissionGranted') is not True:
     raise RuntimeError('REFIT_WOOD_TEXTURE_SOURCE_DRIFT:'+stem)
    with Image.open(path) as source_image:
     wood_maps[suffix]=source_image.convert('RGB').resize((256,256) if self.mobile else (512,512),Image.Resampling.LANCZOS)
    wood_sources[stem]={'sha256':digest,'license':'CC0-1.0','author':license_data['author'],'source':license_data['sourcePage']}
   rough=wood_maps['r'].convert('L')
   wood_maps['mr']=Image.merge('RGB',(Image.new('L',rough.size,255),rough,Image.new('L',rough.size,0)))
   # 외부 재질은 검수 후보 환경에서만, 다운로드 검증한 정확한 원본으로 사용한다.
   # 등록·게시 승인이나 실물 갈대 대체로 취급하지 않는다.
   source_dir=os.environ.get('MARE_REFIT_MATERIAL_CANDIDATES')
   if source_dir and self.form!='reed':
    pinned={
     'Metal054B':('da5c4d581fb20b0e84f0f8ab5e17d52151671b0ec24f255957dd527fb6147e4d',{'Color':'114a08d0cb9570ed21a9b016e8191e66649778548ebdbac3563c836dcad9c5e6','NormalGL':'4cf573948169bb5b196edf45910d865253ae462af85aa03ca9a431f7bc5c1779','Roughness':'7d83aaa87e59dd054acda4040ea5a040e8dee2bd3485d725561b325a0ffb2e33','Metalness':'60bc9dc9f1b91a379a8607deb9d32e56d17363beeb5c2f542f2fc75c5343f706'}),
     'Fabric001':('cea13f8f2b44ba8a9d4bced83d26ab344e39502dba24b0b4025b7bd3a180a4c2',{'Color':'e4d03bf5210d01b4b21a846b0256b5d322104094688a7f2f7babb84e8140a20a','NormalGL':'c2b8a5e28b31b330095500eb2d4b03c635e62d526f2fac0781f1409309be1d63','Roughness':'1ecb388fff96904e1eead5dd1ebb270e0645c222b96c4f7343b2e84a869ef7b7'})}
    for name,(archive_hash,hashes) in pinned.items():
     folder=Path(source_dir)/name
     proof=json.loads((folder/'manifest.json').read_text(encoding='utf-8'))
     if proof['license']!='CC0-1.0' or proof['provider']!='ambientCG' or proof['asset']!=name or proof['archiveSha256']!=archive_hash or proof['robloxRegistrationVerified'] is not False:
      raise RuntimeError('REFIT_EXTERNAL_MATERIAL_PROVENANCE:'+name)
     if hashlib.sha256((folder/(name+'_1K-JPG.zip')).read_bytes()).hexdigest()!=archive_hash:
      raise RuntimeError('REFIT_EXTERNAL_MATERIAL_ARCHIVE_DRIFT:'+name)
     maps={}
     for kind,digest in hashes.items():
      path=folder/(kind+'.jpg')
      if hashlib.sha256(path.read_bytes()).hexdigest()!=digest or proof['maps'][kind]['sha256']!=digest:
       raise RuntimeError('REFIT_EXTERNAL_MATERIAL_MAP_DRIFT:'+name+':'+kind)
      with Image.open(path) as im:
       if list(im.size)!=proof['maps'][kind]['resolution']:raise RuntimeError('REFIT_EXTERNAL_MATERIAL_DIMENSION:'+name)
       image=im.convert('RGB');image.thumbnail((256,256) if self.mobile else (512,512),Image.Resampling.LANCZOS);maps[kind]=image
     rough=maps['Roughness'].convert('L')
     metal=maps['Metalness'].convert('L') if 'Metalness' in maps else Image.new('L',rough.size,0)
     external_maps[name]={'bc':maps['Color'],'n':maps['NormalGL'],'mr':Image.merge('RGB',(Image.new('L',rough.size,255),rough,metal))}
     external_sources[name]={name:{'sha256':archive_hash,'license':'CC0-1.0','author':'ambientCG / Lennart Demes','source':proof['sourcePage'],'maps':hashes,'registrationVerified':False,'visualQualityApproved':False}}
  # [후보 표면] 원본 파일과 UV는 보존. 후보의 재질 종류별 과도한 명암과 노멀 요철을 완화.
  if self.refit:
   for kind,maps in (('wood',wood_maps),('iron',external_maps.get('Metal054B',{})),('cloth',external_maps.get('Fabric001',{}))):
    if 'n' not in maps:continue
    # 12각도 검사에서 전 후보의 거친 경계가 검출됨: 미세 노멀을 저역화하고 강도를 낮춘다.
    normal=maps['n'].filter(ImageFilter.GaussianBlur(radius=1.0 if self.mobile else 1.6))
    strength=self.surface_strength*{'wood':.34,'iron':.28,'cloth':.22}[kind]*self.relief_strength
    if self.id=='geobukseon' and kind in ('wood','iron'):strength*=.65
    if 'HARSH_EDGE_INCREASED' in self.repair_causes:strength*=self.relief_strength
    if self.repair_causes=={'LOW_MEAN_GAIN'}:strength=min(.40,strength*(1.+.08*self.repair_round))
    maps['n']=Image.blend(Image.new('RGB',normal.size,(128,128,255)),normal,strength)
    # 출처 색상으로 함종 팔레트를 덮지 않고 원본 색에 중립 명암만 곱한다.
    luminance=np.asarray(maps['bc'].convert('L').filter(ImageFilter.GaussianBlur(radius=.7)),dtype=float)
    contrast=(.12+.12*self.surface_strength)*self.relief_strength
    if self.id=='geobukseon' and kind in ('wood','iron'):contrast*=.85
    if 'HARSH_EDGE_INCREASED' in self.repair_causes:contrast*=self.relief_strength
    if self.repair_causes=={'LOW_MEAN_GAIN'}:contrast=min(.30,contrast+.02*self.repair_round)
    neutral=np.clip(248.+(luminance-luminance.mean())*contrast,232.,255.)
    maps['bc']=Image.fromarray(np.rint(neutral).astype(np.uint8),'L').convert('RGB')
    if self.repair_round:
     rgb=np.asarray(maps['bc'],dtype=float)
     if 'DARK_AREA_INCREASED' in self.repair_causes:rgb+=np.maximum(0.,112.-rgb)*(.09*self.repair_round)
     if 'BRIGHT_AREA_INCREASED' in self.repair_causes:rgb-=np.maximum(0.,rgb-175.)*(.12*self.repair_round)
     maps['bc']=Image.fromarray(np.clip(np.rint(rgb),0,255).astype(np.uint8))
    ao,rough,metal=maps['mr'].split()
    rough=Image.blend(rough,Image.new('L',rough.size,{'wood':214,'iron':190,'cloth':232}[kind]),.42)
    # 텍스처 PBR은 별도 재질 계수가 아니라 실제 거칠기/금속 맵을 사용한다.
    # 거친 경계와 과도한 반사광을 검출한 재가공 회차에만 두 채널을 직접 보정한다.
    if self.repair_round and {'HARSH_EDGE_INCREASED','VIEW_QUALITY_LOSS','BRIGHT_AREA_INCREASED'} & self.repair_causes:
     floor=min(250,{'wood':214,'iron':190,'cloth':232}[kind]+10*self.repair_round)
     rough=rough.point(lambda p:max(p,floor))
     if kind=='iron':metal=metal.point(lambda p:round(p*self.relief_strength))
    maps['mr']=Image.merge('RGB',(ao,rough,metal))
  for (role,mat),shapes in self.parts.items():
   offset=0;vv=[];ff=[]
   for v,f in shapes:
    vv.append(v);ff.append(f+offset);offset+=len(v)
   arr=np.concatenate(vv).astype(np.float32); faces=np.concatenate(ff).astype(np.int32)
   mesh=trimesh.Trimesh(vertices=arr,faces=faces,process=False,validate=False)
   metallic=.45 if mat in ('gold','lightgold','bronze','iron','silver') else .0
   roughness=.42 if mat in ('gold','lightgold','bronze') else .88
   if self.refit:
    # 동일 검정색도 목재와 철판의 광택이 다르다. 승인 기본 출력은 그대로 둔다.
    if mat in ('gold','lightgold','bronze','silver'):metallic,roughness=.48+.14*self.surface_strength,.72-.08*self.surface_strength
    elif mat=='iron' or (mat=='black' and role in ('armor','cannons')):metallic,roughness=.50+.13*self.surface_strength,.82-.10*self.surface_strength
    elif mat in ('sail','sail2','sailbright','sailshade','ivory','cream'):metallic,roughness=0.,.88
    elif mat in ('rope','rig','reed','reed2'):metallic,roughness=0.,.94
    elif mat in ('hull','hull2','darkwood','wood','pine','pale','deck','decklight','seam') or (mat=='black' and role=='hull'):metallic,roughness=0.,.78
    elif mat=='olive' and (role=='armor' or (self.id=='geobukseon' and role=='deck')):metallic,roughness=.42+.12*self.surface_strength,.82-.08*self.surface_strength
   if self.repair_round and {'HARSH_EDGE_INCREASED','VIEW_QUALITY_LOSS'} & self.repair_causes and metallic>0:
    metallic*=self.relief_strength;roughness=min(.95,roughness+.055*self.repair_round)
   if self.refit and 'BRIGHT_AREA_INCREASED' in self.repair_causes and self.form=='reed':
    # 갈대/섬유 표면의 반사광을 줄이고 금속 재질로 대체하지 않는다.
    if mat in ('reed','reed2','rope','rig','pale','wood','deck','decklight'):metallic,roughness=0.,.98
   # 판재 방향은 선체 길이축, 갑판은 수평면. 갈대·돛·금속·밧줄에는 목재 맵을 사용하지 않는다.
   # 도장된 외판도 원본 색을 유지하는 목재 표면이다. 검은 함포/장갑은 별도 금속 분기.
   painted_hull=role=='hull' and mat in ('black','red','red2','vermillion','blue','blue2','teal','ghostdark')
   textured=bool(wood_maps) and (painted_hull or mat in ('hull','hull2','darkwood','wood','pine','pale','deck','decklight')) and role in ('hull','deck','fittings','railings') and not (self.form=='reed' and role=='hull')
   maps=wood_maps if textured else {};sources=wood_sources if textured else {};surface='wood'
   if external_maps and ((role in ('armor','cannons') and mat in ('iron','black')) or (self.id=='geobukseon' and role=='deck' and mat=='olive')):
    maps=external_maps['Metal054B'];sources=external_sources['Metal054B'];surface='iron'
   elif external_maps and role=='sails' and mat in ('sail','sail2','sailbright','sailshade','ivory','cream','white'):
    maps=external_maps['Fabric001'];sources=external_sources['Fabric001'];surface='cloth'
   if maps:
    # 승인 원본에는 UV가 없으므로 가공 후보에만 면 방향별 좌표를 생성.
    # 수평/측면/선수 면 경계는 정점 분리로 UV 간섭 방지. 삼각형 수와 형상은 그대로.
    # UV 분리 전에 원래 곡면 법선을 계산하고, 분리 정점에 같은 법선을 전달한다.
    # UV 경계의 인위적인 음영 단절을 막고 원래 부품의 분리 구조는 유지한다.
    original_normals=mesh.vertex_normals.copy()
    verts=[];faces_uv=[];uv=[];normals=[];offset=0
    if surface=='cloth':
     # 돛 한 장마다 고유 투영면을 유지하여 주름이 생겨도 좌표가 끊기지 않도록 한다.
     for pos,face in shapes:
      axis=int(np.argmin(np.ptp(pos,axis=0)))
      plane=(2,1) if axis==0 else (0,2) if axis==1 else (0,1)
      coords=pos[:,plane]/max(self.B*.26,1e-6)
      coords[:,0]*=maps['bc'].height/maps['bc'].width
      verts.append(pos);uv.append(coords);normals.append(original_normals[offset:offset+len(pos)]);faces_uv.append(face+offset);offset+=len(pos)
    else:
     # 외판은 면 방향에 따라 UV 축을 바꾸지 않는다. 기존 5개 외판 띠의
     # 길이/횡단면 호길이 좌표를 공유해 선수와 선저의 텍스처 절단선을 없앤다.
     skin_faces=0
     if surface=='wood' and role=='hull':
      rows=[i for i,m in enumerate(('darkwood','hull','hull2','hull','hull2')) if self.material(m)==mat]
      slices=2 if self.mobile else 4
      stride=2*(slices+1)
      n=36 if self.mobile else 56
      section=np.asarray([self.hull_cross(0.,float(lev))[1:] for lev in np.linspace(0.,5.,5*slices+1)])
      arc=np.r_[0.,np.cumsum(np.linalg.norm(np.diff(section,axis=0),axis=1))]
      scale=max(self.B*.42,1e-6)
      for row,(pos,face) in zip(rows,shapes):
       if len(pos)!=(n+1)*stride or len(face)!=4*n*slices:
        raise RuntimeError('REFIT_HULL_SKIN_LAYOUT:'+self.id)
       levels=np.tile(np.tile(np.linspace(row,row+1,slices+1),2),n+1)
       sides=np.tile(np.repeat((-1.,1.),slices+1),n+1)
       coords=np.column_stack((pos[:,0]*sides/scale,arc[np.rint(levels*slices).astype(int)]/scale))
       coords[:,0]*=maps['bc'].height/maps['bc'].width
       skin_normal=original_normals[offset:offset+len(pos)].copy()
       if self.form not in ('flat','turtle','war','reed'):
        # 동일 횡단면의 접선으로 외판 띠 양쪽 경계에서 동일 법선을 계산한다.
        # 평저 전선의 실제 각진 선형은 기존 법선을 유지한다.
        qs=np.repeat(np.linspace(-1.,1.,n+1),stride)
        for i,(q,lev,side) in enumerate(zip(qs,levels,sides)):
         q0,q1=max(-1.,q-.001),min(1.,q+.001)
         l0,l1=max(0.,lev-.001),min(5.,lev+.001)
         a=np.asarray(self.hull_cross(q1,lev))-self.hull_cross(q0,lev)
         b=np.asarray(self.hull_cross(q,l1))-self.hull_cross(q,l0)
         a[2]*=side;b[2]*=side
         normal=np.cross(a,b)*side
         norm=np.linalg.norm(normal)
         if norm<=1e-12:raise RuntimeError('REFIT_HULL_SKIN_NORMAL:'+self.id)
         skin_normal[i]=normal/norm
       verts.append(pos);uv.append(coords);normals.append(skin_normal);faces_uv.append(face+offset)
       offset+=len(pos);skin_faces+=len(face)
     axes=np.argmax(np.abs(mesh.face_normals),axis=1)
     for axis in range(3):
      selected=mesh.faces[(axes==axis)&(np.arange(len(mesh.faces))>=skin_faces)]
      if not len(selected):continue
      unique,inv=np.unique(selected.reshape(-1),return_inverse=True)
      pos=mesh.vertices[unique]
      plane=(2,1) if axis==0 else (0,2) if axis==1 else (0,1)
      coords=pos[:,plane]/max(self.B*(.30 if surface=='iron' else .42),1e-6)
      # 원본 판재의 종횡비를 유지하여 선체 길이축과 갑판의 결이 늘어나지 않도록 한다.
      if surface=='wood':coords[:,0]*=maps['bc'].height/maps['bc'].width
      verts.append(pos);uv.append(coords);normals.append(original_normals[unique]);faces_uv.append(inv.reshape(-1,3)+offset);offset+=len(unique)
    mesh=trimesh.Trimesh(vertices=np.concatenate(verts),faces=np.concatenate(faces_uv),process=False,validate=False)
    mesh.vertex_normals=np.concatenate(normals)
    # 기존 무텍스처 승인 원본과 같은 팔레트 계수. 최대 채널 정규화로 인한 색상 변질 금지.
    material=trimesh.visual.material.PBRMaterial(name=mat,baseColorFactor=PALETTE[mat],baseColorTexture=maps['bc'],normalTexture=maps['n'],metallicRoughnessTexture=maps['mr'],metallicFactor=.38 if surface=='iron' else 0.,roughnessFactor=1.,doubleSided=True)
    mesh.visual=trimesh.visual.TextureVisuals(uv=np.concatenate(uv),material=material)
   else:
    # 후보의 밝은 천/금장과 짙은 이음선은 재질 고유 색을 유지하면서 대비만 줄인다.
    color=PALETTE[mat]
    if self.refit:
     rgb=np.asarray(color[:3],dtype=float)
     if mat in ('sail','sail2','sailbright','ivory','cream','white','lightgold'):rgb*=.90+.05*self.surface_strength
     elif mat in ('seam','rig','rope','darkwood'):rgb+=(np.asarray(PALETTE['wood'][:3],dtype=float)-rgb)*(.10+.10*(1.-self.surface_strength))
     elif mat=='black' and role in ('armor','cannons'):rgb+=(np.asarray(PALETTE['iron'][:3],dtype=float)-rgb)*.28
     # 갈대의 선명한 결속선은 유지하되 검은 줄과 밝은 섬유의 과도한 대비를 줄인다.
     if self.form=='reed' and role in ('hull','ornament'):
      if mat=='rope':rgb+=(np.asarray(PALETTE['reed'][:3],dtype=float)-rgb)*.18
      elif mat in ('reed','reed2'):rgb*=.96
     if self.id=='sekibune' and mat in ('ivory','sail','sail2','sailbright','window'):rgb*=.97
     if self.id=='kobaya' and mat in ('ivory','sail','sail2','sailbright','window','pale','decklight'):rgb*=.94
     if self.id=='javanese_jong' and mat in ('rope','seam','darkwood'):rgb+=(np.asarray(PALETTE['wood'][:3],dtype=float)-rgb)*.08
     if self.repair_round:
      if 'DARK_AREA_INCREASED' in self.repair_causes:rgb+=np.maximum(0.,112.-rgb)*(.09*self.repair_round)
      if 'BRIGHT_AREA_INCREASED' in self.repair_causes:rgb-=np.maximum(0.,rgb-175.)*(.12*self.repair_round)
      if 'BRIGHT_AREA_INCREASED' in self.repair_causes and self.form=='reed' and mat in ('reed','reed2','pale','wood','deck','decklight'):rgb*=1.-.045*self.repair_round
      if 'COLOR_DRIFT' in self.repair_causes:rgb+=(np.asarray(color[:3],dtype=float)-rgb)*(.18*self.repair_round)
      if 'HARSH_EDGE_INCREASED' in self.repair_causes and mat in ('seam','rig','rope','sailshade'):rgb+=(np.asarray(PALETTE['wood' if mat!='sailshade' else 'sail'][:3],dtype=float)-rgb)*(.07*self.repair_round)
      if 'HARSH_EDGE_INCREASED' in self.repair_causes and self.form=='reed' and mat=='rope' and role in ('hull','ornament'):
       rgb+=(np.asarray(PALETTE['reed'][:3],dtype=float)-rgb)*(.14*self.repair_round)
     color=[*np.clip(np.rint(rgb),0,255).astype(int).tolist(),color[3]]
    mesh.visual=trimesh.visual.TextureVisuals(material=trimesh.visual.material.PBRMaterial(name=mat,baseColorFactor=color,metallicFactor=metallic,roughnessFactor=roughness,doubleSided=True))
   scene.add_geometry(mesh,geom_name=self.id+'_'+role+'_'+mat,node_name=self.id+'_'+role+'_'+mat)
   entry={'role':role,'name':mat,'vertices':len(mesh.vertices),'triangles':len(mesh.faces)}
   if maps:entry['textureSources']=sources
   info.append(entry)
  # 후보는 기존 임시 출력에만 둔다. 승인 V5 파일과 등록 폴더를 덮지 않는다.
  stem=self.id if not self.refit else self.id+'-refit-'+self.refit[0]+'-p'+str(self.refit[1])
  p=ROOT/('models_mobile' if self.mobile else 'models')/(stem+'.glb');p.parent.mkdir(parents=True,exist_ok=True)
  # 승인 원본의 바이트 출력은 그대로. 검수 후보에만 실제 정점 법선을 내장한다.
  blob=scene.export(file_type='glb',include_normals=True) if self.refit else scene.export(file_type='glb')
  if self.refit:
   size=int.from_bytes(blob[12:16],'little')
   gltf=json.loads(blob[20:20+size])
   for item in gltf['meshes']:
    for primitive in item['primitives']:
     attrs=primitive['attributes'];normal=gltf['accessors'][attrs['NORMAL']];position=gltf['accessors'][attrs['POSITION']]
     if normal['type']!='VEC3' or normal['componentType']!=5126 or normal['count']!=position['count']:
      raise RuntimeError('REFIT_NORMAL_ACCESSOR_INVALID:'+item['name'])
     view=gltf['bufferViews'][normal['bufferView']]
     if view.get('byteStride',12)!=12 or view.get('buffer',0)!=0:
      raise RuntimeError('REFIT_NORMAL_LAYOUT_INVALID:'+item['name'])
     offset=28+size+view.get('byteOffset',0)+normal.get('byteOffset',0)
     vectors=np.frombuffer(blob,dtype='<f4',count=normal['count']*3,offset=offset).reshape(-1,3)
     lengths=np.linalg.norm(vectors,axis=1)
     if not np.isfinite(vectors).all() or np.any(np.abs(lengths-1.)>.01):
      raise RuntimeError('REFIT_NORMAL_VECTOR_INVALID:'+item['name'])
  p.write_bytes(blob)
  return p,info
 def build(self):
  # 메인: 역할별 분리. 실제 돛/노/돛대 단위로 Roblox 개별 MeshPart 조작 가능.
  for role,method in (('hull',self.hull),('cannons',self.gundeck),('deck',self.superstructure),('railings',self.railings),('fittings',self.fittings),('oars',self.oars),('rigging',self.sails),('flags',self.flags),('windows',self.portholes),('ornament',self.signature)):
   self.role=role;method()
  return self.export()

if __name__=='__main__':
 import sys,time
 entries=OLD
 # 기존 제작기의 검수 후보 기능. 기존 등록 단계로 진입하지 않는다.
 if len(sys.argv)>1 and sys.argv[1]=='--refit-preview':
  import argparse
  parser=argparse.ArgumentParser()
  parser.add_argument('--refit-preview',action='store_true')
  parser.add_argument('--cannon',choices=('basic','culverin','demi','carronade','steam_gun'),required=True)
  parser.add_argument('--plating',type=int,choices=range(4),required=True)
  parser.add_argument('--surface-strength',type=float,choices=(.45,.65,.85,1.),default=.65,help='Candidate normal detail / metal reflection strength; use separate MARE_V5_BUILD_DIR per trial')
  parser.add_argument('--repair-round',type=int,choices=range(4),default=0)
  parser.add_argument('--repair-cause',action='append',choices=('SILHOUETTE_CHANGED','DARK_AREA_INCREASED','BRIGHT_AREA_INCREASED','HARSH_EDGE_INCREASED','COLOR_DRIFT','VIEW_QUALITY_LOSS','LOW_MEAN_GAIN'),default=[])
  parser.add_argument('ships',nargs='+',choices=['all']+[e['id'] for e in OLD])
  args=parser.parse_args()
  if 'all' in args.ships and args.ships!=['all']:parser.error('all must be used alone')
  if bool(args.repair_round)!=bool(args.repair_cause):parser.error('repair round and causes must be paired')
  refit=(args.cannon,args.plating)
  approved=Path(__file__).resolve().parents[1]/'roblox-games/mare-essentia/assets/naval'
  for e in OLD:
   if args.ships!=['all'] and e['id'] not in args.ships:continue
   results=[]
   for light in (False,True):
    variant='mobile' if light else 'full'
    parent=approved/(e['id']+('-v5-mobile.glb' if light else '-v5.glb'))
    expected=EXPECTED_SHIP_HASHES[e['id']][variant]
    parent_meta=json.loads(parent.with_suffix('.glb.license.json').read_text(encoding='utf-8'))
    if (hashlib.sha256(parent.read_bytes()).hexdigest()!=expected or parent_meta.get('sourceSha256')!=expected
        or parent_meta.get('license')!='PROJECT_ORIGINAL_ART' or parent_meta.get('shipBlueprintId')!=e['id']
        or parent_meta.get('variant')!=variant):
     raise RuntimeError('REFIT_PARENT_SOURCE_DRIFT:'+e['id']+':'+variant)
    # 후보 가공 전 기존 제작기가 승인 원본을 실제로 재현하는지도 검증.
    original=Builder(e);original.mobile=light;original_path,original_info=original.build()
    if hashlib.sha256(original_path.read_bytes()).hexdigest()!=expected:
     raise RuntimeError('REFIT_PARENT_REPRODUCTION_DRIFT:'+e['id']+':'+variant)
    b=Builder(e,refit,args.surface_strength,args.repair_round,args.repair_cause);b.mobile=light;p,info=b.build()
    s=trimesh.load(p,force='scene')
    if not len(s.geometry) or not np.isfinite(s.bounds).all() or not all(g.is_winding_consistent for g in s.geometry.values()):
     raise RuntimeError('BAD_REFIT_CANDIDATE:'+str(p))
    parent_roles={r['role'] for r in original_info}
    if parent_roles!=set(parent_meta['meshRoles']) or {r['role'] for r in info}-{'armor'}!=parent_roles:
     raise RuntimeError('REFIT_PARENT_ROLE_DRIFT:'+e['id']+':'+variant)
    results.append((p,s,info,parent,expected,variant))
   full,light=results
   if sum(len(g.faces) for g in light[1].geometry.values())>=sum(len(g.faces) for g in full[1].geometry.values())*.83:
    raise RuntimeError('REFIT_MOBILE_NOT_LIGHTER:'+e['id'])
   if np.max(np.abs(light[1].extents-full[1].extents)/np.maximum(1,full[1].extents))>.025:
    raise RuntimeError('REFIT_MOBILE_SILHOUETTE_DRIFT:'+e['id'])
   if {r['role'] for r in full[2]}!={r['role'] for r in light[2]}:
    raise RuntimeError('REFIT_MOBILE_ROLE_DRIFT:'+e['id'])
   for p,s,info,parent,expected,variant in results:
    roles=sorted({r['role'] for r in info})
    proof={'shipBlueprintId':e['id'],'variant':variant,'cannon':args.cannon,'cannonGeometryApplied':args.cannon!='basic' and 'cannons' in roles,'plating':args.plating,'surfaceStrength':args.surface_strength,'repairRound':args.repair_round,'repairCauses':sorted(set(args.repair_cause)),'approvedReferenceSha256':expected,'referenceComparisonVerified':True,'parentAsset':parent.name,'parentSha256':expected,'derived':True,'source':'derived from exact hash-verified V5 generator and approved original','transform':'existing hull detail and reinforcement, cannon geometry, bow and stern fittings, hatch and hoist proportions, sail seams, existing steering proportions, mast and rigging, oar and stern window proportions, role-specific PBR, representative hull cross-section interpolation and fitted curved armor, fleet-wide approved wood and role-specific candidate cloth/metal maps, tension-shaped square, triangular, gaff and batten-panel sails, longitudinal deck seams, rope lashings, lantern cages, reed bindings and stern gallery trim, turtle roof fitted tiles and sculpted existing bow ornaments, explicit vertex normals preserved across UV seams, double-sided panel duplicate removal and unit-vector verification, exposed armor rivets and reinforced culverin profile, six ship-specific stern and side ornament refinements, three lost-faction ship-specific bow and lantern fittings, candidate-only material-specific normal relief, map contrast and roughness, muted untextured metal reflection and sail/seam contrast, reduced refit protrusions preserving upgrade distinction, continuous outer hull longitudinal and section arc UV, shared curved hull boundary normals, restrained reed bindings, connected path cross sections without internal caps, embedded plank seams and softened galleon sail stitching','sourceSha256':hashlib.sha256(p.read_bytes()).hexdigest(),'triangles':sum(len(g.faces) for g in s.geometry.values()),'materialSources':{k:v for row in info for k,v in row.get('textureSources',{}).items()},'license':'PROJECT_ORIGINAL_ART','meshRoles':roles,'visualQualityApproved':False,'actualRobloxRuntimeVerified':False,'robloxPublishedVerified':False,'assetProductionStatus':'SOURCE_CANDIDATE_NATIVE_QA_PENDING'}
    p.with_suffix('.glb.license.json').write_text(json.dumps(proof,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    print('MARE_REFIT_CANDIDATE',p,proof['sourceSha256'],flush=True)
  sys.exit(0)
 if len(sys.argv)>1 and sys.argv[1]!='all':entries=[e for e in OLD if e['id'] in sys.argv[1:]]
 catalog=[]
 for e in entries:
  tick=time.time();b=Builder(e);p,info=b.build()
  s=trimesh.load(p,force='scene'); bounds=s.bounds; dims=s.extents
  if not len(s.geometry) or not np.isfinite(bounds).all() or not all(g.is_winding_consistent for g in s.geometry.values()):
   raise RuntimeError('BAD_MODEL:'+str(p))
  roles=sorted({r['role'] for r in info})
  if ('sails' not in roles) != (e['id'] in ('geobukseon','nile_papyrus')): raise RuntimeError('SHIP_SAIL_ROLE_MISMATCH:'+e['id'])
  mobile=Builder(e);mobile.mobile=True;mobilepath,mobileinfo=mobile.build()
  mobile_scene=trimesh.load(mobilepath,force='scene')
  mobiletriangles=sum(len(g.faces) for g in mobile_scene.geometry.values())
  if mobiletriangles>=sum(len(g.faces) for g in s.geometry.values())*.83: raise RuntimeError('SHIP_MOBILE_NOT_LIGHTER:'+e['id'])
  if np.max(np.abs(mobile_scene.extents-dims)/np.maximum(1,dims))>.025: raise RuntimeError('SHIP_MOBILE_SILHOUETTE_DRIFT:'+e['id'])
  if sorted({g['role'] for g in mobileinfo})!=roles: raise RuntimeError('SHIP_MOBILE_ROLE_DRIFT:'+e['id'])
  entry={'mobileModelPath':'models_mobile/'+e['id']+'.glb','mobileSha256':hashlib.sha256(mobilepath.read_bytes()).hexdigest(),'mobileTriangles':mobiletriangles,'meshRoles':roles,'id':e['id'],'name':e['name'],'faction':e['faction'],'stage':e['stage'],'targetStuds':e['targetStuds'],'modelPath':'models/'+e['id']+'.glb','sha256':hashlib.sha256(p.read_bytes()).hexdigest(),'bytes':p.stat().st_size,'meshCount':len(s.geometry),'triangles':sum(len(g.faces) for g in s.geometry.values()),'extents':dims.round(3).tolist(),'origin':'PROJECT_ORIGINAL_ART','author':'Original parametric model created for user; no external meshes used','source':'Generated geometry from original code','RobloxUploaded':False,'StudioRuntimeVerified':False,'meshes':info}
  catalog.append(entry);print(e['id'],p.stat().st_size,entry['triangles'],len(s.geometry),'elapsed',round(time.time()-tick,1),flush=True)
 (ROOT/'catalog.json').write_text(json.dumps({'modelCount':len(catalog),'entries':catalog},ensure_ascii=False,indent=2))

 # [자산 등록] 기존 업로더가 읽는 naval 원본 폴더에만 설치한다.
 # 원본 5차 제작본과 비트 단위로 다른 메시/모바일 경량 모델은 업로드하지 않는다.
 output = Path('roblox-games/mare-essentia/assets/naval')
 output.mkdir(parents=True,exist_ok=True)
 if len(entries) == len(OLD) and len(catalog) != 36:
  raise RuntimeError('MARE_V5_EXPECTED_36_SHIPS')
 published = 0
 for entry in catalog:
  ship_id=entry['id']
  full=ROOT/entry['modelPath'];mobile=ROOT/entry['mobileModelPath']
  for variant, file_path, target_name, info, tris in (
   ('full',full,ship_id+'-v5.glb',entry['sha256'],entry['triangles']),
   ('mobile',mobile,ship_id+'-v5-mobile.glb',entry['mobileSha256'],entry['mobileTriangles'])
  ):
   blob=file_path.read_bytes()
   sha=hashlib.sha256(blob).hexdigest()
   expected=EXPECTED_SHIP_HASHES[ship_id][variant]
   if sha!=expected or sha!=info:
    raise RuntimeError('MARE_V5_SOURCE_SHA256_DRIFT:'+ship_id+':'+variant)
   if blob[:4]!=b'glTF' or int.from_bytes(blob[8:12],'little')!=len(blob):
    raise RuntimeError('MARE_V5_GLB_INVALID:'+ship_id+':'+variant)
   target=output/target_name
   if target.exists() and hashlib.sha256(target.read_bytes()).hexdigest()!=sha:
    raise RuntimeError('MARE_V5_EXISTING_ASSET_DRIFT:'+target_name)
   shutil.copyfile(file_path,target)
   meta={
    'license':'PROJECT_ORIGINAL_ART',
    'author':'Original 3D geometry generated for Mare Essentia',
    'source':'directly generated original procedural geometry',
    'sourceSha256':sha,
    'shipBlueprintId':ship_id,
    'platform':'ROBLOX',
    'variant':variant,
    'meshRoles':entry['meshRoles'],
    'triangles':tris,
    'structuralGlbVerified':True,
    'actualRobloxRuntimeVerified':False,
    'visualQualityApproved':False,
    'robloxPublishedVerified':False,
    'assetProductionStatus':'SOURCE_READY_NATIVE_QA_PENDING'
   }
   proof=target.with_suffix('.glb.license.json')
   if proof.exists() and json.loads(proof.read_text())['sourceSha256']!=sha:
    raise RuntimeError('MARE_V5_EXISTING_LICENSE_DRIFT:'+target_name)
   proof.write_text(json.dumps(meta,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
   published+=1
 print('MARE_V5_SOURCE_MATCHED_MODELS='+str(published),flush=True)
