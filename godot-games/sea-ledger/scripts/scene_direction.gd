extends RefCounted
## Authored narrative pages drive shot changes, not new narrative or gameplay state.
## One art request per unique path in a moving 2-page horizon; never block a frame on a pending resource.
const SHOTS := {
 "eve": ["", "amb_port"], "fire": ["storm", "amb_fire"], "wreck": ["sad", "amb_storm"],
 "seize": ["sad", "amb_port"], "dawn": ["home", "amb_sea"], "farewell": ["home", "amb_port"],
 "storm": ["storm", "amb_storm"], "port": ["", "amb_port"]
}
const MOODS := {"fire": ["storm", "amb_fire"], "storm": ["storm", "amb_storm"], "horror": ["sad", ""],
 "sad": ["sad", ""], "grief": ["sad", ""], "dread": ["sad", ""], "tense": ["storm", "amb_storm"],
 "night": ["", ""], "dusk": ["", ""], "dawn": ["home", ""]}
# Cut duration is deliberately different from camera duration; dialogue begins only after reveal.
const CUT := {"eve": [0.23, 0.48], "fire": [0.22, 0.38], "wreck": [0.30, 0.62],
 "seize": [0.26, 0.48], "dawn": [0.30, 0.62], "farewell": [0.30, 0.62], "storm": [0.22, 0.40]}
const SHOT_FX := {"eve": ["gull", -12.0], "wreck": ["splash", -13.0], "dawn": ["sail", -9.0], "farewell": ["gull", -12.0]}
var shot := ""
var art := ""
var _requested := {}
var _cached := {}

static func cue(kind: String, mood: String, base: Array) -> Array:
 var selected: Array = (MOODS.get(mood, SHOTS.get(kind, ["", ""])) if kind in ["", "port"] else SHOTS.get(kind, MOODS.get(mood, ["", ""])))
 # Explicit stage wins; a missing channel inherits the real port/sea router.
 return [selected[0] if selected[0] != "" else base[0], selected[1] if selected[1] != "" else base[1]]

static func timing(kind: String, reduced: bool) -> Array:
 return [0.12, 0.20] if reduced else CUT.get(kind, [0.28, 0.52])

func prefetch(pages: Array, at: int) -> void:
 var wanted: Array = []
 for i in range(at, mini(pages.size(), at + 2)):
  var p := str(pages[i].get("art", ""))
  if p != "": wanted.append(p)
 for old in _requested.keys():
  if old in wanted: continue
  var state := ResourceLoader.load_threaded_get_status(old)
  if state != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
   if state == ResourceLoader.THREAD_LOAD_LOADED: ResourceLoader.load_threaded_get(old)
   _requested.erase(old)
 for old in _cached.keys():
  if old not in wanted and old != art: _cached.erase(old)
 for i in range(at, mini(pages.size(), at + 2)):
  var path := str(pages[i].get("art", ""))
  if path == "" or _requested.has(path) or _cached.has(path) or not ResourceLoader.exists(path): continue
  if ResourceLoader.load_threaded_request(path, "Texture2D", false) == OK: _requested[path] = true

func ready(path: String) -> bool:
 if path == "" or _cached.has(path) or not ResourceLoader.exists(path): return true
 if not _requested.has(path):
  if ResourceLoader.load_threaded_request(path, "Texture2D", false) == OK: _requested[path] = true
  else: return true
 return ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS

func texture(path: String) -> Texture2D:
 if _cached.has(path): return _cached[path] as Texture2D
 if path == "" or not _requested.has(path): return null
 if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED:
  var tex := ResourceLoader.load_threaded_get(path) as Texture2D
  _requested.erase(path)
  if tex: _cached[path] = tex
  return tex
 return null

func plan(p: Dictionary, spec: Dictionary, first: bool) -> Dictionary:
 var target := str(p.get("cine", spec.get("cine", "port") if first else ""))
 var pic := str(p.get("art", ""))
 return {"shot": target if target != "" else shot, "art": pic, "cut": first or (target != "" and target != shot) or pic != art}

func commit(plan_: Dictionary) -> void:
 shot = str(plan_.shot)
 art = str(plan_.art)
