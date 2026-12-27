class_name Careers
## 3대 경력(교역·모험·전투) — 원판 Shared/Careers.luau 를 줄 단위로 옮김(parity 'career' 구역으로 대조).

const IDS := ["trade", "adventure", "battle"]
const MAX_LEVEL := 30

static func xp_for_next(level: int) -> int:
	return int(floor(60.0 * pow(level, 1.4)))

static func fresh() -> Dictionary:
	return {"trade": {"level": 1, "xp": 0}, "adventure": {"level": 1, "xp": 0}, "battle": {"level": 1, "xp": 0}}

## 경험치를 더하고 오른 레벨 수를 돌려준다(c 를 직접 바꾼다).
static func add_xp(c: Dictionary, amount: float) -> int:
	if amount <= 0:
		return 0
	var gained := 0
	c.xp = int(c.xp) + int(floor(amount))
	while int(c.level) < MAX_LEVEL and int(c.xp) >= xp_for_next(int(c.level)):
		c.xp = int(c.xp) - xp_for_next(int(c.level))
		c.level = int(c.level) + 1
		gained += 1
	if int(c.level) >= MAX_LEVEL:
		c.xp = 0
	return gained

## 교역 레벨: 되파는 비율 보너스(최대 +7%)
static func sell_bonus(level: int) -> float:
	return minf(0.07, 0.005 * (level - 1))

## 모험 레벨: 발견 확률 보너스
static func discover_bonus(level: int) -> float:
	return minf(0.3, 0.02 * (level - 1))
