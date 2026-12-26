extends "res://scripts/avatar_appearance_registry_access.gd"
## A route is an allowlist of *complete* vetted assemblies, never arbitrary mesh
## combinations. Restriction applies at source validation, options and mutations.
var _restricted := false
var _allowed: Dictionary = {}

func open_location_catalog(path: String, pinned_sha: String, ids: Array, diagnostic := false) -> bool:
	_restricted = false
	_allowed.clear()
	if not super.open_catalog(path, pinned_sha, diagnostic):
		return false
	for id: Variant in ids:
		if not id is String or not super._assembly_ok(id):
			clear()
			return false
		_allowed[id] = true
	_restricted = true
	if _allowed.is_empty():
		clear()
		return false
	return true

func _assembly_ok(id: Variant) -> bool:
	return (not _restricted or _allowed.has(id)) and super._assembly_ok(id)
