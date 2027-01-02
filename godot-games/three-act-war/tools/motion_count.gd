extends SceneTree
# 전투를 여러 판 돌려 어떤 동작이 몇 번 나왔는지 센다
const Battle=preload("res://scripts/battle.gd")
const Cards=preload("res://scripts/cards.gd")
func _initialize()->void:
	var arena:Node3D=load("res://scripts/arena_view.gd").new();root.add_child(arena);await process_frame
	var seen:={};var before:={};var most:=0
	for game in range(3):
		seed(10+game);var b=Battle.new();b.begin(Cards.HUMAN_DECK,Cards.UNDEAD_DECK);b.decks=[["sword","spear","archer","bless","order","sword","spear","archer","sword","fire","sword","spear","archer","sword","order"],["bones","zombie","ghoul","bone_archer","knight","bones","bone_shield","knight","ghoul","soul","bones","necromancer","ghoul","knight","revive"]]
		arena._clear_actors();arena.seen_events=0;before.clear();var acc:=0.0
		while not b.finished:
			acc+=1.0/20.0
			if acc>=0.25:acc-=0.25;b.step();arena.sync_units(b.units);arena.show_events(b.events,b.units)
			await process_frame
			most=maxi(most,arena.clashes.size())
			for a in arena.actors.values()+arena.fallen:
				if a.is_empty():continue
				var clip:String=a.anim.current_animation;var key:String=str(a.side)+":"+clip
				if before.get(a.id,"")!=clip:before[a.id]=clip;seen[key]=seen.get(key,0)+1
	var keys:=seen.keys();keys.sort()
	for k in keys:print("동작 ",k," ",seen[k])
	print("동시에 힘겨루기 최대 ",most," 쌍");quit()
