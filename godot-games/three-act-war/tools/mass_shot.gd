extends SceneTree
const Battle=preload("res://scripts/battle.gd")
const Cards=preload("res://scripts/cards.gd")
func _initialize()->void:
	var arena:Node3D=load("res://scripts/arena_view.gd").new();root.add_child(arena);await process_frame
	seed(3);var b=Battle.new();b.begin(Cards.HUMAN_DECK,Cards.UNDEAD_DECK);arena.set_focus(true);var n:=0
	while b.tick<300:
		b.step();arena.sync_units(b.units)
		for k in 5:await process_frame
		if b.tick in [34,60,150,290]:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("/dev/shm/rev2/ms%d.jpg"%n,0.9);print(b.tick," ",b.units.size());n+=1
	quit()
