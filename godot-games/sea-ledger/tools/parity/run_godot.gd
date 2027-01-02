extends SceneTree
## 고도 이식본 쪽 계산. parity.py 가 실행: godot --headless --path <프로젝트> --script res://tools/parity/run_godot.gd -- <cases.json> <out.json>
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var cases: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[0]))
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ports.json"))
	TradeMath.setup(data)
	var out := {"price": {}, "sellPrice": {}, "sellRate": {}, "stock": {}, "recover": {}, "supplies": {}, "plan": {}, "weather": {}, "route": {}, "combat": {}, "equiv": {}, "reward": {}, "events": {}, "seacards": {}, "harborWave": {}, "harborFest": {}, "career": {}, "orderTarget": {}, "reel": {}}
	var pids: Array = data.Ports.keys(); pids.sort()
	var gids: Array = data.Goods.keys(); gids.sort()
	for pi in range(0, pids.size(), 9):
		var p: String = pids[pi]
		for g in gids:
			for s in cases.stock:
				for e in cases.event:
					var k := "%s|%s|%s|%s" % [p, g, _n(s), _n(e)]
					out.price[k] = TradeMath.get_price(p, g, float(s), float(e))
					for b in cases.sellBonus:
						out.sellPrice[k + "|" + _n(b)] = TradeMath.sell_price(p, g, float(s), TradeMath.sell_rate(float(b)), float(e))
	for b in cases.sellBonus:
		out.sellRate[_n(b)] = TradeMath.sell_rate(float(b))
	for i in cases.stockSteps.size():
		var c: Array = cases.stockSteps[i]
		out.stock[str(i + 1)] = TradeMath.next_stock_mult(float(c[0]), int(c[1]), bool(c[2]))
	for i in cases.recover.size():
		var c: Array = cases.recover[i]
		out.recover[str(i + 1)] = TradeMath.recover(float(c[0]), float(c[1]))
	for c in cases.crew:
		out.supplies[str(int(c))] = Voyage.supplies_per_day(int(c))
	for i in cases.plans.size():
		var c: Array = cases.plans[i]
		var r := Voyage.plan(float(c[0]), int(c[1]), float(c[2]), float(c[3]))
		out.plan[str(i + 1)] = {"days": r.days, "supplies": r.supplies}
	for p in cases.weatherPorts:
		for d in int(cases.weatherDays):
			var w := Voyage.weather(d, p)
			out.weather["%s|%d" % [p, d]] = {"id": w.id, "wind": w.wind}
	for r in cases.routes:
		out.route[r[0] + "|" + r[1]] = SeaRoutes.length_km(r[0], r[1], data.Ports)
	var cb: Dictionary = cases.combat
	for pi in cb.players.size():
		var pl: Dictionary = cb.players[pi]
		for lv in cb.levels:
			for sd in cb.seeds:
				var rng := Combat.lcg(int(sd) * 31 + int(lv))
				var foe := Combat.pirate(int(lv), rng)
				var r := Combat.run(pl, foe, rng, false)
				out.combat["%d|%d|%d" % [pi + 1, int(lv), int(sd)]] = {"winner": r.winner, "reason": r.reason, "rounds": r.rounds, "ah": r.a.hull, "ac": r.a.crew, "bh": r.b.hull, "bc": r.b.crew, "foe": foe.name, "log": "\n".join(r.log)}
	for i in cb.equiv.size():
		var e: Array = cb.equiv[i]
		out.equiv[str(i + 1)] = Combat.equivalent_level(float(e[0]), float(e[1]), float(e[2]))
	for lv in cb.levels:
		out.reward[str(int(lv))] = Combat.pirate_reward(int(lv))
	var evc: Dictionary = cases.events
	for sd in evc.seeds:
		for dd in evc.days:
			for wid in evc.weather:
				for kr in evc.kraken:
					var ev := Voyage.roll_event(Combat.lcg(int(sd) * 7 + int(dd)), int(dd), wid, bool(kr))
					out.events["%d|%d|%s|%s" % [int(sd), int(dd), wid, "true" if kr else "false"]] = {"kind": ev.kind, "amount": ev.amount}
	var sc: Dictionary = cases.seacards
	for sd in sc.seeds:
		for r in sc.routes:
			for dd in sc.days:
				for ek in sc.events:
					var pa: Dictionary = data.Ports[r[0]]
					var pb: Dictionary = data.Ports[r[1]]
					var got := Voyage.sea_card_roll(float(pa.lat), float(pa.lon), float(pb.lat), float(pb.lon), ek, int(dd), Combat.lcg(int(sd) * 13 + int(dd)), {})
					out.seacards["%d|%s|%s|%d|%s" % [int(sd), r[0], r[1], int(dd), ek]] = got if got != "" else "none"
	var hgf: Dictionary = data.get("HarborGrow", {}).get("FESTIVALS", {})
	for p in cases.harbor.ports:
		for d in cases.harbor.days:
			out.harborWave["%s|%d" % [p, int(d)]] = HarborGrow.port_wave(p, int(d))
	for r in cases.harbor.regions:
		for d in range(0, 401, 3):
			var f := HarborGrow.festival_at(hgf, r, d)
			out.harborFest["%s|%d" % [r, d]] = int(f.day) if not f.is_empty() else -1
	for lv in range(1, 32):
		out.career["next|%d" % lv] = Careers.xp_for_next(lv)
		out.career["sell|%d" % lv] = Careers.sell_bonus(lv)
		out.career["disc|%d" % lv] = Careers.discover_bonus(lv)
	for seq in cases.career:
		var cs := Careers.fresh()
		var key := ",".join((seq as Array).map(func(x): return str(int(x)) if float(x) == floor(float(x)) else str(x)))
		for amt in seq:
			Careers.add_xp(cs.trade, float(amt))
		out.career["add|" + key] = int(cs.trade.level) * 100000 + int(cs.trade.xp)
	var po: Dictionary = data.get("PortOrder", {})
	for c in cases.order:
		var key := "%s|%s|%s|%s|%s" % [c[0], c[1], _lnum(c[2]), _lnum(c[3]), _lnum(c[4])]
		out.orderTarget[key] = PortOrder.target(po, c[0], c[1], float(c[2]), int(c[3]), int(c[4]))
		out.orderTarget["label|" + _lnum(float(c[2]) - 1500)] = PortOrder.label_idx(po, float(c[2]) - 1500)
	for k in range(0, 381):
		var e := k / 100.0
		out.reel["pos|%d" % k] = TradeMath.reel_position(e)
		out.reel["grade|%d" % k] = TradeMath.reel_grade(e)
	var f := FileAccess.open(a[1], FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	print("PARITY_GODOT_DONE")
	quit()

# Luau 의 tostring(숫자) 와 같은 키 표기: 정수면 "1", 아니면 "0.7"
func _n(v: Variant) -> String:
	var x := float(v)
	return str(int(x)) if x == floor(x) else str(x)


# Luau tostring 과 같은 숫자 글자(정수는 소수점 없이)
func _lnum(x: Variant) -> String:
	var f := float(x)
	return str(int(f)) if f == floor(f) else str(f)
