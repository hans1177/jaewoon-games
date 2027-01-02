extends RefCounted
# Review-only route: idle_shield (loop), block_shield (one-shot).
# The historical 651-key sequence is archived separately and is not a default state route.
const ROUTES={"idle":"idle_shield","defense":"block_shield"}
var data:Dictionary
var changed:Array
func _init(d:Dictionary):
 data=d;changed=d.changed
 assert(changed.size()==11 and d.state_routes==ROUTES and d.states.size()==2)
func apply(sk:Skeleton3D, state:String, source_clip:String, time_s:float)->bool:
 if not ROUTES.has(state) or ROUTES[state]!=source_clip:return false
 var route:Dictionary=data.states[0 if state=="idle" else 1]
 if route.source_clip!=source_clip:return false
 var t=clampf(time_s,0.,float(route.duration))
 var a=route.frames[min(int(floor(t*60.)),route.frames.size()-1)]
 var b=route.frames[min(int(a.i)+1,route.frames.size()-1)]
 var u=0. if float(b.time)<=float(a.time) else clampf((t-float(a.time))/(float(b.time)-float(a.time)),0.,1.)
 for n in changed:
  var i=sk.find_bone(n)
  if i<0:return false
  var x=a.rotations[n];var y=b.rotations[n]
  sk.set_bone_pose_rotation(i,Quaternion(x[0],x[1],x[2],x[3]).slerp(Quaternion(y[0],y[1],y[2],y[3]),u).normalized())
 sk.force_update_all_bone_transforms()
 return true
