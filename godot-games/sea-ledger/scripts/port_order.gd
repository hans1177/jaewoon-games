class_name PortOrder
## 항구 치안 목표·이름 — 원판 Shared/PortOrder.luau target·labelOf 를 줄 단위로(parity orderTarget 구역).

static func target(o: Dictionary, region: String, pid: String, year: float, guard_stage: int, harbor_level: int) -> float:
	var t := float(o.BASE.get(region, 55)) + guard_stage * float(o.GUARD_STAGE_BONUS) + (harbor_level - 1) * float(o.HARBOR_LEVEL_BONUS)
	if o.HAVENS.has(pid):
		t -= float(o.HAVEN_MALUS)
		if year >= float(o.PIRATE_ERA[0]) and year <= float(o.PIRATE_ERA[1]):
			t -= float(o.HAVEN_MALUS)
	return maxf(5.0, minf(100.0, t))

## 치안 이름 번호 1~5(무법·불안·보통·안정·평온)
static func label_idx(o: Dictionary, v: float) -> int:
	var lb: Array = o.LABELS_BELOW
	for i in lb.size():
		if v < float(lb[i]):
			return i + 1
	return lb.size()
