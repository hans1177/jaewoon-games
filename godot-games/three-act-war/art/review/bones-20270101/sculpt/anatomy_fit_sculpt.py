# Executed inside the existing original-source armor/rig maker after parts are prepared.
import json,numpy as np
from mathutils import Vector
anatomy=json.load(open('source_profile/anatomy_exact_base.json'))
removed=[]
for ob in parts[:]:
 if ob.data.materials[0] in (bone,bone_l,cavity):
  removed.append(ob.name);parts.remove(ob);bpy.data.objects.remove(ob,do_unlink=True)
print('REPLACED_PRIMITIVE_BONES',len(removed))
def group_fit(names,target_lo,target_hi,group,subdiv=False,decimate=0):
 data=[anatomy[n] for n in names]
 points=np.asarray([v for m in data for v in m['verts']]);src_lo=points.min(0);src_hi=points.max(0)
 dst_lo=np.asarray(target_lo);dst_hi=np.asarray(target_hi)
 scale=(dst_hi-dst_lo)/np.maximum(src_hi-src_lo,1e-8)
 for name,m in zip(names,data):
  vs=((np.asarray(m['verts'])-src_lo)*scale+dst_lo).tolist()
  if group.startswith('hand_'):
   arr=np.asarray(vs);ctr=arr.mean(0);_,evec=np.linalg.eigh(np.cov(arr-ctr,rowvar=False));ax=evec[:,-1]
   longitudinal=((arr-ctr)@ax)[:,None]*ax
   vs=(ctr+longitudinal+1.82*((arr-ctr)-longitudinal)).tolist()
  o=addmesh('CC0 source fitted '+name,vs,m['faces'],bone,group,smooth=True)
  if name=='skull':
   o.data.materials.append(cavity)
   for p in o.data.polygons:
    x,y,z=p.center
    if .050<abs(x)<.151 and 2.158<z<2.218 and y>-.129:p.material_index=1
  if decimate:
   bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o
   mod=o.modifiers.new('Preserve anatomical silhouette mobile reduction','DECIMATE');mod.ratio=decimate
   bpy.ops.object.modifier_apply(modifier=mod.name);o.select_set(False)
  if subdiv:
   # no extra subdivisions; source surface topology and smooth material are retained.
   pass
 return len(names)
def segment_fit(names,a,b,group,radial=1.25):
 # Source proximal/distal endpoints derived from principal 3D anatomy axis;
 # maintain relative paired radius/ulna positions and orient the entire anatomical group.
 ps=np.asarray([v for n in names for v in anatomy[n]['verts']])
 center=ps.mean(0);cov=np.cov(ps-center,rowvar=False);_,vectors=np.linalg.eigh(cov);axis=vectors[:,-1]
 if axis[2]>0:axis=-axis
 t=(ps-center)@axis
 scl=(t.max()-t.min());src_mid=center+axis*(t.min()+t.max())/2
 a,b=Vector(a),Vector(b);dst=b-a;rot=Vector(axis.tolist()).rotation_difference(dst.normalized())
 q=dst.length/scl;dmid=(a+b)/2
 for n in names:
  m=anatomy[n];vs=[]
  for p in m['verts']:
   v=Vector(p)-Vector(src_mid.tolist());along=v.dot(Vector(axis.tolist()));ortho=v-Vector(axis.tolist())*along
   vs.append(tuple(dmid+rot@(Vector(axis.tolist())*along*q+ortho*radial)))
  addmesh('CC0 fitted articulated '+n,vs,m['faces'],bone,group,smooth=True)
 return len(names)
counts={}
sk=json.load(open('sculpt/skull_feature_warp.json'))
o=addmesh('CC0 skull source landmark sculpt',sk['verts'],sk['faces'],bone,'head',smooth=True)
o.data.materials.append(cavity);o.data.materials.append(bone_l)
for p in o.data.polygons:
 x,y,z=p.center
 if (.049<abs(x)<.156 and 2.157<z<2.236 and y>-.130) or (abs(x)<.031 and 2.108<z<2.175 and y>-.136):p.material_index=1
 elif 2.01<z<2.127 and y<-.155 and abs(x)<.113:p.material_index=2
bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o
m=o.modifiers.new('Sculpt source surface retopology','DECIMATE');m.ratio=.42;bpy.ops.object.modifier_apply(modifier=m.name);o.select_set(False)
counts['skull']=1
counts['pelvis']=group_fit(['hip','sacral','coccygeal'],(-.21,-.12,1.12),(.21,.12,1.31),'pelvis')
rib=['ripcage','clavicle.L','clavicle.R','shoulder_scapula.L','shoulder_scapula.R']
counts['thorax']=group_fit(rib,(-.30,-.14,1.37),(.30,.13,1.91),'chest')
spine=[k for k in anatomy if 'spine_lumbar' in k or 'spine_thoracic' in k]
counts['spine']=group_fit(spine,(-.077,-.012,1.26),(.077,.09,1.82),'spine')
neck=[k for k in anatomy if 'spine_cervical' in k]
counts['neck']=group_fit(neck,(-.076,-.07,1.90),(.076,.07,2.033),'neck')
for k,side,sign in [('R','L',1),('L','R',-1)]:
 for source_names,grp in [(['arm_humerus.'+side],'upper_'+k),(['arm_radius.'+side,'arm_ulna.'+side],'fore_'+k),(['leg_femur.'+side],'thigh_'+k),(['leg_tibula.'+side,'leg_fibula.'+side],'shin_'+k)]:
  counts[grp]=segment_fit(source_names,B[grp][0],B[grp][1],grp,radial=2.05 if grp.startswith(('upper_','fore_')) else 1.50)
 hand=[n for n in anatomy if n.endswith('.'+side) and (n.startswith('hand_center') or any(x in n for x in ['thumb','index','middle.middle','middle.ring','middle.little','metacarpal.middle','metacarpal.ring','metacarpal.little','proximal.middle','proximal.ring','proximal.little','distal.middle','distal.ring','distal.little']))]
 # Anatomical left and right source hands remain distinct; fit exact hand piece relative offsets together.
 counts['hand_'+k]=group_fit(hand,((.625 if sign>0 else -.82),-.135,.788),((.82 if sign>0 else -.625),.015,1.04),'hand_'+k)
print('FITTED_ANATOMY_EXACT_GROUPS',counts,'total',sum(counts.values()))
