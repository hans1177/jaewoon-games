class_name HarborGrow
## 항구 자연 성장의 순수 계산 — 원판 Shared/Harbor.luau portWave·festivalAt 를 줄 단위로 옮김(parity 로 대조).

static func port_wave(pid: String, day: int) -> float:
	var h := 0
	for i in pid.length():
		h = (h * 31 + pid.unicode_at(i)) % 100003
	var period := 700 + (h % 600)
	var phase := (h % 360) * PI / 180.0
	return 1.0 + 0.25 * sin(2.0 * PI * day / period + phase)

static func festival_at(fests: Dictionary, region: String, day: int) -> Dictionary:
	var list: Array = fests.get(region, [])
	var doy := posmod(day, 365)
	for f in list:
		if absi(doy - int(f.day)) <= 7:
			return f
	return {}

## 연도별 값 표({{연도, 값}, ...})에서 그 해 값
static func at_year(table: Array, year: int, idx: int = 1) -> Variant:
	var v: Variant = table[0][idx] if not table.is_empty() else null
	for row in table:
		if year >= int(row[0]):
			v = row[idx]
	return v
