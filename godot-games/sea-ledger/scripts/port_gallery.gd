extends Node
## 항구 화보·성능 측정: 실행할 때 `-- --gallery=<폴더> [--ports=a,b]`. 항구마다 도시를 짓고 화면 한 장과 초당 화면 수를 남긴다.
## 그래픽카드가 있는 오너 노트북용(그림 품질·버벅임을 사람 없이 전수 확인). 저장 파일은 건드리지 않는다.
var out := ""
var only := PackedStringArray()


func _ready() -> void:
	GameState.no_save = true
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DirAccess.make_dir_recursive_absolute(out)
	run.call_deferred()


func run() -> void:
	var game := get_parent()
	if game.ledger_ui:
		game.ledger_ui.set_open(false)
	for c in game.get_children():   # 화면 글자·버튼은 빼고 풍경만
		if c is CanvasLayer and c.name != "Grade":
			(c as CanvasLayer).visible = false
	var rows: Array = []
	var ids: Array = GameState.data.get("Ports", {}).keys()
	ids.sort()
	for pid: String in ids:
		if not only.is_empty() and not only.has(pid):
			continue
		var t0 := Time.get_ticks_msec()
		GameState.port_id = pid
		game._build_port(pid)
		var build_ms := Time.get_ticks_msec() - t0
		game.ship.position = Vector3(20, 0, -150)
		game.ship_heading = 0.0
		game.local_weather_port = ""
		if rows.is_empty():
			var w := Time.get_ticks_msec()
			while Time.get_ticks_msec() - w < 20000 and DisplayServer.get_name() != "headless" and RenderingServer.get_video_adapter_name().find("llvmpipe") < 0:
				await get_tree().process_frame
		for i in 45:
			await get_tree().process_frame
		var t1 := Time.get_ticks_usec()
		var n := 0
		while Time.get_ticks_usec() - t1 < 700000 or n < 5:
			await get_tree().process_frame
			n += 1
		var fps := n / ((Time.get_ticks_usec() - t1) / 1e6)
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_jpg("%s/%s.jpg" % [out, pid], 0.86)
		var row := {"port": pid, "fps": snappedf(fps, 0.1), "tier": game.auto_tier, "build_ms": build_ms, "draws": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), "tris": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)}
		rows.append(row)
		print("GALLERY ", JSON.stringify(row))
	var f := FileAccess.open(out + "/gallery.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"gpu": RenderingServer.get_video_adapter_name(), "renderer": str(ProjectSettings.get_setting("rendering/renderer/rendering_method")), "size": str(get_viewport().get_visible_rect().size), "ports": rows}, "\t"))
	f.close()
	print("GALLERY_DONE ", rows.size(), " gpu=", RenderingServer.get_video_adapter_name())
	get_tree().quit()
