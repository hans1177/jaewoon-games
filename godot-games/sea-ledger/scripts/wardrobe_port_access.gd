extends RefCounted
## Logical appearance-service facility IDs shared by menus and future building
## entrances. A HOLD blueprint, parcel, visual mesh or port level is NOT a
## reviewed menu facility. Building/interior placement remains a separate task.
const FACILITIES := {"tailor": "wardrobe_tailor", "barber": "wardrobe_barber", "cobbler": "wardrobe_cobbler"}
const PORT_ERA_PATH := "res://data/port_eras_1517.json"
const READY_MENU := "reviewed_menu_facility"

static func open_at_1517(port_id: String) -> bool:
	if not FileAccess.file_exists(PORT_ERA_PATH): return false
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PORT_ERA_PATH))
	if not data is Dictionary or data.get("schemaVersion") != 1 or data.get("referenceYear") != 1517: return false
	var ports: Variant = data.get("ports")
	if not ports is Dictionary or not ports.has(port_id): return false
	var row: Variant = ports[port_id]
	return row is Dictionary and row.get("openAt1517") == true

## Caller provides vetted menu-service records. Basic offerings can be drawn
## only from starter assemblies; developed offerings require a real level
## threshold in the existing five-stage harbor system and an explicit facility.
## Historical style metadata is not a nationality filter.
static func valid_record(route: String, record: Variant, known_ids: Dictionary, starter: Array) -> bool:
	if not FACILITIES.has(route) or not record is Dictionary: return false
	if record.get("facility_id") != FACILITIES[route] or record.get("facility_state") != READY_MENU: return false
	var minimum: Variant = record.get("min_harbor_level")
	if not minimum is int or minimum < 2 or minimum > 5: return false
	# Mandatory explicit arrays, not inferred from generic building roles.
	var basic: Variant = record.get("basic_ids")
	var developed: Variant = record.get("developed_ids")
	if not basic is Array or not developed is Array or (basic.is_empty() and developed.is_empty()): return false
	for id: Variant in basic:
		if not id is String or not known_ids.has(id) or not id in starter: return false
	for id: Variant in developed:
		if not id is String or not known_ids.has(id): return false
	return true

static func available_ids(record: Dictionary, port_id: String, state: Dictionary) -> Array:
	if state.get("known_port") != true or state.get("current_port", "") != port_id: return []
	var level: Variant = state.get("harbor_level")
	if not level is int or level < 1 or level > 5: return []
	if not open_at_1517(port_id): return []
	var result: Array = []
	if state.get("starter_port", "") == port_id:
		result.append_array(record.basic_ids)
	if level >= record.min_harbor_level:
		for id: Variant in record.developed_ids:
			if not result.has(id): result.append(id)
	return result

# Exposed for future building entrances; no physical building is created here.
static func facility_id(route: String) -> String:
	return String(FACILITIES.get(route, ""))
