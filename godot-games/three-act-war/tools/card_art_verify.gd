extends SceneTree
const Cards=preload("res://scripts/cards.gd")
func _initialize():call_deferred("run")
func run():
 var count=0
 var errors=[]
 for id in Cards.CARDS:
  var p="res://assets/card_art/"+id+".webp"
  if not ResourceLoader.exists(p,"Texture2D"):errors.append(id);continue
  var t=load(p) as Texture2D
  if t==null or t.get_width()<200 or t.get_height()<200 or t.get_width()>480 or t.get_height()>480:errors.append(id);continue
  count+=1
 print("CARD_ART_NATIVE_LOAD ",count,"/",Cards.CARDS.size()," errors=",errors)
 quit(0 if errors.is_empty() else 1)
