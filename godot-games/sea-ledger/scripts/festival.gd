extends RefCounted
## 고장 축제(오너 2026-12-27 14:24 축제 지시, 15개국): 언제 열리는지는 원판 항구 축제표(Harbor.FESTIVALS, 앞뒤 이레)를 그대로 쓰고,
## 꾸밈·춤·장단은 나라마다 다르다. 돈·물건·명성을 주지 않는다. 함께한 기록(도장)만 saga.fest 에 남는다.
## 등불: ball 붉은 둥근 등 · silk 청사초롱 · paper 종이등 · glass 색유리 · tin 쇠등 · bowl 기름 등잔
## 가운데: drum 북단 · pole 오월 기둥 · fire 모닥불 · rose 소원 나무 · carpet 꽃그림 · palm 야자 문 · marigold 꽃길
const LOOK := {
	"korea": {"dance": "dance_korea", "lamp": "silk", "mid": "drum", "c": ["b8322a", "2f5a9a", "f0e6d0"], "bpm": 92, "beat": "x.oox.o."},
	"japan": {"dance": "dance_japan", "lamp": "paper", "mid": "drum", "c": ["c0392b", "f4ecdc", "27304a"], "bpm": 96, "beat": "x..ox.oo"},
	"china": {"dance": "dance_china", "lamp": "ball", "mid": "drum", "c": ["c0201c", "e0a92c", "c0201c"], "bpm": 100, "beat": "x.o.xoo."},
	"ottoman": {"dance": "dance_ottoman", "lamp": "glass", "mid": "rose", "c": ["b0283a", "1f7a78", "e0b040"], "bpm": 112, "beat": "xo.oxo.."},
	"malabar": {"dance": "dance_malabar", "lamp": "bowl", "mid": "carpet", "c": ["e08a1e", "c83a2a", "f2c84b"], "bpm": 108, "beat": "xoo.xo.o"},
	"swahili": {"dance": "dance_swahili", "lamp": "tin", "mid": "palm", "c": ["c8502a", "f0e0c0", "2c6a5a"], "bpm": 116, "beat": "x.oxo.xo"},
	"new_spain": {"dance": "dance_mexica", "lamp": "bowl", "mid": "marigold", "c": ["e8861a", "2a8a7a", "c8322e"], "bpm": 104, "beat": "x.x.oox."},
	"portugal": {"dance": "dance_iberia", "lamp": "tin", "mid": "fire", "c": ["c0342c", "2c7a4a", "e8c060"], "bpm": 110, "beat": "x.oox.o."},
	"spain": {"dance": "dance_iberia", "lamp": "tin", "mid": "fire", "c": ["c8281e", "e6b43a", "c8281e"], "bpm": 114, "beat": "x.oxo.oo"},
	"england": {"dance": "dance_ring", "lamp": "tin", "mid": "pole", "c": ["b8322e", "f0ead8", "3a7a48"], "bpm": 108, "beat": "x.o.x.o."},
	"netherlands": {"dance": "dance_ring", "lamp": "tin", "mid": "pole", "c": ["d8742a", "f0ead8", "2f5a9a"], "bpm": 106, "beat": "x.oox.o."},
	"denmark": {"dance": "dance_ring", "lamp": "tin", "mid": "pole", "c": ["b02a30", "f2ecdc", "4a8a4a"], "bpm": 104, "beat": "x.o.xoo."},
	"sweden": {"dance": "dance_ring", "lamp": "tin", "mid": "pole", "c": ["2f62a2", "e6c040", "4a8a4a"], "bpm": 104, "beat": "x.o.x.oo"},
	"france": {"dance": "dance_court", "lamp": "tin", "mid": "fire", "c": ["2c4a92", "e2bc50", "f0ead8"], "bpm": 96, "beat": "x.o.x.o."},
	"venice": {"dance": "dance_court", "lamp": "glass", "mid": "fire", "c": ["9a2030", "e0b040", "2a3a6a"], "bpm": 94, "beat": "x..ox.o."}}
const AS := {"se_asia": "malabar", "west_africa": "swahili"}

static func kin(pid: String) -> String:
	var F = load("res://scripts/port_folk.gd")
	var c := str(GameState.port(pid).get("country", ""))
	if LOOK.has(c): return c
	if _kits.is_empty(): _kits = (JSON.parse_string(FileAccess.get_file_as_string("res://data/port_kits.json")) as Dictionary).kits
	var k := str(F.KIN.get(c, F.ZONE.get(str((_kits.get(pid, {}) as Dictionary).get("region", "")), "portugal")))
	return str(AS.get(k, k))
static var _kits := {}

static func look(pid: String) -> Dictionary: return LOOK[kin(pid)]

static func _table(pid: String) -> Array:
	var hg: Dictionary = GameState.data.get("HarborGrow", {})
	return (hg.get("FESTIVALS", {}) as Dictionary).get(str(hg.get("region", {}).get(pid, "")), [])

static func region(pid: String) -> String: return str(GameState.data.get("HarborGrow", {}).get("region", {}).get(pid, ""))

## 오늘 이 항구의 축제 {day, name} — 없으면 {}
static func today(pid: String) -> Dictionary:
	return HarborGrow.festival_at(GameState.data.get("HarborGrow", {}).get("FESTIVALS", {}), region(pid), GameState.day)

## 다음 축제까지 [며칠, 축제]
static func next(pid: String) -> Array:
	var best: Array = []
	for f in _table(pid):
		var n := posmod(int(f.day) - 7 - GameState.day, 365)
		if best.is_empty() or n < int(best[0]): best = [n, f]
	return best

static func title(pid: String, f: Dictionary) -> String: return L.t("FEST_%s_%d" % [region(pid), int(f.day)])

static func stamps() -> Dictionary: return GameState.saga.get("fest", {})

## 끝까지 함께했으면 도장. 나라마다 하나(가장 신났던 때를 남긴다)
static func stamp(pid: String, joy: float) -> bool:
	var k := kin(pid)
	if not GameState.saga.has("fest"): GameState.saga["fest"] = {}
	var was := float(GameState.saga.fest.get(k, -1.0))
	GameState.saga.fest[k] = maxf(was, snappedf(joy, 0.01))
	GameState.save_game()
	return was < 0.0
