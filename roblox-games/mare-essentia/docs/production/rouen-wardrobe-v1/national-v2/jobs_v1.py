# 파일명: national-v2/jobs_v1.py
# 출신(직업) 10종 선장 장신구 — 허리에 차는 직업 도구. 성직자는 지역 종교별 4종(가톨릭·이슬람·불교·힌두).
# 기존 장신구와 같은 좌표(원점 중심, 앞=-Y, 위=+Z). 출력: extras/captain_job_<id>.glb. 결정적.
from pathlib import Path
import bpy, math
D = Path(__file__).resolve().parent / 'extras'
D.mkdir(exist_ok=True)
WOOD, LEATHER, IRON, GOLD, CLOTH = (.36, .24, .13), (.34, .22, .13), (.70, .72, .74), (.86, .70, .28), (.84, .80, .70)

def clear(): bpy.ops.wm.read_factory_settings(use_empty=True)
def mat(n, c, rough=.7, metal=0.):
 m = bpy.data.materials.new(n); m.diffuse_color = (*c, 1); m.use_nodes = True
 b = m.node_tree.nodes.get('Principled BSDF'); b.inputs['Base Color'].default_value = (*c, 1)
 b.inputs['Roughness'].default_value = rough; b.inputs['Metallic'].default_value = metal
 return m
def obj(n, vs, fs, c, rough=.7, metal=0.):
 me = bpy.data.meshes.new(n); me.from_pydata(vs, [], fs); me.update(); o = bpy.data.objects.new(n, me)
 bpy.context.collection.objects.link(o); me.materials.append(mat(n, c, rough, metal))
 for f in me.polygons: f.use_smooth = True
 return o
def loft(n, rings, c, nseg=28, rough=.7, metal=0.):  # rings: (z, cx, cy, rx, ry)
 vs = []; fs = []
 for z, cx, cy, rx, ry in rings:
  for i in range(nseg):
   a = i * math.tau / nseg; vs.append((cx + rx * math.cos(a), cy + ry * math.sin(a), z))
 for j in range(len(rings) - 1): fs += [(j*nseg+i, j*nseg+(i+1)%nseg, (j+1)*nseg+(i+1)%nseg, (j+1)*nseg+i) for i in range(nseg)]
 fs += [tuple(reversed(range(nseg))), tuple(range(len(vs) - nseg, len(vs)))]
 return obj(n, vs, fs, c, rough, metal)
def rope(n, pts, r, c, rough=.7, metal=0.):
 cu = bpy.data.curves.new(n, 'CURVE'); cu.dimensions = '3D'; cu.bevel_depth = r; cu.bevel_resolution = 3
 s = cu.splines.new('POLY'); s.points.add(len(pts) - 1)
 for v, p in zip(s.points, pts): v.co = (*p, 1)
 o = bpy.data.objects.new(n, cu); bpy.context.collection.objects.link(o); cu.materials.append(mat(n, c, rough, metal))
 bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o
 bpy.ops.object.convert(target='MESH'); return o
def box(n, ctr, size, c, rough=.7, metal=0.):
 bpy.ops.mesh.primitive_cube_add(size=1, location=ctr); o = bpy.context.active_object; o.name = n
 o.scale = size; bpy.ops.object.transform_apply(scale=True); o.data.materials.append(mat(n, c, rough, metal)); return o
def ball(n, p, r, c, rough=.4, metal=.3):
 bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=8, radius=r, location=p)
 o = bpy.context.active_object; o.name = n; o.data.materials.append(mat(n, c, rough, metal)); return o
def bead_loop(n, r, count, br, c, drop=.06, rough=.4, metal=.1):
 # 앞으로 늘어진 염주 고리(허리 앞)
 for i in range(count):
  a = math.tau * i / count; x = r * math.cos(a); z = -drop * (1 - math.cos(a)) * .5 + r * .25 * math.sin(a)
  ball(n, (x, -.03, z), br, c, rough, metal)
def save(name): bpy.ops.export_scene.gltf(filepath=str(D / (name + '.glb')), export_format='GLB', export_yup=True)

def farmer():  # 낫 + 씨앗 주머니
 rope('Sickle handle', [(.06, -.02, .06), (.06, -.02, -.06)], .014, WOOD)
 rope('Sickle blade', [(.06, -.02, .06), (.10, -.025, .10), (.15, -.03, .08), (.17, -.03, .03), (.15, -.03, -.01)], .009, IRON, .3, .8)
 loft('Seed pouch', [(-.08, -.08, 0, .040, .030), (-.03, -.08, 0, .055, .040), (.02, -.08, 0, .040, .030), (.035, -.08, 0, .015, .012)], (.62, .52, .34))
 rope('Pouch tie', [(-.11, -.03, .03), (-.08, -.03, .04), (-.05, -.03, .03)], .006, (.50, .40, .24))
def noble():  # 문장 새긴 금 지갑 + 장식 단검
 loft('Crest purse', [(-.06, -.07, 0, .045, .030), (.00, -.07, 0, .060, .038), (.05, -.07, .003, .045, .028)], (.40, .06, .10))
 ball('Purse crest', (-.07, -.035, .00), .020, GOLD, .25, .9)
 rope('Ornate blade', [(.10, 0, .00), (.10, 0, -.18)], .011, IRON, .2, .9)
 loft('Ornate guard', [(.005, .10, 0, .012, .045), (.016, .10, 0, .012, .045)], GOLD, rough=.25, metal=.9)
 rope('Ornate grip', [(.10, 0, .016), (.10, 0, .08)], .013, (.20, .06, .08))
 ball('Ruby pommel', (.10, 0, .092), .020, (.70, .06, .10), .2, .3)
def merchant():  # 동전 지갑 + 작은 저울
 loft('Coin purse', [(-.07, -.07, 0, .050, .034), (-.02, -.07, 0, .062, .042), (.03, -.07, 0, .045, .030), (.045, -.07, 0, .018, .014)], LEATHER)
 rope('Scale beam', [(.04, -.02, .06), (.18, -.02, .06)], .006, GOLD, .3, .8)
 rope('Scale post', [(.11, -.02, .06), (.11, -.02, .10)], .006, GOLD, .3, .8)
 for x in (.05, .17):
  rope('Scale cord', [(x, -.02, .06), (x - .02, -.02, .00)], .003, GOLD, .3, .8)
  loft('Scale pan', [(-.005, x, -.02, .030, .030), (.004, x, -.02, .034, .034)], GOLD, rough=.3, metal=.8)
def sailor():  # 망원경 + 감은 밧줄
 loft('Spyglass', [(-.12, .10, -.02, .018, .018), (.02, .10, -.02, .020, .020), (.03, .10, -.02, .024, .024), (.12, .10, -.02, .026, .026)], (.72, .56, .24), rough=.3, metal=.7)
 loft('Spyglass grip', [(-.06, .10, -.02, .021, .021), (-.02, .10, -.02, .021, .021)], LEATHER)
 for k in range(4):
  r = .045 - k * .004
  rope('Coiled rope', [(-.08 + r * math.cos(a * math.pi / 8), -.06, -.02 + r * math.sin(a * math.pi / 8)) for a in range(17)], .008, (.70, .60, .40))
def soldier():  # 짧은 검 + 칼집 + 멜빵 고리
 rope('Scabbard', [(.0, 0, .04), (.03, -.005, -.10), (.06, -.01, -.24)], .020, (.18, .12, .08))
 rope('Scabbard chape', [(.055, -.01, -.22), (.062, -.01, -.25)], .022, IRON, .3, .8)
 loft('Cross guard', [(.040, -.012, 0, .060, .012), (.052, -.012, 0, .060, .012)], IRON, rough=.3, metal=.85)
 rope('Sword grip', [(-.012, 0, .052), (-.025, 0, .12)], .014, LEATHER)
 ball('Sword pommel', (-.028, 0, .13), .022, IRON, .3, .85)
 loft('Frog loop', [(.02, 0, 0, .030, .028), (.04, 0, 0, .030, .028)], LEATHER)
def scholar():  # 작은 책 + 깃펜 + 잉크병
 box('Book', (-.06, -.06, 0), (.08, .03, .11), (.36, .10, .08))
 box('Book pages', (-.06, -.06, 0), (.075, .034, .104), (.90, .86, .74))
 rope('Book strap', [(-.10, -.08, .03), (-.06, -.08, .03), (-.02, -.08, .03)], .006, LEATHER)
 loft('Ink horn', [(-.04, .05, -.05, .020, .020), (.03, .05, -.05, .016, .016), (.04, .05, -.05, .010, .010)], (.12, .10, .08), rough=.3)
 rope('Quill', [(.08, -.04, -.04), (.11, -.05, .10), (.13, -.05, .16)], .006, (.95, .94, .90))
def cook():  # 국자 + 식칼 + 행주
 rope('Ladle handle', [(.05, -.03, .10), (.05, -.03, -.06)], .008, WOOD)
 loft('Ladle bowl', [(-.10, .05, -.03, .030, .030), (-.075, .05, -.03, .036, .036), (-.06, .05, -.03, .020, .020)], IRON, rough=.35, metal=.7)
 box('Knife blade', (.12, -.03, -.02), (.012, .004, .10), IRON, .25, .85)
 rope('Knife handle', [(.12, -.03, .03), (.12, -.03, .08)], .010, WOOD)
 box('Kitchen towel', (-.06, -.04, -.04), (.08, .006, .13), CLOTH)
 for z in (-.07, -.01): box('Towel stripe', (-.06, -.044, z), (.081, .004, .01), (.62, .18, .14))
def doctor():  # 약초 주머니 + 유리병 + 막자
 loft('Herb pouch', [(-.07, -.07, 0, .045, .032), (-.02, -.07, 0, .055, .038), (.03, -.07, 0, .040, .028)], (.36, .42, .24))
 rope('Herb sprig', [(-.07, -.04, .04), (-.06, -.05, .09), (-.05, -.06, .12)], .006, (.24, .46, .18))
 loft('Vial', [(-.04, .09, -.05, .016, .016), (.03, .09, -.05, .016, .016), (.04, .09, -.05, .008, .008), (.055, .09, -.05, .008, .008)], (.30, .55, .62), rough=.1)
 ball('Vial cork', (.09, -.05, .06), .009, WOOD, .8, 0)
 loft('Mortar', [(-.06, .12, -.04, .022, .022), (-.02, .12, -.04, .030, .030)], (.80, .78, .72), rough=.6)
 rope('Pestle', [(.12, -.04, -.03), (.13, -.04, .03)], .008, (.78, .76, .70))
def craftsman():  # 망치 + 끌 + 도구 띠
 rope('Hammer handle', [(.06, -.02, .08), (.06, -.02, -.10)], .011, WOOD)
 box('Hammer head', (.06, -.02, .09), (.08, .03, .03), IRON, .35, .85)
 box('Chisel', (-.04, -.03, -.03), (.014, .010, .12), IRON, .3, .85)
 rope('Chisel grip', [(-.04, -.03, .03), (-.04, -.03, .07)], .011, WOOD)
 box('Tool loop', (0, -.01, .03), (.20, .02, .025), LEATHER)
def clergy(faith):
 if faith == 'christian':  # 묵주 + 십자가
  bead_loop('Rosary bead', .07, 18, .010, (.30, .18, .10))
  box('Cross upright', (0, -.03, -.13), (.012, .008, .07), GOLD, .3, .8)
  box('Cross arm', (0, -.03, -.115), (.040, .008, .012), GOLD, .3, .8)
 elif faith == 'islam':  # 타스비흐 염주 + 술 + 작은 책 주머니
  bead_loop('Tasbih bead', .065, 24, .009, (.12, .30, .22))
  rope('Tasbih tassel', [(0, -.03, -.06), (0, -.03, -.12)], .010, GOLD)
  box('Book pouch', (-.11, -.02, -.02), (.05, .025, .07), (.10, .30, .22))
 elif faith == 'buddhist':  # 큰 알 염주
  bead_loop('Mala bead', .075, 16, .013, (.42, .26, .12), rough=.6, metal=0.)
  rope('Mala tassel', [(0, -.03, -.07), (0, -.03, -.13)], .011, (.72, .30, .12))
 else:  # 힌두 루드락샤 + 작은 종
  bead_loop('Rudraksha bead', .07, 20, .011, (.40, .20, .10), rough=.85, metal=0.)
  loft('Prayer bell', [(-.13, 0, -.03, .022, .022), (-.08, 0, -.03, .014, .014), (-.07, 0, -.03, .006, .006)], GOLD, rough=.3, metal=.85)

JOBS = {'farmer': farmer, 'noble': noble, 'merchant': merchant, 'sailor': sailor, 'soldier': soldier,
 'scholar': scholar, 'cook': cook, 'doctor': doctor, 'craftsman': craftsman}
if __name__ == '__main__':
 for k, f in JOBS.items(): clear(); f(); save('captain_job_' + k); print('JOB', k)
 for faith in ('christian', 'islam', 'buddhist', 'hindu'): clear(); clergy(faith); save('captain_job_clergy_' + faith); print('JOB clergy', faith)
