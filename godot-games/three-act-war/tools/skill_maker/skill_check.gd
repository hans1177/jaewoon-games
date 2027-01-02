extends SceneTree
# 스킬 장면을 같은 무대에서 재생하고 재는 도구(개발용). 켜기 전과 비교해 얼마나 밝은지·가리는지·긴지를 적는다
# KEYS=order,bless OUT=/tmp/skill.json SHOT=/tmp godot --script tools/skill_maker/skill_check.gd
const Battle=preload("res://scripts/battle.gd")
const Cards=preload("res://scripts/cards.gd")
func _grab()->Image:
	await RenderingServer.frame_post_draw
	var i:=root.get_texture().get_image();i.resize(240,135,Image.INTERPOLATE_BILINEAR);return i
func _initialize()->void:
	var arena:Node3D=load("res://scripts/arena_view.gd").new();root.add_child(arena);await process_frame
	seed(3);var b=Battle.new();b.begin(Cards.HUMAN_DECK,Cards.UNDEAD_DECK);b.tick=40
	for s in [1,2,3]:b.spawn("sword",0,s);b.spawn("bones",1,s)
	b.spawn("archer",0,2);b.spawn("bone_archer",1,2)
	for u in b.units:u.pos.x*=0.3
	arena.sync_units(b.units);arena.set_focus(true)
	for k in range(30):await process_frame
	arena.fx.clear();arena.slow=0.0;arena.shake=0.0
	for a in arena.actors.values():a.anim.speed_scale=0.0
	arena.pace=0.0
	for k in range(3):await process_frame
	var base:=await _grab()
	var result:={}
	for key in OS.get_environment("KEYS").split(","):
		var side:=1 if ("morden" in key or key in ["revive"] or "undead" in str(arena.skills.book.get(key,{}).get("진영",""))) else 0
		var own:Array=arena._spots(side,b.units,14);var foes:Array=arena._spots(1-side,b.units,14);var mid:=Vector3.ZERO
		for p in own:mid+=p/maxf(1.0,own.size())
		arena.fx.clear();arena.skills.clear();seed(5)
		arena.skills.play(key,{"mid":mid,"own":own,"foes":foes,"hero":mid,"who":{"at":mid},"side":side})
		var wide:=0.0;var hot:=0.0;var last:=0.0;var many:=0;var hide:=0.0
		for k in range(60):
			arena.skills.tick(0.07);arena.fx.tick(0.07);many=maxi(many,arena.fx.items.size());await process_frame
			var now:=await _grab()
			var c:=0;var h:=0
			for y in range(0,135,2):
				for x in range(0,240,2):
					var p:=base.get_pixel(x,y);var q:=now.get_pixel(x,y);var dl:=absf(p.get_luminance()-q.get_luminance())+absf(p.g-q.g)*0.5
					if dl>0.10:c+=1
					if q.get_luminance()>0.90 and p.get_luminance()<0.80:h+=1
			var f:=c/8160.0
			wide=maxf(wide,f);hot=maxf(hot,h/8160.0)
			if f>0.004:last=(k+1)*0.07
			if k==9 and OS.get_environment("SHOT")!="":root.get_texture().get_image().save_jpg(OS.get_environment("SHOT")+"/skill_%s.jpg"%key.replace("+","_"),0.85)
			if k>8 and arena.fx.items.is_empty() and arena.skills.queue.is_empty():break
		result[key]={"가림":snappedf(wide,0.0001),"눈부심":snappedf(hot,0.0001),"길이":snappedf(last,0.01),"개수":many}
	var out:=FileAccess.open(OS.get_environment("OUT"),FileAccess.WRITE);out.store_string(JSON.stringify(result));out.close();quit()
