# SPDX-License-Identifier: GPL-2.0-or-later
"""Independent offline Blender authoring adapter; no GPL source copied; not runtime."""
import bpy,json,hashlib,math,collections
import numpy as np
from mathutils import Vector,Quaternion
from pathlib import Path
P=Path(__file__).parent;BASE=P.parent/'triwar-retarget-review/shield.glb'
sha=lambda p:hashlib.sha256(Path(p).read_bytes()).hexdigest()
assert sha(BASE)=='cbc9b5b14059bd1d34ab3bbb154f101e1ed5bb2714e9774cbf4587279d1390a8'
assert bpy.app.version==(4,3,2)
D=json.loads((P/'neutral_finger_authoring.json').read_text())
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath=str(BASE));scene=bpy.context.scene;rig=next(o for o in scene.objects if o.type=='ARMATURE');ad=rig.animation_data
oldbones=[b.name for b in rig.data.bones];assert len(oldbones)==17
old_mesh=[o for o in scene.objects if o.type=='MESH']
original_actions={a.name:a for a in bpy.data.actions};assert len(original_actions)==5
def vals(m):return [float(x) for row in m for x in row]
def rest():return {n:{'matrix':vals(rig.data.bones[n].matrix_local),'parent':rig.data.bones[n].parent.name if rig.data.bones[n].parent else None} for n in oldbones}
def action_fingerprint():
 out={}
 for n,a in original_actions.items():
  entries=[]
  for f in a.fcurves:
   entries.append([f.data_path,f.array_index,[[list(k.co),list(k.handle_left),list(k.handle_right),k.interpolation] for k in f.keyframe_points]])
  out[n]=hashlib.sha256(json.dumps(entries,sort_keys=True).encode()).hexdigest()
 return out
def mesh_fingerprint():
 out={}
 for o in old_mesh:
  v=np.asarray([tuple(i.co) for i in o.data.vertices],np.float32);g=[[(w.group,w.weight) for w in x.groups] for x in o.data.vertices]
  f=[tuple(p.vertices) for p in o.data.polygons]
  h=hashlib.sha256(v.tobytes()+json.dumps([g,f]).encode()).hexdigest();out[o.name]=h
 return out
def samples():
 out={}
 for n,a in original_actions.items():
  for track in ad.nla_tracks:track.mute=True
  ad.action=a
  for t in [0,.25,.5,.75,.999]:
   st,en=a.frame_range;fr=st+(en-st)*t;scene.frame_set(int(fr),subframe=fr-int(fr));bpy.context.view_layer.update()
   out[n+':'+str(t)]=[vals(rig.pose.bones[b].matrix) for b in oldbones]
 return out
pre_rest=rest();pre_actions=action_fingerprint();pre_geometry=mesh_fingerprint();pre_pose=samples()
# Restore armature identity pose, no original action edited.
ad.action=None
for track in ad.nla_tracks:track.mute=True
for b in rig.pose.bones:b.matrix_basis.identity()
scene.frame_set(0);bpy.context.view_layer.update()
bpy.ops.object.select_all(action='DESELECT');rig.select_set(True);bpy.context.view_layer.objects.active=rig
bpy.ops.object.mode_set(mode='EDIT');inv=rig.matrix_world.inverted()
for s,data in D.items():
 for name,spec in data['bones'].items():
  assert name not in rig.data.edit_bones
  b=rig.data.edit_bones.new(name);b.head=inv@Vector(spec['head']);b.tail=inv@Vector(spec['tail']);b.parent=rig.data.edit_bones[spec['parent']]
  b.use_connect=bool(b.parent.name not in oldbones and (b.head-b.parent.tail).length<1e-6)
  # Roll consistent with actual measured neutral digit bending plane.
  axis=inv.to_3x3()@Vector(data['curl_axis_world'])
  b.align_roll(axis)
bpy.ops.object.mode_set(mode='OBJECT')
assert len(rig.data.bones)==49
hands={}
for s,data in D.items():
 name='CC0 neutral finger rig review.'+s;me=bpy.data.meshes.new(name);me.from_pydata(data['vertices'],[],data['faces']);me.update();o=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(o)
 # All measured neutral source coordinates are world-space; identity mesh transform
 # with original rig world transform handled by Blender's Armature modifier.
 for p in me.polygons:p.use_smooth=True
 groups={}
 for i,weights in enumerate(data['weights']):
  assert abs(sum(weights.values())-1)<1e-6 and 1<=len(weights)<=4
  for key,val in weights.items():
   assert key in rig.data.bones
   if key not in groups:groups[key]=o.vertex_groups.new(name=key)
   groups[key].add([i],val,'REPLACE')
 m=o.modifiers.new('Blender Armature preserve volume – offline review','ARMATURE');m.object=rig;m.use_vertex_groups=True;m.use_bone_envelopes=False;m.use_deform_preserve_volume=True
 hands[s]=(o,m)
 # Original V10 hand kept, hidden only in the offline review viewport/render.
 for source in old_mesh:
  if source.name.startswith('CC0 fitted hand.'+s):source.hide_render=True;source.hide_set(True)
assert pre_rest.keys()==rest().keys()
rest_err=max(abs(x-y) for n in oldbones for x,y in zip(pre_rest[n]['matrix'],rest()[n]['matrix']))
assert all(pre_rest[n]['parent']==rest()[n]['parent'] for n in oldbones)
assert pre_actions==action_fingerprint() and pre_geometry==mesh_fingerprint()
post_pose=samples();pose_err=float(max(np.max(np.abs(np.asarray(pre_pose[n])-np.asarray(post_pose[n]))) for n in pre_pose))
assert rest_err<1e-6 and pose_err<1e-6,(rest_err,pose_err)
ad.action=None
for b in rig.pose.bones:b.matrix_basis.identity()
scene.frame_set(0);bpy.context.view_layer.update()
def evaluated(o):
 dg=bpy.context.evaluated_depsgraph_get();ev=o.evaluated_get(dg);m=ev.to_mesh();v=np.asarray([tuple(ev.matrix_world@i.co) for i in m.vertices]);ev.to_mesh_clear();return v
def volume_cap(v,ff):
 # The source is an open wrist (22 boundary edges). Virtual cap for numeric
 # volume proxy only; not a new rendered/rigged mesh surface.
 edges=collections.Counter();directions={}
 for f in ff:
  for a,b in zip(f,f[1:]+f[:1]):k=tuple(sorted((a,b)));edges[k]+=1;directions[k]=(a,b)
 bd=[directions[k] for k,n in edges.items() if n==1];assert len(bd)==22
 center=np.mean(v[sorted({x for e in bd for x in e})],axis=0)
 q=v-center;vol=0.0
 for f in ff:
  for k in range(1,len(f)-1):vol+=np.dot(q[f[0]],np.cross(q[f[k]],q[f[k+1]]))/6
 # Centroid cap triangles have center origin; their contribution is zero.
 return abs(float(vol))
def set_curl(amount,only=None,key=None):
 for s,data in D.items():
  world_axis=Vector(data['curl_axis_world']);axis=rig.matrix_world.inverted().to_3x3()@world_axis
  for name,spec in data['bones'].items():
   pb=rig.pose.bones[name];pb.rotation_mode='QUATERNION';pb.rotation_quaternion=Quaternion((1,0,0,0))
   if name.startswith('finger_palm.'):continue
   digit,part,side=name.split('.');ang=[25,38,27][int(part)-1] if digit!='thumb' else [15,23,13][int(part)-1]
   if only is None or (digit,side)==only:
    bax=rig.data.bones[name].matrix_local.to_quaternion().inverted()@axis
    pb.rotation_quaternion=Quaternion(bax.normalized(),math.radians(ang)*amount)
   if key is not None:pb.keyframe_insert('rotation_quaternion',frame=key,group=name)
 bpy.context.view_layer.update()
set_curl(0);neutral={s:evaluated(o) for s,(o,m) in hands.items()}
# actual independent index curl verifies the opposite hand stays unchanged.
set_curl(1,only=('index','L'));independent={s:float(np.linalg.norm(evaluated(o)-neutral[s],axis=1).max()) for s,(o,m) in hands.items()}
assert independent['L']>.004 and independent['R']<1e-6
set_curl(1)
proof={}
for s,(o,m) in hands.items():
 base=neutral[s];dual=evaluated(o);m.use_deform_preserve_volume=False;bpy.context.view_layer.update();linear=evaluated(o);m.use_deform_preserve_volume=True;bpy.context.view_layer.update()
 assert np.isfinite(dual).all() and np.isfinite(linear).all()
 ff=D[s]['faces'];vb=volume_cap(base,ff);vd=volume_cap(dual,ff);vl=volume_cap(linear,ff)
 hinge={}
 for key,ids in D[s]['hinge_regions'].items():
  if len(ids)<3:continue
  spread=lambda v:float(np.sqrt(np.mean(np.sum((v[ids]-v[ids].mean(0))**2,axis=1))))
  ref=spread(base[...]);hinge[key]={'sample_vertices':len(ids),'dual_radial_spread_ratio':spread(dual)/max(ref,1e-9),'linear_radial_spread_ratio':spread(linear)/max(ref,1e-9)}
 proof[s]={'source_vertices':len(base),'source_faces':len(ff),'new_bones':len(D[s]['bones']),'actual_DQS_enabled':m.use_deform_preserve_volume,'virtual_wrist_cap_volume_neutral_m3':vb,'virtual_cap_volume_DQS_ratio':vd/vb,'virtual_cap_volume_LBS_ratio':vl/vb,'DQS_max_curl_motion_m':float(np.linalg.norm(dual-base,axis=1).max()),'hinge_region_spread_proxy':hinge}
# Author one independent technical curl action, don't mutate the five imported actions.
curl=bpy.data.actions.new('finger_curl_review');ad.action=curl
for fr,amt in [(1,0),(12,1),(24,0)]:
 scene.frame_set(fr);set_curl(amt,key=fr)
ad.action=None
for b in rig.pose.bones:b.matrix_basis.identity()
scene.frame_set(0);bpy.context.view_layer.update()
# Keep curl in its own review NLA track, muted by default; existing five original actions retained.
track=ad.nla_tracks.new();track.name='finger_curl_review';track.strips.new('finger_curl_review',1,curl);track.mute=True
assert pre_actions==action_fingerprint() and pre_geometry==mesh_fingerprint()
report={'status':'OFFLINE_TECHNICAL_SCAFFOLD_HOLD','source_glb_sha256':sha(BASE),'source_neutral_sha256':'8e761e6624b8f54536409135d1636da63b32486a90d4897f84e121d144f6fb4c','blender_version':bpy.app.version_string,'blender_binary_sha256':sha(Path(bpy.app.binary_path)),'original_body_bones':17,'added_per_hand':16,'total_bones':49,'original_clips':sorted(original_actions),'original_body_action_fcurves_identical':True,'original_body_mesh_vertex_face_weight_identical':True,'original_rest_max_abs_delta':rest_err,'original_pose_matrix_max_abs_delta':pose_err,'original_pose_matrix_samples':len(pre_pose)*17,'new_curl_action':{'name':curl.name,'frame_range':list(curl.frame_range),'tracks':len(curl.fcurves),'body_track_count':sum(f.data_path.split('"')[1] in oldbones for f in curl.fcurves)},'independent_index_curl_displacement_m':independent,'actual_hand_deformation':proof,'volume_limit':'virtual wrist cap numerical proxy; neutral hand scaffold, not final grip or device proof. DQS Blender modifier only; glTF/Godot not assumed DQS.','visual_approval':False,'game_registration':False}
assert report['new_curl_action']['body_track_count']==0
(P/'finger_rig_receipt.json').write_text(json.dumps(report,indent=2))
bpy.ops.wm.save_as_mainfile(filepath=str(P/'finger_rig_offline_review.blend'))
print('FINGER_RIG_ACTUAL',json.dumps(report),flush=True)
