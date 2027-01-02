# models.gd — 실제 베이크 모델만 로드하는 게임 런타임 준비 점검
extends RefCounted

const Cards = preload("res://scripts/cards.gd")
const REQUIRED := ["idle", "walk", "attack", "hit", "death"]
const ROOT := "res://assets/characters/"

static func path_for(id: String) -> String:
	return ROOT + id + ".glb"

# 모델 유무와 스켈레톤/메시/클립의 로드 가능 여부만 확인.
# 출처, 실물 외형, 모바일 성능 승인 및 공개 배포는 별도 검증 대상이다.
static func inspect(id: String) -> Dictionary:
	if not Cards.CARDS.has(id) or int(Cards.CARDS[id][4]) == 0:
		return {"ready": false, "reason": "유닛 카드 아님"}
	var path := path_for(id)
	if not ResourceLoader.exists(path, "PackedScene"):
		return {"ready": false, "reason": "실제 베이크 모델 없음"}
	var scene := load(path) as PackedScene
	if scene == null:
		return {"ready": false, "reason": "모델 로드 실패"}
	var model := scene.instantiate()
	var mesh_ok := false
	var skeleton_ok := false
	var clips: Array[String] = []
	var nodes: Array[Node] = [model]
	while not nodes.is_empty():
		var node: Node = nodes.pop_back()
		for child in node.get_children(): nodes.append(child)
		if node is MeshInstance3D and node.mesh != null and node.mesh.get_surface_count() > 0: mesh_ok = true
		if node is Skeleton3D and node.get_bone_count() > 0: skeleton_ok = true
		if node is AnimationPlayer:
			for clip in node.get_animation_list():
				var clip_name: String = str(clip).get_file().to_lower()
				if node.get_animation(clip).length > 0.0: clips.append(clip_name)
	model.free()
	if not mesh_ok or not skeleton_ok:
		return {"ready": false, "reason": "메시 또는 골격 미확인"}
	for name in REQUIRED:
		if name not in clips: return {"ready": false, "reason": "필수 모션 누락: " + name}
	return {"ready": true, "reason": "구조 로드 확인", "path": path}

static func deck_report(decks: Array) -> Dictionary:
	var checked := {}
	var missing := []
	var ready := 0
	for deck in decks:
		for id in deck:
			if checked.has(id) or not Cards.CARDS.has(id) or int(Cards.CARDS[id][4]) == 0: continue
			var report := inspect(id)
			checked[id] = report
			if report.ready: ready += 1
			else: missing.append(str(Cards.CARDS[id][1]) + ": " + report.reason)
	return {"ready": ready, "total": checked.size(), "missing": missing}
