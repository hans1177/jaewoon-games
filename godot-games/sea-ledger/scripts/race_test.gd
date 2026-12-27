extends RefCounted
## 나라 겨루기 셈 확인: 여러 해를 돌려 순환 고리가 이어지는지 본다(--test-race)
static func run() -> void:
	var R = GameState.Race
	R.live = true
	GameState.saga.erase("race")
	GameState.day = 0
	R.st()
	var show := func():
		print("RACE %d년" % GameState.year())
		for r in R.ranking(): print("  %-12s 종합%3d %s 기술%2d 먼저%d 힘%.2f %s" % [r[0], r[1], R.SCORES.map(func(k): return R.score(r[0], k)), R.count(r[0]), r[2], r[3], R.target(r[0])])
	show.call()
	for y in [3, 6, 15, 30, 60, 84]:
		var o: Array = []
		while GameState.day < y * 365:
			GameState.day += 12
			R.arrive(o)
		if y < 7: for m in o: print("   ", L.t(m[0], m[1]))
		show.call()
	print("사건 ", R.st().past)
	for p in ["busan", "lisbon", "venice"]:
		for v in [0, 2000, 15000]:
			GameState.harbor[p] = v
			var b: Dictionary = R.buildings(p)
			print(p, " 발전도", GameState.harbor_level(p), " 건물 ", b.up.map(R.b_name), " 다음 ", b.next.size(), " 일꾼 ", R.jobs(p).size())
	GameState.harbor["venice"] = 15000
	GameState.port_id = "venice"
	GameState.reported["ast_polaris"] = true
	GameState.discovered["ast_polaris"] = true
	for p in ["lisbon", "london", "venice", "istanbul", "busan"]: print(p, " 학자 ", GameState.Academy.scholars(p).map(func(s): return [s.name, s.disc]))
	var sc: Array = GameState.Academy.scholars("venice")
	if not sc.is_empty():
		for n in GameState.Knowledge.data().nodes: if str(n.disc) == str(sc[0].disc[0]): GameState.reported[str(n.id)] = true
		for m in GameState.Academy.present(str(sc[0].disc[0])): print("   발표 ", L.t(m[0], m[1]))
	GameState.coins = 5000
	for y in [0, 21, 60]:
		GameState.day = y * 365 + 100
		print(1517 + y, " 관계 ", ["spain", "ottoman", "venice", "netherlands", "england", "japan"].map(func(p): return p + ":" + GameState.Diplo.status(p)))
	for m in GameState.Diplo.gift() + GameState.Diplo.buy_pass(): print("   ", L.t(m[0], m[1]))
