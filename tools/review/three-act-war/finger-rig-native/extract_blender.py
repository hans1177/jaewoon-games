# SPDX-License-Identifier: GPL-2.0-or-later
"""Offline authored joint rest/basis and LBS/DQS reference extraction."""
import bpy,json,hashlib
from pathlib import Path
from mathutils import Matrix
P=Path(__file__).parent;B=P.parent/'finger-rig-review/finger_rig_offline_review.blend'
assert hashlib.sha256(B.read_bytes()).hexdigest()=='328ea95053c967bbda355a24e5a3aabe0dff2eb650d09e087604d8db8eaa87f0'
D=json.loads((P.parent/'finger-rig-review/neutral_finger_authoring.json').read_text())
rig=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE');scene=bpy.context.scene
assert len(rig.data.bones)==49
C=Matrix(((1,0,0,0),(0,0,1,0),(0,-1,0,0),(0,0,0,1)))
fl=lambda m:[[float(x) for x in row] for row in m]
J={}
for s,data in D.items():
 for name in data['bones']:
  b=rig.data.bones[name];J[name]={'rest_world_y_up':fl(C@rig.matrix_world@b.matrix_local),'parent':b.parent.name}
ad=rig.animation_data
for t in ad.nla_tracks:t.mute=True
action=bpy.data.actions['finger_curl_review'];ad.action=action
for fr in [1,12,24]:
 scene.frame_set(fr);bpy.context.view_layer.update()
 for name in J:
  q=rig.pose.bones[name].matrix_basis.to_quaternion();J[name].setdefault('basis_quaternions_xyzw',[]).append([q.x,q.y,q.z,q.w])
scene.frame_set(12);bpy.context.view_layer.update();refs={}
for s in 'LR':
 o=bpy.data.objects['CC0 neutral finger rig review.'+s];m=next(m for m in o.modifiers if m.type=='ARMATURE')
 def ev():
  e=o.evaluated_get(bpy.context.evaluated_depsgraph_get());me=e.to_mesh();out=[list((C@e.matrix_world@v.co.to_4d())[:3]) for v in me.vertices];e.to_mesh_clear();return out
 m.use_deform_preserve_volume=False;bpy.context.view_layer.update();lbs=ev()
 m.use_deform_preserve_volume=True;bpy.context.view_layer.update();dqs=ev();refs[s]={'lbs':lbs,'dqs':dqs}
(P/'blender_finger_export_profile.json').write_text(json.dumps({'blender_version':bpy.app.version_string,'source_blend_sha256':hashlib.sha256(B.read_bytes()).hexdigest(),'joints':J,'frames':[1,12,24],'fps':24,'reference_positions':refs}))
print('EXTRACT_ACTUAL',len(J),{s:len(x['lbs']) for s,x in refs.items()})
