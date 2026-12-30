extends RefCounted
class_name ResidentAttirePalette
## Original shared visual palette; data only. Does not select meshes, hair, dress,
## skin tone, body coverage or spawn residents. No new game rules.

var _data: Dictionary = {}

func load_palette(path: String = "res://data/nation_attire_palette.json") -> bool:
	_data.clear()
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var decoded: Variant = JSON.parse_string(f.get_as_text())
	if not decoded is Dictionary:
		return false
	if not decoded.get("palette") is Dictionary or not decoded.get("aliases") is Dictionary or not decoded.get("eliteJobs") is Array or not decoded.get("merchantJobs") is Array:
		return false
	_data = decoded
	return true

func class_for(profession: String) -> String:
	var p := profession.to_lower()
	if p in _data.get("eliteJobs", []) or p.contains("royal") or p.contains("official"):
		return "elite"
	if p in _data.get("merchantJobs", []) or p.contains("merchant"):
		return "merchant"
	return "commoner"

## Stable original visual color indices using non-negative integer hash.
## Returns empty for unknown country, invalid data or nonfinite hash.
func pick(country: String, profession: String, female: bool, seed_hash: float) -> Dictionary:
	if _data.is_empty() or not is_finite(seed_hash) or absf(seed_hash) > 9007199254740991.0:
		return {}
	var alias := String(_data.aliases.get(country, country))
	var nations: Dictionary = _data.palette
	var nat: Variant = nations.get(alias)
	if not nat is Dictionary:
		return {}
	var cls: Variant = nat.get(class_for(profession))
	if not cls is Dictionary:
		return {}
	var row: Variant = cls.get("f" if female else "m")
	if not row is Dictionary:
		return {}
	var outer: Variant = row.get("outer")
	var lower: Variant = row.get("lower")
	var hats: Variant = row.get("hatColors")
	if not outer is Array or not lower is Array or not hats is Array or outer.is_empty() or lower.is_empty() or hats.is_empty():
		return {}
	var h := absi(int(floor(seed_hash)))
	return {"outer":outer[floori(float(h)/7.0)%outer.size()], "lower":lower[floori(float(h)/11.0)%lower.size()], "hat":row.get("hat","none"), "hatColor":hats[floori(float(h)/17.0)%hats.size()]}
