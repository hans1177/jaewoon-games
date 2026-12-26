#!/usr/bin/env python3
"""실물 스캔 식물·바위(Poly Haven, CC0)를 게임용으로 굽는다. blender 파이썬(bpy)으로 실행: python photo_plants.py <받아 둔 폴더> [이름…]
- 나무(삼각형 수백만): 여덟 방향에서 색·법선을 찍은 판(4×2) → shaders/photo_tree.gdshader 가 보는 방향에 맞는 칸을 보여 준다.
- 풀·고사리·덤불·바위·통나무: 삼각형만 줄인 실물 모양 → assets/wild/<이름>.glb (메시 여러 개 = 모양 여러 가지)
받기: https://dl.polyhaven.org/file/ph-assets/Models/gltf/1k/<id>/<id>_1k.gltf (API 는 쓰지 않는다)"""
import bpy, json, math, os, subprocess, sys
from PIL import Image
src = sys.argv[1]; only = sys.argv[2:]; here = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); out = here + '/assets/wild'; tmp = '/tmp/pp'; os.makedirs(tmp, exist_ok=True); os.makedirs(out, exist_ok=True)
#        이름: (스캔 id, 고를 물체 이름 조각들) — 나무마다 판 한 장
TREES = {'broad': ('tree_small_02', ''), 'island': ('island_tree_01', ''), 'island2': ('island_tree_02', ''), 'grand': ('jacaranda_tree', ''), 'fir': ('fir_sapling_medium', '_a_'), 'fir2': ('fir_sapling_medium', '_b_'), 'thorn': ('searsia_burchellii', 'large'), 'quiver': ('quiver_tree_01', '')}
#        이름: (스캔 id, 모양 수, 모양마다 삼각형 상한, 그림 크기)
SMALL = {'fern': ('fern_02', 3, 700, 512), 'tuft': ('grass_medium_02', 5, 420, 512), 'bush': ('shrub_02', 4, 1700, 512), 'weed': ('weed_plant_02', 3, 420, 512), 'nettle': ('nettle_plant', 3, 600, 512), 'blossom': ('flower_empodium', 4, 320, 512), 'celandine': ('celandine_01', 3, 380, 512),
    'mossrock': ('rock_moss_set_01', 5, 1100, 1024), 'mossrock2': ('rock_moss_set_02', 6, 800, 1024), 'boulder': ('namaqualand_boulder_03', 1, 2200, 1024), 'stump': ('tree_stump_01', 1, 1800, 512), 'log': ('dead_tree_trunk_02', 1, 2200, 512)}
FR = 640

def fresh():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def alpha_of(i, uri):   # 잎 뚫린 자리: 색 그림과 따로 있다
    if 'diff' not in uri: return None
    b = os.path.basename(uri).replace('_diff_', '_alpha_').replace('.jpg', '.png'); p = f'{src}/{i}/textures/{b}'
    if not os.path.exists(p): subprocess.run(['curl', '-sf', '-o', p, f'https://dl.polyhaven.org/file/ph-assets/Models/png/1k/{i}/{b}'])
    return p if os.path.exists(p) and os.path.getsize(p) > 500 else None

def load(i, part=''):
    fresh(); bpy.ops.import_scene.gltf(filepath=f'{src}/{i}/{i}.gltf')
    ob = [o for o in bpy.data.objects if o.type == 'MESH']
    for o in list(ob):
        if part and part not in o.name: bpy.data.objects.remove(o); ob.remove(o)
    ob.sort(key=lambda o: o.name)
    return ob

def tex(m):   # 재질의 색·법선 그림과 잎인지
    d = n = None
    for x in m.node_tree.nodes:
        if x.type == 'TEX_IMAGE' and x.image:
            if 'diff' in x.image.name: d = x.image
            elif 'nor' in x.image.name: n = x.image
    return d, n

def emit(ob, i, mode):
    for m in {s.material for o in ob for s in o.material_slots if s.material}:
        if 'k_d' not in m: d, n = tex(m); m['k_d'] = d.name if d else ''; m['k_leaf'] = m.blend_method != 'OPAQUE' or m.surface_render_method == 'BLENDED' or any(l.to_socket.name == 'Alpha' for l in m.node_tree.links)
        d = bpy.data.images.get(m['k_d']); nt = m.node_tree; nt.nodes.clear(); o = nt.nodes.new('ShaderNodeOutputMaterial'); e = nt.nodes.new('ShaderNodeEmission'); mix = nt.nodes.new('ShaderNodeMixShader'); tr = nt.nodes.new('ShaderNodeBsdfTransparent')
        if mode == 'color' and d: t = nt.nodes.new('ShaderNodeTexImage'); t.image = d; nt.links.new(t.outputs[0], e.inputs[0])
        else:   # 법선(물체 기준)을 0~1 색으로
            g = nt.nodes.new('ShaderNodeNewGeometry'); a = nt.nodes.new('ShaderNodeVectorMath'); a.operation = 'MULTIPLY_ADD'; a.inputs[1].default_value = (.5,) * 3; a.inputs[2].default_value = (.5,) * 3; nt.links.new(g.outputs['Normal'], a.inputs[0]); nt.links.new(a.outputs[0], e.inputs[0])
        mix.inputs[0].default_value = 1.0; nt.links.new(tr.outputs[0], mix.inputs[1]); nt.links.new(e.outputs[0], mix.inputs[2]); nt.links.new(mix.outputs[0], o.inputs[0])
        al = alpha_of(i, os.path.basename(d.filepath) if d else '')
        if al and m['k_leaf']: t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(al, check_existing=True); t.image.colorspace_settings.name = 'Non-Color'; nt.links.new(t.outputs[0], mix.inputs[0])

def bounds(ob):
    from mathutils import Vector
    p = [o.matrix_world @ Vector(c) for o in ob for c in o.bound_box]
    return Vector(map(min, *p)), Vector(map(max, *p))

def tree(name):
    i, part = TREES[name]; ob = load(i, part); lo, hi = bounds(ob); mid = (lo + hi) / 2; H = hi.z - lo.z
    R = max(hi.x - lo.x, hi.y - lo.y) / 2 * 1.08; S = max(2 * R, H * 1.02)
    sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = 24; sc.cycles.use_denoising = False; sc.cycles.transparent_max_bounces = 24; sc.cycles.max_bounces = 0; sc.render.film_transparent = True; sc.render.resolution_x = sc.render.resolution_y = FR; sc.view_settings.view_transform = 'Raw' ; sc.render.image_settings.color_mode = 'RGBA'; sc.render.image_settings.color_depth = '8'
    cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera = cam; cam.data.type = 'ORTHO'; cam.data.ortho_scale = S; cam.data.clip_end = 1000
    from mathutils import Vector
    for mode in ('color', 'normal'):
        emit(ob, i, mode); sc.view_settings.view_transform = 'Standard' if mode == 'color' else 'Raw'; at = Image.new('RGBA', (FR * 4, FR * 2))
        for k in range(8):   # k*45도: 고도 좌표에서 +Z(블렌더 -Y) 쪽부터 +X 쪽으로
            a = k * math.pi / 4; d = Vector((math.sin(a), -math.cos(a), 0.10)).normalized(); c = Vector((mid.x, mid.y, lo.z + S / 2)); cam.location = c + d * 100; cam.rotation_euler = d.to_track_quat('Z', 'Y').to_euler(); sc.render.filepath = f'{tmp}/{name}_{mode}_{k}.png'; bpy.ops.render.render(write_still=True)
            at.paste(Image.open(sc.render.filepath).convert('RGBA'), (k % 4 * FR, k // 4 * FR))
        if mode == 'color': at = bleed(at); at.save(f'{out}/tree_{name}.webp', quality=88, method=6)
        else: bg = Image.new('RGB', at.size, (128, 128, 255)); bg.paste(at, mask=at.getchannel('A')); bg.save(f'{out}/tree_{name}_n.webp', quality=82, method=6)
    meta = json.load(open(f'{out}/trees.json')) if os.path.exists(f'{out}/trees.json') else {}
    meta[name] = {'src': i, 'size': round(S, 3), 'h': round(H, 3)}; json.dump(meta, open(f'{out}/trees.json', 'w'), indent=0); print('TREE', name, meta[name], os.path.getsize(f'{out}/tree_{name}.webp') // 1000, 'KB', flush=True)

def bleed(im):   # 투명한 자리에 둘레 잎 색을 번지게(가장자리 검은 테 방지)
    from PIL import ImageFilter
    a = im.getchannel('A'); base = Image.new('RGB', im.size); base.paste(im.convert('RGB'), mask=a)
    acc = im.convert('RGB').copy(); 
    for r in (2, 6, 18, 50):
        import numpy as np
        b = np.asarray(base.filter(ImageFilter.GaussianBlur(r)), float); w = np.asarray(a.filter(ImageFilter.GaussianBlur(r)), float)[..., None] / 255
        f = Image.fromarray(np.clip(b / np.maximum(w, .004), 0, 255).astype('uint8')); keep = a.point(lambda v: 255 if v > 8 else 0) if r == 2 else done
        t = f.copy(); t.paste(acc, mask=keep); acc = t; done = Image.fromarray(((np.asarray(w[..., 0]) > .02) * 255).astype('uint8')); done.paste(255, mask=keep)
    acc.putalpha(a); return acc

def small(name):
    i, cnt, tri, px = SMALL[name]; ob = load(i)
    ob = [o for o in ob if len(o.data.polygons) > 20]; ob.sort(key=lambda o: -len(o.data.polygons)); ob = ob[:cnt]
    for o in list(bpy.data.objects):
        if o.type == 'MESH' and o not in ob: bpy.data.objects.remove(o)
    for k, o in enumerate(ob):
        bpy.context.view_layer.objects.active = o; o.select_set(True); n = sum(len(p.vertices) - 2 for p in o.data.polygons)
        if n > tri: m = o.modifiers.new('d', 'DECIMATE'); m.ratio = tri / n; bpy.ops.object.modifier_apply(modifier='d')
        o.parent = None; o.location = (0, 0, 0); o.name = f'{name}_{k}'
        lo, hi = bounds([o]); 
        for v in o.data.vertices: v.co.x -= (lo.x + hi.x) / 2; v.co.y -= (lo.y + hi.y) / 2; v.co.z -= lo.z
    for m in {s.material for o in ob for s in o.material_slots if s.material}:
        d, n = tex(m); leaf = m.surface_render_method == 'BLENDED' or any(l.to_socket.name == 'Alpha' for l in m.node_tree.links); al = alpha_of(i, os.path.basename(d.filepath)) if leaf else None
        c = Image.open(bpy.path.abspath(d.filepath)).convert('RGB').resize((px, px), Image.LANCZOS)
        if al: c = c.convert('RGBA'); c.putalpha(Image.open(al).convert('L').resize((px, px), Image.LANCZOS))
        p = f'{tmp}/{name}_c.png' if al else f'{tmp}/{name}_c.jpg'; c.save(p, quality=88); q = f'{tmp}/{name}_n.jpg'; Image.open(bpy.path.abspath(n.filepath)).convert('RGB').resize((px, px), Image.LANCZOS).save(q, quality=88)
        nt = m.node_tree; nt.nodes.clear(); o_ = nt.nodes.new('ShaderNodeOutputMaterial'); b = nt.nodes.new('ShaderNodeBsdfPrincipled'); nt.links.new(b.outputs[0], o_.inputs[0]); t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(p); nt.links.new(t.outputs[0], b.inputs['Base Color']); b.inputs['Roughness'].default_value = .9
        if al: nt.links.new(t.outputs[1], b.inputs['Alpha'])
        u = nt.nodes.new('ShaderNodeTexImage'); u.image = bpy.data.images.load(q); u.image.colorspace_settings.name = 'Non-Color'; w = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(u.outputs[0], w.inputs[1]); nt.links.new(w.outputs[0], b.inputs['Normal'])
    bpy.ops.object.select_all(action='DESELECT')
    for o in ob: o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=f'{out}/{name}.glb', export_format='GLB', use_selection=True, export_image_format='AUTO', export_animations=False, export_yup=True)
    print('SMALL', name, [sum(len(p.vertices) - 2 for p in o.data.polygons) for o in ob], os.path.getsize(f'{out}/{name}.glb') // 1000, 'KB', flush=True)

for n in only or list(SMALL) + list(TREES): (tree if n in TREES else small)(n)
