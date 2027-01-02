extends SceneTree
# 전투 연출 시험 촬영(개발용): TICK=40 FOCUS=1 FPS=30 FROM=0 TO=200 godot --script tools/battle_stage_shot.gd
const Battle=preload("res://scripts/battle.gd")
const Cards=preload("res://scripts/cards.gd")
func _initialize()->void:
	var arena:Node3D=load("res://scripts/arena_view.gd").new();root.add_child(arena);await process_frame
	seed(4)
	var b=Battle.new();b.begin(Cards.HUMAN_DECK,Cards.UNDEAD_DECK)
	b.tick=int(OS.get_environment("TICK"))
	for s in [1,2,3]:b.spawn("sword",0,s)
	b.spawn("spear",0,1);b.spawn("spear",0,3)
	b.spawn("bones",1,1);b.spawn("bones",1,3);b.spawn("bone_shield",1,2);b.spawn("bone_archer",1,2);b.spawn("knight",1,2)
	for u in b.units:u.pos.x*=0.72
	arena.set_focus(OS.get_environment("FOCUS")=="1")
	var fps:=float(OS.get_environment("FPS"));var acc:=0.0;var n:=0;var from:=int(OS.get_environment("FROM"));var to:=int(OS.get_environment("TO"))
	var hold:int=b.tick
	for k in range(to):
		acc+=1.0/fps
		if acc>=0.25:
			acc-=0.25;b.step();b.tick=mini(b.tick,hold+30)
			arena.sync_units(b.units);arena.set_act(mini(hold/120,2));arena.show_events(b.events,b.units)
		if k==int(fps*1.5) or k==int(fps*4.0) or k==int(fps*6.0):
			var c:String={int(fps*1.5):"bless",int(fps*4.0):"order",int(fps*6.0):"fire"}[k]
			arena._cast(c,0,b.units)
		await process_frame
		if k>=from:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("user://f%04d.jpg"%n,0.9);n+=1
	quit()
