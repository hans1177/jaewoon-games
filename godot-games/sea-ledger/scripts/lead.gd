extends RefCounted
## 이야기 길잡이(오너 2026-12-28 01:12 "튜토리얼 이후 뭘 해야 할지.. 동료가 어떻게 갚자고"):
## 배를 지킨 사람과 동료가 다음 한 걸음을 말로 이끈다. 실제 저장 상태(빚·단계)에서만 계산하고, 각 대화는 한 번만 나온다.
static func due() -> String:
	var S = GameState.Saga
	var d: Dictionary = S.drama()
	if d.is_empty(): return ""
	var led: Dictionary = GameState.saga.led
	var key := ""
	if d.paid: key = "free"
	elif GameState.coins >= int(d.debt): key = "pay"
	else:
		if not led.has("plan"): return "plan"
		key = "earn"
		for st in S.stages():
			if not st.done:
				key = "go_" + str(st.id)
				break
		if key == "go_trade": key = ""   # 첫 걸음은 계획에서 이미 말했다
	return key if key != "" and not led.has(key) else ""

static func spec(key: String) -> Dictionary:
	GameState.saga.led[key] = true
	GameState.save_game()
	var S = GameState.Saga
	var F = load("res://scripts/faces.gd")
	var d: Dictionary = S.drama()
	var n: Dictionary = S.nation()
	var kp := str(n.keeper)
	var keeper := {"who": S._guide_person(kp), "role": L.t("LD_KEEPER"), "face": F.npc(kp, GameState.port_id)}
	var mate := keeper
	if not (GameState.saga.companions as Array).is_empty():
		var id := str(GameState.saga.companions[0])
		mate = {"who": str(S.comp(id).get("name", "")), "role": L.t("LD_MATE"), "face": F.crew(id)}
	var arg := {"debt": int(d.debt), "days": maxi(0, int(d.deadline) - GameState.day), "left": maxi(0, int(d.debt) - GameState.coins), "who": S._guide_person(str(n.creditor)), "port": GameState.port_name(str(d.port)), "ship": str(n.ship)}
	var g: Dictionary = S.guide()
	var pages: Array = []
	var up := key.to_upper()
	for i in 3:
		var k := "LD_%s_%d" % [up, i + 1]
		if L.t(k) == k: break
		var p: Dictionary = (keeper if i != 1 else mate).duplicate()
		p["text"] = L.t(k, arg)
		pages.append(p)
	if key in ["plan", "earn"] and str(g.get("text", "")) != "":   # 지금 이 항구의 진짜 시세로 첫 걸음을 짚는다
		var p := mate.duplicate()
		p["text"] = str(g.text)
		pages.append(p)
	return {"title": L.t("LD_T_" + up), "chapter": L.t("DR_DAY", {"n": GameState.day - (int(d.deadline) - int(n.days)), "left": arg.days}) if not d.paid else GameState.port_name(GameState.port_id), "mood": "warm", "cine": "port", "pages": pages, "choices": [], "last": L.t("LD_GO")}
