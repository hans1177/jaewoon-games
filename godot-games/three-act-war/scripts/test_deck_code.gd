# Self-running actual Godot 4.3 deck-code contract (no writes to player saves).
extends SceneTree
const C=preload("res://scripts/cards.gd")
const D=preload("res://scripts/deck_code.gd")
var checks:Dictionary={}
func check(k:String,ok:bool)->void:checks[k]=ok
# Encode a raw payload only for illegal-wire tests with valid checksum.
func payload(deck:Array,faction:int,leader_index:int)->PackedByteArray:
	var p:=PackedByteArray([faction,leader_index])
	for id in deck:p.append(D.CARD_IDS.find(id))
	return p
func shuffle_valid(d:Array,side:int,rng:RandomNumberGenerator)->Array:
	for attempt in range(50):
		var x:=d.duplicate()
		for i in range(x.size()-1,0,-1):
			var j:=rng.randi_range(0,i);var tmp=x[i];x[i]=x[j];x[j]=tmp
		if C.validate(x,side)=="":return x
	return d.duplicate()
func _initialize()->void:
	check("wire mapping exact current34/6 and unique",D.CARD_IDS.size()==34 and D.LEADER_IDS.size()==6 and D.CARD_IDS.all(func(id):return C.CARDS.has(id)) and D.LEADER_IDS.all(func(id):return C.LEADERS.has(id)) and D.CARD_IDS.size()==Dictionary(D.CARD_IDS.reduce(func(acc,id):acc[id]=true;return acc,{})).size())
	var h:=D.encode(C.HUMAN_DECK,0,"marshal");var u:=D.encode(C.UNDEAD_DECK,1,"immortal")
	check("both starter encode",h.ok and u.ok)
	check("32 chars URL-safe no padding",h.code.length()==32 and u.code.length()==32 and not h.code.contains("=") and not u.code.contains("="))
	var dh:=D.decode(h.code);var du:=D.decode(u.code)
	check("exact H roundtrip order and leader",dh.ok and dh.deck==C.HUMAN_DECK and dh.faction==0 and dh.leader=="marshal" and dh.version==1)
	check("exact U roundtrip order and leader",du.ok and du.deck==C.UNDEAD_DECK and du.faction==1 and du.leader=="immortal")
	check("canonical deterministic code",D.encode(dh.deck,dh.faction,dh.leader).code==h.code and D.encode(du.deck,du.faction,du.leader).code==u.code)
	var rng:=RandomNumberGenerator.new();rng.seed=20270103;var roundtrip:=true;var examples:Array=[]
	for i in range(6):
		var faction:int=int(C.LEADERS[D.LEADER_IDS[i]][0]);var src:Array=C.HUMAN_DECK if faction==0 else C.UNDEAD_DECK
		for j in range(4):
			var x:=shuffle_valid(src,faction,rng);var r:=D.encode(x,faction,D.LEADER_IDS[i]);var y:=D.decode(r.code)
			roundtrip=roundtrip and r.ok and y.ok and y.deck==x and y.leader==D.LEADER_IDS[i] and y.faction==faction and D.encode(y.deck,y.faction,y.leader).code==r.code
			examples.append({"faction":faction,"leader":y.leader,"code":r.code})
	check("24 seeded legal ordered decks across all six leaders",roundtrip)
	var hn:=C.HUMAN_DECK.duplicate();hn[3]="ironwall_formation";hn[9]="silence";hn[13]="earthquake";var un:=C.UNDEAD_DECK.duplicate();un[4]="bone_prison";un[13]="skeleton_legion";un[14]="plague_spread"
	var hnew:=D.encode(hn,0,"ironwall");var unew:=D.encode(un,1,"arch_necro")
	check("registered new specials roundtrip",hnew.ok and unew.ok and D.decode(hnew.code).deck==hn and D.decode(unew.code).deck==un)
	var all8:=true
	for spec in [[0,3,"ironwall_formation"],[0,14,"cavalry_charge"],[0,3,"arrow_rain"],[1,4,"bone_prison"],[1,4,"plague_spread"],[1,13,"skeleton_legion"],[0,13,"earthquake"],[0,9,"silence"]]:
		var faction:int=spec[0];var deck:Array=(C.HUMAN_DECK if faction==0 else C.UNDEAD_DECK).duplicate()
		deck[spec[1]]=spec[2]
		var encoded:=D.encode(deck,faction,"marshal" if faction==0 else "immortal")
		all8=all8 and encoded.ok and D.decode(encoded.code).deck==deck
	check("all eight new registered specials have valid exact wire codes",all8)
	check("reject unknown version",D.decode(h.code.replace("TA1-","TA2-")).error=="unsupported_version")
	check("reject leading/trailing spaces and short input",not D.decode(" "+h.code).ok and not D.decode(h.code+" ").ok and D.decode(h.code.substr(0,31)).error=="invalid_length")
	check("reject non-ascii and base64 punctuation",D.decode(h.code.substr(0,5)+"é"+h.code.substr(6)).error=="invalid_char" and D.decode(h.code.substr(0,5)+"+"+h.code.substr(6)).error=="invalid_char")
	var altered:String=h.code.substr(0,9)+("A" if h.code[9]!="A" else "B")+h.code.substr(10)
	check("single-character corruption checksum caught",D.decode(altered).error=="checksum_mismatch")
	var raw:=payload(C.HUMAN_DECK,0,0);raw[0]=2
	check("checksummed invalid faction rejected",D.decode(D._seal(raw)).error=="invalid_faction")
	raw=payload(C.HUMAN_DECK,0,0);raw[1]=255
	check("checksummed unknown leader rejected",D.decode(D._seal(raw)).error=="unknown_leader")
	raw=payload(C.HUMAN_DECK,0,3)
	check("checksummed wrong faction leader rejected",D.decode(D._seal(raw)).error=="illegal_leader" and not D.encode(C.HUMAN_DECK,0,"immortal").ok)
	raw=payload(C.HUMAN_DECK,0,0);raw[3]=255
	check("checksummed unknown card rejected",D.decode(D._seal(raw)).error=="unknown_card")
	var bad:Array=C.HUMAN_DECK.duplicate();bad[0]="bones"
	check("mixed faction rejected encode and wire",not D.encode(bad,0,"marshal").ok and D.decode(D._seal(payload(bad,0,0))).error=="illegal_deck")
	bad=C.HUMAN_DECK.duplicate();bad[0]="royal"
	check("one-copy rarity enforced",not D.encode(bad,0,"marshal").ok and not D.decode(D._seal(payload(bad,0,0))).ok)
	bad=C.HUMAN_DECK.duplicate();bad[1]="shield"
	check("two-copy rarity enforced",not D.encode(bad,0,"marshal").ok and not D.decode(D._seal(payload(bad,0,0))).ok)
	bad=["royal","paladin","leon","order","cavalry_charge","cavalry","cavalry","order","cavalry_charge","bless","priest","standard","bless","fire","earthquake"]
	check("91 cost rejected",not D.encode(bad,0,"marshal").ok and not D.decode(D._seal(payload(bad,0,0))).ok)
	bad=["shield","bless","fire","cleanse","earthquake","shield","priest","standard","cavalry","bless","royal","paladin","leon","fire","order"]
	check("act minimum two units enforced",not D.decode(D._seal(payload(bad,0,0))).ok)
	bad=["shield","spear","bless","fire","cleanse","shield","priest","standard","fire","cleanse","royal","paladin","leon","earthquake","silence"]
	check("neutral max five enforced",not D.decode(D._seal(payload(bad,0,0))).ok)
	check("wrong deck length/type/unknown leader rejected",not D.encode([],0,"marshal").ok and not D.encode([42],0,"marshal").ok and not D.encode(C.HUMAN_DECK,0,"none").ok)
	var fail:Array=[]
	for k in checks:
		if not checks[k]:fail.append(k)
	var proof={"pass":fail.is_empty(),"checks":checks,"failures":fail,"examples":examples,"default_codes":{"human":h.code,"undead":u.code},"format":"TA1- + 28 ASCII base64url chars; checksum not authentication"}
	print(JSON.stringify(proof))
	if DirAccess.dir_exists_absolute("res://output"):
		var f:=FileAccess.open("res://output/deck_code_receipt.json",FileAccess.WRITE)
		if f!=null:f.store_string(JSON.stringify(proof,"  "));f.close()
	quit(0 if fail.is_empty() else 1)

