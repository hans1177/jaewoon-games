extends SceneTree
func _initialize():
 call_deferred("run")
func run():
 for role in ["cavalry","knight"]:
  var scene=load("res://assets/"+role+"_mount.glb")
  assert(scene!=null)
  var item=scene.instantiate()
  var i=0
  for n in item.find_children("*","MeshInstance3D",true,false):
   assert(n.mesh!=null)
   var path="res://probe/"+role+"_"+str(i)+"_"+str(n.name)+".tres"
   assert(ResourceSaver.save(n.mesh,path)==OK)
   i+=1
  print("LOD_MESHES ",role," ",i)
  item.free()
 quit(0)
