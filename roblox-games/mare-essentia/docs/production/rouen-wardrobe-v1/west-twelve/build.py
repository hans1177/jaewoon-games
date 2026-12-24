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
KEEP = ('cut sleeve', 'sleeve facing', 'standing collar', 'pleated linen ruff', 'deep winter shoulder mantle')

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
COAT = {  # 남 아랫단(허리→단)
 'doublet': [(.86, .283, .190), (.78, .300, .200), (.66, .318, .212)],
 'jerkin':  [(.86, .285, .190), (.70, .306, .203), (.48, .332, .220)],
 'long':    [(.86, .288, .192), (.62, .318, .208), (.30, .352, .226), (.10, .368, .232)],
 'robe':    [(.86, .290, .194), (.58, .322, .210), (.20, .360, .228), (-.12, .382, .238)],
}
GOWN = {  # 여 치마(허리→발목)
 'gown': [(.86, .262, .178), (.74, .300, .205), (.48, .360, .240), (.18, .405, .262), (-.24, .455, .286)],
 'robe': [(.86, .266, .180), (.62, .300, .200), (.22, .345, .222), (-.23, .372, .236)],
 'wrap': [(.86, .262, .176), (.62, .282, .190), (.22, .305, .200), (-.22, .318, .206)],
}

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
  line('Front closure', [(0, -.196, 1.40), (0, -.198, 1.10), (0, -.200, .88)], .012, trim, rig)
  for z in (1.30, 1.18, 1.06, .96):
   line('Button', [(-.012, -.201, z), (.012, -.201, z)], .014, trim, rig)
 else:
  tube('Cut garment body ' + key, BODY_F, upper, rig, 3, 'body')
  tube('Long skirt ' + key, GOWN[gown], lower if gown != 'robe' else upper, rig, 22 if gown == 'gown' else 10, 'panel' if gown == 'gown' else 'skirt')
  tube('Waist sash ' + key, [(.90, .268, .184), (.83, .272, .187)], trim, rig, 0, 'belt')
  line('Square neckline', [(-.13, -.150, 1.40), (-.12, -.176, 1.30), (.12, -.176, 1.30), (.13, -.150, 1.40)], .012, cream, rig)
 for o in bpy.context.scene.objects:
  if o.type == 'MESH' and o.name.lower().startswith(('cut sleeve', 'sleeve facing')) and o.data.materials:
   o.data.materials[0] = mat(o.name, upper if o.name.lower().startswith('cut sleeve') else trim)
 out = OUT / f'{nation}-skin-{gender}.glb'
 bpy.ops.export_scene.gltf(filepath=str(out), export_format='GLB', export_yup=True)
 meshes = sum(1 for o in bpy.context.scene.objects if o.type == 'MESH')
 print('BUILT', key, 'meshes', meshes)

if __name__ == '__main__':
 only = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else list(N)
 for nation in only:
  for g in ('m', 'f'): build(nation, g)
