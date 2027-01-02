# Isolated, opt-in original SFX audition. Observes existing presentation events;
# never changes battle rules, card state, hit timing, or simulation results.
extends Node

const Cards = preload("res://scripts/cards.gd")
const CLIPS := {
	"metal_hit": preload("res://assets/audio/sfx_preview/metal_hit.ogg"),
	"ranged_hit": preload("res://assets/audio/sfx_preview/ranged_hit.ogg"),
	"charge_hit": preload("res://assets/audio/sfx_preview/charge_hit.ogg"),
	"bless": preload("res://assets/audio/sfx_preview/bless.ogg"),
	"order": preload("res://assets/audio/sfx_preview/order.ogg"),
	"fire": preload("res://assets/audio/sfx_preview/fire.ogg"),
	"cleanse": preload("res://assets/audio/sfx_preview/cleanse.ogg"),
	"revive": preload("res://assets/audio/sfx_preview/revive.ogg"),
	"mist": preload("res://assets/audio/sfx_preview/mist.ogg"),
	"heal": preload("res://assets/audio/sfx_preview/heal.ogg"),
}
const MIN_GAP_MSEC := 360
const SPECIAL_GAP_MSEC := 650
const HEAL_GAP_MSEC := 1500

var enabled := false
var player: AudioStreamPlayer
var current_priority := 0
var last_play_msec := -MIN_GAP_MSEC
var last_special_msec := -SPECIAL_GAP_MSEC
var last_heal_msec := -HEAL_GAP_MSEC
var last_side := -1

func _ready() -> void:
	player = AudioStreamPlayer.new()
	player.name = "SingleSfxPlayer"
	player.volume_db = -7.0
	player.max_polyphony = 1
	add_child(player)

func set_enabled(value: bool) -> void:
	enabled = value
	if not enabled: stop_fx()

func stop_fx() -> void:
	player.stop()
	current_priority = 0

func reset_battle() -> void:
	stop_fx()
	last_play_msec = -MIN_GAP_MSEC
	last_special_msec = -SPECIAL_GAP_MSEC
	last_heal_msec = -HEAL_GAP_MSEC
	last_side = -1

func _candidate(e: Dictionary) -> Dictionary:
	var card := str(e.get("card", ""))
	var kind := str(e.get("kind", ""))
	var side := int(e.get("side", -1))
	if side not in [0, 1] or not Cards.CARDS.has(card): return {}
	# Only successful spell events. In particular bless is the existing shield
	# effect, not a new block event. Revive also occurs through necromancer.
	if kind == "spell" and card in ["bless","order","fire","cleanse","revive","mist"]:
		return {"key": card, "priority": 3, "side": side}
	if kind == "revive":
		return {"key": "revive", "priority": 3, "side": side}
	if kind == "heal":
		return {"key": "heal", "priority": 1, "side": side}
	if kind != "hit": return {}
	var role := str(Cards.CARDS[card][3])
	var key := "charge_hit" if role == "charge" else ("ranged_hit" if role == "ranged" else "metal_hit")
	return {"key": key, "priority": 2, "side": side}

func offer(events: Array, first: int) -> void:
	# The existing main event cursor is consumed regardless of mute. No queue,
	# catch-up sound, or repeated per-soldier narration.
	if not enabled: return
	var now := Time.get_ticks_msec()
	var best: Dictionary = {}
	for i in range(first, events.size()):
		var c := _candidate(events[i])
		if c.is_empty(): continue
		if c.priority == 3 and now-last_special_msec < SPECIAL_GAP_MSEC: continue
		if c.key == "heal" and now-last_heal_msec < HEAL_GAP_MSEC: continue
		# A successful special can replace a short impact tail, never overlap
		# it. Normal impacts do not interrupt anything or bypass throttling.
		if player.playing and not (c.priority == 3 and current_priority < 3): continue
		if c.priority < 3 and now-last_play_msec < MIN_GAP_MSEC: continue
		if best.is_empty() or int(c.priority) > int(best.priority) or (c.priority == best.priority and c.side != last_side and best.side == last_side):
			best = c
	if best.is_empty(): return
	if player.playing: player.stop()
	player.stream = CLIPS[best.key]
	player.play()
	current_priority = int(best.priority)
	last_play_msec = now
	last_side = int(best.side)
	if current_priority == 3: last_special_msec = now
	if best.key == "heal": last_heal_msec = now
