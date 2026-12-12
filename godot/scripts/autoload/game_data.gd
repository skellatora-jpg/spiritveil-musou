extends Node
## Loads the game data exported from the prototype (tools/export_data.mjs) and sets up controls.

var characters: Dictionary = {}
var movesets: Dictionary = {}
var enemy_moves: Dictionary = {}
var troops: Dictionary = {}
var officers: Dictionary = {}
var factions: Dictionary = {}
var bosses: Dictionary = {}
var voices: Dictionary = {}
var moods: Dictionary = {}
var biomes: Dictionary = {}
var missions: Array = []

## Which Meshy model each character / troop uses. Troops without their own model borrow the
## footman and get a material tint until their Meshy models exist.
const MODEL_FOR := {
	"kaede": "kaede", "rovan": "rovan", "gwynir": "gwynir", "rhyza": "rhyza",
	"elias": "elias", "brom": "brom",
}

var settings := {"shake": 1.0, "dmg_numbers": true, "quality": "high", "music_volume": 0.8, "voice_volume": 1.0}

func _ready() -> void:
	_load_all()
	_setup_input()

func _json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Missing data file " + path)
		return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}

func _load_all() -> void:
	var c := _json("res://data/characters.json")
	characters = c.get("CHARACTERS", {})
	# small painted head-and-shoulders portraits for the HUD and dialogue boxes
	for fid in characters:
		var fp := "assets/art/face_%s.jpg" % fid
		characters[fid]["face"] = fp if ResourceLoader.exists("res://" + fp) else characters[fid].get("portrait")
	var m := _json("res://data/movesets.json")
	movesets = m.get("MOVESETS", {})
	enemy_moves = m.get("ENEMY_MOVES", {})
	var e := _json("res://data/enemies.json")
	troops = e.get("TROOPS", {})
	officers = e.get("OFFICERS", {})
	factions = e.get("FACTIONS", {})
	bosses = _json("res://data/bosses.json").get("BOSSES", {})
	var v := _json("res://data/voices.json")
	voices = v.get("VOICES", {})
	moods = v.get("MOODS", {})
	biomes = _json("res://data/biomes.json").get("BIOMES", {})
	missions = _json("res://data/missions.json").get("MISSIONS", [])
	var camp := _json("res://data/campaign.json")
	missions.append_array(camp.get("MISSIONS", []))
	volumes = camp.get("VOLUMES", [])
	if FileAccess.file_exists("res://data/story.json"):
		scenes = _json("res://data/story.json").get("SCENES", {})
	# The campaign order lives in one list so missions can be slotted in between the old ones.
	var order: Array = camp.get("ORDER", [])
	var flat := []
	for vol in order:
		flat.append_array(vol)
	for mm in missions:
		var md: Dictionary = mm
		var i := flat.find(md.id)
		if i >= 0:
			md["num"] = i + 1
			md["unlocks"] = [flat[i + 1]] if i + 1 < flat.size() else []
			for vi in order.size():
				if md.id in order[vi]:
					md["vol"] = vi + 1
		if scenes.has(md.id + "_in"):
			md["intro"] = md.id + "_in"
		if scenes.has(md.id + "_out"):
			md["outro"] = md.id + "_out"
	missions.sort_custom(func(a, b): return int(a.get("num", 0)) < int(b.get("num", 0)))
	for cid in characters:
		_build_heavy(characters[cid])

## Right-click string. Three slow, hard hits built from the hero's own light moves, so reach and
## element stay in character: a wide sweep, a driving blow, then a slam that lifts the crowd.
func _build_heavy(c: Dictionary) -> void:
	var ms: Dictionary = c.get("moves", {})
	var normal: Array = ms.get("normal", [])
	if normal.is_empty() or ms.has("heavy"):
		return
	var sweep_fx := "slash"
	for m in normal:
		if str(m.get("fx", "slash")) != "slash":
			sweep_fx = str(m.fx)
			break
	var burst_fx := str(normal[normal.size() - 1].get("fx", "quake"))
	var out := []
	for i in 3:
		var h: Dictionary = (normal[mini(i, normal.size() - 1)] as Dictionary).duplicate(true)
		var ranged := h.has("proj")
		h["dmg"] = float(h.get("dmg", 1.0)) * [1.9, 2.3, 3.0][i]
		h["dur"] = maxf(float(h.get("dur", 0.35)) * 1.6, [0.52, 0.58, 0.78][i])
		h["s0"] = [0.36, 0.38, 0.42][i]
		h["s1"] = [0.56, 0.58, 0.6][i]
		h["knock"] = float(h.get("knock", 3)) + [3.0, 5.0, 8.0][i]
		h["super"] = 1
		h["sfx"] = "heavy" if i < 2 else "boom"
		h["musouGain"] = 2.2
		h["heavy"] = i + 1
		h.erase("hits")
		if ranged:
			h["proj"]["count"] = [3, 5, 1][i]
			h["proj"]["spread"] = [0.16, 0.2, 0.0][i]
		elif i == 0:
			h["range"] = float(h.get("range", 3.0)) + 0.7
			h["arc"] = maxf(float(h.get("arc", 2.2)), 3.0)
			h["fx"] = sweep_fx
		elif i == 1:
			h["range"] = float(h.get("range", 3.0)) + 1.0
			h["arc"] = 1.4
			h["lunge"] = 2.2
			h["fx"] = sweep_fx
		if i == 2:
			h.erase("proj")
			h.erase("line")
			h["range"] = 4.6
			h["arc"] = 6.3
			h["aoe"] = 4.6
			h["launch"] = 7
			h["lunge"] = 0.6
			h["fx"] = burst_fx if burst_fx != "slash" else "quake"
		out.append(h)
	ms["heavy"] = out

var scenes: Dictionary = {}
var volumes: Array = []

## A scene can be written inline as a list of commands or named and kept in story.json.
func scene(ref) -> Array:
	if ref is Array:
		return ref
	return scenes.get(str(ref), [])

func mission(id: String) -> Dictionary:
	for m in missions:
		if m.get("id") == id:
			return m
	return {}

func hostile(fa: String, fb: String) -> bool:
	if fa == fb:
		return false
	var f: Dictionary = factions.get(fa, {})
	return fb in f.get("hostile", [])

func color(hex, fallback := Color.WHITE) -> Color:
	if hex is String and hex.begins_with("#"):
		return Color.html(hex)
	return fallback

# ---------------------------------------------------------------- controls
func _key(action: String, keys: Array, mouse := -1, pad := -1, axis := -1, axis_dir := 0.0) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.2)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)
	if mouse >= 0:
		var mb := InputEventMouseButton.new()
		mb.button_index = mouse
		InputMap.action_add_event(action, mb)
	if pad >= 0:
		var jb := InputEventJoypadButton.new()
		jb.button_index = pad
		InputMap.action_add_event(action, jb)
	if axis >= 0:
		var ja := InputEventJoypadMotion.new()
		ja.axis = axis
		ja.axis_value = axis_dir
		InputMap.action_add_event(action, ja)

func _setup_input() -> void:
	_key("move_forward", [KEY_W], -1, -1, JOY_AXIS_LEFT_Y, -1.0)
	_key("move_back", [KEY_S], -1, -1, JOY_AXIS_LEFT_Y, 1.0)
	_key("move_left", [KEY_A], -1, -1, JOY_AXIS_LEFT_X, -1.0)
	_key("move_right", [KEY_D], -1, -1, JOY_AXIS_LEFT_X, 1.0)
	_key("cam_left", [KEY_LEFT], -1, -1, JOY_AXIS_RIGHT_X, -1.0)
	_key("cam_right", [KEY_RIGHT], -1, -1, JOY_AXIS_RIGHT_X, 1.0)
	_key("attack", [KEY_J], MOUSE_BUTTON_LEFT, JOY_BUTTON_X)
	_key("heavy", [KEY_K], MOUSE_BUTTON_RIGHT, JOY_BUTTON_Y)
	_key("dodge", [KEY_SPACE], -1, JOY_BUTTON_A)
	_key("guard", [KEY_SHIFT], -1, JOY_BUTTON_LEFT_SHOULDER)
	_key("musou", [KEY_L], MOUSE_BUTTON_MIDDLE, JOY_BUTTON_B)
	_key("art", [KEY_E], -1, JOY_BUTTON_RIGHT_SHOULDER)
	_key("lock", [KEY_TAB], -1, JOY_BUTTON_RIGHT_STICK)
	_key("pause", [KEY_ESCAPE], -1, JOY_BUTTON_START)
	_key("advance", [KEY_ENTER], -1, JOY_BUTTON_A)
