extends SceneTree
const Battle=preload("res://scripts/battle.gd")
const Cards=preload("res://scripts/cards.gd")
func _initialize()->void:
	var arena:Node3D=load("res://scripts/arena_view.gd").new();root.add_child(arena);await process_frame
	seed(3);var b=Battle.new();b.begin(Cards.HUMAN_DECK,Cards.UNDEAD_DECK);b.tick=40
	for s in [1,3]:b.spawn("sword",0,s);b.spawn("bones",1,s)
	b.spawn("spear",0,2);b.spawn("archer",0,2);b.spawn("ghoul",1,2);b.spawn("lich",1,2)
	for u in b.units:u.pos.x*=0.62
	arena.sync_units(b.units);arena.set_focus(true)
	var n:=0
	for k in range(110):
		if k==25:
			for u in b.units:u.pos.x*=0.33
			arena.sync_units(b.units)
		if k==110:arena.celebrate(0)
		await process_frame
		if k in [108]:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("/dev/shm/rev2/rd%d.jpg"%n,0.9);n+=1
	quit()
