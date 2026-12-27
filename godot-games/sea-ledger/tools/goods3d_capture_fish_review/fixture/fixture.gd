extends Control
const MV=preload("res://model_view.gd")
func _ready()->void:
	var args=OS.get_cmdline_user_args()
	var id:String=args[0]
	var view:String=args[1]
	var path="res://assets/shared/cargo/fish-large.glb" if id=="legacy" else "res://assets/goods3d_glb/"+id+".glb"
	var mv:=MV.new()
	add_child(mv)
	assert(mv.show_model(path,600))
	mv.size=Vector2(600,600)
	mv.set_process(false)
	mv.holder.rotation.y=0.6 if id=="legacy" else (-PI/2 if view=="front" else (0.0 if view=="side" else PI/2))
	mv.vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	for i in 6:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img:=mv.vp.get_texture().get_image()
	assert(img.get_size()==Vector2i(600,600))
	assert(img.save_png("user://fish_"+id+"_"+view+".png")==OK)
	print("NATIVE_FISH ",id," ",view," ",img.get_size()," source=",FileAccess.get_sha256(path))
	get_tree().quit()
