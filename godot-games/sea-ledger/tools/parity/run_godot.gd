extends SceneTree
## 고도 이식본 쪽 계산. parity.py 가 실행: godot --headless --path <프로젝트> --script res://tools/parity/run_godot.gd -- <cases.json> <out.json>
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var cases: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[0]))
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ports.json"))
	TradeMath.setup(data)
	var out := {"price": {}, "sellPrice": {}, "sellRate": {}, "stock": {}, "recover": {}, "supplies": {}, "plan": {}, "weather": {}, "route": {}}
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
	var f := FileAccess.open(a[1], FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	print("PARITY_GODOT_DONE")
	quit()

# Luau 의 tostring(숫자) 와 같은 키 표기: 정수면 "1", 아니면 "0.7"
func _n(v: Variant) -> String:
	var x := float(v)
	return str(int(x)) if x == floor(x) else str(x)
