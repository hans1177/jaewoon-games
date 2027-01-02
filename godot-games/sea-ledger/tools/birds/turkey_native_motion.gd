extends SceneTree
func _initialize():
  call_deferred("run")
func bone_positions(sk:Skeleton3D)->Array:
  sk.force_update_all_bone_transforms()
  var arr=[]
  for i in sk.get_bone_count():
    arr.append(sk.get_bone_global_pose(i).origin)
  return arr
func max_jump(a:Array,b:Array)->float:
  var m=0.0
  for i in a.size():m=maxf(m,a[i].distance_to(b[i]))
  return m
func run():
  for name in ["turkey","turkey_mobile"]:
    var s=load("res://"+name+".glb")
    assert(s!=null)
    var n=s.instantiate()
    root.add_child(n)
    var ap:AnimationPlayer=n.find_children("*","AnimationPlayer",true,false)[0]
    var sk:Skeleton3D=n.find_children("*","Skeleton3D",true,false)[0]
    var meshes=n.find_children("*","MeshInstance3D",true,false)
    assert(sk.get_bone_count()==79 and ap.get_animation_list().size()==12 and meshes.size()==4)
    var morph:MeshInstance3D=null
    for m in meshes:
      assert(m.skin!=null)
      if m.mesh.get_blend_shape_count()>0:morph=m
    assert(morph!=null and morph.mesh.get_blend_shape_count()==1)
    var il=sk.find_bone("wing_tip_L")
    var ir=sk.find_bone("wing_tip_R")
    var loops={}
    var gait={}
    for clip in ["Idle","Walk","Run","Fly_Flap","Fly_Glide"]:
      ap.play(clip)
      ap.seek(0.0,true)
      var first=bone_positions(sk)
      var last=first
      var jump=0.0
      var len=ap.get_animation(clip).length
      var count=ceil(len*60)
      var old={"L":null,"R":null}
      var max_stance_slide=0.0
      var min_toe=100.0
      var stance=.62 if clip=="Walk" else .52
      var speed=(.25 if clip=="Walk" else .31)/(stance*len)
      for i in range(1,count+1):
        var tm=minf(len,float(i)/60.0)
        ap.seek(tm,true)
        var a=bone_positions(sk)
        jump=maxf(jump,max_jump(last,a))
        last=a
        if clip=="Walk" or clip=="Run":
          for lab in ["L","R"]:
            var p=fposmod(tm/len+(0.0 if lab=="L" else .5),1.0)
            var foot=sk.find_bone("foot_"+lab)
            if p<stance and tm<len-.0001:
              var world=a[foot]+Vector3(0,0,speed*tm)
              if old[lab]!=null:max_stance_slide=maxf(max_stance_slide,world.distance_to(old[lab]))
              old[lab]=world
              for k in range(1,5):
                min_toe=minf(min_toe,a[sk.find_bone("toe%d_tip_%s"%[k,lab])].y)
            else:old[lab]=null
      loops[clip]={"loop_position_delta":max_jump(first,last),"max_step_60hz":jump}
      if clip=="Walk" or clip=="Run":gait[clip]={"max_adjacent_stance_slide_m":max_stance_slide,"min_toe_y_m":min_toe,"nominal_root_speed_m_s":speed}
    ap.play("Idle")
    ap.advance(0.0)
    var idle=bone_positions(sk)
    var idle_span=idle[il].distance_to(idle[ir])
    var previous=idle
    assert(absf(morph.get_blend_shape_value(0))<.001)
    var transitions={}
    for clip in ["Walk","Run","Fly_Takeoff","Fly_Glide","Fly_Flap","Fly_Land","Idle"]:
      ap.play(clip,.2,1.0)
      var mx=0.0
      var min_weight=1.0
      var max_weight=0.0
      var prev_weight=morph.get_blend_shape_value(0)
      var max_weight_step=0.0
      var nsteps=ceil(ap.get_animation(clip).length*60)
      for i in range(nsteps):
        ap.advance(1.0/60)
        var pp=bone_positions(sk)
        mx=maxf(mx,max_jump(previous,pp))
        previous=pp
        var w=morph.get_blend_shape_value(0)
        min_weight=minf(min_weight,w)
        max_weight=maxf(max_weight,w)
        max_weight_step=maxf(max_weight_step,absf(w-prev_weight))
        prev_weight=w
      transitions[clip]={"max_step_60hz":mx,"wingtip_span_at_end":previous[il].distance_to(previous[ir]),"morph_min":min_weight,"morph_max":max_weight,"morph_end":morph.get_blend_shape_value(0),"morph_max_step":max_weight_step}
    assert(transitions["Fly_Glide"].morph_end>.999 and transitions["Fly_Land"].morph_end<.001 and transitions["Idle"].morph_end<.001)
    print(JSON.stringify({"asset":name,"joints":sk.get_bone_count(),"skinned_meshes":meshes.size(),"clips":ap.get_animation_list(),"idle_span":idle_span,"loops":loops,"gait":gait,"transitions":transitions}))
    n.free()
  await process_frame
  quit()
