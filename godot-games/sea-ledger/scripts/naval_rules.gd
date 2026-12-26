extends RefCounted
## 직접 조종하는 해전의 판정. 피해 공식·기술·재사용·접현·결말은 전부 원판 이식 combat.gd 를 그대로 부른다(새 수치 없음).
## 바뀐 것은 하나: 원판이 주사위로 정하던 0~1 을 사람 솜씨가 정한다 — 포격은 조준, 접현은 박자. 그리고 빗나간 포탄은 피해를 주지 않는다.
var a: Dictionary
var b: Dictionary
var rng: Callable
var level := 1
var volleys := 0
var rounds := 0
var said := ""
var log: Array = []


func setup(me: Dictionary, foe: Dictionary, r: Callable, lv: int) -> void:
	a = Combat._rt(me)
	b = Combat._rt(foe)
	rng = r
	level = lv
	a.luck = 0.85 + 0.3 * float(rng.call())
	b.luck = 0.85 + 0.3 * float(rng.call())


func has(who: Dictionary, skill: String) -> bool:
	return who.f.skills.has(skill)

func ready(who: Dictionary, skill: String) -> bool:
	return skill == "" or (has(who, skill) and int(who.cd.get(skill, 0)) <= 0)

func pick(who: Dictionary, phase: String) -> String:   # 적이 고르는 기술: 원판처럼 준비된 첫 기술
	for id in who.f.skills:
		var s: Dictionary = Combat.load_data().Skills.get(id, {})
		if not s.is_empty() and (s.phase == "any" or s.phase == phase) and int(who.cd.get(id, 0)) <= 0 and not s.steamOnly:
			return id
	return ""


## 한 번의 일제 포격: 원판 _ranged 를 사본에 돌려 '다 맞았을 때' 값을 얻는다. 실제로는 맞은 포탄 비율만큼만 들어간다.
func volley(x: Dictionary, y: Dictionary, skill: String, quality: float) -> Dictionary:
	volleys += 1
	Combat._tick(x)
	var keep: Array = x.f.skills
	x.f.skills = [skill] if skill != "" and ready(x, skill) else []
	var y2 := {"f": y.f.duplicate(true), "cd": {}, "speedDebuff": y.speedDebuff, "rally": 0, "stunned": 0, "luck": y.luck}
	y2.f.hull = 1.0e6
	y2.f.crew = 1.0e6
	Combat._ranged(x, y2, func() -> float: return clampf(quality, 0.0, 1.0), func(s: String) -> void: said = s, volleys)
	x.f.skills = keep
	log.append(said)
	return {"hull": 1.0e6 - float(y2.f.hull), "crew": 1.0e6 - float(y2.f.crew), "slow": y2.speedDebuff - y.speedDebuff, "luck": y2.luck - y.luck, "skill": skill, "fresh": true}


## 포탄 하나가 맞음(전체 n 발 중)
func hit(y: Dictionary, v: Dictionary, n: int) -> void:
	y.f.hull = maxf(0.0, float(y.f.hull) - float(v.hull) / n)
	y.f.crew = maxf(0.0, float(y.f.crew) - float(v.crew) / n)
	if v.fresh:
		v.fresh = false
		y.speedDebuff += float(v.slow)
		y.luck += float(v.luck)


## 끝났으면 [이긴 쪽, 까닭], 아니면 []
func down() -> Array:
	return Combat._down_outcome(a, b)

## 접현 직전: 원판과 같은 이탈·항복 조건
func before_board() -> Array:
	if a.f.crew < b.f.crew * 0.3:
		return ["draw", "fled"]
	if b.f.crew < a.f.crew * 0.3:
		return ["a", "surrender"]
	return []

## 백병전 한 합. quality = 내 박자, skill = 내가 고른 기술("" 이면 보통)
func board_round(skill: String, quality: float) -> Dictionary:
	rounds += 1
	Combat._tick(a)
	Combat._tick(b)
	var ca := float(a.f.crew)
	var cb := float(b.f.crew)
	var keep: Array = a.f.skills
	a.f.skills = [skill] if skill != "" and ready(a, skill) else []
	Combat._boarding(a, b, func() -> float: return clampf(quality, 0.0, 1.0), func(s: String) -> void: log.append(s), rounds)
	a.f.skills = keep
	Combat._boarding(b, a, rng, func(s: String) -> void: log.append(s), rounds)
	return {"dealt": cb - float(b.f.crew), "taken": maxf(0.0, ca - float(a.f.crew))}

func board_over() -> Array:
	if a.f.crew <= 0 and b.f.crew <= 0: return ["draw", "boarded"]
	if b.f.crew <= 0: return ["a", "boarded"]
	if a.f.crew <= 0: return ["b", "boarded"]
	if rounds < Combat.BOARDING_ROUNDS: return []
	if a.f.crew > b.f.crew * 1.1: return ["a", "stalemate"]
	if b.f.crew > a.f.crew * 1.1: return ["b", "stalemate"]
	return ["draw", "stalemate"]

## 원판 Services/Battle: 도망 성공 확률
func flee_chance() -> float:
	return clampf(0.5 + (float(a.f.speed) - float(b.f.speed)) * 0.08, 0.15, 0.9)

func result(o: Array) -> Dictionary:
	return Combat._finish(o[0], o[1], volleys + rounds, log, a, b)

## 부관에게 맡기기: 지금 상태에서 원판 자동 전투
func auto() -> Dictionary:
	return Combat.run(a.f, b.f, rng, false)
