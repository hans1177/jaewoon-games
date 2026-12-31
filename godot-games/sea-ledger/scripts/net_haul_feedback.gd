extends RefCounted
## 조업 중 어종 이름과 종료 후 실제 적재한 어종별 수량을 표시한다.

const SPECIES := {"청어":"HERRING","정어리":"SARDINE","대구":"COD","고등어":"MACKEREL","연어":"SALMON","참치":"TUNA","가다랑어":"SKIPJACK","만새기":"MAHI","도미":"BREAM","농어":"BASS","조기":"CROAKER"}

static func species(kind: String) -> String:
	return L.t("FV_NET_KIND_" + str(SPECIES[kind])) if SPECIES.has(kind) else kind

## Final species receipt is capped by actual cargo, not visible haul totals.
static func settled_species(run: Dictionary, receipt: Array, loaded: int) -> String:
	var kinds: Array = run.get("kinds", [])
	if kinds.is_empty() or loaded <= 0: return ""
	var names := {}
	var remaining := loaded
	for h in receipt:
		var i := int(h.get("i", -1))
		if i < 0 or i >= (run.get("schools", []) as Array).size(): continue
		var got := mini(remaining, maxi(0, int(h.get("count", 0))))
		remaining -= got
		if got <= 0: continue
		var kind := str(kinds[i % kinds.size()])
		names[kind] = int(names.get(kind, 0)) + got
	var lines: Array = []
	for kind in names: lines.append(species(kind) + " ×%d" % int(names[kind]))
	return " · ".join(lines)
