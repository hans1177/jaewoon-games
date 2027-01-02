extends SceneTree
# 실제 전투 계산으로 전장을 돌리며 장면을 찍는다(검수용). 그림은 user:// 에 남는다
const Battle = preload("res://scripts/battle.gd")
const Cards = preload("res://scripts/cards.gd")
func _initialize()->void:
	var arena:Node3D=load("res://scripts/arena_view.gd").new()
	root.add_child(arena)
	await process_frame
	var b=Battle.new()
	var e:String=b.begin(Cards.HUMAN_DECK,Cards.UNDEAD_DECK)
	if e!="":print(e)
	arena.set_focus(true)
	var acc:=0.0
	var shots:={8.0:"a",13.0:"b",17.0:"c"}
	var t:=0.0
	var most:=0
	while t<17.3:
		var dt:=1.0/12.0
		acc+=dt;t+=dt
		while acc>=0.25:
			acc-=0.25;b.step();arena.sync_units(b.units)
		most=maxi(most,arena.actor_count())
		await process_frame
		for k in shots.keys():
			if t>=k:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("user://arena_%s.png"%shots[k]);print(k," 병사 ",arena.actor_count(),"/",b.units.size());shots.erase(k)
	arena.sync_units([])
	print("MOST=",most," CLEARED=",arena.actor_count()==0);quit()
