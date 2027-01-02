extends SceneTree
# 걸음 빠르기와 디딘 발의 미끄러짐을 숫자로 잰다
const Battle=preload("res://scripts/battle.gd")
const Cards=preload("res://scripts/cards.gd")
func _initialize()->void:
	var arena:Node3D=load("res://scripts/arena_view.gd").new();root.add_child(arena);await process_frame
	seed(4);var b=Battle.new();b.begin(Cards.HUMAN_DECK,Cards.UNDEAD_DECK);b.decks=[["sword","spear","archer","sword","sword","sword","spear","archer","sword","sword","sword","spear","archer","sword","sword"],["bones","zombie","ghoul","bone_archer","knight","bones","bone_shield","knight","ghoul","bones","bones","zombie","ghoul","knight","bones"]]
	var acc:=0.0;var last:={};var slide:={};var count:={};var low:={}
	for k in range(900):
		acc+=1.0/30.0
		if acc>=0.25:acc-=0.25;b.step();arena.sync_units(b.units);arena.show_events(b.events,b.units)
		await process_frame
		for id in arena.actors:
			var a:Dictionary=arena.actors[id]
			if a.is_empty() or a.role=="charge":continue
			var sk:Skeleton3D=a.node.find_children("*","Skeleton3D",true,false)[0]
			var best:=INF;var pts:=[]
			for n in ["ball_l","ball_r"]:
				var i:=sk.find_bone(n)
				if i>=0:pts.append((sk.global_transform*sk.get_bone_global_pose(i)).origin)
			if pts.size()<2:continue
			if last.has(id): # 더 낮은(디딘) 발이 한 장면에 움직인 거리
				var w:=0 if pts[0].y<pts[1].y else 1
				var ky:String=a.card;low[ky]=minf(low.get(ky,INF),pts[w].y)
				if pts[w].y>low[ky]+0.035:last[id]=pts;continue # 떠 있는 발은 빼고
				var v:float=Vector2(pts[w].x-last[id][w].x,pts[w].z-last[id][w].z).length()*30.0
				var st:String=a.state;slide[st]=slide.get(st,0.0)+v;count[st]=count.get(st,0)+1
			last[id]=pts
	for c in arena.weapon_info:print("걸음 ",c," ",arena.weapon_info[c].get("gait",""))
	for st in slide:print("미끄러짐 ",st," ",snappedf(slide[st]/count[st],0.01)," m/s (",count[st],")")
	quit()
