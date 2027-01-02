extends Control
const Scene = preload("res://scripts/story_scene.gd")
const Baseline = preload("res://scripts/story_baseline.gd")
const Drama = preload("res://scripts/drama_fixture.gd")
var docked:=true
var sea_state:=0.6
var market:Control
var shots:Array=[]
var shot:=""
var sc:Control
var failures:=0
var checks:=0
var bg:ColorRect
func check(v:bool,msg:String)->void:
	checks+=1
	if not v:failures+=1;print("FAIL ",msg)
func cine(kind:String)->void:
	shot=kind
	shots.append([kind, sc.veil.modulate.a if is_instance_valid(sc) else -1.0, sc.body.visible_characters if is_instance_valid(sc) else -1])
	bg.color={"eve":Color("75503d"),"fire":Color("351c16"),"wreck":Color("29394c"),"seize":Color("778080"),"dawn":Color("9e7853")}.get(kind,Color("607888"))
func wait_frames(n:int)->void:
	for i in n: await get_tree().process_frame
func ready_scene()->void:
	var begin:=Time.get_ticks_msec()
	while is_instance_valid(sc) and bool(sc.get("_transitioning")) and Time.get_ticks_msec()-begin<4000:
		await get_tree().process_frame
func _ready()->void:
	bg=ColorRect.new();bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);bg.color=Color("607888");bg.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(bg)
	await get_tree().process_frame
	L.lang="ko"
	var spec=Drama.drama_spec()
	var tested_fire:=false
	check(spec.pages.size()==6,"canonical opening pages")
	var use_base:=OS.get_cmdline_user_args().has("baseline")
	sc=Baseline.new() if use_base else Scene.new()
	add_child(sc);sc.play(spec)
	await get_tree().create_timer(1.7).timeout
	sc._finish_line()
	await wait_frames(2)
	if not use_base:
		check(shot=="eve","first stage eve")
		check(shots[0][1]>0.99,"first commit covered")
		check(Sfx.want()[1]=="amb_port","eve ambience")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://opening_"+("baseline" if use_base else "candidate")+".png")
	while sc.at < sc.pages.size()-1:
		var next:Dictionary=sc.pages[sc.at+1]
		var next_shot:=str(next.get("cine",""))
		var was:=shot
		sc._next()
		if next_shot=="fire" and not tested_fire:
			tested_fire=true
			print("FIRE immediate chars ",sc.body.visible_characters," shot=",shot," veil=",sc.veil.modulate.a)
			if not use_base:
				check(shot==was,"old shot remains before cover")
				check(sc._transitioning,"wait barrier")
				sc._finish_line()
		if not use_base:await ready_scene()
		else:await get_tree().create_timer(1.5 if next_shot!="" else 0.1).timeout
		sc._finish_line()
		await wait_frames(2)
		if next_shot!="":
			check(shot==next_shot,"stage "+next_shot)
			if not use_base:
				check(shots[-1][1]>.99,"commit covered "+next_shot)
				if next_shot=="fire":
					check(sc.body.visible_characters==-1,"queued fast-forward once")
					check(Sfx.want()==["storm","amb_fire"],"fire audio")
				if next_shot=="wreck":check(Sfx.want()==["sad","amb_storm"],"wreck audio")
				if next_shot=="seize":check(Sfx.want()==["sad","amb_port"],"debt cue")
		if DisplayServer.get_name()!="headless" and next_shot=="fire":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("res://fire_"+("baseline" if use_base else "candidate")+".png")
	check(tested_fire,"authored fire reached")
	if not use_base:check(shots.map(func(x):return x[0])==["eve","fire","wreck","seize"],"repeat pages no reset")
	sc._choose(1)
	await wait_frames(2)
	if not use_base: await ready_scene()
	sc._finish_line()
	while sc.at < sc.pages.size()-1:
		sc._next()
		if not use_base:await ready_scene()
		else:await get_tree().create_timer(1.5).timeout
		sc._finish_line()
		await wait_frames(2)
	check(GameState.choices==["who"],"one real canonical callback")
	check(sc.picked==1,"chosen branch")
	if not use_base:check(shot=="dawn","keeper reveal")
	sc.closed.connect(func(_i):print("CLOSED ",_i))
	sc._close()
	await get_tree().create_timer(0.6).timeout
	check(not is_instance_valid(sc),"closed freed")
	check(shot=="","restored camera")
	if not use_base:check(shots[-1][1]>.99,"camera restored under cover")
	print("CINE_NATIVE checks=",checks," failures=",failures," shots=",shots)
	get_tree().quit(failures)
