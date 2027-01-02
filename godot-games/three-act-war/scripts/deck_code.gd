# Versioned offline deck sharing. No ownership grant, network, UI, or save side effects.
extends RefCounted

const Cards=preload("res://scripts/cards.gd")
const VERSION=1
const PREFIX="TA1-"
# Frozen v1 wire ID tables. Never reorder or reuse IDs; use a new version for incompatible mapping.
const CARD_IDS=["shield","spear","archer","sword","priest","standard","cavalry","royal","paladin","leon","bless","order","fire","cleanse","bones","bone_shield","zombie","bone_archer","ghoul","soul","necromancer","knight","lich","morden","revive","mist","ironwall_formation","cavalry_charge","arrow_rain","bone_prison","plague_spread","skeleton_legion","earthquake","silence"]
const LEADER_IDS=["marshal","ironwall","high_priest","immortal","arch_necro","plague"]
const PAYLOAD_SIZE=17
const CHECKSUM_SIZE=4
const CODE_LENGTH=32

# Compute the first four SHA-256 bytes to detect accidental corruption, not establish authenticity.
static func _checksum(payload:PackedByteArray)->PackedByteArray:
	var ctx:=HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(payload)
	return ctx.finish().slice(0,CHECKSUM_SIZE)

# Pack a 17-byte payload into a canonical 32-char ASCII base64url code.
static func _seal(payload:PackedByteArray)->String:
	var wire:=payload.duplicate()
	wire.append_array(_checksum(payload))
	return PREFIX+Marshalls.raw_to_base64(wire).replace("+","-").replace("/","_")

# Encode a legal ordered fifteen-card deck with its faction and compatible leader.
static func encode(deck:Array,faction:int,leader:String)->Dictionary:
	var error:=Cards.validate(deck,faction)
	if error!="":return {"ok":false,"error":"illegal_deck","detail":error}
	if not Cards.validate_leader(leader,faction):return {"ok":false,"error":"illegal_leader"}
	var leader_index:=LEADER_IDS.find(leader)
	if leader_index<0:return {"ok":false,"error":"unsupported_v1_leader"}
	var payload:=PackedByteArray([faction,leader_index])
	for id in deck:
		var index:=CARD_IDS.find(id)
		if index<0:return {"ok":false,"error":"unsupported_v1_card","detail":id}
		payload.append(index)
	return {"ok":true,"version":VERSION,"code":_seal(payload)}

# Decode a canonical share code only when every index, checksum and current deck/leader rule is valid.
# The returned deck is a proposal, not ownership; apply Collection.validate_owned_deck before play.
static func decode(code:String)->Dictionary:
	if not code.begins_with(PREFIX):return {"ok":false,"error":"unsupported_version"}
	if code.length()!=CODE_LENGTH:return {"ok":false,"error":"invalid_length"}
	var encoded:=code.substr(PREFIX.length())
	for i in range(encoded.length()):
		var cp:=encoded.unicode_at(i)
		if not (cp>=48 and cp<=57 or cp>=65 and cp<=90 or cp>=97 and cp<=122 or cp in [45,95]):return {"ok":false,"error":"invalid_char"}
	var wire:=Marshalls.base64_to_raw(encoded.replace("-","+").replace("_","/"))
	if wire.size()!=PAYLOAD_SIZE+CHECKSUM_SIZE:return {"ok":false,"error":"invalid_length"}
	var payload:=wire.slice(0,PAYLOAD_SIZE)
	if wire.slice(PAYLOAD_SIZE)!=_checksum(payload) or _seal(payload)!=code:return {"ok":false,"error":"checksum_mismatch"}
	var faction:int=payload[0]
	var leader_index:int=payload[1]
	if faction not in [Cards.HUMAN,Cards.UNDEAD]:return {"ok":false,"error":"invalid_faction"}
	if leader_index>=LEADER_IDS.size():return {"ok":false,"error":"unknown_leader"}
	var leader:String=LEADER_IDS[leader_index]
	if not Cards.validate_leader(leader,faction):return {"ok":false,"error":"illegal_leader"}
	var deck:Array=[]
	for i in range(2,PAYLOAD_SIZE):
		var index:int=payload[i]
		if index>=CARD_IDS.size():return {"ok":false,"error":"unknown_card"}
		var id:String=CARD_IDS[index]
		if not Cards.CARDS.has(id):return {"ok":false,"error":"unknown_card"}
		deck.append(id)
	var error:=Cards.validate(deck,faction)
	if error!="":return {"ok":false,"error":"illegal_deck","detail":error}
	return {"ok":true,"version":VERSION,"faction":faction,"leader":leader,"deck":deck}

