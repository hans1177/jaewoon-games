extends RefCounted
## Source-specific 65-joint Quaternius hand pose. Optional diagnostic: not game integration.
const DIGITS := ["index","middle","ring","pinky","thumb"]
const SIDES := ["l","r"]
const RELAX := [[10.0,14.0,8.0],[12.0,16.0,9.0],[14.0,18.0,10.0],[16.0,20.0,12.0],[7.0,8.0,4.0]]
const GRIP := [[27.0,37.0,19.0],[31.0,42.0,23.0],[34.0,45.0,25.0],[37.0,47.0,27.0],[14.0,17.0,10.0]]
const EXACT_REST_SHA := ["1c64203f4e96d4fac0b7d4257eb411463d8d263ee066fadb55a04042b0844b39","2e7b4469b35b235eb0b97a43335bbf3a8f86197b1bcf7d33413484de9831f709"]
static func fingerprint(sk:Skeleton3D)->String:
 var a:=PackedStringArray()
 for i in sk.get_bone_count():
  var t:=sk.get_bone_rest(i);a.append(sk.get_bone_name(i));a.append(str(sk.get_bone_parent(i)))
  for v in [t.basis.x,t.basis.y,t.basis.z,t.origin]:
   for f in [v.x,v.y,v.z]:a.append(str(roundi(float(f)*1000000.0)))
 return "|".join(a).sha256_text()
var _sk:Skeleton3D
var _rot:Dictionary={}
var _axis:Dictionary={}
var _digit:Dictionary={}
var _joint:Dictionary={}
func configure(sk:Skeleton3D)->bool:
 _sk=null;_rot.clear();_axis.clear();_digit.clear();_joint.clear()
 if not is_instance_valid(sk) or sk.get_bone_count()!=65:return false
 if not fingerprint(sk) in EXACT_REST_SHA:return false
 for side:String in SIDES:
  var hand:=sk.find_bone("hand_"+side)
  if hand<0:return false
  # Actual T-rest hand length points predominantly ±X, fingers palm-down.
  var hand_pos:=sk.get_bone_global_rest(hand).origin
  var mid:=sk.find_bone("middle_01_"+side)
  if mid<0:return false
  var palm:=sk.get_bone_global_rest(mid).origin-hand_pos
  if palm.length()<0.03 or absf(palm.normalized().x)<0.8:return false
  for di in range(DIGITS.size()):
   var d:String=DIGITS[di]
   var prior:=hand
   for k in range(3):
    var name:String=d+"_0"+str(k+1)+"_"+side
    var bn:=sk.find_bone(name)
    var child:=sk.find_bone(d+("_04_leaf_" if k==2 else "_0"+str(k+2)+"_")+side)
    if bn<0 or child<0 or sk.get_bone_parent(bn)!=prior or sk.get_bone_parent(child)!=bn:return false
    var g:=sk.get_bone_global_rest(bn)
    var f:=sk.get_bone_global_rest(child).origin-g.origin
    if f.length()<0.004:return false
    # Four digits flex towards palm (down at this authored rest); thumb moves across palm.
    var target:=Vector3.DOWN
    if d=="thumb":
     target=(sk.get_bone_global_rest(mid).origin-g.origin).normalized()+Vector3.DOWN*0.35
    var world_axis:=f.normalized().cross(target.normalized())
    if world_axis.length()<0.05:return false
    _axis[bn]=(g.basis.inverse()*world_axis.normalized()).normalized()
    _rot[bn]=sk.get_bone_rest(bn).basis.get_rotation_quaternion()
    if not sk.get_bone_pose_rotation(bn).is_equal_approx(_rot[bn]):return false
    _digit[bn]=di;_joint[bn]=k
    prior=bn
 _sk=sk
 return _axis.size()==30
func apply_pose(grip:float, activation:float=1.0)->bool:
 if not is_instance_valid(_sk) or not is_finite(grip) or not is_finite(activation) or grip<0.0 or grip>1.0 or activation<0.0 or activation>1.0:return false
 for bn: int in _rot:
  var di:int=_digit[bn];var k:int=_joint[bn]
  var degrees:=lerpf(RELAX[di][k],GRIP[di][k],grip)*activation
  _sk.set_bone_pose_rotation(bn,_rot[bn]*Quaternion(_axis[bn],deg_to_rad(degrees)))
 _sk.force_update_all_bone_transforms()
 return true
func reset_pose()->bool:
 return apply_pose(0.0,0.0)
