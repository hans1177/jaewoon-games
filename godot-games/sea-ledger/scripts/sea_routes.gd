class_name SeaRoutes
extends RefCounted
## Canonical SeaRoutes.luau route decoder, shared by map/voyage callers.
## Data files are generated from SeaRoutes1..6, never hand-adjusted.

const CHUNK_COUNT := 6
const UNITS := 20.0
const EARTH_RADIUS_KM := 6371.0
const DETOUR_FACTOR := 1.05
const CACHE_LIMIT := 256

# Load each immutable JSON chunk only when a lookup reaches it. Keep a bounded
# decoded cache so exploring many ports does not retain every waypoint array.
static var _chunks: Dictionary = {}
static var _decoded: Dictionary = {}
static var _cache_order: Array[String] = []


static func _valid_id(id: String) -> bool:
	return not id.is_empty() and not id.contains(">")


static func _route_key(from_id: String, to_id: String) -> String:
	return from_id + ">" + to_id if from_id < to_id else to_id + ">" + from_id


static func _chunk(index: int) -> Dictionary:
	if _chunks.has(index):
		return _chunks[index]
	var data: Dictionary = {}
	var file := FileAccess.open("res://data/sea_routes_%d.json" % index, FileAccess.READ)
	if file != null:
		var parser := JSON.new()
		if parser.parse(file.get_as_text()) == OK and parser.data is Dictionary:
			data = parser.data
	_chunks[index] = data
	return data


static func _decode_route(encoded: String) -> Variant:
	var tokens := encoded.split(",", true)
	if tokens.size() < 2 or tokens.size() % 2 != 0:
		return null
	var points: Array = []
	var lat := 0
	var lon := 0
	for i in range(0, tokens.size(), 2):
		if not tokens[i].is_valid_int() or not tokens[i + 1].is_valid_int():
			return null
		lat += int(tokens[i])
		lon += int(tokens[i + 1])
		points.append([float(lat) / UNITS, float(lon) / UNITS])
	return points


static func _lookup(key: String) -> Variant:
	if _decoded.has(key):
		return _decoded[key]
	for i in range(1, CHUNK_COUNT + 1):
		var chunk := _chunk(i)
		if not chunk.has(key):
			continue
		var encoded: Variant = chunk[key]
		if not encoded is String:
			return null
		var points: Variant = _decode_route(encoded)
		if points == null:
			return null
		if _cache_order.size() >= CACHE_LIMIT:
			_decoded.erase(_cache_order.pop_front())
		_decoded[key] = points
		_cache_order.append(key)
		return points
	return null


## A straight-line fallback is not an authored native route.
static func has_native_route(from_id: String, to_id: String) -> bool:
	if not _valid_id(from_id) or not _valid_id(to_id) or from_id == to_id:
		return false
	return _lookup(_route_key(from_id, to_id)) != null


static func _port_point(id: String, ports: Dictionary) -> Array:
	var port: Variant = ports.get(id)
	if not port is Dictionary:
		return []
	var lat: Variant = port.get("lat")
	var lon: Variant = port.get("lon")
	if not (lat is float or lat is int) or not (lon is float or lon is int):
		return []
	if not is_finite(float(lat)) or not is_finite(float(lon)):
		return []
	return [float(lat), float(lon)]


## Native waypoint convention is [latitude, longitude], NOT Vector2(lon, lat).
## For map_ui.gd's ll_to_px(lon, lat) pass point[1], point[0].
## Valid endpoints are always included, even when no native route exists.
## Unknown/invalid endpoints return []. Same port returns two identical endpoints.
## Each returned point is a fresh array, so callers cannot modify cached routes.
static func path(from_id: String, to_id: String, ports: Dictionary) -> Array:
	if not _valid_id(from_id) or not _valid_id(to_id):
		return []
	var a := _port_point(from_id, ports)
	var b := _port_point(to_id, ports)
	if a.is_empty() or b.is_empty():
		return []
	var out: Array = [a]
	if from_id != to_id:
		var points: Variant = _lookup(_route_key(from_id, to_id))
		if points != null:
			if from_id < to_id:
				for p in points:
					out.append(p.duplicate())
			else:
				for i in range(points.size() - 1, -1, -1):
					out.append(points[i].duplicate())
	out.append(b)
	return out


## Sum of great-circle distances between route points, plus the canonical 5%.
## Invalid endpoint paths and same-port paths have zero length.
static func length_km(from_id: String, to_id: String, ports: Dictionary) -> float:
	var route := path(from_id, to_id, ports)
	var total := 0.0
	for i in range(route.size() - 1):
		var a: Array = route[i]
		var b: Array = route[i + 1]
		var p1 := deg_to_rad(float(a[0]))
		var p2 := deg_to_rad(float(b[0]))
		var dp := deg_to_rad(float(b[0]) - float(a[0]))
		var dl := deg_to_rad(float(b[1]) - float(a[1]))
		var h := pow(sin(dp / 2.0), 2.0) + cos(p1) * cos(p2) * pow(sin(dl / 2.0), 2.0)
		total += 2.0 * EARTH_RADIUS_KM * asin(minf(1.0, sqrt(maxf(0.0, h))))
	return total * DETOUR_FACTOR
