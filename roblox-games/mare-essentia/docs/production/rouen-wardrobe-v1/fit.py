# 파일명: fit.py
import bpy, math
from pathlib import Path
from mathutils import Vector
from collections import Counter
D=Path(__file__).resolve().parent
# Reference armature in source coordinates, named for R15 motion transfer.
# Roblox layered clothing cages and native motor binding are not baked by this step.
def skeleton():
 a=bpy.data.armatures.new('Mare fitting rig'); o=bpy.data.objects.new('Mare fitting rig',a);bpy.context.collection.objects.link(o)
 bpy.context.view_layer.objects.active=o;o.select_set(True);bpy.ops.object.mode_set(mode='EDIT')
 def add(n,h,t,p=None):
  b=a.edit_bones.new(n);b.head=h;b.tail=t
  if p:b.parent=a.edit_bones[p]
 add('Root',(0,0,.16),(0,0,.35));add('LowerTorso',(0,0,.53),(0,0,.86),'Root');add('UpperTorso',(0,0,.86),(0,0,1.49),'LowerTorso');add('Head',(0,0,1.50),(0,0,1.8),'UpperTorso')
 for sign,side in [(-1,'Right'),(1,'Left')]:
  add(side+'UpperArm',(sign*.34,0,1.43),(sign*.46,0,1.02),'UpperTorso')
  add(side+'LowerArm',(sign*.46,0,1.02),(sign*.50,0,.68),side+'UpperArm')
  add(side+'UpperLeg',(sign*.15,0,.61),(sign*.17,0,.15),'LowerTorso')
  add(side+'LowerLeg',(sign*.17,0,.15),(sign*.17,0,-.30),side+'UpperLeg')
 bpy.ops.object.mode_set(mode='OBJECT');return o
def blend(y,lo,hi):
 t=max(0,min(1,(y-lo)/(hi-lo)));return t*t*(3-2*t)
def attach(o,rig):
 # Work in world/body coordinates so buttons and belt follow the same anatomical points as cloth.
 name=o.name.lower();world=o.matrix_world.copy()
 isarm=('sleeve' in name or 'cuff' in name)
 istrous=('trouser' in name or 'breeches' in name)
 for v in o.data.vertices:
  pos=world@v.co;x,y,z=pos; side='Left' if x>=0 else 'Right'
  if isarm:
   a=blend(z,.92,1.13); weights={side+'UpperArm':a,side+'LowerArm':1-a}
   # Blend shoulder seam into the torso rather than hinging the full garment on a single joint.
   shoulder=blend(z,1.28,1.48)*.53
   weights={k:w*(1-shoulder) for k,w in weights.items()};weights['UpperTorso']=shoulder
  elif istrous:
   up=blend(z,.035,.265);hip=blend(z,.48,.66)*.40
   weights={side+'UpperLeg':up*(1-hip),side+'LowerLeg':(1-up)*(1-hip),'LowerTorso':hip}
  else:
   upper=blend(z,.69,.98)
   # The skirt/split hem follows both thighs softly, with pelvis remaining dominant.
   tails=(1-blend(z,.39,.68))*.63
   right=1-blend(x,-.24,.24)
   weights={'UpperTorso':upper*(1-tails),'LowerTorso':(1-upper)*(1-tails),
            'RightUpperLeg':tails*right,'LeftUpperLeg':tails*(1-right)}
  keep={k:w for k,w in weights.items() if w>.00001};total=sum(keep.values())
  for k,w in keep.items():
   vg=o.vertex_groups.get(k) or o.vertex_groups.new(name=k);vg.add([v.index],w/total,'REPLACE')
 m=o.modifiers.new('Mare continuous cloth deformation','ARMATURE');m.object=rig;m.use_deform_preserve_volume=True
 o.parent=rig;o.matrix_world=world
def run(src):
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
 bpy.ops.import_scene.gltf(filepath=str(src));objects=[o for o in bpy.context.scene.objects if o.type=='MESH']
 rig=skeleton()
 for o in objects:attach(o,rig)
 dest=D/'skinned'/src.name.replace('-source.glb','-fit-v1.glb')
 bpy.ops.export_scene.gltf(filepath=str(dest), export_format='GLB',export_yup=True,export_apply=False)
 if src.name.startswith('france-'):
  bpy.ops.wm.save_as_mainfile(filepath=str(D/'france-garment-fit-v1.blend'))

# Cage authoring: use a licensed, privately acquired official template.
# No synthetic topology, UV remapping, registration, or game-source mutation.
def file_hash(path):
 import hashlib
 h=hashlib.sha256()
 with path.open('rb') as stream:
  for block in iter(lambda:stream.read(1024*1024),b''):h.update(block)
 return h.hexdigest()

def cage_candidate(src,template,alignment,out,max_offset,template_sha):
 from mathutils.bvhtree import BVHTree
 import json
 # Start a separate authoring scene; never overwrite source GLBs.
 bpy.ops.wm.read_factory_settings(use_empty=True)
 bpy.ops.import_scene.gltf(filepath=str(src))
 # Exclude glTF importer bone display meshes by their actual pose-bone references.
 shapes={bone.custom_shape for arm in bpy.context.scene.objects if arm.type=='ARMATURE'
         for bone in arm.pose.bones if bone.custom_shape is not None}
 meshes=[o for o in bpy.context.scene.objects if o.type=='MESH' and o not in shapes]
 if not meshes:raise ValueError('No clothing mesh: '+str(src))
 # Join material primitives only when their armature binding is compatible.
 rigs={m.object for o in meshes for m in o.modifiers if m.type=='ARMATURE'}
 if len(rigs)>1:raise ValueError('Multiple garment armatures require manual fitting')
 bpy.ops.object.select_all(action='DESELECT')
 for o in meshes:o.select_set(True)
 bpy.context.view_layer.objects.active=meshes[0]
 if len(meshes)>1:bpy.ops.object.join()
 garment=bpy.context.view_layer.objects.active
 garment.name=src.stem.removesuffix('-fit-v1').removesuffix('-source')
 if isinstance(alignment,dict) and alignment.get('shoeTransform'):
  from mathutils import Matrix
  garment.matrix_world=Matrix(alignment['shoeTransform'])@garment.matrix_world
 # Build an actual surface index in the garment's existing rest coordinates.
 bpy.context.view_layer.update()
 points=[garment.matrix_world@v.co for v in garment.data.vertices]
 if not points or not all(math.isfinite(c) for p in points for c in p):raise ValueError('WARDROBE_EMPTY_OR_NONFINITE_SURFACE')
 bounds_min=Vector(tuple(min(p[i] for p in points) for i in range(3)))
 bounds_max=Vector(tuple(max(p[i] for p in points) for i in range(3)))
 faces=[tuple(p.vertices) for p in garment.data.polygons]
 surface=BVHTree.FromPolygons(points,faces,all_triangles=False)
 # Append/import only the reference cage; its topology and UVs remain intact.
 if template.suffix.lower()=='.blend':
  with bpy.data.libraries.load(str(template),link=False) as (available,loaded):
   names=[n for n in available.objects if n.lower().endswith('_innercage')]
   if len(names)!=1:raise ValueError('Template must contain one full-body inner cage')
   loaded.objects=names
  inner=loaded.objects[0]
  bpy.context.collection.objects.link(inner)
 else:
  before=set(bpy.data.objects)
  bpy.ops.import_scene.fbx(filepath=str(template),use_anim=False)
  imported=set(bpy.data.objects)-before
  candidates=[o for o in imported if o.type=='MESH' and o.name.lower().endswith('_innercage')]
  if len(candidates)!=1:raise ValueError('Template must contain one full-body inner cage')
  inner=candidates[0]
  bpy.context.view_layer.update()
  world=inner.matrix_world.copy()
  inner.parent=None
  inner.matrix_world=world
  for o in imported-{inner}:bpy.data.objects.remove(o,do_unlink=True)
 if inner.type!='MESH' or not inner.data.uv_layers:raise ValueError('Template cage UV missing')
 bpy.context.view_layer.update()
 world=inner.matrix_world.copy()
 inner.parent=None
 if isinstance(alignment,dict):
  inner.matrix_world=world
  bpy.context.view_layer.update()
  layer=inner.data.uv_layers.active
  signature=cage_layout_hash(tuple(tuple(p.vertices) for p in inner.data.polygons),
      tuple((loop.vertex_index,tuple(layer.data[loop.index].uv)) for loop in inner.data.loops))
  if signature!=alignment['layoutSha256'] or len(inner.data.vertices)!=len(alignment['restVertices']):
   raise ValueError('Template vertex order or UV layout changed')
  inv=inner.matrix_world.inverted()
  for v,xyz in zip(inner.data.vertices,alignment['restVertices']):v.co=inv@Vector(xyz)
  inner.data.update()
 else:inner.matrix_world=alignment@world
 inner.name=garment.name+'_InnerCage'
 # The outer cage starts as an exact copy: no topology or UV changes.
 outer=inner.copy()
 outer.data=inner.data.copy()
 outer.name=garment.name+'_OuterCage'
 bpy.context.collection.objects.link(outer)
 bpy.context.view_layer.update()
 matrix=outer.matrix_world.copy()
 inv=matrix.inverted()
 normal_matrix=matrix.to_3x3().inverted().transposed()
 eps=max_offset*0.0001
 moved=0
 largest=0.0
 eligible=0; missed=0; outside_budget=0; ray_limit=0; exhausted=0
 precision_retries=0; precision_recovered=0; extended_rays=0
 # Keep exact surface-supported minima and original normal directions.
 # These are scoped to this source garment and never reused for another body.
 supported={}
 rework=alignment.get('learningRework') if isinstance(alignment,dict) else None
 clearance=0.0
 if rework is not None:
  if rework.get('sourceSha256')!=file_hash(src) or rework.get('strategy')!='BOUNDED_OUTER_CLEARANCE' or rework.get('fitRevision')!=file_hash(Path(__file__)) or rework.get('templateSha256')!=template_sha:
   raise ValueError('Learning rework identity mismatch')
  # 재실패 학습은 기존 최대 가공 범위를 넓히지 않는다.
  steps=rework.get('clearanceSteps',1)
  if type(steps) is not int or not 1<=steps<=3:
   raise ValueError('Learning clearance steps invalid')
  clearance=max_offset*.02*steps
 # Cast outward from each reference vertex; use the farthest cloth surface
 # along that ray, leaving unrelated body areas unchanged. This is a
 # first-pass sculpt candidate, not proof of full enclosure or native fit.
 allowed=set(alignment['allowedVertices']) if isinstance(alignment,dict) and 'allowedVertices' in alignment else None
 for v in outer.data.vertices:
  if allowed is not None and v.index not in allowed:continue
  normal=(normal_matrix@v.normal).normalized()
  if normal.length_squared<1e-12:continue
  origin=matrix@v.co
  eligible+=1
  # [실측 범위] 원본 경계와 교차하는 광선만 처리하고 기존 이동 상한을 지킨다.
  near=0.0; far=float('inf')
  for axis in range(3):
   d=normal[axis]; lo=bounds_min[axis]-eps; hi=bounds_max[axis]+eps
   if abs(d)<1e-12:
    if origin[axis]<lo or origin[axis]>hi:far=-1.0;break
   else:
    a=(lo-origin[axis])/d; b=(hi-origin[axis])/d
    near=max(near,min(a,b));far=min(far,max(a,b))
  if far<near:
   missed+=1;continue
  if near>max_offset:
   outside_budget+=1;continue
  if far>max_offset:ray_limit+=1
  farthest=None
  ray_end=min(max_offset,far)
  for attempt,step in enumerate((eps,eps*.1)):
   if attempt:precision_retries+=1
   start=origin-normal*step
   distance_left=ray_end+step
   best=None; complete=False
   for iteration in range(256):
    hit,_,_,distance=surface.ray_cast(start,normal,distance_left)
    if hit is None:
     complete=True;break
    offset=(hit-origin).dot(normal)
    if 0<=offset<=max_offset:best=offset if best is None else max(best,offset)
    advance=max(distance+step,step)
    distance_left-=advance
    if distance_left<=0:
     complete=True;break
    start+=normal*advance
    if iteration==63:extended_rays+=1
   if not complete:
    exhausted+=1
    continue
   if best is not None:
    farthest=best
    if attempt:precision_recovered+=1
    break
  if farthest is not None:
   # [검증 실패 재가공] 동일 원본의 관통 실패에서만 작은 여유 후보를 만든다.
   # 실제 교차점과 기존 최대 이동 한도를 보존하며 착용 합격으로 취급하지 않는다.
   offset=min(max_offset,farthest+eps+clearance)
   v.co=inv@(origin+normal*offset)
   supported[v.index]=(origin.copy(),normal.copy(),offset)
   moved+=1
   largest=max(largest,offset)
 if moved==0:
  if eligible and outside_budget+missed==eligible and outside_budget:raise ValueError('WARDROBE_OFFSET_BUDGET_EXCEEDED')
  if exhausted:raise ValueError('WARDROBE_RAY_ITERATION_EXHAUSTED')
  raise ValueError('WARDROBE_NO_OUTWARD_INTERSECTIONS')
 # [관통 억제] 광선이 실제 원본 표면을 찾은 정점 사이에서만 보간한다.
 # 한 정점의 실측 최소 여유를 줄이지 않고, 급격히 작은 인접 오프셋을
 # 두 차례 완화한다. 반대편 면, 미확인 영역, 다른 신체 슬롯으로
 # 변형이 번지는 것을 막고 기존 이동 한도/공식 위상을 유지한다.
 neighbors={index:[] for index in supported}
 for edge in outer.data.edges:
  a,b=edge.vertices
  if a not in supported or b not in supported:continue
  pa,na,_=supported[a];pb,nb,_=supported[b]
  if na.dot(nb)<.55:continue
  length=(pa-pb).length
  if length<=eps or length>max_offset:continue
  weight=1./length
  neighbors[a].append((b,weight));neighbors[b].append((a,weight))
 offsets={idx:sample[2] for idx,sample in supported.items()}
 smoothed=set()
 for _ in range(2):
  next_offsets=dict(offsets)
  for idx,adjacent in neighbors.items():
   if not adjacent:continue
   total=sum(weight for _,weight in adjacent)
   avg=sum(offsets[other]*weight for other,weight in adjacent)/total
   # Outward-only, small correction; retain learned clearance and exact ray
   # evidence. Limit smoothing to 3% of the existing offset budget per vertex.
   extra_cap=min(max_offset,supported[idx][2]+max_offset*.03)
   raised=min(extra_cap,max(offsets[idx],offsets[idx]+.35*(avg-offsets[idx])))
   if raised>offsets[idx]+eps:
    next_offsets[idx]=raised;smoothed.add(idx)
  offsets=next_offsets
 for idx in smoothed:
  origin,normal,_=supported[idx]
  outer.data.vertices[idx].co=inv@(origin+normal*offsets[idx])
  largest=max(largest,offsets[idx])
 outer.data.update()
 for cage in (inner,outer):
  cage.display_type='WIRE'
  cage.hide_render=True
 # Save editable private output and source lineage, never overwrite.
 target=out/(garment.name+'-cage-candidate.blend')
 receipt=target.with_suffix('.json')
 if target.exists() or receipt.exists():raise FileExistsError(str(target))
 # Keep source texture bytes embedded in the private editable candidate.
 bpy.ops.file.pack_all()
 bpy.ops.wm.save_as_mainfile(filepath=str(target),compress=True)
 receipt.write_text(json.dumps({
  'stage':'CAGE_SCULPT_CANDIDATE',
  'source':src.name,'sourceSha256':file_hash(src),
  'officialTemplateSha256':template_sha,
  'cageVertices':len(inner.data.vertices),'cageFaces':len(inner.data.polygons),
  'outerMovedVertices':moved,'maxOuterOffset':largest,
  'fitDiagnostics':{'method':'MEASURED_SOURCE_RAY_BOUNDS','eligibleVertices':eligible,
   'raysOutsideSourceBounds':missed,'raysOutsideOffsetBudget':outside_budget,
   'raysLimitedByOffsetBudget':ray_limit,'rayIterationLimitReached':exhausted,
   'extendedRays':extended_rays,'precisionRetries':precision_retries,'precisionRecovered':precision_recovered,
   'surfaceSupportedNeighborRelaxationVertices':len(smoothed),
   'neighborRelaxationMaxExtraOffset':max((offsets[i]-supported[i][2] for i in smoothed),default=0.0),
   'maxOffsetBudget':max_offset,'learningState':'PENDING_NATIVE_EVIDENCE'},
  'alignmentMethod':alignment.get('method') if isinstance(alignment,dict) else 'EXPLICIT_REST_MATRIX',
  'alignmentVerified':False,'skinWeightsPresent':bool(rigs),
  'restFitFeedback':alignment.get('fitFeedback') if isinstance(alignment,dict) else None,
  'learningRework':rework,'extraClearanceLimit':clearance,
  'candidateSha256':file_hash(target),
  'alignment':None if isinstance(alignment,dict) else [[float(x) for x in row] for row in alignment],
  'nativeWearVerified':False,'registrationApproved':False,
  'remaining':'Manual enclosure and deformation fitting against the exact game body; native import and wear verification.'
 },indent=2)+'\n',encoding='utf-8')

# Independent Blender processes: bpy is never shared between worker threads.
def parallel_blender(arguments,requested=4,allow_partial=False):
 import os,subprocess
 from concurrent.futures import ThreadPoolExecutor
 from collections import deque
 if not arguments:return []
 cpu=os.cpu_count() or 1
 def free_memory():
  try:
   if os.name=='nt':
    import ctypes
    class Memory(ctypes.Structure):
     _fields_=[('length',ctypes.c_ulong),('load',ctypes.c_ulong)]+[(n,ctypes.c_ulonglong) for n in ('total','available','page_total','page_available','virtual_total','virtual_available','extended')]
    info=Memory();info.length=ctypes.sizeof(info)
    if ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(info)):return info.available
   else:return os.sysconf('SC_AVPHYS_PAGES')*os.sysconf('SC_PAGE_SIZE')
  except (OSError,ValueError,AttributeError):pass
  return 0
 reserve=2*1024**3; per_worker=1536*1024**2
 limit=max(1,min(4,requested,cpu,len(arguments)))
 pending=deque(arguments);failed=[]
 with ThreadPoolExecutor(max_workers=limit) as pool:
  while pending:
   memory=free_memory()
   workers=max(1,min(limit,(max(0,memory-reserve)//per_worker) if memory else 1))
   batch=[pending.popleft() for _ in range(min(workers,len(pending)))]
   print('MARE_WARDROBE_PARALLEL='+str(len(batch)),flush=True)
   threads=max(1,cpu//len(batch))
   def launch(args):
    result=subprocess.run([bpy.app.binary_path,'--background','--factory-startup','--disable-autoexec','--threads',str(threads),'--python-exit-code','1','--python',str(D/'fit.py'),'--',*args],stdout=subprocess.PIPE,stderr=subprocess.STDOUT,encoding='utf-8',errors='replace')
    known=('WARDROBE_EMPTY_OR_NONFINITE_SURFACE','WARDROBE_NO_OUTWARD_INTERSECTIONS',
      'WARDROBE_OFFSET_BUDGET_EXCEEDED','WARDROBE_RAY_ITERATION_EXHAUSTED')
    reason=next((code for code in known if code in result.stdout),'WARDROBE_WORKER_EXIT')
    return args,result.returncode,reason
   for args,code,reason in pool.map(launch,batch):
    if code:failed.append((args,code,reason))
 if failed and not allow_partial:raise RuntimeError('WARDROBE_WORKER_FAILED count='+str(len(failed))+' exit='+str(failed[0][1]))
 return failed

def scene_measurement(file,include_cage_uv=False,measure_body_pattern=False):
 bpy.ops.wm.read_factory_settings(use_empty=True)
 if file.suffix.lower()=='.fbx':bpy.ops.import_scene.fbx(filepath=str(file),use_anim=False)
 else:bpy.ops.import_scene.gltf(filepath=str(file))
 bpy.context.view_layer.update()
 meshes=[]; bones=[]; cage_uv={}; body_parts={}; ambiguous_parts=set(); head_part=None; head_ambiguous=False
 shapes={bone.custom_shape for arm in bpy.context.scene.objects if arm.type=='ARMATURE'
         for bone in arm.pose.bones if bone.custom_shape is not None}
 for obj in bpy.context.scene.objects:
  if obj.type=='MESH' and obj not in shapes and len(obj.data.vertices):
   pts=[obj.matrix_world@v.co for v in obj.data.vertices]
   meshes.append({'name':obj.name,'vertices':len(pts),'faces':len(obj.data.polygons),
     'uvLayers':len(obj.data.uv_layers),'min':[min(v[i] for v in pts) for i in range(3)],
     'max':[max(v[i] for v in pts) for i in range(3)]})
   if measure_body_pattern:
    # Only anatomical surface names, never cages, accessories or bone displays.
    name=obj.name.lower().removesuffix('_geo')
    if name=='head':
     if head_part is not None:head_ambiguous=True
     else:head_part=(pts,[tuple(p.vertices) for p in obj.data.polygons])
    elif name in ('uppertorso','lowertorso','leftupperarm','rightupperarm','leftlowerarm','rightlowerarm'):
     if name in body_parts:ambiguous_parts.add(name)
     else:body_parts[name]=(pts,[tuple(p.vertices) for p in obj.data.polygons])
   if include_cage_uv and obj.name.lower().endswith(('_innercage','_outercage')) and obj.data.uv_layers:
    # Original UVs and coordinates are read-only and remain private.
    layer=obj.data.uv_layers.active
    if layer is None:raise ValueError('Missing active cage UV map')
    entries={}
    for loop in obj.data.loops:
     uv=layer.data[loop.index].uv
     key=(round(float(uv.x),5),round(float(uv.y),5))
     entries.setdefault(key,set()).add(loop.vertex_index)
    cage_uv[obj.name]={'entries':entries,'positions':pts,
      'topology':tuple(tuple(p.vertices) for p in obj.data.polygons),
      'loopUv':tuple((loop.vertex_index,tuple(layer.data[loop.index].uv)) for loop in obj.data.loops)}
  elif obj.type=='ARMATURE':
   for bone in obj.data.bones:
    bones.append({'name':bone.name,'head':list(obj.matrix_world@bone.head_local),
      'tail':list(obj.matrix_world@bone.tail_local)})
 if not meshes:raise ValueError('No mesh in '+file.name)
 result={'name':file.name,'sha256':file_hash(file),'meshes':meshes,'bones':bones,
         'excludedBoneDisplayMeshes':sorted(o.name for o in shapes)}
 if include_cage_uv:result['_cageUv']=cage_uv
 if measure_body_pattern:
  # [실측 → 재봉 치수] 공식 신체 원본의 실제 표면 단면을 사용한다.
  # 측정 실패는 기존 케이지 가공을 중단시키지 않고 치수 입력만 보류한다.
  pattern={'state':'UNAVAILABLE','sourceSha256':result['sha256'],
    'method':'BODY_SURFACE_SECTION_AND_ARM_REST_AXIS','nativeWearVerified':False,'registrationApproved':False}
  # The same true polygon-section operation serves torso and head. Optional
  # bounds retain the actual section center for asymmetric headwear fitting.
  def section(part,axis,origin,level,u,v,bounds=False):
   pts,faces=part;hits=[]
   for f in faces:
    for i,idx in enumerate(f):
     a=pts[idx]-origin;b=pts[f[(i+1)%len(f)]]-origin
     da=a.dot(axis)-level;db=b.dot(axis)-level
     if abs(da)<=1e-8:hits.append(a)
     if da*db<0:hits.append(a+(b-a)*(da/(da-db)))
   if len(hits)<4:raise ValueError('BODY_SECTION_NOT_RESOLVED')
   limits=tuple((min(p.dot(k) for p in hits),max(p.dot(k) for p in hits)) for k in (u,v))
   return limits if bounds else tuple(hi-lo for lo,hi in limits)
  z=Vector((0,0,1));x=Vector((1,0,0));y=Vector((0,1,0));origin=Vector((0,0,0))
  # Independent of garment proportions. Exact head surface only, not hair,
  # hats, cage clearance, guessed attachment transforms or a whole-body box.
  head={'state':'UNAVAILABLE','sourceSha256':result['sha256'],
    'method':'HEAD_SURFACE_SECTIONS_IN_IMPORTED_REST','nativeWearVerified':False,
    'registrationApproved':False,'officialAttachmentVerified':False}
  try:
   if head_part is None or head_ambiguous:raise ValueError('HEAD_SURFACE_IDENTITY_INCOMPLETE')
   pts=head_part[0]
   if any(not math.isfinite(float(value)) for point in pts for value in point):
    raise ValueError('HEAD_SURFACE_NONFINITE')
   lo=[min(p[i] for p in pts) for i in range(3)];hi=[max(p[i] for p in pts) for i in range(3)]
   dims=[b-a for a,b in zip(lo,hi)]
   if not all(.05<=size<=3. for size in dims):raise ValueError('HEAD_DIMENSIONS_UNSUPPORTED')
   rings=[]
   for fraction in (.50,.65,.80,.90):
    height=lo[2]+dims[2]*fraction
    (xmin,xmax),(ymin,ymax)=section(head_part,z,origin,height,x,y,bounds=True)
    if min(xmax-xmin,ymax-ymin)<=1e-8:raise ValueError('HEAD_SECTION_DEGENERATE')
    rings.append({'heightFraction':fraction,'height':height,'width':xmax-xmin,'depth':ymax-ymin,
       'center':[(xmin+xmax)/2,(ymin+ymax)/2,height]})
   head.update({'state':'MEASURED_INPUT_ONLY','coordinateFrame':'BLENDER_IMPORTED_BODY_REST',
      'headDimensions':dict(zip(('headWidth','headDepth','headHeight'),dims)),
      'bounds':{'min':lo,'max':hi},'sections':rings,
      'clearanceVerified':False,'attachmentIntent':'HatAttachment'})
  except (ValueError,ArithmeticError) as exc:
   head['reason']=str(exc)
  result['headwearPatternInput']=head
  try:
   required={'uppertorso','lowertorso','leftupperarm','rightupperarm','leftlowerarm','rightlowerarm'}
   if set(body_parts)!=required or ambiguous_parts:raise ValueError('BODY_SURFACE_IDENTITY_INCOMPLETE')
   if any(not math.isfinite(float(c)) for pts,_ in body_parts.values() for point in pts for c in point):
    raise ValueError('BODY_SURFACE_NONFINITE')
   joints={}
   for b in bones:
    name=b['name'].lower()
    if name in joints:raise ValueError('BODY_BONE_IDENTITY_AMBIGUOUS')
    joints[name]=b
   upper,lower=body_parts['uppertorso'],body_parts['lowertorso']
   bottom=min(p.z for p in lower[0]);top=max(p.z for p in upper[0])
   h=top-bottom
   if not math.isfinite(h) or not .05<=h<=5:raise ValueError('BODY_TORSO_SCALE_UNSUPPORTED')
   def torso_section(part,fraction):
    lo=min(p.z for p in part[0]);hi=max(p.z for p in part[0])
    return section(part,z,origin,lo+(hi-lo)*fraction,x,y)
   chest=torso_section(upper,.65);waist=torso_section(lower,.84)
   hip=torso_section(lower,.20);neck=torso_section(upper,.96)
   arms=[];cuffs=[];lengths=[]
   for side in ('left','right'):
    for limb,fraction,destination in (('upperarm',.40,arms),('lowerarm',.85,cuffs)):
     name=side+limb
     if name not in joints:raise ValueError('BODY_ARM_JOINT_MISSING')
     a=Vector(joints[name]['head']);b=Vector(joints[name]['tail'])
     length=(b-a).length
     if not math.isfinite(length) or length<=1e-8:raise ValueError('BODY_ARM_AXIS_INVALID')
     axis=(b-a).normalized();u=axis.cross(y)
     if u.length<1e-6:u=axis.cross(x)
     u.normalize();v=axis.cross(u).normalized()
     # Bone heads/tails define the section direction. Use the actual surface
     # extent along that axis, so an FBX tail outside the mesh is not a sample.
     pts=body_parts[name][0];lo=min((p-a).dot(axis) for p in pts);hi=max((p-a).dot(axis) for p in pts)
     widths=section(body_parts[name],axis,a,lo+(hi-lo)*fraction,u,v)
     destination.append(max(widths))
     if limb=='upperarm':lengths.append(length)
     else:lengths[-1]+=length
   dims={'torsoHeight':h,'chestWidth':chest[0],'chestDepth':chest[1],
    'waistWidth':waist[0],'waistDepth':waist[1],'hipWidth':hip[0],'hipDepth':hip[1],
    'neckWidth':neck[0],'neckDepth':neck[1],'sleeveLength':max(lengths),
    'upperArmDiameter':max(arms),'cuffDiameter':max(cuffs),'ease':h*.027,'fabricThickness':h*.007}
   # Same input contract as the existing clothing maker. Do not silently clamp
   # anatomically incompatible dimensions or claim an actual wear result.
   if any(not math.isfinite(v) or v<=0 for v in dims.values()) or not all(.08*h<=dims[k]<=1.2*h for k in
    ('chestWidth','waistWidth','hipWidth','chestDepth','waistDepth','hipDepth','neckWidth','neckDepth','sleeveLength','upperArmDiameter','cuffDiameter')):
    raise ValueError('BODY_PATTERN_PROPORTION_UNSUPPORTED')
   if (dims['neckWidth']>=dims['chestWidth'] or dims['neckDepth']>=dims['chestDepth']
    or dims['upperArmDiameter']>=min(dims['chestDepth'],h*.42)
    or dims['cuffDiameter']>dims['upperArmDiameter']*1.2):
    raise ValueError('BODY_PATTERN_SEAM_PROPORTION_UNSUPPORTED')
   pattern.update({'state':'MEASURED_INPUT_ONLY','styleInput':{'garmentMeasurements':dims},
    'allowanceMethod':'TORSO_RELATIVE_DESIGN_ALLOWANCES','coordinateFrame':'BLENDER_IMPORTED_BODY_REST',
    'armPoseFitVerified':False})
  except (ValueError,KeyError,ArithmeticError) as exc:
   pattern['reason']=str(exc)
  result['garmentPatternInput']=pattern
 return result

# [Private cage alignment] Map official UV seam landmarks to the existing source rig.
# This is an editable first pass, never evidence of actual wear or native registration.
def cage_layout_hash(topology,loop_uv):
 import hashlib,json
 raw=json.dumps([topology,loop_uv],separators=(',',':'),allow_nan=False).encode()
 return hashlib.sha256(raw).hexdigest()

def fit_rest_vertices(inner,vertex_parts,bones,feedback=None,revision=None):
 import hashlib
 import numpy as np
 def joint(name,tail=False):
  b=bones.get(name)
  if b is None:raise ValueError('Missing source rig joint '+name)
  return b['tail' if tail else 'head']
 seams=[('Head','UpperTorso','Head',False),('LowerTorso','UpperTorso','UpperTorso',False)]
 for side in ('Left','Right'):
  seams.extend([(side+'UpperArm','UpperTorso',side+'UpperArm',False),
    (side+'LowerArm',side+'UpperArm',side+'LowerArm',False),
    (side+'Hand',side+'LowerArm',side+'LowerArm',True),
    (side+'UpperLeg','LowerTorso',side+'UpperLeg',False),
    (side+'LowerLeg',side+'UpperLeg',side+'LowerLeg',False),
    (side+'Foot',side+'LowerLeg',side+'LowerLeg',True)])
 vertices=np.asarray([tuple(p) for p in inner['positions']],dtype=float)
 anchors=[]; targets=[]
 for a,b,name,tail in seams:
  ids=[i for i,parts in enumerate(vertex_parts) if a in parts and b in parts]
  if len(ids)<3:raise ValueError('Official anatomical UV seam missing')
  anchors.append(vertices[ids].mean(axis=0));targets.append(joint(name,tail))
 anchors=np.asarray(anchors);targets=np.asarray(targets)
 # Interpolate on the XZ plane; preserve depth instead of collapsing the
 # near-planar source joint centers. Scale comes from actual landmark distances.
 xz=anchors[:,[0,2]];center=xz.mean(axis=0);span=float(np.ptp(xz,axis=0).max())
 if span<=0:raise ValueError('Degenerate anatomical landmarks')
 x=(xz-center)/span
 ratios=[]
 for i in range(len(x)):
  for j in range(i):
   d=np.linalg.norm(anchors[i,[0,2]]-anchors[j,[0,2]])
   if d>span*.08:ratios.append(np.linalg.norm(targets[i,[0,2]]-targets[j,[0,2]])/d)
 scale=float(np.median(ratios))
 if not math.isfinite(scale) or scale<=0:raise ValueError('Invalid rest scale')
 def kernel(a,b):
  r2=((a[:,None,:]-b[None,:,:])**2).sum(axis=2)
  return .5*r2*np.log(np.maximum(r2,1e-30))
 poly=np.c_[np.ones(len(x)),x]
 # [실측 피드백] Preserve the existing solution when it passes. If the
 # actual landmark error or bounds reject it, retry bounded conditioning
 # against the same measurements, never relaxing the original limits.
 values=targets.copy();values[:,1]-=anchors[:,1]*scale
 rhs=np.vstack([values,np.zeros((3,3))])
 gram=kernel(x,x)
 limit=float(np.ptp(targets,axis=0).max()*3)
 # Identical measured landmarks and cage geometry may reuse only the
 # numerical starting choice, not a previous fit result or runtime verdict.
 identity=hashlib.sha256()
 for values_array in (vertices,anchors,targets):
  identity.update(str(values_array.shape).encode('ascii'))
  identity.update(np.asarray(values_array,dtype='<f8').tobytes())
 geometry=identity.hexdigest()
 candidates=(1e-9,1e-8,1e-7,1e-6,1e-5)
 prior=(feedback or {}).get(geometry)
 preferred=prior.get('selectedRegularization') if isinstance(prior,dict) and prior.get('fitRevision')==revision else None
 order=([preferred]+[v for v in candidates if v!=preferred]) if preferred in candidates else list(candidates)
 attempts=[]
 for regularization in order:
  system=np.block([[gram+np.eye(len(x))*regularization,poly],[poly.T,np.zeros((3,3))]])
  try:coeff=np.linalg.solve(system,rhs)
  except np.linalg.LinAlgError:
   attempts.append({'regularization':regularization,'reason':'SINGULAR_LANDMARK_SYSTEM'})
   continue
  def evaluate(points):
   q=(points[:,[0,2]]-center)/span
   result=np.c_[kernel(q,x),np.ones(len(q)),q]@coeff
   result[:,1]+=points[:,1]*scale
   return result
  mapped=evaluate(vertices)
  error=float(np.linalg.norm(evaluate(anchors)-targets,axis=1).max())
  if not np.isfinite(mapped).all() or not math.isfinite(error):
   attempts.append({'regularization':regularization,'reason':'NONFINITE_MAPPING'})
   continue
  extent=float(np.ptp(mapped,axis=0).max())
  if not math.isfinite(extent):
   attempts.append({'regularization':regularization,'reason':'NONFINITE_BOUNDS'})
   continue
  reason='LANDMARK_ERROR' if error>.002 else 'EXCESSIVE_BOUNDS' if extent>limit else 'REST_GEOMETRY_ACCEPTED'
  attempts.append({'regularization':regularization,'reason':reason,'landmarkError':error,'extent':extent})
  if reason=='REST_GEOMETRY_ACCEPTED':
   result={'geometrySha256':geometry,'fitRevision':revision,'selectedRegularization':regularization,
     'reusedMeasuredStrategy':preferred in candidates,'attempts':attempts}
   if feedback is not None:feedback[geometry]=result
   return mapped.tolist(),error,result
 raise ValueError('Unstable anatomical alignment: '+','.join(a['reason'] for a in attempts))

def read_verified_fit_experience(learning_root):
 import json,re,subprocess
 # [기존 바이브 학습 장부] 읽기 전용으로 정확한 자산 원본의 검증된 기록만 사용.
 # 다른 게임/자산의 실패나 일반 경험치 점수는 피팅 품질 판정을 변경하지 않는다.
 learning_revision=None; learning_by_sha={}
 if learning_root:
  learning_root=learning_root.resolve()
  learning_revision=subprocess.check_output(['git','rev-parse','HEAD'],cwd=learning_root,text=True).strip()
  if not re.fullmatch(r'[0-9a-f]{40}',learning_revision):raise ValueError('LEARNING_REVISION_INVALID')
  memory=json.loads((learning_root/'.vibe2'/'experience.json').read_text(encoding='utf-8'))
  for record in memory.get('records',[]):
   if not isinstance(record,dict) or record.get('verified') is not True or record.get('reusable') is not True:continue
   if record.get('gameId')!='mare-essentia' or str(record.get('engine','')).lower()!='roblox':continue
   if record.get('infrastructureFailure') is True or record.get('retrievalEligible') is False or record.get('quarantineReason'):continue
   if str(record.get('outcome','')).upper() not in ('PASS','FAIL'):continue
   identity=record.get('id')
   if not isinstance(identity,str) or not re.fullmatch(r'[A-Za-z0-9_.:-]{1,160}',identity):continue
   evidence=[x for x in record.get('evidence',[]) if isinstance(x,str)]
   if any(re.fullmatch(r'(?:infrastructure|infra)[ _-]?failure\s*[:=]\s*(?:true|yes|1)',x,re.I) for x in evidence):continue
   hashes={m.group(1) for x in evidence if (m:=re.fullmatch(r'(?:asset-source-sha256|asset-sha256):([0-9a-f]{64})',x))}
   if len(hashes)!=1:continue
   revisions={x for x in evidence if re.fullmatch(r'source-revision:[0-9a-f]{40}',x)}
   artifacts={x for x in evidence if re.fullmatch(r'artifact-id:\S+',x)}
   runs={x for x in evidence if re.fullmatch(r'(?:actions-run|qa-run):[1-9][0-9]*',x)}
   refs={x for x in evidence if re.fullmatch(r'(?:runtime-evidence-ref|qa-evidence-ref):\S+',x)}
   outcome=str(record.get('outcome','')).upper()
   exact_proof=len(revisions)==1 and len(artifacts)==1 and bool(runs) and bool(refs)
   clipping=outcome=='FAIL' and exact_proof and any(re.fullmatch(r'(?:verified-marker:)?VERIFIED_CLOTHING_CLIPPING_FAILURE',x,re.I) for x in evidence)
   runtime_pass=outcome=='PASS' and exact_proof and any(x=='ROBLOX_OPEN_CLOUD_ASSET_RUNTIME_BINDING_PASS' for x in evidence) and 'roblox-open-cloud-runtime:PASS' in evidence
   entry=learning_by_sha.setdefault(next(iter(hashes)),[])
   if not any(x['id']==identity for x in entry):
    entry.append({'id':identity,'outcome':outcome,'cause':str(record.get('failureCause') or '')[:160],
      'verifiedAt':record.get('lastVerifiedAt') or record.get('createdAt'),
      'clippingVerified':clipping,'runtimePassVerified':runtime_pass,
      'artifactIdentity':next(iter(artifacts)) if exact_proof else None})
 return learning_revision,learning_by_sha


def prepare_cage_candidates(args,out,inner,vertex_parts,garments,sources):
 import json,re,tempfile
 import numpy as np
 # No public derivative: all mapping files and editable models stay outside checkout.
 dest=out/'candidates';dest.mkdir(exist_ok=False)
 common_bones={b['name']:b for b in args.reference_bones}
 layout=cage_layout_hash(inner['topology'],inner['loopUv'])
 commands=[];rejected=[]
 # Read recent existing private receipts, not a separate learning store.
 # Only exact geometry + implementation can suggest a bounded starting choice.
 revision=file_hash(Path(__file__))
 feedback={}
 previous=sorted((p for p in out.parent.iterdir() if p!=out and not p.is_symlink() and p.is_dir()
   and re.fullmatch(r'[0-9]{5,15}-[0-9]{1,3}',p.name)),
   key=lambda p:tuple(map(int,p.name.split('-'))),reverse=True)[:8]
 for prior_run in previous:
  report=prior_run/'cage-summary.json'
  try:
   if report.is_symlink() or not report.is_file() or report.stat().st_size>1024*1024:continue
   prior=json.loads(report.read_text(encoding='utf-8'))
   if prior.get('stage')!='PRIVATE_CAGE_CANDIDATES' or prior.get('registrationApproved') is not False:continue
   for row in prior.get('rows',[]):
    fit=row.get('restFitFeedback')
    if not isinstance(fit,dict) or fit.get('fitRevision')!=revision:continue
    geometry=fit.get('geometrySha256','')
    if not isinstance(geometry,str) or not re.fullmatch(r'[a-f0-9]{64}',geometry):continue
    chosen=fit.get('selectedRegularization')
    if chosen not in (1e-9,1e-8,1e-7,1e-6,1e-5):continue
    attempts=fit.get('attempts',[])
    if not isinstance(attempts,list) or not attempts:continue
    last=attempts[-1]
    if not isinstance(last,dict) or last.get('reason')!='REST_GEOMETRY_ACCEPTED' or last.get('regularization')!=chosen:continue
    feedback.setdefault(geometry,fit)
  except (OSError,ValueError,TypeError,AttributeError):continue
 with tempfile.TemporaryDirectory(prefix='fit-',dir=out) as work:
  for src,row in zip(sources,garments):
   try:
    bones={b['name']:b for b in row['bones']}
    shoe=src.stem in ('outfit_korea_boot_left-fit-v1','outfit_korea_boot_right-fit-v1')
    mapped,error,fit_feedback=fit_rest_vertices(inner,vertex_parts,common_bones if shoe else bones,feedback,revision)
    plan={'method':'OFFICIAL_UV_SEAM_SOURCE_REST_CANDIDATE','sourceSha256':row['sha256'],
      'templateSha256':args.template_sha256,'layoutSha256':layout,'restVertices':mapped,'landmarkError':error,'fitFeedback':fit_feedback}
    rework=args.learning_rework.get(row['sha256'])
    if rework is not None:plan['learningRework']=rework
    if shoe:
     side='Left' if '_left-' in src.stem else 'Right'
     foot=[i for i,parts in enumerate(vertex_parts) if side+'Foot' in parts]
     if not foot:raise ValueError('Missing official shoe region')
     pts=np.asarray(mapped)[foot];lo=pts.min(axis=0);hi=pts.max(axis=0)
     mlo=np.min([m['min'] for m in row['meshes']],axis=0);mhi=np.max([m['max'] for m in row['meshes']],axis=0)
     width=mhi-mlo
     if min(width)<=0:raise ValueError('Degenerate shoe source')
     scale=float(max((hi[0]-lo[0])/width[0],(hi[1]-lo[1])/width[1])*1.08)
     center=(lo+hi)/2;shift=center-(mlo+mhi)*scale/2
     shift[2]=lo[2]-.015-mlo[2]*scale
     plan['shoeTransform']=[[scale,0,0,float(shift[0])],[0,scale,0,float(shift[1])],[0,0,scale,float(shift[2])],[0,0,0,1]]
     plan['allowedVertices']=foot
     plan['method']='OFFICIAL_UV_FOOT_SOURCE_REST_CANDIDATE'
    path=Path(work)/(src.stem+'.json')
    path.write_text(json.dumps(plan,allow_nan=False),encoding='utf-8')
    commands.append(['--cage-template',str(args.cage_template.resolve()),'--template-sha256',args.template_sha256,
      '--cage-source',str(src),'--alignment',str(path),'--max-offset','.6','--private-output',str(dest),'--workers','1'])
   except (ValueError,ArithmeticError,RuntimeError) as exc:
    rejected.append({'source':src.name,'sourceSha256':row['sha256'],'reason':type(exc).__name__,
      'diagnostic':str(exc)[:240] if isinstance(exc,ValueError) else type(exc).__name__})
  failed=parallel_blender(commands,4,allow_partial=True)
 rows=[]
 for src in sources:
  name=src.stem.removesuffix('-fit-v1').removesuffix('-source')
  blendfile=dest/(name+'-cage-candidate.blend');proof=blendfile.with_suffix('.json')
  if blendfile.is_file() and proof.is_file():
   row=json.loads(proof.read_text(encoding='utf-8'))
   if row.get('candidateSha256')!=file_hash(blendfile) or row.get('sourceSha256')!=file_hash(src) or row.get('registrationApproved') is not False:
    raise ValueError('Private candidate identity mismatch')
   rows.append({'source':src.name,'file':blendfile.name,'receipt':proof.name,'sha256':row['candidateSha256'],
     'sourceSha256':row['sourceSha256'],'restFitFeedback':row.get('restFitFeedback'),
     'learningRework':row.get('learningRework'),'fitDiagnostics':row.get('fitDiagnostics')})
 summary={'stage':'PRIVATE_CAGE_CANDIDATES','requested':len(sources),'completed':len(rows),'rows':rows,
   'rejected':rejected,'workerFailures':len(failed),'learningRevision':args.learning_revision,
   'failureEvidence':[{'source':Path(cmd[cmd.index('--cage-source')+1]).name,
     'sourceSha256':file_hash(Path(cmd[cmd.index('--cage-source')+1])),
     'exitCode':code,'reason':reason} for cmd,code,reason in failed],
   'learnedReworkCount':sum(bool(r.get('learningRework')) for r in rows),'learningState':'PENDING_NATIVE_EVIDENCE',
   'nativeWearVerified':False,'registrationApproved':False}
 (out/'cage-summary.json').write_text(json.dumps(summary,indent=2),encoding='utf-8')
 print('MARE_WARDROBE_CANDIDATES='+str(len(rows))+'/'+str(len(sources)),flush=True)

# Private rest-frame measurement for the existing fitting workflow.
# Official references and their measurements never enter the public checkout.
def measure_reference(argv):
 import argparse,hashlib,json,re
 from datetime import datetime
 parser=argparse.ArgumentParser()
 parser.add_argument('--measure-reference',action='store_true',required=True)
 parser.add_argument('--prepare-candidates',action='store_true')
 parser.add_argument('--learning-root',type=Path)
 parser.add_argument('--learned-only',action='store_true')
 parser.add_argument('--body-reference',type=Path,required=True)
 parser.add_argument('--body-sha256',required=True)
 parser.add_argument('--cage-template',type=Path,required=True)
 parser.add_argument('--template-sha256',required=True)
 parser.add_argument('--private-output',type=Path,required=True)
 args=parser.parse_args(argv)
 root=next((p for p in D.parents if (p/'.git').exists()),None)
 out=args.private_output.resolve()
 if root is None or out==root or root in out.parents:raise ValueError('Private output outside checkout required')
 for file,digest in ((args.body_reference,args.body_sha256),(args.cage_template,args.template_sha256)):
  file=file.resolve()
  if root in file.parents or file.suffix.lower()!='.fbx' or not re.fullmatch(r'[0-9a-f]{64}',digest) or file_hash(file)!=digest:
   raise ValueError('Private official FBX identity mismatch')
 manifest=json.loads((D/'fit-manifest.json').read_text(encoding='utf-8'))
 sources=[]
 for row in manifest['rows']:
  src=(D/row['file']).resolve()
  if src.parent!=(D/'skinned').resolve() or file_hash(src)!=row['sha256']:raise ValueError('Garment source mismatch')
  sources.append(src)
 for row in manifest['residentOriginalFitCandidates']:
  src=(D/row['path']).resolve()
  if src.parent!=(D/'skinned').resolve():raise ValueError('Garment source path mismatch')
  raw=src.read_bytes()
  if hashlib.sha1(b'blob '+str(len(raw)).encode()+b'\x00'+raw).hexdigest()!=row['blob']:raise ValueError('Resident garment source mismatch')
  sources.append(src)
 if not sources or len(set(sources))!=len(sources):raise ValueError('Expected unique manifest sources')
 # [학습 → 기존 가공기] 검증된 동일 원본의 최신 판정만 사용한다.
 # 장착 불일치나 인프라 실패는 형상 변경 근거가 아니다.
 if args.learned_only and (not args.learning_root or not args.prepare_candidates):
  raise ValueError('Learned rework requires verified memory and candidate preparation')
 args.learning_revision,lessons=read_verified_fit_experience(args.learning_root)
 args.learning_rework={}
 revision=file_hash(Path(__file__))
 for src in sources:
  sha=file_hash(src);dated=[]
  for lesson in lessons.get(sha,[]):
   try:
    when=datetime.fromisoformat(str(lesson['verifiedAt']).replace('Z','+00:00'))
    if when.tzinfo is None:continue
   except (ValueError,TypeError):continue
   dated.append((when,lesson))
  if not dated:continue
  # 같은 후보의 반복 보고는 한 건으로 계산한다. 관련 없는 성공/실패는
  # 관통을 수정할 근거도, 이전 관통 실패를 해결했다는 근거도 아니다.
  clipping=[(t,v) for t,v in dated if v.get('clippingVerified') and re.search(r'clothing[ _-]*clipping|garment[ _-]*clipping|wardrobe[ _-]*clipping|복장[ \t]*관통|의상[ \t]*관통',v['cause'],re.I)]
  if not clipping:continue
  newest=max(t for t,_ in clipping)
  # 일반 로드 성공은 착용 관통 해결을 증명하지 않는다. 같은 아티팩트의
  # 검증된 성공과 실패가 함께 존재할 때는 모순된 증거로 보고 재가공 보류.
  latest_artifacts={v['artifactIdentity'] for t,v in clipping if t==newest}
  if any(t>=newest and v.get('runtimePassVerified') and v['artifactIdentity'] in latest_artifacts for t,v in dated):continue
  distinct={}
  for t,v in sorted(clipping,key=lambda x:(x[0],x[1]['id'])):
   distinct[v['artifactIdentity']]=(t,v)
  # 재실패는 후보 비교 실험에만 사용한다. 성공 승격/등록 여부는 기존 실제 착용 검증에서 결정.
  recent=sorted(distinct.values(),key=lambda x:(x[0],x[1]['id']),reverse=True)[:3]
  ids=sorted(v['id'] for _,v in recent)
  args.learning_rework[sha]={'sourceSha256':sha,'experienceIds':ids,'verifiedAt':newest.isoformat(),
    'strategy':'BOUNDED_OUTER_CLEARANCE','clearanceSteps':len(recent),'fitRevision':revision,'templateSha256':args.template_sha256}
 if args.learned_only:
  # 기존 비공개 후보 영수증에서 이미 전송된 같은 전략만 중복 제외한다.
  out.mkdir(parents=True,exist_ok=True)
  completed=set()
  previous=sorted((p for p in out.parent.iterdir() if p!=out and not p.is_symlink() and p.is_dir()
    and re.fullmatch(r'[0-9]{5,15}-[0-9]{1,3}',p.name)),key=lambda p:tuple(map(int,p.name.split('-'))),reverse=True)
  for prior_run in (previous if args.learning_rework else []):
   report=prior_run/'cage-summary.json'
   try:
    if report.is_symlink() or not report.is_file() or report.stat().st_size>1024*1024:continue
    prior=json.loads(report.read_text(encoding='utf-8'))
    if prior.get('stage')!='PRIVATE_CAGE_CANDIDATES' or prior.get('registrationApproved') is not False or not prior.get('dropboxFiles'):continue
    uploaded={(item.get('file'),item.get('sha256')) for item in prior['dropboxFiles'] if isinstance(item,dict)}
    for row in prior.get('rows',[]):
     sha=row.get('sourceSha256')
     if sha not in args.learning_rework or row.get('learningRework')!=args.learning_rework[sha]:continue
     if (row.get('file'),row.get('sha256')) in uploaded and any(name==row.get('receipt') for name,_ in uploaded):
      completed.add(sha)
    if completed==set(args.learning_rework):break
   except (OSError,ValueError,TypeError,AttributeError):continue
  reference_source=sources[0]
  sources=[src for src in sources if file_hash(src) in args.learning_rework and file_hash(src) not in completed]
  if not sources:
   (out/'cage-summary.json').write_text(json.dumps({'stage':'PRIVATE_CAGE_CANDIDATES','requested':0,'completed':0,
     'rows':[],'learningRevision':args.learning_revision,'learningState':'NO_NEW_VERIFIED_REWORK',
     'nativeWearVerified':False,'registrationApproved':False},indent=2),encoding='utf-8')
   print('MARE_WARDROBE_LEARNED_REWORK=0',flush=True)
   return
  print('MARE_WARDROBE_LEARNED_REWORK='+str(len(sources)),flush=True)
 body=scene_measurement(args.body_reference.resolve(),True,measure_body_pattern=True);template=scene_measurement(args.cage_template.resolve(),True)
 body_uv=body.pop('_cageUv');template_uv=template.pop('_cageUv')
 inners=[v for k,v in template_uv.items() if k.lower().endswith('_innercage')]
 outers=[v for k,v in template_uv.items() if k.lower().endswith('_outercage')]
 if len(inners)!=1 or len(outers)!=1:raise ValueError('Expected exact inner and outer cage UV maps')
 inner,outer=inners[0],outers[0]
 # Compare UV correspondences against the official 15-part body reference.
 # Coincident seam duplicates are distinct from UVs mapping to different positions.
 body_index={}
 for name,part in body_uv.items():
  if not name.lower().endswith('_outercage'):continue
  for key,indices in part['entries'].items():
   for i in indices:body_index.setdefault(key,[]).append((name,part['positions'][i]))
 matching=set();ambiguous=set();parts=Counter();missing=0
 vertex_parts=[set() for _ in inner['positions']]
 for key,indices in inner['entries'].items():
  hits=body_index.get(key,[])
  if not hits:missing+=1;continue
  matching.update(indices)
  if any((pos-hits[0][1]).length>0.00001 for _,pos in hits):ambiguous.update(indices)
  for name in {name for name,_ in hits}:
   parts[name]+=1
   for i in indices:vertex_parts[i].add(name.removesuffix('_OuterCage'))
 correspondence={'uvDecimalPlaces':5,'bodyCageCount':len([k for k in body_uv if k.lower().endswith('_outercage')]),
   'templateVertices':len(inner['positions']),'matchedTemplateVertices':len(matching),
   'ambiguousTemplateVertices':len(ambiguous),'unmatchedTemplateUvKeys':missing,
   'sharedKeysByBodyPart':dict(sorted(parts.items())),
   'templatePairSameTopologyAndUv':inner['topology']==outer['topology'] and inner['loopUv']==outer['loopUv'],
   'alignmentVerified':False,'meaning':'UV correspondence measurement only; anatomical rest-pose fitting still required'}
 print('MARE_WARDROBE_UV_MATCH='+str(len(matching))+'/'+str(len(inner['positions'])),flush=True)
 out.mkdir(parents=True,exist_ok=True)
 import tempfile
 with tempfile.TemporaryDirectory(prefix='measure-',dir=out) as work:
  files=[Path(work)/(src.stem+'.json') for src in sources]
  parallel_blender([['--measure-one',str(src),'--source-sha256',file_hash(src),'--private-output',str(dest)] for src,dest in zip(sources,files)])
  garments=[json.loads(dest.read_text(encoding='utf-8')) for dest in files]
  if any(row['sha256']!=file_hash(src) for row,src in zip(garments,sources)):raise ValueError('Measurement source identity mismatch')
  args.reference_bones=garments[0]['bones']
  if args.learned_only:
   if reference_source in sources:args.reference_bones=garments[sources.index(reference_source)]['bones']
   else:args.reference_bones=scene_measurement(reference_source)['bones']
 target=out/'rest-measurements.json'
 with target.open('x',encoding='utf-8') as stream:
  json.dump({'stage':'REST_MEASUREMENTS_ONLY','body':body,'template':template,'garments':garments,'uvCorrespondence':correspondence,
    'alignmentVerified':False,'nativeWearVerified':False,'registrationApproved':False},
    stream,ensure_ascii=True,indent=2,allow_nan=False)
 print('MARE_WARDROBE_REST_MEASURED='+str(len(garments)))
 if args.prepare_candidates:
  if len(matching)!=len(inner['positions']) or ambiguous or correspondence['bodyCageCount']!=15 or not correspondence['templatePairSameTopologyAndUv']:
   raise ValueError('Official cage UV correspondence incomplete')
  prepare_cage_candidates(args,out,inner,vertex_parts,garments,sources)

# [원본 자동 분류] 자체 제작 주민 자산과 등록 장부로 출처가 확인된 CC0 원본을 비공개 실측한다.
# 공식 착용 좌표 또는 케이지가 없는 원본은 공식 Studio 피팅 대상으로 남긴다.
def resident_inventory(argv):
 import argparse,hashlib,json,os,re,subprocess,tempfile,time
 parser=argparse.ArgumentParser()
 parser.add_argument('--resident-inventory',action='store_true',required=True)
 parser.add_argument('--private-output',type=Path,required=True)
 parser.add_argument('--learning-root',type=Path)
 args=parser.parse_args(argv)
 root=next((p for p in D.parents if (p/'.git').exists()),None)
 out=args.private_output.resolve()
 if root is None or out==root or root in out.parents:raise ValueError('Private output outside checkout required')
 game=root/'roblox-games'/'mare-essentia'
 manifest=json.loads((D/'fit-manifest.json').read_text(encoding='utf-8'))
 prepared={row['sourceBlob'] for row in manifest['residentOriginalFitCandidates']}
 people=game/'assets'/'people'
 registry_path=game/'assets-registered.json'
 registered={}
 if not registry_path.is_symlink():
  try:
   registry=json.loads(registry_path.read_text(encoding='utf-8'))
   if isinstance(registry,dict) and isinstance(registry.get('assets'),dict):
    registered=registry['assets']
  except (ValueError,OSError):
   pass # Keep the existing project-original path when no usable registry is available.
 policy=json.loads((root/'company-learning'/'platform-release-roadmap.json').read_text(encoding='utf-8'))
 blocked=policy['livingMotionVisualQualityContract']['assetAdaptation']['contentSafety']['blockedAssets']
 blocked_paths={p for row in blocked for p in row.get('sourcePaths',[])}
 blocked_hashes={h for row in blocked for h in row.get('sha256',[])}
 learning_revision,learning_by_sha=read_verified_fit_experience(args.learning_root)
 rows=[]; jobs=[]; duplicate_rows=[]; seen={}
 for folder in (game/'assets'/'people',game/'assets'/'inbox'/'People',game/'assets'/'inbox-hold'/'People'):
  if not folder.is_dir() or folder.is_symlink():continue
  for src in sorted(folder.glob('*.glb')):
   if not re.fullmatch(r'(?:outfit|hair|acc)_[a-z0-9_]+',src.stem):continue
   key=src.relative_to(root).as_posix()
   proof=src.with_suffix('.glb.license.json')
   stem=src.stem
   # Route by the authored family before checking its slot tokens. In particular,
   # "captain" is not "cap", and hair must not be sent to the hat fitter.
   tokens=set(stem.split('_')[1:])
   if stem.startswith('outfit_'):
    kind='SHOE' if tokens & {'boot','boots','shoe','shoes','sandal','sandals','geta','zori'} else 'CLOTHING'
   elif stem.startswith('hair_'):
    kind='BEARD' if tokens & {'beard','mustache','goatee'} else 'HAIR'
   else:
    kind='HAT' if tokens & {'hat','hats','furhat','cap','caps','turban','headcloth','gele','bonnet','tricorn','gat','sakkat','kasa','kofia','kokoshnik','guanmao'} else 'ACCESSORY'
   # This list matches the existing resident Pose slots for these original props.
   # It never promotes a catalog key without the proof + geometry checks below.
   row={'source':key,'kind':kind,'nativeWearVerified':False,'registrationApproved':False}
   rows.append(row)
   if src.is_symlink() or not proof.is_file() or proof.is_symlink() or src.stat().st_size>20*1024*1024 or proof.stat().st_size>256*1024:
    row['status']='HOLD_SOURCE_OR_PROOF';continue
   raw=src.read_bytes();sha=hashlib.sha256(raw).hexdigest()
   blob=hashlib.sha1(b'blob '+str(len(raw)).encode()+b'\x00'+raw).hexdigest()
   row['sourceSha256']=sha
   if key in blocked_paths or proof.relative_to(root).as_posix() in blocked_paths or sha in blocked_hashes:
    row['status']='HOLD_BLOCKED';continue
   try:meta=json.loads(proof.read_text(encoding='utf-8'))
   except (ValueError,OSError):row['status']='HOLD_PROOF_INVALID';continue
   if not isinstance(meta,dict):row['status']='HOLD_PROOF_INVALID';continue
   original=meta.get('dropboxOriginalProof',meta)
   if not isinstance(original,dict):row['status']='HOLD_PROOF_INVALID';continue
   exact_source=original.get('sourceSha256')==sha and original.get('sourceGitBlobSha1')==blob
   project_original=meta.get('license')=='PROJECT_ORIGINAL_ART' and original.get('projectOriginal') is True
   entry=registered.get('People/'+stem) if src.parent==people and meta.get('license')=='CC0-1.0' else None
   # Legacy CC0 sidecars describe the original; the current registry anchors
   # the exact bytes. This enables private measurements, not reupload or wear approval.
   registered_cc0=(
    isinstance(entry,dict) and entry.get('license')=='CC0-1.0' and entry.get('assetType')=='Model'
    and entry.get('usePermissionGranted') is True and re.fullmatch(r'[1-9][0-9]*',str(entry.get('assetId','')))
    and entry.get('source')==key and entry.get('sourceSha256')==sha and original.get('sourceSizeBytes')==len(raw)
   )
   if not exact_source or not (project_original or registered_cc0):
    row['status']='HOLD_RIGHTS_OR_HASH';continue
   if subprocess.run(['git','ls-files','--error-unmatch',key,proof.relative_to(root).as_posix()],cwd=root,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL).returncode:
    row['status']='HOLD_UNTRACKED';continue
   if blob in prepared:row['status']='EXISTING_FIT_CANDIDATE';continue
   if sha in seen:
    row['status']='DUPLICATE_SOURCE'; row['duplicateOf']=seen[sha]
    duplicate_rows.append(row);continue
   seen[sha]=key
   row['status']='PENDING_OFFICIAL_FIT'
   lessons=learning_by_sha.get(sha,[])
   row['learningEvidenceIds']=[x['id'] for x in lessons][:16]
   row['verifiedPriorFailure']=any(x['outcome']=='FAIL' and re.search(r'wardrobe|garment|cage|measurement|clothing|accessory.fit',x['cause'],re.I) for x in lessons)
   jobs.append((src,row))
 out.mkdir(parents=True,exist_ok=True)
 # Cache only complete, finite measurements of the exact source and fitter.
 # Failed temporary outputs must never become permanent cached evidence.
 cache=out.parent/'resident-measurements'
 if cache.is_symlink():raise ValueError('Invalid private measurement cache')
 cache.mkdir(exist_ok=True)
 revision=file_hash(Path(__file__))
 def read_measurement(file,sha):
  if file.is_symlink():return None,'MEASUREMENT_PATH_INVALID'
  if not file.is_file():return None,'MEASUREMENT_MISSING'
  try:measured=json.loads(file.read_text(encoding='utf-8'))
  except (ValueError,OSError):return None,'MEASUREMENT_INVALID_JSON'
  if not isinstance(measured,dict) or measured.get('sha256')!=sha:return None,'MEASUREMENT_IDENTITY_MISMATCH'
  meshes=measured.get('meshes')
  if not isinstance(meshes,list) or not meshes or not isinstance(measured.get('bones'),list):
   return None,'MEASUREMENT_GEOMETRY_MISSING'
  for mesh in meshes:
   if not isinstance(mesh,dict):return None,'MEASUREMENT_GEOMETRY_INVALID'
   lo=mesh.get('min');hi=mesh.get('max')
   if not isinstance(lo,list) or not isinstance(hi,list) or len(lo)!=3 or len(hi)!=3:
    return None,'MEASUREMENT_BOUNDS_INVALID'
   if not all(type(v) in (int,float) and math.isfinite(v) for v in lo+hi) or any(x>y for x,y in zip(lo,hi)):
    return None,'MEASUREMENT_BOUNDS_INVALID'
   if type(mesh.get('vertices')) is not int or mesh['vertices']<=0:
    return None,'MEASUREMENT_GEOMETRY_INVALID'
  return measured,None
 measured_by_sha={};pending=[];isolated=[];initial_failures=0;recovered=0;retried=0;start=time.monotonic()
 with tempfile.TemporaryDirectory(prefix='resident-',dir=out) as work:
  work=Path(work)
  for src,row in jobs:
   sha=row['sourceSha256'];dest=cache/(sha+'-'+revision[:16]+'.json')
   measured,cause=read_measurement(dest,sha)
   if measured is not None:
    measured_by_sha[sha]=measured;row['measurementOutcome']='CACHE_REUSED'
   else:
    row['previousMeasurementCause']=cause
    (isolated if row['verifiedPriorFailure'] else pending).append((src,row,dest))
  def run_measurements(entries,attempt,workers):
   nonlocal initial_failures
   commands=[];attempt_paths={}
   for src,row,dest in entries:
    tmp=work/(row['sourceSha256']+'-'+attempt+'.json')
    commands.append(['--measure-one',str(src),'--source-sha256',row['sourceSha256'],'--private-output',str(tmp)])
    attempt_paths[row['sourceSha256']]=tmp
   failed=parallel_blender(commands,workers,allow_partial=True)
   failed_paths={Path(args[args.index('--private-output')+1]):reason for args,code,reason in failed}
   if attempt=='parallel':initial_failures=len(failed)
   unresolved=[]
   for src,row,dest in entries:
    sha=row['sourceSha256'];tmp=attempt_paths[sha]
    measured,cause=read_measurement(tmp,sha)
    if tmp in failed_paths:cause=('MEASUREMENT_WORKER_EXIT' if failed_paths[tmp]=='WARDROBE_WORKER_EXIT' else failed_paths[tmp])
    if cause is not None:
     row['measurementFailureCause']=cause
     unresolved.append((src,row,dest));continue
    os.replace(tmp,dest)
    measured_by_sha[sha]=measured
    row['measurementOutcome']='SERIAL_RECOVERED' if attempt=='serial' else 'VERIFIED_FAILURE_ISOLATED' if attempt=='learned' else 'PARALLEL_MEASURED'
   return unresolved
  unresolved=run_measurements(pending,'parallel',4)
  unresolved+=run_measurements(isolated,'learned',1)
  # Use the observed failure to change the next processing attempt, not to
  # manufacture native wear evidence or penalize the canonical game mastery.
  if unresolved:
   retried=len(unresolved)
   for _,row,_ in unresolved:row['firstAttemptFailureCause']=row['measurementFailureCause']
   unresolved=run_measurements(unresolved,'serial',1)
   recovered=retried-len(unresolved)
  for _,row,_ in unresolved:
   row['status']='HOLD_MEASUREMENT_FAILED';row['measurementOutcome']='UNRESOLVED'
 # Share the measured geometry, not the source's category, route or approval.
 # Every alias passed its own proof and block-list checks above; no new Blender job.
 for row in [row for _,row in jobs]+duplicate_rows:
  measured=measured_by_sha.get(row['sourceSha256'])
  if measured is None:continue
  row.pop('measurementFailureCause',None)
  if row['status']=='DUPLICATE_SOURCE':row['measurementOutcome']='DUPLICATE_MEASUREMENT_REUSED'
  row['meshCount']=len(measured['meshes'])
  row['vertices']=sum(m['vertices'] for m in measured['meshes'])
  row['boneCount']=len(measured['bones'])
  row['bounds']={'min':[min(m['min'][i] for m in measured['meshes']) for i in range(3)],'max':[max(m['max'][i] for m in measured['meshes']) for i in range(3)]}
  rigid_targets={
   'acc_sailor_headband':'Head',
   'acc_pearl_hairpin':'Head',
   'acc_guild_badge':'UpperTorso',
  }
  stem=Path(row['source']).stem
  target=rigid_targets.get(stem)
  size=[hi-lo for lo,hi in zip(row['bounds']['min'],row['bounds']['max'])]
  if target and row['boneCount']==0 and 1<=row['meshCount']<=24 and min(size)>0.0001:
   # These exact props already follow one joint in the resident runtime.
   # Several meshes do not make a rigid headband or badge a caged garment.
   row['residentFitTarget']=target
   row['nextAction']='OFFICIAL_ATTACHMENT_FIT_AND_NATIVE_WEAR'
  else:
   row['nextAction']='OFFICIAL_AVATAR_SETUP_AND_ACCESSORY_FITTING' if row['kind'] in ('CLOTHING','SHOE') or row['meshCount']!=1 else 'OFFICIAL_ATTACHMENT_FIT_AND_NATIVE_WEAR'
 summary={'stage':'RESIDENT_FIT_INVENTORY','rows':rows,'counts':dict(Counter(r['status'] for r in rows)),'kinds':dict(Counter(r['kind'] for r in rows)),
  'sourceRevision':subprocess.check_output(['git','rev-parse','HEAD'],cwd=root,text=True).strip(),
  'workerFailures':len(unresolved),'initialWorkerFailures':initial_failures,'serialRetryCount':retried,'recoveredMeasurements':recovered,
  'learningRevision':learning_revision,'learningMatches':sum(bool(r.get('learningEvidenceIds')) for r in rows),
  'learnedIsolationCount':len(isolated),'measurementSeconds':round(time.monotonic()-start,3),
  'measurementOutcomes':dict(Counter(r['measurementOutcome'] for r in rows if 'measurementOutcome' in r)),
  'learningState':'PENDING_NATIVE_EVIDENCE','nativeWearVerified':False,'registrationApproved':False}
 (out/'resident-fit-inventory.json').write_text(json.dumps(summary,indent=2,allow_nan=False),encoding='utf-8')
 print('MARE_RESIDENT_FIT_INVENTORY='+json.dumps(summary['counts'],sort_keys=True),flush=True)
 print('MARE_RESIDENT_FIT_RECOVERY='+json.dumps({'retried':retried,'recovered':recovered,'unresolved':len(unresolved)},sort_keys=True),flush=True)
 if unresolved:raise RuntimeError('RESIDENT_MEASUREMENT_PARTIAL')

def main():
 import argparse,sys,json,re
 from mathutils import Matrix
 if '--' not in sys.argv:
  for src in sorted((D/'national').glob('*.glb')):run(src)
  return
 if '--resident-inventory' in sys.argv[sys.argv.index('--')+1:]:
  resident_inventory(sys.argv[sys.argv.index('--')+1:]);return
 if '--measure-one' in sys.argv[sys.argv.index('--')+1:]:
  parser=argparse.ArgumentParser()
  parser.add_argument('--measure-one',type=Path,required=True)
  parser.add_argument('--source-sha256',required=True)
  parser.add_argument('--private-output',type=Path,required=True)
  a=parser.parse_args(sys.argv[sys.argv.index('--')+1:])
  src=a.measure_one.resolve();out=a.private_output.resolve()
  root=next((p for p in D.parents if (p/'.git').exists()),None)
  allowed={ (D/'skinned').resolve() }
  if root is not None:
   game=root/'roblox-games'/'mare-essentia'/'assets'
   allowed.update((game/p).resolve() for p in ('people','inbox/People','inbox-hold/People'))
  if root is None or root in out.parents or out==root or src.parent not in allowed or src.suffix.lower()!='.glb' or file_hash(src)!=a.source_sha256:
   raise ValueError('Invalid private measurement input')
  # Keep incomplete measurements out of the published private receipt.
  import os,tempfile
  if out.exists():raise FileExistsError(str(out))
  payload=scene_measurement(src)
  tmp=None
  try:
   with tempfile.NamedTemporaryFile(mode='w',encoding='utf-8',dir=out.parent,prefix=out.name+'.',suffix='.tmp',delete=False) as stream:
    tmp=Path(stream.name)
    json.dump(payload,stream,allow_nan=False)
    stream.flush()
    os.fsync(stream.fileno())
   if out.exists():raise FileExistsError(str(out))
   os.replace(tmp,out)
  finally:
   if tmp is not None and tmp.exists():tmp.unlink()
  return
 if '--measure-reference' in sys.argv[sys.argv.index('--')+1:]:
  measure_reference(sys.argv[sys.argv.index('--')+1:]);return
 parser=argparse.ArgumentParser()
 parser.add_argument('--cage-template',type=Path,required=True)
 parser.add_argument('--template-sha256',required=True)
 parser.add_argument('--cage-source',type=Path,nargs='+',required=True)
 parser.add_argument('--alignment',type=Path,required=True,help='4x4 template-to-source rest transform JSON; same frame for all selected sources')
 parser.add_argument('--max-offset',type=float,required=True,help='Maximum outward fitting distance in source units')
 parser.add_argument('--workers',type=int,choices=range(1,5),default=4)
 parser.add_argument('--private-output',type=Path,required=True)
 args=parser.parse_args(sys.argv[sys.argv.index('--')+1:])
 template=args.cage_template.resolve()
 output=args.private_output.resolve()
 repo_root=next((p for p in D.parents if (p/'.git').exists()),None)
 if repo_root is None:raise ValueError('Use the existing repository checkout')
 if output==repo_root or repo_root in output.parents:raise ValueError('Official derivatives must stay outside public checkout')
 if template.suffix.lower() not in ('.blend','.fbx'):raise ValueError('Use a licensed Blender/FBX template')
 if not re.fullmatch(r'[a-fA-F0-9]{64}',args.template_sha256) or file_hash(template)!=args.template_sha256.lower():
  raise ValueError('Official template hash mismatch')
 raw_alignment=json.loads(args.alignment.read_text(encoding='utf-8'))
 if isinstance(raw_alignment,dict):
  alignment=raw_alignment
  if len(args.cage_source)!=1 or alignment.get('sourceSha256')!=file_hash(args.cage_source[0].resolve()) or alignment.get('templateSha256')!=args.template_sha256.lower():
   raise ValueError('Private rest mapping identity mismatch')
  if repo_root in args.alignment.resolve().parents or not all(len(row)==3 and all(math.isfinite(x) for x in row) for row in alignment['restVertices']):
   raise ValueError('Invalid private rest vertices')
 else:
  alignment=Matrix(raw_alignment)
  if len(alignment)!=4 or len(alignment[0])!=4 or not all(math.isfinite(x) for row in alignment for x in row):
   raise ValueError('Expected a finite 4x4 rest transform')
 if not math.isfinite(args.max_offset) or args.max_offset<=0:raise ValueError('Positive fitting distance required')
 output.mkdir(parents=True,exist_ok=True)
 sources=[src.resolve() for src in args.cage_source]
 names=[src.stem.removesuffix('-fit-v1').removesuffix('-source') for src in sources]
 if len(set(names))!=len(names):raise ValueError('Duplicate garment output')
 for src in sources:
  if src.suffix.lower()!='.glb' or not src.is_file():raise ValueError('Expected existing GLB source')
 if args.workers>1 and len(sources)>1:
  parallel_blender([['--cage-template',str(template),'--template-sha256',args.template_sha256,'--cage-source',str(src),'--alignment',str(args.alignment.resolve()),'--max-offset',str(args.max_offset),'--private-output',str(output),'--workers','1'] for src in sources],args.workers)
 else:
  for src in sources:cage_candidate(src,template,alignment,output,args.max_offset,args.template_sha256.lower())

if __name__=='__main__':main()
