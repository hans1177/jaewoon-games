extends RefCounted
# Isolated reviewed upper-body pose data layer. This does not alter original AnimationLibrary or runtime game scripts.
var changed:Array
var frames:Array
func _init(data:Dictionary):
 changed=data.changed;frames=data.frames
 assert(changed.size()==11 and frames.size()==651)
func apply(sk:Skeleton3D,frame_index:int)->void:
 assert(frame_index>=0 and frame_index<frames.size())
 var row:Dictionary=frames[frame_index]
 assert(int(row.i)==frame_index)
 for n in changed:
  var id=sk.find_bone(n);assert(id>=0)
  var v=row.rotations[n]
  sk.set_bone_pose_rotation(id,Quaternion(v[0],v[1],v[2],v[3]))
 sk.force_update_all_bone_transforms()
