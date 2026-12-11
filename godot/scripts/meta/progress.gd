class_name Progress
extends RefCounted
## Everything that carries over between battles: cleared missions, shards, relics, hero levels,
## and the current Veilstorm run. Lives in user://save.cfg.

const SAVE := "user://save.cfg"
const MAX_EQUIP := 3
const MAX_LEVEL := 10
const RUN_STAGES := 4

static var _cf: ConfigFile
static var _data: Dictionary = {}

static func _load() -> void:
	if _cf != null:
		return
	_cf = ConfigFile.new()
	_cf.load(SAVE)
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/relics.json"))
	_data = d

static func _save() -> void:
	_cf.save(SAVE)

static func get_v(key: String, def):
	_load()
	return _cf.get_value("progress", key, def)

static func set_v(key: String, v) -> void:
	_load()
	_cf.set_value("progress", key, v)
	_save()

# ---------------------------------------------------------------- data
static func relics() -> Array:
	_load()
	return _data.get("relics", [])

static func boons() -> Array:
	_load()
	return _data.get("boons", [])

static func relic(id: String) -> Dictionary:
	for r in relics():
		if r.id == id:
			return r
	for b in boons():
		if b.id == id:
			return b
	return {}

# ---------------------------------------------------------------- shards and relics
static func shards() -> int:
	return int(get_v("shards", 0))

static func add_shards(n: int) -> void:
	set_v("shards", shards() + n)

static func owned() -> Array:
	return get_v("relics", [])

static func equipped() -> Array:
	return get_v("equipped", [])

static func give_relic(id: String) -> void:
	var o := owned()
	if not id in o:
		o.append(id)
		set_v("relics", o)
		# first few relics go straight into empty slots so people notice them
		var e := equipped()
		if e.size() < MAX_EQUIP:
			e.append(id)
			set_v("equipped", e)

static func toggle_equip(id: String) -> bool:
	var e := equipped()
	if id in e:
		e.erase(id)
	elif e.size() < MAX_EQUIP and id in owned():
		e.append(id)
	else:
		return false
	set_v("equipped", e)
	return true

## A relic you don't have yet, weighted toward the common ones. Empty when you own them all.
static func roll_relic(min_rarity := 1) -> String:
	var pool := []
	for r in relics():
		if r.id in owned() or int(r.rarity) < min_rarity:
			continue
		for i in (4 - int(r.rarity)):
			pool.append(r.id)
	if pool.is_empty():
		for r in relics():
			if not r.id in owned():
				pool.append(r.id)
	return "" if pool.is_empty() else pool[randi() % pool.size()]

# ---------------------------------------------------------------- hero levels
static func level(hero: String) -> int:
	return int(get_v("lv_" + hero, 1))

static func level_cost(hero: String) -> int:
	var l := level(hero)
	return 30 + (l - 1) * 25

static func level_up(hero: String) -> bool:
	var l := level(hero)
	var c := level_cost(hero)
	if l >= MAX_LEVEL or shards() < c:
		return false
	set_v("shards", shards() - c)
	set_v("lv_" + hero, l + 1)
	return true

# ---------------------------------------------------------------- bonuses
## Adds up every effect from equipped relics, run boons and the hero's level.
static func bonuses(hero: String, extra: Array = []) -> Dictionary:
	var fx := {}
	var ids: Array = equipped().duplicate()
	ids.append_array(extra)
	for id in ids:
		var r := relic(id)
		for k in r.get("fx", {}):
			fx[k] = float(fx.get(k, 0.0)) + float(r.fx[k])
	var l := level(hero) - 1
	if l > 0:
		fx["hp_mul"] = float(fx.get("hp_mul", 0.0)) + l * 0.05
		fx["atk_mul"] = float(fx.get("atk_mul", 0.0)) + l * 0.04
		fx["def_mul"] = float(fx.get("def_mul", 0.0)) + l * 0.03
	return fx

# ---------------------------------------------------------------- cleared missions
static func cleared() -> Array:
	return get_v("cleared", [])

static func mark_cleared(id: String) -> void:
	var c := cleared()
	if not id in c:
		c.append(id)
		set_v("cleared", c)

# ---------------------------------------------------------------- Veilstorm run
static func run() -> Dictionary:
	return get_v("run", {})

static func set_run(r: Dictionary) -> void:
	set_v("run", r)

static func new_run(hero: String) -> Dictionary:
	var pool := []
	for m in GameData.missions:
		if m.id in cleared() or m.id == "m1":
			pool.append(m.id)
	pool.shuffle()
	var stages := []
	for i in RUN_STAGES:
		stages.append(pool[i % pool.size()])
	var r := {"hero": hero, "stage": 0, "stages": stages, "boons": [], "shards": 0, "offer": []}
	set_run(r)
	return r

static func offer_boons(r: Dictionary) -> Array:
	var pool := boons().duplicate()
	pool.shuffle()
	var o := []
	for b in pool:
		if o.size() >= 3:
			break
		o.append(b.id)
	r["offer"] = o
	set_run(r)
	return o
