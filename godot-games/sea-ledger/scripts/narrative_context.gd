extends RefCounted
## 원래 의뢰의 장 제목·조건·선행/후속 기록만 읽는다. 보상을 주거나 새 이야기를 만들지 않는다.
const Quests = preload("res://scripts/quests.gd")
const Explore = preload("res://scripts/explore.gd")
const THEMES := {
	"pr_england": ["서막 · 붉은 닻을 믿지 마라","Prologue · Trust Not the Red Anchor","序幕・赤い錨を信じるな","序幕 · 勿信红锚"],
	"pr_netherlands": ["서막 · 내 이름으로 팔린 선물","Prologue · The Gift Sold in My Name","序幕・私の名で売られた贈り物","序幕 · 以我之名出售的礼物"],
	"pr_france": ["서막 · 위조된 증서","Prologue · The Forged Deed","序幕・偽造された証書","序幕 · 伪造的证书"],
	"pr_portugal": ["서막 · 왕실 선단의 붉은 닻","Prologue · The Royal Fleet’s Red Anchor","序幕・王室船団の赤い錨","序幕 · 王室船队的红锚"],
	"pr_ottoman": ["서막 · 가짜 우물의 지도","Prologue · The Map of the False Well","序幕・偽の井戸の地図","序幕 · 假井之图"],
	"pr_swahili": ["서막 · 노래가 숨긴 항로","Prologue · The Route Hidden in Song","序幕・歌に隠された航路","序幕 · 歌中隐藏的航路"],
	"pr_malabar": ["서막 · 하루 먼저 울린 종","Prologue · The Bell That Rang a Day Early","序幕・一日早く鳴った鐘","序幕 · 早响一天的钟"],
	"pr_japan": ["서막 · 가짜 선주 문서","Prologue · The False Shipowner’s Document","序幕・偽の船主文書","序幕 · 伪造的船主文书"],
	"pr_china": ["서막 · 마조의 바늘","Prologue · Mazu’s Needle","序幕・媽祖の針","序幕 · 妈祖的针"],
	"pr_spain": ["서막 · 왕관 대신 붉은 닻","Prologue · The Red Anchor Instead of a Crown","序幕・王冠の代わりの赤い錨","序幕 · 取代王冠的红锚"],
	"pr_korea": ["서막 · 반쪽 호패","Prologue · Half an Identity Tag","序幕・半分の戸牌","序幕 · 半块户牌"],
	"pr_new_spain": ["서막 · 점 네 개의 표식","Prologue · The Mark of Four Dots","序幕・四つの点の印","序幕 · 四点印记"],
	"pr_denmark": ["서막 · 꺼진 신호불","Prologue · The Extinguished Beacon","序幕・消えた烽火","序幕 · 熄灭的信号火"],
	"pr_sweden": ["서막 · 두 동강 난 용골","Prologue · The Broken Keel","序幕・二つに割れた竜骨","序幕 · 断成两截的龙骨"],
	"pr_venice": ["서막 · 유리에 새긴 붉은 닻","Prologue · The Red Anchor Etched in Glass","序幕・ガラスに刻まれた赤い錨","序幕 · 刻在玻璃上的红锚"],
	"sc_england": ["학자의 길 · 핼리","Scholar’s Path · Halley","学者の道・ハレー","学者之路 · 哈雷"],
	"sc_netherlands": ["학자의 길 · 하위헌스","Scholar’s Path · Huygens","学者の道・ホイヘンス","学者之路 · 惠更斯"],
	"sc_france": ["학자의 길 · 카시니","Scholar’s Path · Cassini","学者の道・カッシーニ","学者之路 · 卡西尼"],
	"sc_portugal": ["학자의 길 · 누녜스의 제자","Scholar’s Path · A Disciple of Nunes","学者の道・ヌネスの弟子","学者之路 · 努内斯的弟子"],
	"sc_ottoman": ["학자의 길 · 카티프 첼레비","Scholar’s Path · Katip Çelebi","学者の道・キャーティプ・チェレビー","学者之路 · 卡蒂普·切莱比"],
	"sc_swahili": ["학자의 길 · 이븐 마지드의 책","Scholar’s Path · The Book of Ibn Majid","学者の道・イブン・マージドの書","学者之路 · 伊本·马吉德之书"],
	"sc_malabar": ["학자의 길 · 이티 아추탄","Scholar’s Path · Itty Achudan","学者の道・イッティ・アチュタン","学者之路 · 伊蒂·阿楚坦"],
	"sc_japan": ["학자의 길 · 세키 다카카즈","Scholar’s Path · Seki Takakazu","学者の道・関孝和","学者之路 · 关孝和"],
	"sc_china": ["학자의 길 · 송응성","Scholar’s Path · Song Yingxing","学者の道・宋応星","学者之路 · 宋应星"],
	"sc_spain": ["학자의 길 · 호세 데 아코스타","Scholar’s Path · José de Acosta","学者の道・ホセ・デ・アコスタ","学者之路 · 何塞·德·阿科斯塔"],
	"sc_korea": ["학자의 길 · 허준","Scholar’s Path · Heo Jun","学者の道・許浚","学者之路 · 许浚"],
	"sc_new_spain": ["학자의 길 · 시구엔사 이 공고라","Scholar’s Path · Sigüenza y Góngora","学者の道・シグエンサ・イ・ゴンゴラ","学者之路 · 西古恩萨·贡戈拉"],
	"ch1": ["제1장 · 막힌 항로","Chapter 1 · The Blocked Route","第1章・閉ざされた航路","第1章 · 受阻的航路"],
	"ch2": ["제2장 · 지중해의 꺼진 불","Chapter 2 · The Extinguished Fires of the Mediterranean","第2章・地中海の消えた火","第2章 · 地中海熄灭的火"],
	"ch3": ["제3장 · 인도양의 검은 향신료","Chapter 3 · The Black Spice of the Indian Ocean","第3章・インド洋の黒い香辛料","第3章 · 印度洋的黑色香料"],
	"ch4": ["제4장 · 동아시아의 닫힌 문","Chapter 4 · The Closed Gates of East Asia","第4章・東アジアの閉ざされた門","第4章 · 东亚关闭的大门"],
	"ch5": ["제5장 · 북해의 레비아탄","Chapter 5 · The Leviathan of the North Sea","第5章・北海のリヴァイアサン","第5章 · 北海的利维坦"],
	"ch6": ["제6장 · 안개 속의 유령선","Chapter 6 · The Ghost Ship in the Fog","第6章・霧の中の幽霊船","第6章 · 雾中的幽灵船"],
	"ch7": ["제7장 · 사라진 은 함대","Chapter 7 · The Missing Silver Fleet","第7章・消えた銀の船団","第7章 · 消失的白银船队"],
	"ch8": ["제8장 · 대양의 결전","Chapter 8 · The Oceanic Showdown","第8章・大洋の決戦","第8章 · 大洋决战"],
	"il_il1": ["막간 1 · 남쪽 바다의 편지","Interlude 1 · A Letter from the Southern Sea","幕間1・南の海からの手紙","幕间1 · 南方海域的来信"],
	"il_il2": ["막간 2 · 향신료 냄새가 나는 지도","Interlude 2 · A Map Scented with Spice","幕間2・香辛料の香る地図","幕间2 · 散发香料气息的地图"],
	"il_il3": ["막간 3 · 닫힌 문 너머의 은","Interlude 3 · Silver Beyond the Closed Gates","幕間3・閉ざされた門の向こうの銀","幕间3 · 闭门之外的白银"],
	"il_il4": ["막간 4 · 얼음 바다에서 온 뼈","Interlude 4 · Bones from the Ice Sea","幕間4・氷の海から来た骨","幕间4 · 冰海而来的骨头"],
	"il_il5": ["막간 5 · 안개 속 낯선 돛","Interlude 5 · Unfamiliar Sails in the Fog","幕間5・霧の中の見知らぬ帆","幕间5 · 雾中陌生的船帆"],
	"il_il6": ["막간 6 · 서쪽 바다 너머 (중막으로)","Interlude 6 · Beyond the Western Sea (Into the Middle Act)","幕間6・西の海の彼方へ（中幕へ）","幕间6 · 西海之外（进入中幕）"],
	"il_il7": ["막간 7 · 대양의 결전 전야","Interlude 7 · The Eve of the Oceanic Showdown","幕間7・大洋決戦の前夜","幕间7 · 大洋决战前夜"],
}

static func theme(q: Dictionary) -> String:
	var id := str(q.get("id",""))
	var key := id.substr(0,id.rfind("_")) if id.rfind("_") >= 0 else id
	var row: Array = THEMES.get(key,[])
	if not row.is_empty():
		var lang := ["ko","en","ja","zh_CN"].find(L.lang)
		return str(row[maxi(0,lang)])
	var chapter := str(q.get("chapter","")) if q.get("chapter") != null else ""
	if chapter != "": return chapter
	return L.t("QS_MAIN") if q.get("strand") == "main" else L.t("QS_REQUEST")

static func stage(q: Dictionary) -> int:
	var id := str(q.get("id",""))
	if id.rfind("_") < 0 or not THEMES.has(id.substr(0,id.rfind("_"))): return 0
	var suffix := id.substr(id.rfind("_")+1)
	var number := ""
	for ch in suffix:
		if ch not in "0123456789": break
		number += ch
	return int(number) if number != "" else 0

static func port(q: Dictionary) -> String:
	return GameState.port_name(str(q.portId)) if q.get("portId") != null else ""

## 잠긴 발견의 카드 이름은 공개하지 않는다. 목적지는 원래 의뢰 데이터만 쓴다.
static func goal(q: Dictionary) -> String:
	if str(q.get("kind", "")) == "starter_home":
		var dr: Dictionary = GameState.saga.drama
		if not dr.is_empty() and not dr.get("paid", false):
			return L.t("DR_PAY_PORT", {"port": GameState.port_name(str(dr.port))})
		var home := GameState.start_port(GameState.nation_id)
		return L.t("GD_HOME_READY" if GameState.port_id == home else "Q_HOME_TOWN", {"port": GameState.port_name(home)})
	var authored := Quests.text(q,"summary")
	# 한국어 장 제목 뒤의 정확한 목적/개입 이유를 우선 보인다. 번역 없는 한국어 요약을 다른 언어에 복제하지 않는다.
	if authored.contains(" — ") and (L.lang == "ko" or authored != str(q.get("summary",""))):
		return authored.substr(authored.find(" — ")+3).strip_edges()
	var n := maxi(1,int(q.get("amount",1)))
	var pid := port(q)
	match str(q.get("kind","")):
		"deliver":
			return L.t("NAR_DELIVER",{"n":n,"good":GameState.good_name(str(q.goodId)),"port":pid}) if q.get("goodId") != null and pid != "" else Quests.text(q,"summary")
		"visit":
			return L.t("NAR_VISIT",{"port":pid}) if pid != "" else L.t("NAR_VISITS",{"n":n})
		"understand": return L.t("NAR_UNDERSTAND",{"n":n})
		"discover": return L.t("NAR_DISCOVER",{"n":n})
		"discover_card":
			if q.get("exploreSite") != null:
				var site := str(q.exploreSite)
				for row in Explore.data().sites:
					if str(row.id) == str(q.exploreSite):
						site = Explore.site_label(row)
						break
				return L.t("NAR_INVESTIGATE",{"site":site,"port":pid}) if pid != "" else L.t("NAR_INVESTIGATE_SITE",{"site":site})
		"present": return L.t("NAR_PRESENT",{"n":n})
		"win": return L.t("NAR_WINS",{"n":n})
		"war_clear":
			return L.t("NAR_FLEET_PORT",{"port":pid}) if pid != "" else L.t("NAR_FLEET")
		"duel_leader":
			return L.t("NAR_DUEL_PORT",{"port":pid}) if pid != "" else L.t("NAR_DUEL")
		"choice":
			return L.t("NAR_CHOOSE_PORT",{"port":pid}) if pid != "" else L.t("NAR_CHOOSE")
	var summary := Quests.text(q,"summary")
	return summary

static func previous(q: Dictionary) -> Array:
	var ids: Array = []
	if q.get("after") != null: ids.append(str(q.after))
	if q.get("afterAny") is Array: ids.append_array(q.afterAny)
	var done: Array = []
	for id in ids:
		if not GameState.quests_done.has(str(id)): continue
		var old := Quests.by_id(str(id))
		if not old.is_empty():
			var name := Quests.text(old,"name")
			if name != "" and not done.has(name): done.append(name)
	return done

## 현재 열린 가지와 실제 목적지가 있는 가지, 미이식 조건만 표시. 선택하지 않은 가지는 드러내지 않는다.
static func next_lines(q: Dictionary) -> Array:
	Quests.all()
	var out: Array = []
	var current := str(q.get("id", ""))
	var links: Array = Quests.followups.get(current, [])
	# 서막 마지막 장면과 의뢰판은 같은 다음 목표를 보여 준다.
	if current == "pr_%s_4" % GameState.nation_id and GameState.quest_visible(Quests.by_id("hm_noble_1")) == "":
		links = ["hm_noble_1"]
	for id in links:
		var nq := Quests.by_id(str(id))
		if nq.is_empty(): continue
		var why: String = GameState.quest_visible(nq)
		if why not in ["","Q_NEED_PORT","Q_NEED_CLUE","Q_UNPORTED_KIND","Q_UNPORTED_SYS"]: continue
		var name := Quests.text(nq,"name")
		if name == "": continue
		var target := port(nq)
		var line := name + (" · " + target if target != "" else "")
		if why == "Q_NEED_PORT" and target != "":
			line += "\n" + L.t("NAR_GO_PORT",{"port":target})
		elif why != "":
			line += "\n" + L.t(why)
		else:
			var task := goal(nq)
			if task != "": line += "\n" + task
		out.append(line)
	return out
