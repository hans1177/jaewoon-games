# 파일명: west-twelve/build.py
# 서양·기타 12국 선장 스킨 의상(남·여) — east-six/build.py 와 같은 구조(맞춤 뼈 + 'Cut garment body' 몸판 튜브).
# 입력: ../skinned/<nation>-garment-fit-v1.glb (fit.py 산출, 뼈 가중치 포함). 출력: <nation>-m.glb / <nation>-f.glb
# 실행: python build.py  (bpy 모듈)  — 결정적(난수 없음).
import bpy, math, sys
from pathlib import Path
from mathutils import Vector
D = Path(__file__).resolve().parent
SK = D.parent / 'skinned' if (D.parent / 'skinned').exists() else D / 'skinned'
OUT = D.parent / 'national-v2' / 'garments' if (D.parent / 'national-v2' / 'garments').exists() else D

# 문화권 실루엣: coat = 남 상의 아랫단 형태, gown = 여 치마 형태
# coat: 'doublet'(짧은 페플럼·더블릿), 'jerkin'(허벅지 중간 저킨), 'long'(무릎 아래 긴 옷), 'robe'(발목 카프탄·튜닉)
# gown: 'gown'(서양 긴 드레스, 주름), 'robe'(긴 겉옷), 'wrap'(감싸 두른 치마)
N = {
 'england':    ('jerkin',  'gown'),
 'netherlands':('jerkin',  'gown'),
 'france':     ('doublet', 'gown'),
 'denmark':    ('long',    'gown'),
 'sweden':     ('long',    'gown'),
 'venice':     ('long',    'gown'),
 'spain':      ('doublet', 'gown'),
 'portugal':   ('doublet', 'gown'),
 'new_spain':  ('doublet', 'gown'),
 'ottoman':    ('robe',    'robe'),
 'swahili':    ('robe',    'robe'),
 'malabar':    ('robe',    'wrap'),
}
KEEP = ('cut sleeve', 'sleeve facing', 'standing collar', 'pleated linen ruff', 'deep winter shoulder mantle', 'separate doublet shoulder wing')

def mat(n, c):
 # glTF 내보내기는 Principled 기본색만 쓴다(diffuse_color 만 넣으면 회색으로 나감).
 m = bpy.data.materials.new(n); m.diffuse_color = (*c, 1); m.use_nodes = True
 b = m.node_tree.nodes.get('Principled BSDF')
 b.inputs['Base Color'].default_value = (*c, 1); b.inputs['Roughness'].default_value = .78
 return m

def mesh(n, vs, fs, m, rig, groups):
 # groups: {뼈: [정점...]} 또는 {뼈: [(정점, 가중치)...]}
 d = bpy.data.meshes.new(n); d.from_pydata(vs, [], fs); d.update()
 o = bpy.data.objects.new(n, d); bpy.context.collection.objects.link(o); d.materials.append(m)
 for g, idx in groups.items():
  if not idx: continue
  vg = o.vertex_groups.new(name=g)
  if isinstance(idx[0], tuple):
   for i, w in idx:
    if w > 1e-4: vg.add([i], w, 'REPLACE')
  else: vg.add(idx, 1, 'REPLACE')
 o.modifiers.new('Skeleton', 'ARMATURE').object = rig
 for f in o.data.polygons: f.use_smooth = True
 return o

def tube(n, rings, c, rig, pleats=0, kind='skirt', offset=0, front_open=0.0):
 # east-six tube 와 같은 링 구조. kind: body→UpperTorso 전부, belt→LowerTorso 전부, skirt→높이·좌우로 다리 뼈 분배
 R = 96; vs = []; groups = {}
 for z, rx, ry in rings:
  for i in range(R):
   a = i * math.tau / R
   f = 1 + (0.025 * math.cos(3 * a + .25) + (.054 * math.cos(pleats * a) if pleats else 0))
   if kind == 'panel' and abs(math.sin(a)) > .92: f = 1
   x = offset + rx * math.cos(a) * f; y = ry * math.sin(a) * f
   vs.append((x, y, z))
   vi = len(vs) - 1
   if kind == 'body': groups.setdefault('UpperTorso' if z > .86 else 'LowerTorso', []).append((vi, 1.0))
   elif kind == 'belt': groups.setdefault('LowerTorso', []).append((vi, 1.0))
   else:
    # 치마·긴 옷: 허리는 몸통, 아래로 갈수록 다리를 일부만 따라간다(다리를 들어도 천이 찢어지지 않게 최대 45%).
    t = max(0.0, min(1.0, (.72 - z) / .80)); t = t * t * (3 - 2 * t); leg = .45 * t
    side = ('Left' if x > 0 else 'Right') + ('UpperLeg' if z > .22 else 'LowerLeg')
    groups.setdefault('LowerTorso', []).append((vi, 1 - leg))
    groups.setdefault(side, []).append((vi, leg))
 fs = [(k * R + i, k * R + (i + 1) % R, (k + 1) * R + (i + 1) % R, (k + 1) * R + i) for k in range(len(rings) - 1) for i in range(R)]
 return mesh(n, vs, fs, mat(n, c), rig, groups)

def line(n, pts, r, c, rig, g='UpperTorso'):
 cu = bpy.data.curves.new(n, 'CURVE'); cu.dimensions = '3D'; cu.bevel_depth = r; cu.bevel_resolution = 2
 s = cu.splines.new('POLY'); s.points.add(len(pts) - 1)
 for v, p in zip(s.points, pts): v.co = (*p, 1)
 ob = bpy.data.objects.new(n, cu); bpy.context.collection.objects.link(ob); cu.materials.append(mat(n, c))
 bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); bpy.context.view_layer.objects.active = ob
 bpy.ops.object.convert(target='MESH')
 ob.vertex_groups.new(name=g).add(list(range(len(ob.data.vertices))), 1, 'REPLACE')
 ob.modifiers.new('Skeleton', 'ARMATURE').object = rig
 return ob

def base_color(o):
 m = o.data.materials[0] if o.data.materials else None
 if not m: return (.5, .5, .5)
 if m.use_nodes:
  b = m.node_tree.nodes.get('Principled BSDF')
  if b: return tuple(b.inputs['Base Color'].default_value[:3])
 return tuple(m.diffuse_color[:3])

# 몸판(상체) — 남: 어깨·가슴, 허리까지. 여: 코르셋 없는 곧은 보디스(가슴 돌출 금지: ry 를 가슴에서 키우지 않는다)
BODY_M = [(.80, .272, .178), (.95, .283, .186), (1.19, .300, .190), (1.36, .360, .156), (1.43, .245, .121), (1.452, .103, .085)]
BODY_F = [(.84, .258, .170), (.95, .262, .176), (1.19, .272, .180), (1.36, .338, .150), (1.43, .236, .116), (1.452, .101, .084)]
# [v4 2026-12-24 Studio run 51491095755] 게임 블록 몸은 다리 두 개 폭이 넓어(허리 폭 ≈ 가슴 폭) 치마·옷자락이 좁으면 다리가 뚫고 나온다.
# 허리에서 곧바로 블록 다리 폭(rx≥.47, ry≥.25)까지 벌어지게 한다.
COAT = {  # 남 아랫단(허리→단)
 'doublet': [(.86, .300, .200), (.78, .470, .262), (.62, .490, .272)],
 'jerkin':  [(.86, .300, .200), (.76, .470, .262), (.46, .505, .280)],
 'long':    [(.86, .300, .200), (.76, .470, .262), (.30, .520, .292), (.08, .535, .300)],
 'robe':    [(.86, .300, .202), (.76, .475, .265), (.20, .535, .298), (-.14, .555, .308)],
}
GOWN = {  # 여 치마(허리→발목)
 'gown': [(.86, .280, .186), (.76, .480, .268), (.48, .520, .290), (.18, .560, .310), (-.24, .610, .335)],
 'robe': [(.86, .282, .188), (.76, .475, .265), (.22, .520, .292), (-.23, .550, .305)],
 'wrap': [(.86, .278, .184), (.76, .470, .262), (.22, .490, .272), (-.22, .505, .280)],
}

def widen_limbs(scale_arm=1.45, scale_leg=1.55):
 # 소매·바지(맞춤본 조각)와 팔 장식 고리를 블록 팔다리 굵기에 맞게 축 기준으로 부풀린다.
 arm = lambda sd: [Vector((sd * .34, 0, 1.43)), Vector((sd * .46, 0, 1.02)), Vector((sd * .50, 0, .68))]
 leg = lambda sd: [Vector((sd * .15, 0, .61)), Vector((sd * .17, 0, .15)), Vector((sd * .17, 0, -.30))]
 def nearest(p, poly):
  best = None
  for a, b in zip(poly, poly[1:]):
   ab = b - a; t = max(0.0, min(1.0, (p - a).dot(ab) / ab.length_squared)); q = a + ab * t
   if best is None or (p - q).length < (p - best).length: best = q
  return best
 for o in bpy.context.scene.objects:
  if o.type != 'MESH': continue
  n = o.name.lower()
  isarm = n.startswith(('cut sleeve', 'sleeve facing', 'shoulder roll', 'slashed puff', 'fur cuff', 'sleeve puff'))
  isleg = 'breeches' in n or 'trouser' in n
  if not (isarm or isleg): continue
  M = o.matrix_world.copy(); inv = M.inverted()
  for v in o.data.vertices:
   p = M @ v.co; sd = 1 if p.x >= 0 else -1
   if isarm:
    q = nearest(p, arm(sd)); k = scale_arm
    # 어깨 이음새(몸통 쪽)는 덜 부풀려 몸판과 벌어지지 않게
    if p.z > 1.30: k = 1 + (scale_arm - 1) * max(0.0, min(1.0, (1.48 - p.z) / .18))
   else:
    q = nearest(p, leg(sd)); k = scale_leg
    if p.z > .55: k = 1 + (scale_leg - 1) * max(0.0, min(1.0, (.70 - p.z) / .15))
   v.co = inv @ (q + (p - q) * k)


def radius_at(profile, z):
 # 몸판 프로필에서 높이 z 의 타원 반지름(rx, ry)
 pts = sorted(profile)
 if z <= pts[0][0]: return pts[0][1], pts[0][2]
 for (z0, a0, b0), (z1, a1, b1) in zip(pts, pts[1:]):
  if z0 <= z <= z1:
   t = (z - z0) / (z1 - z0); return a0 + (a1 - a0) * t, b0 + (b1 - b0) * t
 return pts[-1][1], pts[-1][2]

def front_arc(profile, z, a0, a1, n=14, out=.010):
 # 몸 앞면(−Y)을 따라가는 띠 점들. a: 0=오른쪽 옆구리, pi/2=정면, pi=왼쪽 옆구리
 rx, ry = radius_at(profile, z)
 return [((rx + out) * math.cos(a), -(ry + out) * math.sin(a), z) for a in [a0 + (a1 - a0) * i / (n - 1) for i in range(n)]]

def arm_ring(n, side, t, r, c, rig, w=.035):
 # 팔 축(어깨→팔꿈치) 위 t 지점의 고리(어깨 롤·소매 장식). 윗팔 뼈에 붙인다.
 p0 = Vector((side * .34, 0, 1.43)); p1 = Vector((side * .46, 0, 1.02))
 axis = (p1 - p0).normalized(); c0 = p0 + (p1 - p0) * t
 u = axis.cross(Vector((0, 1, 0))).normalized(); v = axis.cross(u).normalized()
 R = 32; vs = []; fs = []
 for k, dz in enumerate((-w, w)):
  for i in range(R):
   a = i * math.tau / R; vs.append(tuple(c0 + axis * dz + (u * math.cos(a) + v * math.sin(a)) * r))
 fs = [(i, (i + 1) % R, R + (i + 1) % R, R + i) for i in range(R)]
 g = ('Left' if side > 0 else 'Right') + 'UpperArm'
 return mesh(n, vs, fs, mat(n, c), rig, {g: list(range(len(vs)))})

def join_details(prefix='Trim details'):
 # 장식 선들을 한 메시로 묶는다(조각 수 고정 · 뼈 그룹 유지)
 obs = [o for o in bpy.context.scene.objects if o.type == 'MESH' and o.get('detail')]
 if not obs: return
 # 로블록스 가져오기는 재질이 여럿인 메시를 쪼갤 수 있다 → 장식 메시는 장식색 한 재질로 통일(조각 수 고정)
 pick = next((o for o in obs if o.name.startswith(('Front closure', 'Bodice lacing'))), obs[0])
 m0 = pick.data.materials[0]
 for o in obs:
  o.data.materials.clear(); o.data.materials.append(m0)
 bpy.ops.object.select_all(action='DESELECT')
 for o in obs: o.select_set(True)
 bpy.context.view_layer.objects.active = obs[0]
 if len(obs) > 1: bpy.ops.object.join()
 obs[0].name = prefix

def detail(o):
 o['detail'] = True; return o

# 나라별 색(겉감, 하의/치마, 장식) — 같은 맞춤본 색이 겹치는 나라를 구분
PALETTE = {
 'england':    ((.42, .07, .09), (.09, .08, .08), (.78, .60, .22)),
 'france':     ((.10, .18, .45), (.80, .74, .60), (.82, .66, .25)),
 'netherlands':((.08, .08, .09), (.22, .20, .20), (.88, .86, .80)),
 'denmark':    ((.50, .10, .10), (.20, .16, .14), (.90, .88, .84)),
 'sweden':     ((.12, .24, .50), (.24, .20, .16), (.88, .72, .18)),
 'spain':      ((.08, .07, .08), (.36, .08, .10), (.80, .64, .26)),
 'portugal':   ((.11, .30, .20), (.74, .66, .50), (.82, .66, .25)),
 'new_spain':  ((.55, .40, .26), (.30, .22, .15), (.66, .16, .12)),
}
# 나라별 디테일(1500년대 초 고증 범위의 게임 해석)
STYLE = {
 'england':    dict(guards=3, rolls=True, fur=(.36, .25, .16), girdle=True, forepart=(.80, .64, .30), puffs=True),
 'netherlands':dict(guards=0, rolls=False, fur=None, apron=True, ruff=True),
 'france':     dict(frogs=5, rolls=True, guards=2, fur=None, forepart=(.86, .80, .66), puffs=True),
 'denmark':    dict(guards=2, fur=(.82, .78, .70), hemband=True),
 'sweden':     dict(guards=2, fur=(.42, .34, .26), hemband=True),
 'venice':     dict(stole=True, guards=0, fur=(.55, .12, .14), forepart=(.84, .68, .30), opencoat=True),
 'spain':      dict(guards=4, rolls=True, peascod=True, ruff=True, forepart=(.36, .08, .10), puffs=True),
 'portugal':   dict(guards=3, rolls=True, peascod=True, forepart=(.84, .68, .28)),
 'new_spain':  dict(guards=3, rolls=True, hemband=True),
 'ottoman':    dict(frogs=7, sash=True, hemband=True, opencoat=True, forepart=(.86, .70, .28)),
 'swahili':    dict(stripes=3, sash=True, collar=True),
 'malabar':    dict(stripes=2, sash=True, diagonal=True, border=True),
}

def skirt_panel(n, profile, a0, a1, c, rig, out=.006, kind='skirt'):
 # 치마·옷자락 앞면의 다른 색 판(포어파트·앞섶 판). profile 링을 따라 a0~a1 각도 부분만 만든다(앞=-Y → 각 pi/2 기준).
 R = 16; vs = []; groups = {}
 for z, rx, ry in profile:
  for i in range(R + 1):
   a = a0 + (a1 - a0) * i / R
   x = (rx + out) * math.cos(a); y = -(ry + out) * math.sin(a)
   vs.append((x, y, z)); vi = len(vs) - 1
   if kind == 'body': groups.setdefault('UpperTorso' if z > .86 else 'LowerTorso', []).append((vi, 1.0))
   else:
    t = max(0.0, min(1.0, (.72 - z) / .80)); t = t * t * (3 - 2 * t); leg = .45 * t
    side = ('Left' if x > 0 else 'Right') + ('UpperLeg' if z > .22 else 'LowerLeg')
    groups.setdefault('LowerTorso', []).append((vi, 1 - leg)); groups.setdefault(side, []).append((vi, leg))
 W = R + 1
 fs = [(k * W + i, k * W + i + 1, (k + 1) * W + i + 1, (k + 1) * W + i) for k in range(len(profile) - 1) for i in range(R)]
 return mesh(n, vs, fs, mat(n, c), rig, groups)

def ruff(n, c, rig, z=1.445, rx=.17, ry=.15, h=.05):
 # 주름 깃(러프): 목둘레의 촘촘한 물결 고리
 return tube(n, [(z - h / 2, rx * .78, ry * .78), (z, rx, ry), (z + h / 2, rx * .80, ry * .80)], c, rig, 24, 'body')

def build(nation, gender):
 coat, gown = N[nation]
 key = f'{nation}-{gender}'
 bpy.ops.wm.read_factory_settings(use_empty=True)
 bpy.ops.import_scene.gltf(filepath=str(SK / f'{nation}-garment-fit-v1.glb'))
 rig = next(o for o in bpy.context.scene.objects if o.type == 'ARMATURE')
 upper = lower = trim = None
 for o in list(bpy.context.scene.objects):
  if o.type != 'MESH': continue
  n = o.name.lower()
  if n.endswith('silhouette'): upper = base_color(o)
  elif 'breeches' in n or 'trouser' in n: lower = lower or base_color(o)
  elif 'facing' in n or 'closure' in n or 'opening' in n: trim = trim or base_color(o)
 upper = upper or (.25, .2, .15); lower = lower or tuple(c * .8 for c in upper); trim = trim or (.72, .5, .14)
 if nation in PALETTE: upper, lower, trim = PALETTE[nation]
 for o in list(bpy.context.scene.objects):
  if o.type != 'MESH': continue
  n = o.name.lower()
  keep = n.startswith(KEEP) or (gender == 'm' and ('breeches' in n or 'trouser' in n))
  if not o.vertex_groups: keep = False  # 뼈 표시용 Icosphere 등
  if not keep: bpy.data.objects.remove(o, do_unlink=True)
 dark = tuple(c * .55 for c in upper)
 cream = (.80, .72, .58)
 if gender == 'm':
  tube('Cut garment body ' + key, BODY_M, upper, rig, 3, 'body')
  tube('Coat skirt ' + key, COAT[coat], upper, rig, 6 if coat in ('long', 'robe') else 4, 'skirt')
  tube('Waist belt ' + key, [(.90, .292, .198), (.84, .296, .201)], dark, rig, 0, 'belt')
  st = STYLE[nation]
  detail(line('Front closure', [(0, -.196, 1.40), (0, -.198, 1.10), (0, -.200, .88)], .012, trim, rig))
  for z in (1.30, 1.18, 1.06, .96):
   detail(line('Button', [(-.012, -.203, z), (.012, -.203, z)], .016, trim, rig))
  for k in range(st.get('guards', 0)):  # 가슴 가로 장식띠(guards)
   z = 1.24 - k * .09
   detail(line('Chest guard', front_arc(BODY_M, z, .35, math.pi - .35), .008, trim, rig))
  for k in range(st.get('frogs', 0)):  # 매듭 여밈(프로깅)
   z = 1.32 - k * (.42 / max(1, st['frogs'] - 1))
   detail(line('Frog closure', [(-.07, -.20, z), (-.02, -.205, z + .01), (.02, -.205, z + .01), (.07, -.20, z)], .009, trim, rig))
  if st.get('peascod'):  # 스페인식 앞섶 곡선
   detail(line('Peascod front', [(-.17, -.17, 1.38), (-.06, -.205, 1.05), (0, -.215, .90), (.06, -.205, 1.05), (.17, -.17, 1.38)], .007, trim, rig))
  if st.get('rolls'):  # 어깨 롤(윙)
   for sd in (-1, 1): arm_ring('Shoulder roll', sd, .10, .155, trim, rig, .03)
  if st.get('ruff'): ruff('Ruff collar ' + key, (.94, .93, .90), rig)
  if st.get('puffs'):  # 트임 소매: 안감색 부풂 고리
   for sd in (-1, 1):
    for t in (.35, .55): arm_ring('Slashed puff', sd, t, .128, st.get('forepart') or trim, rig, .022)
  if st.get('opencoat'):  # 앞이 열린 긴 겉옷: 앞섶 단 장식 + 안쪽 판
   skirt_panel('Coat inner panel ' + key, COAT[coat], math.pi / 2 - .30, math.pi / 2 + .30, st.get('forepart') or trim, rig)
   for sx in (-.075, .075): detail(line('Coat front edge', [(sx, -.20, 1.40), (sx * 1.15, -.21, .86), (sx * 1.5, -.25, COAT[coat][-1][0] + .02)], .010, trim, rig, 'LowerTorso'))
  if st.get('collar'):  # 스와힐리 칸주 자수 깃
   detail(line('Embroidered collar', [(-.10, -.12, 1.44), (0, -.17, 1.36), (.10, -.12, 1.44)], .012, trim, rig))
   detail(line('Collar tassel', [(.02, -.19, 1.34), (.03, -.205, 1.20)], .007, trim, rig))
  hem = COAT[coat][-1]
  if st.get('hemband') or st.get('fur'):  # 단 장식/모피 단
   fc = st.get('fur') or trim
   tube('Hem band ' + key, [(hem[0] + .05, hem[1] + .004, hem[2] + .004), (hem[0] - .005, hem[1] + .012, hem[2] + .012)], fc, rig, 0, 'skirt')
  if st.get('sash'):  # 넓은 허리띠
   tube('Wide sash ' + key, [(.96, .296, .203), (.80, .304, .208)], trim, rig, 0, 'belt')
  if st.get('stole'):  # 베네치아 어깨 스톨
   detail(line('Shoulder stole', [(-.20, -.12, 1.44), (-.12, -.20, 1.20), (-.10, -.24, .70)], .022, st.get('fur') or trim, rig))
  for k in range(st.get('stripes', 0)):  # 직조 줄무늬 단
   z = hem[0] + .06 + k * .07
   rx, ry = COAT[coat][-2][1], COAT[coat][-2][2]
   tube(f'Woven stripe {k} ' + key, [(z + .015, rx + .02, ry + .015), (z - .015, rx + .022, ry + .016)], trim, rig, 0, 'skirt')
 else:
  tube('Cut garment body ' + key, BODY_F, upper, rig, 3, 'body')
  tube('Long skirt ' + key, GOWN[gown], lower if gown != 'robe' else upper, rig, 22 if gown == 'gown' else 10, 'panel' if gown == 'gown' else 'skirt')
  tube('Waist sash ' + key, [(.90, .268, .184), (.83, .272, .187)], trim, rig, 0, 'belt')
  st = STYLE[nation]
  detail(line('Square neckline', [(-.13, -.150, 1.40), (-.12, -.176, 1.30), (.12, -.176, 1.30), (.13, -.150, 1.40)], .012, cream, rig))
  detail(line('Bodice lacing', [(0, -.188, 1.29), (0, -.190, .92)], .006, trim, rig))
  for k in range(5):
   z = 1.25 - k * .075
   detail(line('Lacing cross', [(-.025, -.190, z), (.025, -.192, z - .03)], .005, trim, rig))
  if st.get('forepart') and gown in ('gown', 'robe'):  # 치마 앞 다른 색 판(포어파트)
   skirt_panel('Forepart ' + key, GOWN[gown], math.pi / 2 - .42, math.pi / 2 + .42, st['forepart'], rig)
  if st.get('ruff'): ruff('Ruff collar ' + key, (.94, .93, .90), rig, 1.44, .15, .13, .04)
  if st.get('puffs'):
   for sd in (-1, 1): arm_ring('Slashed puff', sd, .40, .122, st.get('forepart') or trim, rig, .02)
  if st.get('border'):  # 말라바르 금테 감은 치마 단
   last = GOWN[gown][-1]
   tube('Gold border ' + key, [(last[0] + .07, last[1] + .006, last[2] + .006), (last[0] + .02, last[1] + .010, last[2] + .010)], (.86, .70, .28), rig, 0, 'skirt')
  if st.get('girdle'):  # 허리에서 늘어진 장식 사슬(거들)
   detail(line('Girdle chain', [(.0, -.275, .84), (.01, -.30, .62), (.0, -.33, .40)], .010, (.75, .62, .30), rig, 'LowerTorso'))
  if st.get('apron'):  # 네덜란드식 앞치마
   tube('Apron ' + key, [(.84, .20, .19), (.40, .23, .25)], cream, rig, 0, 'skirt')
  if st.get('fur') and gown == 'gown':  # 소매 끝 모피 접단
   for sd in (-1, 1): arm_ring('Fur cuff', sd, .98, .13, st['fur'], rig, .04)
  if st.get('rolls'):
   for sd in (-1, 1): arm_ring('Sleeve puff', sd, .12, .15, trim, rig, .03)
  if st.get('diagonal') or st.get('stole'):  # 어깨 걸친 천(말라바르 웃천·베네치아 스톨)
   detail(line('Shoulder cloth', [(.20, -.10, 1.44), (.05, -.20, 1.20), (-.18, -.20, .95)], .020, cream if st.get('diagonal') else trim, rig))
  for k in range(st.get('stripes', 0)):
   z = -.10 + k * .07
   rx, ry = radius_at([(r[0], r[1], r[2]) for r in GOWN[gown]], z)
   tube(f'Woven stripe {k} ' + key, [(z + .015, rx + .012, ry + .012), (z - .015, rx + .013, ry + .013)], trim, rig, 0, 'skirt')
  if st.get('hemband') or st.get('fur'):
   last = GOWN[gown][-1]
   tube('Hem band ' + key, [(last[0] + .05, last[1] + .005, last[2] + .005), (last[0] - .004, last[1] + .012, last[2] + .012)], st.get('fur') or trim, rig, 0, 'skirt')
 for o in bpy.context.scene.objects:
  ln = o.name.lower()
  if o.type == 'MESH' and o.data.materials and not o.get('detail'):
   if ln.startswith('cut sleeve'): o.data.materials[0] = mat(o.name, upper)
   elif ln.startswith(('sleeve facing', 'standing collar', 'separate doublet shoulder wing')): o.data.materials[0] = mat(o.name, trim)
   elif 'breeches' in ln or 'trouser' in ln: o.data.materials[0] = mat(o.name, lower)
 widen_limbs()
 join_details()
 out = OUT / f'{nation}-skin3-{gender}.glb'
 bpy.ops.export_scene.gltf(filepath=str(out), export_format='GLB', export_yup=True)
 meshes = sum(1 for o in bpy.context.scene.objects if o.type == 'MESH')
 print('BUILT', key, 'meshes', meshes)

if __name__ == '__main__':
 only = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else list(N)
 for nation in only:
  for g in ('m', 'f'): build(nation, g)
