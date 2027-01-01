extends SceneTree
var skel:Skeleton3D
const ARM_GROUPS := {"blade": ["rapier", "cutlass", "hwando", "katana", "dao", "shamshir", "talwar", "dagger"], "heavy": ["axe", "doubleaxe", "mace", "warhammer", "spear"], "bow": ["crossbow", "english_longbow", "ottoman_composite", "chinese_recurve", "korean_gakgung", "japanese_yumi"], "gun": ["matchlock_musket", "wheellock_pistol", "tanegashima", "ottoman_kubur", "flintlock_musket", "flintlock_pistol"], "tool": ["staff", "astrolabe"]}
const GRIP_R := {"rapier": 0.012, "cutlass": 0.013, "dagger": 0.011, "katana": 0.013, "hwando": 0.013, "dao": 0.013, "shamshir": 0.012, "talwar": 0.012, "axe": 0.015, "doubleaxe": 0.015, "mace": 0.015, "warhammer": 0.016, "spear": 0.0145, "staff": 0.0145, "crossbow": 0.0225, "shield": 0.013}
const SLIDE := {"spear": -0.25, "staff": -0.31}   # 자루를 쥐는 높이
func _initialize():call_deferred("run")
func load_model(path:String,pin:String):
 assert(FileAccess.get_sha256(path)==pin)
 var d=GLTFDocument.new();var st=GLTFState.new();assert(d.append_from_file(path,st)==OK)
 return d.generate_scene(st,30.)
func vec(v:Vector3):return [v.x,v.y,v.z]
func quat(q:Quaternion):return [q.x,q.y,q.z,q.w]
func tf(t:Transform3D):return [vec(t.basis.x),vec(t.basis.y),vec(t.basis.z),vec(t.origin)]
func run():
 var args=OS.get_cmdline_user_args()
 var model=load_model(args[0],"072e0568d275b5a418134dad2644c7778e2803e86d2daa590b1bc1f1e6f33661");root.add_child(model)
 skel=model.find_children("*","Skeleton3D",true,false)[0];var anim=model.find_children("*","AnimationPlayer",true,false)[0]
 assert(skel.get_bone_count()==69 and anim.get_animation_list().size()==132)
 anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
 anim.play("shield_guard");anim.seek(0.,true)
 _fingers("r",true,true,GRIP_R.mace,false,false)
 _fingers("l",false,true,GRIP_R.shield,false,false)
 skel.force_update_all_bone_transforms()
 var props={}
 for k in [0,1]:
  var prop=["mace","shield"][k];var bone=["hand_r","lowerarm_l"][k];var pin=["b455faff8cfe913c1c57c6204a71d92e1bff1a395a832b1a41ca433f11c0c539","7be8f3b747f846aeab5bbce6424f6b58a9cc68fe66dfbf9785fc293f06abc2fc"][k]
  var at=BoneAttachment3D.new();skel.add_child(at);at.bone_name=bone
  var g=load_model(args[k+1],pin);at.add_child(g);_pose(g,prop,k)
  var expected=skel.global_transform*skel.get_bone_global_pose(skel.find_bone(bone))*g.transform
  props[prop]={"bone":bone,"original_local":tf(g.transform),"expected_world":tf(expected),"mesh_count":g.find_children("*","MeshInstance3D",true,false).size()}
 await process_frame
 var rows=[]
 for i in skel.get_bone_count():
  rows.append({"name":skel.get_bone_name(i),"translation":vec(skel.get_bone_pose_position(i)),"rotation":quat(skel.get_bone_pose_rotation(i)),"scale":vec(skel.get_bone_pose_scale(i))})
 var result={"source_pose":"shield_guard","source_time_s":0,"source_native_fingers_function":true,"source_pose_attachment_function":true,"joints":69,"clips":132,"bones":rows,"props":props,"game_activation":false}
 var f=FileAccess.open(args[3],FileAccess.WRITE);f.store_string(JSON.stringify(result));print("MARE_NATIVE_EQUIPMENT ",props);quit()

func _fingers(sd: String, right: bool, hold: bool, r: float, trigger: bool, pinch: bool) -> void:
 var at := func(n: String) -> Vector3: return skel.get_bone_global_rest(skel.find_bone(n + "_" + sd)).origin
 var hand: Vector3 = at.call("hand")
 var out: Vector3 = (at.call("index_01") - at.call("pinky_01")).normalized()   # 자루 = 손가락 마디 줄과 나란히
 var ax: Vector3 = at.call("middle_01") - hand
 ax = (ax - out * ax.dot(out)).normalized()
 var back: Vector3 = ax.cross(out) * (1.0 if right else -1.0)   # 손등
 var inn := -back                                              # 손바닥
 var c: Vector3 = hand + (at.call("middle_01") - hand) * 0.82 + inn * (r + 0.0115)   # 자루가 지나는 점, 방향 = out
 var loose := {"index": 0.24, "middle": 0.33, "ring": 0.40, "pinky": 0.46}
 var mid_dir: Vector3 = (at.call("middle_02") - at.call("middle_01")).normalized()
 for f in loose:
  var p: Array = [at.call(f + "_01"), at.call(f + "_02"), at.call(f + "_03")]
  p.append(p[2] + (p[2] - p[1]) * 0.85)
  var axes: Array = []
  for j in 3:   # 이 축으로 + 돌리면 손바닥 쪽
   var x: Vector3 = (p[j + 1] - p[j]).cross(inn).normalized()
   axes.append((x - ax * x.dot(ax)).normalized())
  var a: Array = [loose[f] * 0.8, loose[f] * 1.25, loose[f] * 0.9]
  if pinch: a = [0.55, 0.75, 0.45]
  if hold and r < 0.01: a = [1.20 + loose[f] * 0.2, 1.62, 0.95]   # 맨주먹
  elif hold:   # 세 마디가 함께 굽다가, 닿으면 끝마디만 마저 감는다
   var k := 0.30
   while k < 1.0 and _gap(p, axes, [1.30 * (k + 0.02), 1.55 * (k + 0.02), 0.95 * (k + 0.02)], c, out) > r + 0.0055:
    k += 0.02
   a = [1.30 * k, 1.55 * k, 0.95 * k]
   for j in [1, 2]:
    var lim: float = [0.0, 1.75, 1.05][j]
    while a[j] < lim:
     var b: Array = a.duplicate()
     b[j] += 0.03
     if _gap(p, axes, b, c, out) < r + 0.0045: break
     a = b
   if trigger and f == "index": a = [0.55, 0.85, 0.40]
  var near := Quaternion.IDENTITY   # 벌어진 손가락을 가운뎃손가락 쪽으로 모은다
  if not hold and f != "middle":
   var fd: Vector3 = (p[1] - p[0]).normalized()
   near = Quaternion.IDENTITY.slerp(Quaternion(fd, mid_dir), 0.75)
  for j in 3:
   var qj := Quaternion(axes[j], a[j])
   skel.set_bone_pose_rotation(skel.find_bone("%s_0%d_%s" % [f, j + 1, sd]), qj * near if j == 0 else qj)
 # 엄지: 자루를 사이에 두고 손가락 반대쪽에서 감싼다
 var t: Array = [at.call("thumb_01"), at.call("thumb_02"), at.call("thumb_03")]
 t.append(t[2] + (t[2] - t[1]) * 0.9)
 var tb := Basis.IDENTITY
 for j in 3:
  var seg2: Vector3 = tb * (t[j + 1] - t[j])
  var goal: Vector3 = (inn * 0.9 + ax * 0.25 + out * 0.35) if j == 0 else (ax * 0.85 + inn * 0.15 + out * 0.25)
  if pinch: goal = (ax * 0.8 + inn * 0.7)
  var turn2 := Quaternion.IDENTITY
  var full: float = seg2.angle_to(goal.normalized())
  var amt: float = [0.62, 0.55, 0.60][j] if hold else ([0.55, 0.40, 0.30][j] if pinch else [0.10, 0.10, 0.12][j])
  if full > 0.01:
   turn2 = Quaternion(tb.inverse() * seg2.cross(goal).normalized(), minf(full, amt))
  skel.set_bone_pose_rotation(skel.find_bone("thumb_0%d_%s" % [j + 1, sd]), turn2)
  tb = tb * Basis(turn2)

## 굽힌 손가락과 자루 중심선 사이의 가장 가까운 거리(첫 마디 시작은 뺀다)

func _gap(p: Array, axes: Array, a: Array, c: Vector3, d: Vector3) -> float:
 var turn := Basis.IDENTITY
 var pos: Vector3 = p[0]
 var m := 9.0
 for j in 3:
  turn = turn * Basis(axes[j], a[j])
  var seg: Vector3 = turn * (p[j + 1] - p[j])
  for q in ([0.6, 1.0] if j == 0 else [0.35, 0.7, 1.0]):
   m = minf(m, _off(pos + seg * q, c, d))
  pos += seg
 return m

func _off(p: Vector3, c: Vector3, d: Vector3) -> float:
 var v := p - c
 return (v - d * v.dot(d)).length()

## 실제 이동 속도에 맞춰 서기·걷기·달리기를 고르고 발놀림 빠르기를 맞춘다

func _pose(g: Node3D, k: String, slot: int) -> void:
 var sd := "r" if slot == 0 else "l"
 var arch: bool = ARM_GROUPS.bow.has(k) and k != "crossbow"
 var hand := skel.get_bone_global_rest(skel.find_bone("hand_" + sd)).origin
 var mid := skel.get_bone_global_rest(skel.find_bone("middle_01_" + sd)).origin
 var out: Vector3 = (skel.get_bone_global_rest(skel.find_bone("index_01_" + sd)).origin - skel.get_bone_global_rest(skel.find_bone("pinky_01_" + sd)).origin).normalized()
 if slot == 2:   # 허리 왼쪽에 비스듬히
  g.basis = Basis(Vector3(1, 0, 0), -2.62) * Basis(Vector3(0, 1, 0), PI * 0.5)
  g.position = Vector3(0.13, 0.075, 0.03)
  return
 var ax := mid - hand                          # 손목 → 손가락
 ax = (ax - out * ax.dot(out)).normalized()    # out = 엄지 쪽 = 날이 나가는 쪽
 var palm := ax.cross(out).normalized() * (1.0 if slot == 0 else -1.0)
 if k == "shield":
  var fore := skel.get_bone_global_rest(skel.find_bone("lowerarm_l")).origin
  var fx := (hand - fore).normalized()
  var nz := (Vector3(1, 0, 0) - fx * fx.x).normalized()
  g.basis = Basis(nz.cross(fx) * -1.0, fx, nz).orthonormalized()
  g.position = fx * (hand - fore).length() * 0.62 + nz * 0.055
  return
 var up := out if k != "astrolabe" else -ax   # 자루는 손가락과 직각으로 쥔다
 var xx := up.cross(palm).normalized()
 g.basis = Basis(xx, up, xx.cross(up)).orthonormalized()
 var rr: float = GRIP_R.get(k, 0.0205 if ARM_GROUPS.gun.has(k) else 0.0155)
 g.position = (mid - hand) * 0.82 + palm * -(rr + 0.0115) + up * float(SLIDE.get(k, 0.0))
 if k == "astrolabe":
  g.position = mid - hand + ax * 0.045
 if arch:   # 시위가 몸 쪽으로 오게
  g.basis = Basis(ax * -1.0, up, (ax * -1.0).cross(up)).orthonormalized()

