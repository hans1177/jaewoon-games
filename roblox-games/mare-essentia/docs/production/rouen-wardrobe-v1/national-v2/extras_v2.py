# 파일명: national-v2/extras_v2.py
# 12국 선장 모자(남)·머리쓰개(여)·신발·장신구 v2 — 1500년대 초 나라별 고증 범위의 게임 해석.
# 기존 extras.py 와 같은 좌표 규칙(모자 바닥 z=0·머리 위, 신발 바닥 z=0·앞=-Y, 장신구 원점 중심).
# 출력: extras/captain_<nation>_<slot>_v2.glb (+ 여성 머리쓰개 captain_<nation>_hat_f_v2.glb). 결정적.
from pathlib import Path
import bpy, math
D = Path(__file__).resolve().parent / 'extras'
D.mkdir(exist_ok=True)

# hat(남), hood(여), shoe, acc, 색(주색, 보조색, 금속)
S = {
 'england':    ('flatcap', 'gable',  'duckbill', 'pouch',  (.12, .10, .10), (.42, .07, .09), (.82, .66, .26)),
 'netherlands':('flatcap', 'coif',   'duckbill', 'pouch',  (.07, .07, .08), (.88, .86, .80), (.75, .72, .66)),
 'france':     ('flatcap', 'french', 'duckbill', 'pouch',  (.10, .18, .45), (.92, .90, .86), (.84, .68, .26)),
 'denmark':    ('fur',     'coif',   'boot',     'pouch',  (.30, .22, .16), (.50, .10, .10), (.78, .74, .68)),
 'sweden':     ('fur',     'coif',   'boot',     'pouch',  (.38, .30, .22), (.12, .24, .50), (.88, .72, .18)),
 'venice':     ('beret',   'french', 'slipper',  'pouch',  (.46, .10, .14), (.30, .08, .16), (.86, .70, .30)),
 'spain':      ('flatcap', 'french', 'slipper',  'pouch',  (.08, .07, .08), (.36, .08, .10), (.82, .66, .26)),
 'portugal':   ('flatcap', 'french', 'slipper',  'pouch',  (.11, .30, .20), (.74, .66, .50), (.84, .68, .26)),
 'new_spain':  ('morion',  'veil',   'boot',     'pouch',  (.62, .62, .64), (.55, .40, .26), (.80, .62, .24)),
 'ottoman':    ('turban',  'veil',   'pointed',  'dagger', (.92, .90, .84), (.05, .30, .22), (.86, .70, .28)),
 'swahili':    ('kofia',   'veil',   'sandal',   'dagger', (.94, .92, .86), (.36, .22, .12), (.80, .62, .26)),
 'malabar':    ('wrap',    'veil',   'sandal',   'amulet', (.92, .86, .70), (.62, .18, .12), (.86, .70, .28)),
}

def clear():
 bpy.ops.wm.read_factory_settings(use_empty=True)

def mat(name, c, rough=.75, metal=0.):
 m = bpy.data.materials.new(name); m.diffuse_color = (*c, 1); m.use_nodes = True
 b = m.node_tree.nodes.get('Principled BSDF')
 b.inputs['Base Color'].default_value = (*c, 1); b.inputs['Roughness'].default_value = rough; b.inputs['Metallic'].default_value = metal
 return m

def obj(name, vs, fs, c, rough=.75, metal=0.):
 m = bpy.data.meshes.new(name); m.from_pydata(vs, [], fs); m.update()
 o = bpy.data.objects.new(name, m); bpy.context.collection.objects.link(o); m.materials.append(mat(name, c, rough, metal))
 for f in m.polygons: f.use_smooth = True
 return o

def loft(name, rings, c, n=40, cap=True, wob=0., rough=.75, metal=0., shape=None):
 # rings: (z, cx, cy, rx, ry). shape(angle, ring_index) -> 반지름 배율(앞코 모양 등)
 vs = []; fs = []
 for k, (z, cx, cy, rx, ry) in enumerate(rings):
  for i in range(n):
   a = i * math.tau / n
   f = 1 + wob * math.cos(6 * a) + (shape(a, k) - 1 if shape else 0)
   vs.append((cx + rx * math.cos(a) * f, cy + ry * math.sin(a) * f, z))
 for j in range(len(rings) - 1):
  fs += [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for i in range(n)]
 if cap: fs += [tuple(reversed(range(n))), tuple(range(len(vs) - n, len(vs)))]
 return obj(name, vs, fs, c, rough, metal)

def rope(name, pts, r, c, rough=.7, metal=0.):
 cu = bpy.data.curves.new(name, 'CURVE'); cu.dimensions = '3D'; cu.bevel_depth = r; cu.bevel_resolution = 3
 s = cu.splines.new('POLY'); s.points.add(len(pts) - 1)
 for v, p in zip(s.points, pts): v.co = (*p, 1)
 o = bpy.data.objects.new(name, cu); bpy.context.collection.objects.link(o); cu.materials.append(mat(name, c, rough, metal))
 bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o
 bpy.ops.object.convert(target='MESH')
 return o

def ball(name, p, r, c, rough=.35, metal=.6):
 bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10, radius=r, location=p)
 o = bpy.context.active_object; o.name = name; o.data.materials.append(mat(name, c, rough, metal))
 return o

def save(name):
 bpy.ops.export_scene.gltf(filepath=str(D / (name + '.glb')), export_format='GLB', export_yup=True)

# ---------- 남자 모자 ----------
def hat(style, c1, c2, metal):
 if style == 'flatcap':  # 튜더·르네상스 납작 모자: 넓은 납작 크라운 + 좁은 챙 + 깃털 + 보석 브로치
  loft('Flat cap brim', [(.000, 0, 0, .215, .200), (.018, 0, 0, .205, .190)], c1, wob=.03)
  loft('Flat cap crown', [(.018, 0, 0, .175, .160), (.050, 0, 0, .225, .205), (.080, 0, 0, .215, .195), (.092, 0, 0, .120, .110)], c1, wob=.045)
  loft('Cap band', [(.016, 0, 0, .178, .163), (.034, 0, 0, .180, .165)], c2)
  rope('Ostrich feather', [(.12, .05, .07), (.18, .10, .13), (.20, .16, .17), (.17, .21, .19)], .018, (.95, .94, .90))
  ball('Cap brooch', (.14, -.11, .05), .022, metal)
 elif style == 'fur':  # 북유럽 모피 모자: 원통 + 접어 올린 모피 띠
  loft('Fur hat crown', [(.0, 0, 0, .168, .152), (.20, 0, 0, .160, .146), (.235, 0, 0, .110, .100)], c2, wob=.02)
  loft('Fur turned band', [(.0, 0, 0, .190, .174), (.075, 0, 0, .196, .180), (.090, 0, 0, .170, .156)], c1, wob=.06, rough=.95)
  ball('Hat clasp', (0, -.19, .045), .018, metal)
 elif style == 'beret':  # 베네치아 베레타: 둥글게 부푼 부드러운 모자
  loft('Beretta crown', [(.0, 0, 0, .170, .155), (.05, 0, 0, .225, .210), (.11, 0, 0, .205, .190), (.145, 0, 0, .070, .065)], c1, wob=.02)
  loft('Beretta band', [(.0, 0, 0, .174, .159), (.022, 0, 0, .176, .161)], metal, metal=.5, rough=.4)
 elif style == 'morion':  # 신대륙 모리온 투구: 위로 휜 챙 + 볏
  loft('Morion brim', [(.0, 0, 0, .250, .200), (.012, 0, 0, .245, .195)], c1, metal=.8, rough=.35,
       shape=lambda a, k: 1 + .0 * a)
  loft('Morion bowl', [(.010, 0, 0, .170, .155), (.12, 0, 0, .160, .148), (.20, 0, 0, .090, .085), (.225, 0, 0, .020, .020)], c1, metal=.8, rough=.35)
  vs = []; fs = []
  for i in range(13):  # 앞뒤로 흐르는 볏(얇은 판)
   t = i / 12; y = -.17 + .34 * t; z = .17 + .09 * math.sin(math.pi * t)
   vs += [(-.006, y, .12), (.006, y, .12), (.006, y, z), (-.006, y, z)]
  for i in range(12): fs += [(4*i+k, 4*i+(k+1)%4, 4*(i+1)+(k+1)%4, 4*(i+1)+k) for k in range(4)]
  obj('Morion comb', vs, fs, c1, .35, .8)
  for sd in (-1, 1): ball('Brim rivet', (sd * .16, -.12, .02), .012, metal)
 elif style == 'turban':  # 오스만 터번: 크게 감은 구 + 깃장식(소르구치) + 보석
  loft('Turban wrap', [(.0, 0, 0, .180, .165), (.06, 0, 0, .235, .220), (.15, 0, 0, .240, .225), (.23, 0, 0, .180, .170), (.27, 0, 0, .060, .060)], c1, wob=.07, n=48)
  for k in range(4):
   z = .04 + k * .055
   loft(f'Turban fold {k}', [(z, 0, 0, .222 + .008 * math.sin(k), .208), (z + .012, 0, 0, .224, .210)], tuple(x * .9 for x in c1), wob=.05)
  loft('Inner cap', [(.20, 0, 0, .110, .100), (.30, 0, 0, .070, .065), (.33, 0, 0, .020, .020)], c2)
  rope('Sorguc plume', [(0, -.20, .12), (0, -.22, .26), (.02, -.18, .36)], .016, (.96, .95, .92))
  ball('Plume jewel', (0, -.235, .12), .028, (.70, .08, .10), rough=.2, metal=.3)
  loft('Jewel mount', [(.10, 0, -.236, .036, .010), (.14, 0, -.236, .036, .010)], metal, metal=.8, rough=.3)
 elif style == 'kofia':  # 스와힐리 코피아: 낮은 원통 + 자수 띠
  loft('Kofia cap', [(.0, 0, 0, .172, .158), (.10, 0, 0, .170, .156), (.115, 0, 0, .160, .148)], c1)
  for k in range(3):
   z = .015 + k * .032
   loft(f'Kofia embroidery {k}', [(z, 0, 0, .174, .160), (z + .012, 0, 0, .174, .160)], c2 if k % 2 == 0 else metal)
 else:  # 말라바르 낮게 감은 천
  loft('Head wrap', [(.0, 0, 0, .185, .170), (.06, 0, 0, .205, .190), (.11, 0, 0, .180, .168), (.135, 0, 0, .080, .075)], c1, wob=.06)
  rope('Wrap end', [(.15, .10, .05), (.20, .16, .03), (.21, .22, -.02)], .025, c1)
  loft('Wrap border', [(.012, 0, 0, .188, .173), (.026, 0, 0, .190, .175)], c2)

# ---------- 여자 머리쓰개 ----------
def hood(style, c1, c2, metal):
 if style == 'gable':  # 튜더 게이블 후드: 오각 테 + 뒤로 늘어진 베일
  rope('Gable frame', [(-.17, -.10, -.05), (-.15, -.16, .08), (0, -.19, .17), (.15, -.16, .08), (.17, -.10, -.05)], .022, metal, metal=.4)
  loft('Hood cap', [(.0, 0, .02, .176, .165), (.10, 0, .02, .170, .160), (.17, 0, .03, .080, .075)], c2)
  vs = []; fs = []
  for i in range(9):  # 뒤 베일(얇은 판, 어깨까지)
   t = i / 8; z = .12 - .34 * t; w = .16 + .05 * t
   vs += [(-w, .17 + .03 * t, z), (w, .17 + .03 * t, z)]
  for i in range(8): fs.append((2*i, 2*i+1, 2*i+3, 2*i+2))
  obj('Back veil', vs, fs, c1)
 elif style == 'french':  # 프렌치 후드: 초승달 테 + 진주 줄 + 짧은 베일
  loft('Hood cap', [(.0, 0, .03, .175, .164), (.09, 0, .03, .168, .158), (.15, 0, .04, .070, .066)], c1)
  rope('Crescent', [(-.17, .00, -.02), (-.14, .02, .12), (0, .04, .18), (.14, .02, .12), (.17, .00, -.02)], .026, c2)
  for i in range(9):
   a = math.pi * i / 8; ball('Pearl', (-.15 * math.cos(a), -.05 + .02 * math.sin(a), .11 * math.sin(a) + .02), .012, (.95, .94, .90), .3, .1)
  vs = []; fs = []
  for i in range(7):
   t = i / 6; z = .10 - .22 * t; w = .15 + .03 * t
   vs += [(-w, .18 + .02 * t, z), (w, .18 + .02 * t, z)]
  for i in range(6): fs.append((2*i, 2*i+1, 2*i+3, 2*i+2))
  obj('Short veil', vs, fs, (.08, .07, .08))
 elif style == 'coif':  # 북유럽 흰 린넨 코이프 + 턱끈
  loft('Linen coif', [(-.08, 0, .03, .178, .170), (.02, 0, .02, .186, .176), (.12, 0, .02, .170, .160), (.18, 0, .03, .070, .066)], c2, wob=.015, rough=.9)
  rope('Chin tie', [(-.17, -.02, -.07), (-.10, -.10, -.18), (0, -.12, -.21), (.10, -.10, -.18), (.17, -.02, -.07)], .010, c2)
  loft('Coif edge', [(-.08, 0, .03, .182, .174), (-.065, 0, .03, .184, .176)], c1)
 else:  # 머릿수건·베일(오스만·스와힐리·말라바르·신대륙)
  loft('Head scarf', [(-.05, 0, .02, .186, .178), (.06, 0, .02, .200, .188), (.15, 0, .03, .150, .140), (.20, 0, .03, .050, .048)], c2, wob=.03)
  vs = []; fs = []
  for i in range(9):
   t = i / 8; z = .02 - .30 * t; w = .19 + .06 * t
   vs += [(-w, .10 + .10 * t, z), (w, .10 + .10 * t, z)]
  for i in range(8): fs.append((2*i, 2*i+1, 2*i+3, 2*i+2))
  obj('Scarf drape', vs, fs, c2)
  loft('Scarf band', [(.0, 0, .02, .190, .181), (.018, 0, .02, .192, .183)], metal, metal=.5, rough=.4)

# ---------- 신발 ----------
def shoe(style, c1, c2, metal, side):
 dark = tuple(x * .45 for x in c1)
 # 앞=-Y. 바닥 z=0. 길이 ±.155, 폭 ±.088(기존 좌표계)
 if style == 'duckbill':  # 튜더 오리부리 구두: 넓은 네모 앞코 + 낮은 갑피 + 끈 + 트임
  toe = lambda a, k: 1 + .22 * max(0., -math.sin(a)) * abs(math.cos(a))
  loft('Sole', [(0, 0, -.005, .092, .158), (.018, 0, -.005, .094, .160)], dark, shape=toe, rough=.8)
  loft('Upper', [(.018, 0, -.005, .090, .156), (.045, 0, -.015, .086, .145), (.070, 0, .020, .070, .090), (.078, 0, .035, .062, .066)], c1, shape=toe, cap=False, rough=.6)
  rope('Instep strap', [(-.075, -.02, .07), (0, -.03, .085), (.075, -.02, .07)], .010, c1)
  ball('Strap buckle', (side * .074, -.02, .07), .012, metal)
  for i in range(3): rope('Toe slash', [(-.04 + .04 * i, -.135, .04), (-.04 + .04 * i, -.110, .055)], .006, c2)
 elif style == 'boot':  # 접단 장화
  loft('Sole', [(0, 0, -.010, .086, .156), (.020, 0, -.010, .088, .158)], dark, rough=.8)
  loft('Heel', [(0, 0, .105, .060, .040), (.032, 0, .105, .062, .042)], dark)
  loft('Boot upper', [(.020, 0, -.010, .084, .152), (.060, 0, -.020, .078, .130), (.110, 0, .020, .068, .080), (.30, 0, .030, .074, .078)], c1, cap=False, rough=.55)
  loft('Turned cuff', [(.27, 0, .030, .086, .090), (.36, 0, .030, .098, .102), (.38, 0, .030, .094, .098)], c2, cap=False)
  ball('Cuff stud', (side * .09, .03, .30), .010, metal)
 elif style == 'slipper':  # 부드러운 가죽 구두 + 버클
  loft('Sole', [(0, 0, -.005, .084, .154), (.016, 0, -.005, .086, .156)], dark)
  loft('Upper', [(.016, 0, -.005, .083, .152), (.050, 0, -.020, .078, .136), (.080, 0, .025, .062, .072)], c1, cap=False, rough=.5)
  loft('Vamp trim', [(.062, 0, -.060, .060, .020), (.070, 0, -.060, .060, .020)], c2)
  loft('Buckle', [(.075, 0, -.085, .024, .008), (.085, 0, -.085, .024, .008)], metal, metal=.8, rough=.3)
 elif style == 'pointed':  # 오스만 뾰족 위로 휜 앞코
  vs0 = [(0, 0, 0)]
  loft('Sole', [(0, 0, -.010, .080, .150), (.016, 0, -.010, .082, .152)], dark)
  loft('Upper', [(.016, 0, -.010, .080, .150), (.055, 0, -.025, .074, .125), (.085, 0, .020, .060, .068)], c1, cap=False, rough=.5)
  rope('Upturned toe', [(0, -.150, .020), (0, -.185, .040), (0, -.200, .075)], .022, c1)
  rope('Toe stitch', [(-.05, -.10, .05), (0, -.13, .06), (.05, -.10, .05)], .006, metal)
 else:  # 샌들: 바닥 + 엄지 끈 + 발등 끈
  loft('Sole', [(0, 0, -.005, .086, .156), (.020, 0, -.005, .088, .158)], dark, rough=.85)
  rope('Toe post', [(side * .03, -.115, .020), (side * .03, -.10, .045), (0, -.05, .060), (-side * .06, -.02, .040)], .010, c1)
  rope('Ankle strap', [(-.07, .06, .030), (0, .09, .060), (.07, .06, .030)], .011, c1)
  ball('Strap bead', (0, -.05, .062), .012, metal)

# ---------- 장신구 ----------
def accessory(style, c1, c2, metal):
 if style == 'pouch':  # 허리 주머니 + 론델 단검
  loft('Belt pouch', [(-.090, 0, 0, .058, .026), (-.070, 0, 0, .084, .044), (.025, 0, 0, .086, .046), (.062, 0, .004, .068, .030)], c1, rough=.7)
  loft('Pouch flap', [(.018, 0, -.033, .068, .018), (.064, 0, -.022, .071, .022)], tuple(x * .8 for x in c1))
  ball('Flap button', (0, -.050, .035), .012, metal)
  rope('Dagger blade', [(.14, 0, .00), (.14, 0, -.20)], .012, (.80, .82, .84), rough=.25, metal=.9)
  loft('Dagger guard', [(.005, .14, 0, .010, .040), (.015, .14, 0, .010, .040)], metal, metal=.8, rough=.3)
  rope('Dagger grip', [(.14, 0, .015), (.14, 0, .085)], .014, (.30, .20, .12))
  ball('Dagger pommel', (.14, 0, .095), .020, metal)
 elif style == 'dagger':  # 잠비야(휜 단검) + 허리띠 고리
  rope('Curved scabbard', [(0, 0, .09), (.01, -.01, .02), (.03, -.012, -.06), (.07, -.01, -.12), (.11, 0, -.14)], .026, c2)
  rope('Hilt', [(0, 0, .09), (0, 0, .16)], .018, (.92, .88, .78))
  ball('Hilt cap', (0, 0, .17), .026, metal)
  for z in (.05, -.03): loft('Scabbard ring', [(z, 0, 0, .032, .030), (z + .012, 0, 0, .032, .030)], metal, metal=.8, rough=.3)
 else:  # 말라바르 목걸이 부적
  pts = [(.12 * math.cos(math.pi * (i / 12)), -.03 * math.sin(math.pi * (i / 12)), -.10 * math.sin(math.pi * (i / 12))) for i in range(13)]
  rope('Neck chain', pts, .006, metal, metal=.8, rough=.3)
  ball('Amulet', (0, -.03, -.11), .028, metal)
  ball('Amulet stone', (0, -.055, -.11), .014, (.10, .35, .20), .2, .2)

if __name__ == '__main__':
 import sys
 only = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else list(S)
 for k in only:
  hs, hd, sh, ac, c1, c2, mt = S[k]
  clear(); hat(hs, c1, c2, mt); save(f'captain_{k}_hat_v2')
  clear(); hood(hd, c1, c2, mt); save(f'captain_{k}_hat_f_v2')
  for hand, side in (('left', 1), ('right', -1)):
   shoe_c = {'pointed': (.80, .60, .16), 'sandal': (.42, .28, .16)}.get(sh, (.32, .22, .14) if k == 'new_spain' else c1)
   clear(); shoe(sh, shoe_c, c2, mt, side); save(f'captain_{k}_shoe_{hand}_v2')
  clear(); accessory(ac, c1 if ac != 'pouch' else (.34, .22, .13), c2, mt); save(f'captain_{k}_accessory_v2')
  print('EXTRAS', k)
