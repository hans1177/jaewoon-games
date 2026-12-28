import bpy, math, json, pathlib, hashlib, os
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
D=pathlib.Path(os.environ['LISBON_RESUME']); SRC=D/'source'; OUT=pathlib.Path(os.environ.get('LISBON_CANDIDATE_OUT',str(D/'candidate')))
assert not OUT.exists()
for record in json.loads((D/'source_manifest.json').read_text())['files']:
 q=SRC/record['file']; assert q.is_file() and not q.is_symlink() and hashlib.sha256(q.read_bytes()).hexdigest()==record['sha256'], record['file']
OUT.mkdir()
bpy.ops.wm.read_factory_settings(use_empty=True)
refs={}; rigs={}
for role in ['Body','Arms','Legs','Feet']:
 before=set(bpy.context.scene.objects)
 bpy.ops.import_scene.gltf(filepath=str(SRC/f'Female_Peasant_{role}.gltf'))
 new=set(bpy.context.scene.objects)-before
 o=next(x for x in new if x.type=='MESH' and x.name.startswith(f'Female_Peasant_{role}'))
 arm=next(x for x in new if x.type=='ARMATURE')
 assert len(arm.data.bones)==65
 arm.data.pose_position='REST'; arm.animation_data_clear(); refs[role]=o; rigs[role]=arm
bpy.context.view_layer.update()
def bvh(o):
 o.data.calc_loop_triangles()
 p=[o.matrix_world@v.co for v in o.data.vertices]
 faces=[tuple(t.vertices) for t in o.data.loop_triangles]
 return BVHTree.FromPolygons(p,faces,all_triangles=True),p,faces
body,bp,bf=bvh(refs['Body'])
# Truly measured waist top/overlap. Envelope lower rows intentionally roomy for narrow-stride skirt gait.
rows=[(.18,.254,.48),(.205,.258,.47),(.24,.258,.46),(.3,.25,.435),(.36,.246,.41),(.43,.242,.385),(.50,.24,.36),(.57,.236,.335),(.64,.248,.34),(.72,.245,.31),(.8,.239,.28),(.88,.231,.25),(.95,.220,.215),(1.0,.212,.185),(1.035,.206,.174),(1.045,.204,.170),(1.06,.197,.165),(1.08,.175,.147),(1.1,.13,.11),(1.12,.12,.109)]
N=80; verts=[]; faces=[]; weights=[]; mids=[]
def radial(theta,y,r=.0095):
 d=Vector((math.sin(theta),math.cos(theta),0)); p=Vector((0,0,y))
 hit=body.ray_cast(p+d*.6,-d,.7)
 if hit[0] is None:return None
 return hit[0]+d*r
def bw(point):
 q,n,i,_=body.find_nearest(point);ids=bf[i];a,b,c=[bp[id] for id in ids];u=b-a;v=c-a;r=q-a;den=u.dot(u)*v.dot(v)-u.dot(v)**2
 if abs(den)<1e-15:w=[1,0,0]
 else:
  x=(v.dot(v)*r.dot(u)-u.dot(v)*r.dot(v))/den;y=(u.dot(u)*r.dot(v)-u.dot(v)*r.dot(u))/den
  w=np.maximum(0,[1-x-y,x,y]);w=w/sum(w)
 W={};o=refs['Body']
 for idx,ww in zip(ids,w):
  for g in o.data.vertices[idx].groups:
   name=o.vertex_groups[g.group].name;W[name]=W.get(name,0)+float(ww)*g.weight
 return W
for j,(z,rx,ry) in enumerate(rows):
 t=(1.12-z)/.94
 for i in range(N):
  a=2*math.pi*i/N
  # Fine, continuous pleat amplitude grows toward hem, never forced into a wide floating waistband.
  wave=(.007+.009*t)*math.sin(10*a+.35*math.sin(z*7))+.004*math.cos(15*a+z*3)
  x=Vector(((rx+wave)*math.sin(a),(ry+wave)*math.cos(a)+.015*math.exp(-((z-.7)/.26)**2)*max(0,math.cos(a)),z+(.004*t*math.cos(6*a) if j<3 else 0)))
  if z>=1.10:
   q=radial(a,z,.0075 if z>=1.08 else .014)
   if q is None: raise RuntimeError('missing waist source ray')
   x=q
  elif z>=1.035:
   q=radial(a,z,.012)
   if q is not None:
    # Keep transition outside the contour and ensure measured source shoulder of hip.
    if q.xy.length>x.xy.length: x=q
  verts.append(x)
  s=max(0,min(1,(1.02-z)/.84));side=max(0,min(1,(x.x+.22)/.44));w1=.44*s;w2=.18*s*s
  w={'pelvis':1-w1-w2,'thigh_l':w1*side,'thigh_r':w1*(1-side),'calf_l':w2*side,'calf_r':w2*(1-side)}
  if z>=1.035:
   b=bw(x); f=1. if z>=1.10 else .8
   w={k:(1-f)*w.get(k,0)+f*b.get(k,0) for k in set(w)|set(b)}
  w=sorted([(v,k) for k,v in w.items() if v>1e-7],reverse=True)[:4];total=sum(v for v,k in w);weights.append({k:v/total for v,k in w})
for j in range(len(rows)-1):
 for i in range(N):
  a=j*N+i;b=j*N+(i+1)%N;c=(j+1)*N+(i+1)%N;d=(j+1)*N+i
  faces.extend([(a,b,c),(a,c,d)]);mids.extend([int(j==0)]*2)
# Turned bottom hem open at top, matching local drape.
for i in range(N):
 a=2*math.pi*i/N;verts.append(verts[i]-Vector((math.sin(a),math.cos(a),-.6))*.004);weights.append(weights[i].copy())
for i in range(N):
 a=i;b=(i+1)%N;c=len(rows)*N+(i+1)%N;d=len(rows)*N+i
 faces.extend([(a,b,c),(a,c,d)]);mids.extend([1,1])
mesh=bpy.data.meshes.new('Measured linen-wool skirt');mesh.from_pydata(verts,[],faces);mesh.update();obj=bpy.data.objects.new('Lisbon1517_independent_earth_wool_skirt',mesh);bpy.context.collection.objects.link(obj)
def material(name,rgb,trim=False):
 m=bpy.data.materials.new(name);m.diffuse_color=(*rgb,1);m.use_nodes=True
 ns=m.node_tree.nodes;ls=m.node_tree.links;bs=ns.get('Principled BSDF');bs.inputs['Base Color'].default_value=(*rgb,1);bs.inputs['Roughness'].default_value=.88;bs.inputs['Specular IOR Level'].default_value=.12
 Y,X=np.mgrid[0:1024,0:1024];U=X/1024;V=Y/1024;rng=np.random.default_rng(1517)
 weave=.013*np.sin(2*np.pi*(X/5+Y/8))+.012*np.cos(2*np.pi*Y/4)+.005*rng.normal(size=X.shape)
 wear=.028*np.sin(2*np.pi*(X/221+Y/337))+.023*np.cos(2*np.pi*Y/197)
 seam=np.zeros(X.shape);stitch=np.zeros(X.shape)
 for a in [0,.1667,.3333,.5,.6667,.8333]:
  q=np.minimum(np.abs(U-a),1-np.abs(U-a)); seam=np.maximum(seam,np.exp(-(q/.0019)**2));stitch=np.maximum(stitch,np.exp(-((q-.0035)/.0009)**2)*(np.mod(Y,13)<4))
 factor=(1+weave+wear)*(1-.19*seam+.09*stitch)
 rgbarr=factor[:,:,None]*np.array(rgb)[None,None,:]
 h=weave*.22+.008*seam;dx=(np.roll(h,-1,1)-np.roll(h,1,1))*2;dy=(np.roll(h,-1,0)-np.roll(h,1,0))*2
 norm=np.stack([-dx,-dy,np.ones_like(dx)],axis=-1);norm/=np.linalg.norm(norm,axis=-1,keepdims=True);norm=norm*.5+.5
 def tx(name,array,srgb):
  im=bpy.data.images.new(name,width=1024,height=1024,alpha=True);im.colorspace_settings.name='sRGB' if srgb else 'Non-Color';pix=np.ones((1024,1024,4),dtype=np.float32);pix[:,:,:3]=np.clip(array,0,1);im.pixels.foreach_set(pix.ravel());im.pack();node=ns.new('ShaderNodeTexImage');node.image=im;return node
 al=tx(name+' albedo',rgbarr,True);ls.new(al.outputs['Color'],bs.inputs['Base Color'])
 nm=tx(name+' normal',norm,False);nn=ns.new('ShaderNodeNormalMap');nn.inputs['Strength'].default_value=.37;ls.new(nm.outputs['Color'],nn.inputs['Color']);ls.new(nn.outputs['Normal'],bs.inputs['Normal'])
 ro=tx(name+' roughness',np.repeat(np.clip(.89+weave,.81,.96)[:,:,None],3,axis=2),False);ls.new(ro.outputs['Color'],bs.inputs['Roughness'])
 return m
obj.data.materials.append(material('Earth wool - muted brown',(.117,.076,.045)))
obj.data.materials.append(material('Turned hem - earth wool',(.080,.049,.030),True))
uv=mesh.uv_layers.new(name='UVMap'); 
for poly,mi in zip(mesh.polygons,mids):
 poly.material_index=mi;poly.use_smooth=True
 for li in poly.loop_indices:
  vi=mesh.loops[li].vertex_index;p=verts[vi];u=math.atan2(p.x,p.y)/(2*math.pi)%1;uv.data[li].uv=(u,(p.z-.18)/.94)
# Recalculate connected outward normals.
bpy.ops.object.select_all(action='DESELECT');obj.select_set(True);bpy.context.view_layer.objects.active=obj;bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.mesh.normals_make_consistent(inside=False);bpy.ops.object.mode_set(mode='OBJECT')
# Lower-only damped drape targets: symmetric signed flex without changing waistband or the exact original upper.
obj.shape_key_add(name='Basis')
for name,dx,dy in [('HemSidePositive',1,0),('HemSideNegative',-1,0),('HemForePositive',0,1),('HemForeNegative',0,-1)]:
 key=obj.shape_key_add(name=name)
 for i,v in enumerate(verts):
  a=math.atan2(v.x,v.y); t=max(0,min(1,(.79-v.z)/.61)); t=t*t*(3-2*t)
  # A few millimeters through mid-skirt, max ~18 mm at hem, subtle diagonal fold lift.
  key.data[i].co=v+Vector((dx*.018*t,dy*.018*t,.004*t*(dx*math.sin(a)+dy*math.cos(a))))
# Measured, gain-dependent rest drape avoids V4's full-gait penetration:
# Keep V3 skin weighting and wide walking envelope. At low locomotion gain
# retract only the lower front/back; no changes to the waist or original body.
key=obj.shape_key_add(name='RestDrape')
for i,v in enumerate(verts):
 a=math.atan2(v.x,v.y); t=max(0,min(1,(.94-v.z)/.76)); t=t*t*(3-2*t)
 key.data[i].co=v+Vector((-.003*t*math.sin(a),-.126*t*math.cos(a),.006*t*(1+math.cos(2*a))))
rig=rigs['Body']; groups={bone.name:obj.vertex_groups.new(name=bone.name) for bone in rig.data.bones}
for i,w in enumerate(weights):
 for k,v in w.items():groups[k].add([i],v,'REPLACE')
mod=obj.modifiers.new('Exact original 65 joints','ARMATURE');mod.object=rig;obj.parent=rig
bpy.context.view_layer.update();st,_,_=bvh(obj);hits={k:len(st.overlap(bvh(o)[0])) for k,o in refs.items()};gaps=[body.find_nearest(v)[3]*1000 for v in verts[-N*(1+3):-N]]
print('REST',hits,'waist sample median',np.median(gaps),'p95',np.percentile(gaps,95))
# Export only candidate and exact rig, original source meshes remain untouched.
bpy.ops.object.select_all(action='DESELECT');obj.select_set(True);rig.select_set(True);bpy.context.view_layer.objects.active=rig
out=OUT/'lisbon_earth_wool_skirt.glb';bpy.ops.export_scene.gltf(filepath=str(out),use_selection=True,export_format='GLB',export_animations=False)
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'fit_scene.blend'))
(OUT/'rest_receipt.json').write_text(json.dumps({'source':'CC0 Female Peasant original four raw GLTF/BIN modules','candidate_sha256':hashlib.sha256(out.read_bytes()).hexdigest(),'triangles':len(faces),'rest_overlap':hits,'waist_gap_median_mm':float(np.median(gaps)),'waist_gap_p95_mm':float(np.percentile(gaps,95)),'status':'HOLD_ACTUAL_GAIT_AND_RENDER_REQUIRED'},indent=2))
