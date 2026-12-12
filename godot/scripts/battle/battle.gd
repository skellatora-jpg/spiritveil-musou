class_name Battle
extends Node3D
## The live battlefield. Port of src/game/battle.js: units, player control, squads, bases,
## front lines, scripted mission events, camera, and win/lose.

signal finished(victory: bool)
signal leave(play_again: bool)

const MAX_SOLDIERS := 170       # cap without the baked crowd
const MAX_CROWD := 1500          # cap when troops draw through Crowd
const CELL := 6.0
const FAR_DIST := 75.0
const CROWD_FAR := 130.0

var mission: Dictionary
var char_id := "kaede"
var cdef: Dictionary
var world: BattleWorld
var fx: FX
var hud: HUD
var mission_script: MissionScript
var setpieces: SetPieces
var cam: Camera3D
var cam_yaw := PI
var cam_pos := Vector3.ZERO
var cam_dist := 8.5
var cam_h := 4.2
var shake_a := 0.0
var player: Unit
var units: Array = []
var grid := {}
var tags := {}
var projs: Array = []
var zones: Array = []
var pickups: Array = []
var objectives: Array = []
var tokens := 0
var hitstop := 0.0
var hitstop_scale := 0.08
var flags := {}
var crowd: Crowd
var time := 0.0
var combo_n := 0
var combo_t := 0.0
var active_boss: Unit = null
var enemy_dmg_mul := 1.0
var enemy_hp_mul := 1.0
var over := false
var won := false
var story_mode := false
var _calm_t := 0.0
var skip_intro := false
var paused := false

func next_mission() -> String:
	var ul: Array = mission.get("unlocks", [])
	return str(ul[0]) if ul.size() > 0 else ""
var autoplay := false
var crowd_variants := {}
var photo := ""
var photo_who := "Orphion"
var stats := {"kos": 0, "max_combo": 0, "officers": 0, "bases": 0, "civ_lost": 0, "dmg_taken": 0.0, "time": 0.0, "shards": 0.0, "relics": []}
var run_boons: Array = []
var cine := false            # a scripted scene is running: gameplay holds still
var cine_cam := {}
var _end_pending := false
var _bonus_cache := {}
var _scheduled: Array = []
var _sfx: SFX
var _footman_pool: Array = []

func setup(m: Dictionary, hero: String, boons: Array = []) -> void:
	run_boons = boons
	mission = m
	char_id = hero
	cdef = GameData.characters.get(hero, {})

func _ready() -> void:
	world = BattleWorld.new()
	add_child(world)
	world.build(mission)
	fx = FX.new()
	add_child(fx)
	crowd = Crowd.new()
	add_child(crowd)
	crowd.setup(self)
	for k in ["footman_bow", "footman_sack", "havenfoot", "havenfoot_bow", "revenant", "revenant_bow", "bloomwight", "bloomwight_bow", "villager"]:
		var c := Crowd.new()
		add_child(c)
		c.setup(self, k)
		crowd_variants[k] = c
	_sfx = SFX.new()
	add_child(_sfx)
	cam = Camera3D.new()
	cam.fov = 58.0
	cam.near = 0.15
	cam.far = 900.0
	add_child(cam)
	cam.make_current()
	hud = HUD.new(self)
	add_child(hud)
	_spawn_player()
	for b in world.bases:
		b["spawn_t"] = 2.0 + randf() * 4.0
		if b.owner != "neutral":
			_spawn_keeper(b)
	setpieces = SetPieces.new(self)
	mission_script = MissionScript.new(self, mission.get("script", []))
	Music.state = ""
	Music.theme = mission.get("music", "common")
	Music.duck(0.0)
	# with an opening scene, the scene picks the music; without one, go straight to the field theme
	if photo != "" or skip_intro or GameData.scene(mission.get("intro", [])).is_empty():
		Music.set_state("explore")
	hud.set_hero(cdef)
	if mission.has("start_title"):
		hud.banner(mission.title, "")
	_spawn_commanders()
	if photo == "" and not skip_intro and not GameData.scene(mission.get("intro", [])).is_empty():
		_intro.call_deferred()

func _intro() -> void:
	await play_scene(GameData.scene(mission.intro))
	hud.banner(mission.get("title", ""), mission.get("chapter", ""), 3.0)

## Runs a cutscene over the battlefield and returns its done signal.
func play_scene(cmds: Array) -> Signal:
	var cs := Cutscene.new()
	cs.B = self
	cs.auto = autoplay and not OS.get_cmdline_user_args().has("--scene-auto")
	cs.auto_text = 1.2 if (GameData.settings.get("auto_text", false) or OS.get_cmdline_user_args().has("--scene-auto")) else 0.0
	add_child(cs)
	hud.visible = false
	cs.done.connect(func(): hud.visible = true)
	cs.play(cmds)
	return cs.done

func cine_walk(u: Unit, p: Vector2, style := "walk") -> void:
	u.data["cine_to"] = p
	u.data["cine_style"] = style

func _cine_update(dt: float) -> void:
	for u in units:
		if u.dead or not u.data.has("cine_to"):
			continue
		var to: Vector2 = u.data.cine_to
		var d = to - u.pos
		if d.length() < 0.4:
			u.data.erase("cine_to")
			u.model.play("idle")
			continue
		u.face = atan2(d.x, d.y)
		var style: String = u.data.get("cine_style", "walk")
		var spd: float = {"walk": 3.2, "walk_calm": 2.6, "walk_formal": 2.2, "jog": 4.5, "run": 7.5, "sprint": 8.5, "sneak": 1.8, "carry": 2.2, "shamble": 1.6}.get(style, 3.2)
		u.pos += d.normalized() * minf(d.length(), spd * dt)
		u.y = world.height_at(u.pos.x, u.pos.y)
		u.model.play("ual/" + style if u.model.has_method("has_clip") and u.model.has_clip("ual/" + style) else ("run" if style in ["run", "sprint", "jog"] else "walk"))
	for u in units:
		if not u.dead:
			u.position = Vector3(u.pos.x, u.y, u.pos.y)
			u.rotation.y = u.face
	if not cine_cam.is_empty():
		cine_cam.t += dt
		var k := clampf(cine_cam.t / maxf(0.01, cine_cam.dur), 0.0, 1.0)
		k = k * k * (3.0 - 2.0 * k)
		var p: Vector3 = (cine_cam.pos as Vector3).lerp(cine_cam.to, k)
		var l: Vector3 = (cine_cam.look as Vector3).lerp(cine_cam.lookTo, k)
		cam.global_position = p
		if p.distance_to(l) > 0.01:
			cam.look_at(l, Vector3.UP)
		world.follow(p)

# ---------------------------------------------------------------- spawning
func _hero_stats(c: Dictionary) -> Dictionary:
	return c.get("stats", {"hp": 1000, "atk": 60, "def": 20, "spd": 8, "musou": 100})

## Relics, run boons and hero level for whoever you're playing as.
func bonus_for(cid: String) -> Dictionary:
	if not _bonus_cache.has(cid):
		_bonus_cache[cid] = Progress.bonuses(cid, run_boons)
	return _bonus_cache[cid]

func pbonus(key: String) -> float:
	return float(bonus_for(char_id).get(key, 0.0)) if player else 0.0

func _player_stats(cid: String) -> Dictionary:
	var st: Dictionary = _hero_stats(GameData.characters.get(cid, {})).duplicate()
	var b := bonus_for(cid)
	st.hp = round(float(st.hp) * (1.0 + float(b.get("hp_mul", 0.0))))
	st.atk = float(st.atk) * (1.0 + float(b.get("atk_mul", 0.0)))
	st.def = float(st.def) * (1.0 + float(b.get("def_mul", 0.0)))
	st.spd = float(st.spd) * (1.0 + float(b.get("spd_mul", 0.0)))
	return st

func _apply_extras(u: Unit, cid: String) -> void:
	var b := bonus_for(cid)
	u.data["crit"] = float(u.data.get("crit", 0.05)) + float(b.get("crit_add", 0.0))
	u.art_max *= maxf(0.3, 1.0 + float(b.get("art_cd", 0.0)))

func add_shards(n: float) -> void:
	stats.shards += n * (1.0 + pbonus("shard_mul"))

func _make_unit(kind: String, faction: String, p: Vector2) -> Unit:
	var u := Unit.new()
	u.kind = kind
	u.faction = faction
	u.pos = p
	u.y = world.height_at(p.x, p.y)
	add_child(u)
	units.append(u)
	return u

func _attach_hero_model(u: Unit, cid: String, ally := false) -> void:
	var c: Dictionary = GameData.characters.get(cid, {})
	var look: Dictionary = c.get("look", {})
	var model_id: String = GameData.MODEL_FOR.get(cid, cid if ResourceLoader.exists("res://assets/characters/%s/%s.glb" % [cid, cid]) else "footman")
	# a hero who is a slime, not a person: his own sculpt, moved as jelly
	var jelly_path := "res://assets/characters/%s/%s.glb" % [cid, cid]
	if look.get("kind", "") == "slime" and ResourceLoader.exists(jelly_path):
		u.model = PropModel.jelly(jelly_path, 1.9 * float(look.get("scale", 1.0)))
		u.add_child(u.model)
		return
	var m := CharModel.new()
	u.add_child(m)
	m.setup(model_id, float(look.get("height", 1.75)), {"hero": true})
	if not GameData.MODEL_FOR.has(cid):
		PropModel._matte(m, 0.0)
	u.model = m
	var wpn: Dictionary = look.get("weapon", {})
	if not wpn.is_empty():
		var w := Weapons.make(wpn.get("type", "sabre"), GameData.color(wpn.get("color", "#cccccc")), float(wpn.get("glow", 0.0)), float(wpn.get("len", 1.0)))
		m.attach_weapon(w, Transform3D(Basis.from_euler(Vector3(0, 0, -PI * 0.5)), Vector3(0, 0.08, 0.02)))
		_fit_weapon.call_deferred(m, w)

func _fit_weapon(m: CharModel, w: Node3D) -> void:
	if not is_instance_valid(w) or not w.is_inside_tree():
		return
	var parent := w.get_parent() as Node3D
	Weapons.fit_to_hand(w, parent.global_transform.basis.get_scale().x)
	# then make it the length that weapon ought to be on a body this size, whatever the rig's units are
	var want: float = {"sabre": 0.95, "greatsword": 1.7, "spear": 2.3, "hammer": 1.0, "bow": 1.35}.get(str(w.get_meta("wtype", "")), 0.0)
	if want <= 0.0:
		return
	want *= float(w.get_meta("wlen", 1.0)) * m.body_height / 1.75
	var longest := 0.0
	for mi in w.find_children("*", "MeshInstance3D", true, false):
		var gm := mi as MeshInstance3D
		var sz: Vector3 = (gm.global_transform.basis * gm.get_aabb().size).abs()
		longest = maxf(longest, maxf(sz.x, maxf(sz.y, sz.z)))
	if longest > 0.01:
		w.scale *= clampf(want / longest, 0.3, 6.0)

func _spawn_player() -> void:
	var s: Array = mission.get("start", [0, 0])
	player = _make_unit("player", "compact", Vector2(s[0], s[1]))
	var st := _player_stats(char_id)
	player.unit_name = cdef.get("name", "")
	player.max_hp = st.hp
	player.hp = st.hp
	player.atk = st.atk
	player.def = st.def
	player.spd = st.spd
	player.musou_max = st.get("musou", 100)
	player.char_id = char_id
	player.face = float(mission.get("startFace", 0.0))
	player.fx_col = GameData.color(cdef.get("fxCol", "#ffffff"))
	player.radius = 0.55
	player.data["crit"] = 0.15 if cdef.get("passive", {}).get("id", "") == "petalOath" else 0.05
	player.data["super_armor"] = cdef.get("passive", {}).get("id", "") == "direPact"
	player.data["unbreakable_guard"] = cdef.get("passive", {}).get("id", "") == "honestJoinery"
	player.art_max = Specials.ARTS.get(cdef.get("art", ""), {"cd": 14.0}).cd
	_apply_extras(player, char_id)
	player.musou = player.musou_max * minf(1.0, pbonus("start_musou"))
	_attach_hero_model(player, char_id)
	cam_yaw = player.face
	cam_pos = player.pos3() - Vector3(sin(cam_yaw), 0, cos(cam_yaw)) * cam_dist + Vector3(0, cam_h, 0)

## Factions whose soldiers have a body of their own (assets/characters/<id> and assets/crowd/<id>, <id>_bow).
## Everyone else is the old footman with a tint. Add a line here when a new troop model arrives.
const OWN_BODY := {"haven": "havenfoot", "veil": "revenant", "rot": "bloomwight"}
const TROOP_LOOK := {
	# tint, tint strength, emission, scale, weapon
	"veil": [Color("#dfe8f4"), 0.75, Color("#8ab0ff"), 1.0, "sabre_short"],
	"compact": [Color("#d2567f"), 0.72, Color.BLACK, 1.0, "spear_short"],
	"civ": [Color("#8a6a4a"), 0.85, Color.BLACK, 0.95, ""],
	"haven": [Color("#fff0c8"), 0.45, Color.BLACK, 1.0, "spear_short"],
	"rot": [Color("#9a6ab0"), 0.7, Color("#8aff5a"), 1.0, "sabre_short"],
	"traitor": [Color("#5a5048"), 0.6, Color.BLACK, 1.0, "sabre_short"],
	"web": [Color("#8a5ab8"), 0.7, Color("#c58aff"), 0.9, ""],
	"unmoored": [Color("#eef0ff"), 0.8, Color("#d0d8ff"), 1.0, "sabre_short"],
}

func _troop_model(u: Unit, T: Dictionary, faction: String, scale_mul := 1.0, crowd_ok := true) -> void:
	if T.get("role", "") == "beast" and ResourceLoader.exists("res://assets/characters/hound/hound.glb"):
		# four legs and a skeleton of its own: walks and runs on its own clips, lunges to bite, tips over when it dies
		var hm := PropModel.rigged("res://assets/characters/hound/hound.glb", 2.1 * scale_mul)
		hm.beast = true
		u.add_child(hm)
		u.model = hm
		return
	var look: Array = TROOP_LOOK.get("civ" if u.kind == "civ" else faction, TROOP_LOOK.compact)
	var tint: Color = look[0]
	var lk: Dictionary = T.get("look", {})
	if lk.has("outfit") and faction != "veil":
		tint = tint.lerp(GameData.color(lk.outfit), 0.4)
	var h = float(lk.get("height", 1.75)) * look[3] * scale_mul
	var role: String = T.get("role", "soldier")
	var wtype: String = look[4]
	if role == "archer":
		wtype = "bow"
	if crowd_ok and crowd.ready_ok:
		var cr: Crowd = crowd
		var show_w := wtype != ""
		# Haven's own soldiery wear their own body and their own colours, untinted
		if u.kind == "civ" and crowd_variants.get("villager", crowd).ready_ok:
			# townsfolk, not soldiers carrying sacks
			var vm = crowd_variants.villager.make_model(h, Color.WHITE, 0.0, false)
			u.add_child(vm)
			u.model = vm
			return
		var body: String = OWN_BODY.get(faction, "")
		var own: bool = body != "" and u.kind != "civ" and crowd_variants.get(body, crowd).ready_ok
		if own:
			cr = crowd_variants[body + "_bow"] if role == "archer" and crowd_variants.get(body + "_bow", crowd).ready_ok else crowd_variants[body]
			# the dead keep a little of their ghost-light; everyone else wears their own colours as painted
			var hm = cr.make_model(h, Color(0.74, 0.76, 0.84) if faction == "veil" else Color.WHITE, 0.0, show_w)
			u.add_child(hm)
			u.model = hm
			return
		if role == "archer" and crowd_variants.get("footman_bow", crowd).ready_ok:
			cr = crowd_variants.footman_bow
		elif u.kind == "civ" and crowd_variants.get("footman_sack", crowd).ready_ok:
			cr = crowd_variants.footman_sack
			show_w = true
		var cm = cr.make_model(h, Color.WHITE.lerp(tint, look[1]), 0.6 if faction == "veil" else 0.0, show_w)
		u.add_child(cm)
		u.model = cm
		return
	var m := CharModel.new()
	u.add_child(m)
	var own_id: String = OWN_BODY.get(faction, "")
	if u.kind == "civ" and ResourceLoader.exists("res://assets/characters/villager/villager.glb"):
		m.setup("villager", h, {})
		PropModel._matte(m, 0.0)
		u.model = m
		return
	if own_id != "" and u.kind != "civ" and ResourceLoader.exists("res://assets/characters/%s/%s.glb" % [own_id, own_id]):
		m.setup(own_id, h, {})
		PropModel._matte(m, 0.0)
	else:
		m.setup("footman", h, {"tint": tint, "tint_strength": look[1], "emission": look[2]})
	u.model = m
	if wtype != "":
		var col := Color("#d8e4f4") if faction == "veil" else Color("#b8b8c0")
		var w := Weapons.make(wtype.trim_suffix("_short").replace("sabre", "blade"), col, 0.6 if faction == "veil" else 0.0, 0.7)
		m.attach_weapon(w, Transform3D(Basis.from_euler(Vector3(0, 0, -PI * 0.5)), Vector3(0, 0.08, 0.02)))
		_fit_weapon.call_deferred(m, w)

func count_soldiers() -> int:
	var n := 0
	for u in units:
		if not u.dead and u.kind in ["soldier", "beast"]:
			n += 1
	return n

## How many rank and file take the field for every one the mission data asks for.
static func troop_mul() -> float:
	return 2.0 if GameData.settings.quality == "low" else 4.0

func spawn_troop(id: String, p: Vector2, faction := "", o := {}) -> Unit:
	if count_soldiers() >= (MAX_CROWD if crowd.ready_ok else MAX_SOLDIERS) and not o.get("force", false):
		return null
	var T: Dictionary = GameData.troops.get(id, {})
	if T.is_empty():
		return null
	if faction == "":
		faction = T.get("faction", "veil")
	var role: String = T.get("role", "soldier")
	var kind := "civ" if role == "civilian" else ("beast" if role == "beast" else "soldier")
	var u := _make_unit(kind, faction, p)
	var hp_mul := (1.0 if faction == "compact" else enemy_hp_mul) * (1.6 if o.get("elite", false) else 1.0)
	u.unit_name = T.get("name", id)
	# four times the bodies, so each one is lighter: the field should feel crowded, not unwinnable
	var fodder: bool = kind == "soldier" and role != "elite" and not o.get("elite", false)
	u.max_hp = round(float(T.get("hp", 60)) * hp_mul * (0.6 if fodder else (3.0 if kind == "civ" else 1.0)))
	u.hp = u.max_hp
	u.atk = float(T.get("atk", 8)) * (0.5 if fodder else 1.0)
	u.def = 12.0 if role == "elite" else 0.0
	u.spd = float(T.get("spd", 5.0))
	u.moves = T.get("moves", ["soldierSlash"])
	u.troop_id = id
	u.guard_rate = float(T.get("guard", 0.0))
	u.data["role"] = role
	u.face = randf() * TAU
	u.leader = o.get("leader", null)
	u.home = o.get("home", null)
	if o.has("route"):
		var r := []
		for q in o.route:
			r.append(Vector2(q[0], q[1]))
		if kind == "civ":
			u.ai["route"] = r
		else:
			u.ai["goal"] = r.pop_front()
			u.ai["route"] = r
	if o.has("goal") and o.goal != null:
		u.ai["goal"] = o.goal if o.goal is Vector2 else Vector2(o.goal[0], o.goal[1])
	if o.has("tag"):
		_tag(o.tag, u)
	if kind == "civ":
		u.ai["need_escort"] = o.get("need_escort", true)
	_troop_model(u, T, faction, 1.12 if o.get("elite", false) or role == "elite" else 1.0, not o.has("stilled"))
	if o.has("stilled"):
		setpieces.still(u, str(o.stilled))
	return u

func spawn_officer(id: String, p: Vector2, o := {}) -> Unit:
	var O: Dictionary = GameData.officers.get(id, {})
	if O.is_empty():
		return null
	var faction: String = o.get("faction", O.get("faction", "veil"))
	var kind := "officer"
	var char_ref: String = O.get("charRef", "")
	if char_ref != "":
		kind = "hero"
		if player and char_ref == player.char_id:
			return null      # you're already on the field
		# a friend who is already here as a commander just takes the new orders
		for ex in units:
			if not ex.dead and ex.kind == "hero" and ex.char_id == char_ref and ex.faction == faction:
				if o.has("post"):
					ex.ai["post"] = Vector2(o.post[0], o.post[1])
				return ex
	var u := _make_unit(kind, faction, p)
	var hp_mul := 1.0 if faction == "compact" else enemy_hp_mul
	u.unit_name = o.get("name", O.get("name", id))
	u.title = o.get("title", O.get("title", ""))
	u.max_hp = round(float(O.get("hp", 800)) * hp_mul * float(o.get("hpMul", 1.0)))
	u.hp = u.max_hp
	u.atk = float(O.get("atk", 14)) * (3.2 if faction == "compact" else 1.0)
	u.def = 14.0
	u.spd = 6.6
	u.officer_id = id
	u.guard_rate = 0.25
	u.radius = 0.6
	u.fx_col = Color("#ff8ac4") if faction == "compact" else Color("#ffe28a")
	u.ai["aggro"] = float(o.get("aggro", 24))
	if o.has("post"):
		u.ai["post"] = Vector2(o.post[0], o.post[1])
	if o.has("goal"):
		u.ai["goal"] = Vector2(o.goal[0], o.goal[1])
	if o.has("route"):
		var r := []
		for q in o.route:
			r.append(Vector2(q[0], q[1]))
		u.ai["goal"] = r.pop_front()
		u.ai["route"] = r
	if char_ref != "" and GameData.MODEL_FOR.has(char_ref):
		var c: Dictionary = GameData.characters[char_ref]
		u.char_id = char_ref
		if faction == "compact":
			hud.party_changed.call_deferred()
		u.data["moveset"] = c.get("moves", {})
		u.fx_col = GameData.color(c.get("fxCol", "#ffffff"))
		_attach_hero_model(u, char_ref, true)
	elif char_ref != "" and GameData.characters.get(char_ref, {}).get("look", {}).get("kind", "") == "slime" and ResourceLoader.exists("res://assets/characters/%s/%s.glb" % [char_ref, char_ref]):
		# the Slime King has no skeleton to share with anyone
		_attach_hero_model(u, char_ref, true)
	elif char_ref != "" and ResourceLoader.exists("res://assets/characters/%s/%s.glb" % [char_ref, char_ref]):
		# a named friend with a body of their own (Maura, Pip...) but no hero move set: officer moves, own model
		var cl: Dictionary = GameData.characters.get(char_ref, {}).get("look", {})
		var om := CharModel.new()
		u.add_child(om)
		om.setup(char_ref, float(cl.get("height", 1.7)), {"normalize": true})
		u.model = om
		var cw: Dictionary = cl.get("weapon", {})
		PropModel._matte(om, 0.0)
		if str(cw.get("type", "")) in ["sabre", "spear", "greatsword", "hammer", "bow", "orb"]:
			var ow := Weapons.make(cw.type, GameData.color(cw.get("color", "#cccccc")), float(cw.get("glow", 0.0)), float(cw.get("len", 1.0)))
			om.attach_weapon(ow, Transform3D(Basis.from_euler(Vector3(0, 0, -PI * 0.5)), Vector3(0, 0.08, 0.02)))
			_fit_weapon.call_deferred(om, ow)
	else:
		var look: Dictionary = O.get("look", {})
		_troop_model(u, {"look": look, "role": "officer"}, faction, 1.15, false)
		u.model._anime_look(Color.WHITE)
	_attach_nameplate(u)
	if o.has("tag"):
		_tag(o.tag, u)
	if o.get("commander", false):
		# field commanders are not part of the mission script, so they must not trip its signals
		u.officer_id = ""
		u.data["commander"] = true
		_banner_pole(u, GameData.color(GameData.factions.get(faction, {}).get("col", "#d04040"), Color("#d04040")) if faction != "compact" else Color("#ff8ac4"))
	else:
		_tag("officer:" + id, u)
	var troop: String = o.get("troop", O.get("troop", ""))
	var n: int = int(int(o.get("troops", 8 if troop != "" else 0)) * minf(troop_mul(), 3.0))
	for i in n:
		var a := float(i) / n * TAU * 2.0
		var tg := {"leader": u}
		if o.has("tag"):
			tg["tag"] = o.tag + ":squad"
		spawn_troop(troop if troop != "" else "revenant", p + Vector2(cos(a), sin(a)) * (3.5 + 4.0 * float(i) / n), faction, tg)
	if o.get("announce", true) and faction != "compact":
		hud.toast(u.unit_name + " is here", "enemy")
	return u

# ---------------------------------------------------------------- commanders
## Who rides with whom. The first two who have joined the story by this mission come along.
const COMPANIONS := {
	"kaede": ["rhyza", "rovan", "gwynir", "brom"], "rovan": ["kaede", "gwynir", "brom", "rhyza"],
	"gwynir": ["kaede", "rovan", "rhyza", "brom"], "rhyza": ["kaede", "gwynir", "brom", "rovan"],
	"brom": ["rovan", "kaede", "rhyza", "gwynir"], "elias": ["kaede", "rhyza", "brom", "rovan"],
}
## The mission number each friend joins at. Elias spends two books on the other side.
const JOINS := {"kaede": 1, "rovan": 1, "rhyza": 2, "gwynir": 4, "brom": 12, "elias": 27}
const ELIAS_EARLY := ["m8", "v2tide", "v2summit"]
const COMMANDER_NAMES := {
	"haven": [["Deacon Orlan", "Tithe Commander"], ["Sister Hale", "Sun-Cantor Commander"], ["Captain Merrow", "Purgation Commander"], ["Proctor Vane", "Synod Commander"], ["Warden Sable", "Archive Commander"]],
	"rot": [["The Lily Priest", "Thorn Commander"], ["Bramble-Mother", "Thorn Commander"], ["Old Rootjaw", "Thorn Commander"]],
	"veil": [["The Hollow Sergeant", "Revenant Commander"], ["Grey Bellman", "Revenant Commander"], ["Widow of Blackbriar", "Revenant Commander"]],
	"traitor": [["Hask's Second", "Raider Commander"], ["Irongut Dren", "Raider Commander"], ["Varga Twice-Sold", "Raider Commander"]],
	"web": [["Krix", "Web-Court Commander"], ["Silk-Warden Ysa", "Web-Court Commander"]],
	"unmoored": [["A Tomorrow That Lost", "Unmoored Commander"], ["The Second Draft", "Unmoored Commander"]],
}
const COMMANDER_STOCK := {"haven": "havenLieutenant", "rot": "rotHerald", "veil": "hollowCaptain", "traitor": "raiderChief"}

func companions_for(hero: String) -> Array:
	var num := int(mission.get("num", 1))
	var out := []
	for c in COMPANIONS.get(hero, ["kaede", "rovan", "rhyza", "gwynir"]):
		if c == hero or not GameData.MODEL_FOR.has(c):
			continue
		var ok := num >= int(JOINS.get(c, 1))
		if c == "elias":
			ok = ok or mission.get("id", "") in ELIAS_EARLY
		if ok:
			out.append(c)
		if out.size() >= 2:
			break
	return out

## Your friends take the field with a squad each, and the other side gets named commanders of its own.
func _spawn_commanders() -> void:
	if photo != "":
		return
	var st: Array = mission.get("start", [0, 0])
	var sp := Vector2(st[0], st[1])
	var f: float = mission.get("startFace", 0.0)
	var side := Vector2(cos(f), -sin(f))
	if not mission.get("solo", false):
		var i := 0
		for c in companions_for(char_id):
			var u := spawn_officer("ally" + c.capitalize(), sp + side * (5.0 if i == 0 else -5.0) - Vector2(sin(f), cos(f)) * 3.0,
				{"faction": "compact", "troops": 5, "troop": "compactMilitia", "announce": false, "commander": true})
			if u:
				u.face = f
				u.data["role"] = "assault" if i == 0 else "escort"
			i += 1
	# enemy commanders sit on the strongest bases that are not a boss arena
	var cands := []
	for b in world.bases:
		if b.owner in ["compact", "neutral"] or b.get("noSpawn", false):
			continue
		cands.append(b)
	cands.sort_custom(func(a, b): return Vector2(a.x, a.z).distance_to(sp) > Vector2(b.x, b.z).distance_to(sp))
	var used := {}
	var n := 0
	for b in cands:
		if n >= 2:
			break
		var names: Array = COMMANDER_NAMES.get(b.owner, COMMANDER_NAMES.veil)
		var k := (int(mission.get("num", 1)) + n * 2) % names.size()
		if used.has(names[k][0]):
			k = (k + 1) % names.size()
		used[names[k][0]] = true
		var troop: String = mission.get("defaultTroops", {}).get(b.owner, ["revenant"])[0]
		var e := spawn_officer(COMMANDER_STOCK.get(b.owner, "hollowCaptain"), Vector2(b.x, b.z) + Vector2(9, 7),
			{"faction": b.owner, "name": names[k][0], "title": names[k][1], "troops": 7, "troop": troop,
			"post": [b.x + 9, b.z + 7], "announce": false, "commander": true, "hpMul": 1.5, "aggro": 30})
		if e:
			e.atk *= 1.25
		n += 1

## A back-banner, so you can pick a commander out of the crowd from across the field.
func _banner_pole(u: Unit, col: Color) -> void:
	var root := Node3D.new()
	root.position = Vector3(0, 0, -0.32)
	u.add_child(root)
	var pole := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.025
	cm.bottom_radius = 0.025
	cm.height = 2.0
	pole.mesh = cm
	pole.position = Vector3(0, 1.3, 0)
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.2, 0.16, 0.12)
	pole.material_override = pm
	root.add_child(pole)
	var flag := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.42, 0.7)
	flag.mesh = qm
	flag.position = Vector3(0.23, 1.93, 0)
	var fm := StandardMaterial3D.new()
	fm.albedo_texture = _banner_tex(col)
	fm.cull_mode = BaseMaterial3D.CULL_DISABLED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	fm.alpha_scissor_threshold = 0.5
	fm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	fm.roughness = 0.9
	flag.material_override = fm
	root.add_child(flag)

## A back-banner cloth: deep field, pale trim, a diamond crest and a swallow-tail cut out of the bottom.
var _banner_cache := {}
func _banner_tex(col: Color) -> Texture2D:
	var key := col.to_html()
	if _banner_cache.has(key):
		return _banner_cache[key]
	var w := 48
	var h := 80
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var field := col.darkened(0.45)
	var trim := col.lightened(0.55)
	for y in h:
		for x in w:
			var c := field
			# swallow-tail: a notch rising from the bottom edge
			var notch := (y - (h - 22)) * 1.1
			if y > h - 22 and absf(x - w * 0.5) < notch:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			if x < 3 or x >= w - 3 or y < 3:
				c = trim
			elif y > 8 and y < 12:
				c = trim.darkened(0.15)
			else:
				var d := absf(x - w * 0.5) / 11.0 + absf(y - 34.0) / 15.0
				if d < 1.0:
					c = trim if d > 0.72 else col
			img.set_pixel(x, y, c)
	var t := ImageTexture.create_from_image(img)
	_banner_cache[key] = t
	return t

const BOSS_MODELS := {"revenantAlpha": "alpha", "saintElian": "elias", "vornen": "rovan",
	"valerius": "valerius", "paragon": "brom", "seraphTwin": "rovan", "nymra": "nymra", "zephyrion": "zephyrion", "aureon": "aureon"}
const BOSS_TINT := {"saintElian": Color("#fff2c8"), "vornen": Color("#4a4050"),
	"paragon": Color("#f0d890"), "seraphTwin": Color("#f4f8ff")}
const BOSS_WINGS := {"seraphTwin": Color("#f4f8ff")}
const BOSS_HALO := {"saintElian": Color("#ffe9a0"), "paragon": Color("#ffd35a")}

## Feathered wings (and a halo) bolted onto a borrowed hero rig, so the angels don't look like our own people.
func _boss_trim(m: Node3D, id: String) -> void:
	if BOSS_WINGS.has(id):
		var col: Color = BOSS_WINGS[id]
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 0.5
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		for side in [-1, 1]:
			var wing := Node3D.new()
			wing.position = Vector3(0.12 * side, 1.35, -0.16)
			wing.rotation = Vector3(0.25, 0.35 * side, 0)
			m.add_child(wing)
			for f in 7:
				var fe := MeshInstance3D.new()
				var bm := BoxMesh.new()
				var ln := 0.55 + f * 0.11
				bm.size = Vector3(ln, 0.1, 0.02)
				fe.mesh = bm
				fe.material_override = mat
				var a := -0.2 + f * 0.17
				fe.position = Vector3(side * (0.25 + f * 0.09), 0.25 - f * 0.05, 0)
				fe.rotation.z = side * (a - 0.4)
				wing.add_child(fe)
			var tw := create_tween().set_loops()
			tw.tween_property(wing, "rotation:y", 0.55 * side, 1.4).set_trans(Tween.TRANS_SINE)
			tw.tween_property(wing, "rotation:y", 0.25 * side, 1.4).set_trans(Tween.TRANS_SINE)
	if BOSS_HALO.has(id):
		var col2: Color = BOSS_HALO[id]
		var h := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.17
		tm.outer_radius = 0.2
		h.mesh = tm
		var hm := StandardMaterial3D.new()
		hm.albedo_color = col2
		hm.emission_enabled = true
		hm.emission = col2
		hm.emission_energy_multiplier = 3.0
		h.material_override = hm
		h.position = Vector3(0, 1.92, -0.08)
		h.rotation.x = 0.3
		m.add_child(h)
const BOSS_MODEL_HEIGHT := {"revenantAlpha": 3.0}   # metres, ears to paws

func spawn_boss(id: String, p: Vector2, o := {}) -> Unit:
	var D: Dictionary = GameData.bosses.get(id, {})
	var u := _make_unit("boss", D.get("faction", "veil"), p)
	u.unit_name = o.get("name", D.get("name", id))
	u.title = o.get("title", D.get("title", ""))
	u.max_hp = round(float(D.get("hp", 5000)) * enemy_hp_mul * float(o.get("hpMul", 1.0)))
	u.hp = u.max_hp
	u.atk = float(D.get("atk", 16))
	u.def = float(D.get("def", 10))
	u.spd = float(D.get("spd", 7))
	u.boss_id = id
	u.guard_rate = float(D.get("guard", 0.0))
	var sc := float(D.get("scale", 1.6))
	u.radius = 0.7 * sc
	var look: Dictionary = D.get("look", {})
	u.fx_col = GameData.color(look.get("body2", look.get("eyeCol", "#ffffff")), Color(0.8, 0.9, 1))
	# Bosses with their own Meshy model use it; hero rigs stand in for people, and the rest are built here.
	var m = CharModel.new()
	u.add_child(m)
	var model_id: String = BOSS_MODELS.get(id, "")
	if model_id != "" and GameData.characters.has(model_id):
		# a hero model playing someone else (Elias as Saint Elian, Rovan's rig for his brother)
		m.queue_free()
		_attach_hero_model(u, model_id)
		u.model.scale *= sc / 1.15
		if BOSS_TINT.has(id):
			u.model.set_tint(BOSS_TINT[id], 0.45)
		m = u.model
		_boss_trim(m, id)
	elif model_id != "":
		m.setup(model_id, float(BOSS_MODEL_HEIGHT.get(id, 2.0 * sc / 1.15)), {"normalize": true, "hero": true})
		if model_id == id:
			PropModel._matte(m, 0.0)
	elif look.get("kind", "") in ["crystal", "plant"]:
		m.queue_free()
		var own_path := "res://assets/characters/%s/%s.glb" % [id, id]
		if ResourceLoader.exists(own_path):
			m = PropModel.statue(own_path, 3.4 * sc / 2.2 if look.kind == "plant" else 2.0 * sc)
		elif look.kind == "plant":
			m = PropModel.bloom(GameData.color(look.get("body", "#7a1a3a")), GameData.color(look.get("body2", "#2a3a1a")),
				GameData.color(look.get("petal", "#a0183a")), GameData.color(look.get("maw", "#c4ff4a")), sc / 2.2)
		else:
			m = PropModel.relic(GameData.color(look.get("body", "#eaf4ff")), GameData.color(look.get("body2", "#ffe9a8")), sc * 0.75, id == "forgeWarden")
		u.add_child(m)
	else:
		m.setup("footman", 1.75 * sc, {"tint": GameData.color(look.get("body", "#6a7a8a")), "tint_strength": 0.8, "emission": Color("#8ab0ff")})
		m._anime_look(Color.WHITE)
	u.model = m
	BossRunner.init_boss(u, id)
	if o.get("censer", false):
		# the censer's smoke turns every blow. Only one thing in this swamp wants to eat it.
		u.data["warded"] = true
		u.data["censer"] = true
	_tag("boss:" + id, u)
	if o.has("tag"):
		_tag(o.tag, u)
	active_boss = u
	_attach_nameplate(u)
	hud.banner(u.unit_name, u.title, 3.5)
	Music.set_state("boss")
	sfx("alert", 1.0, null)
	return u

## Mossbit, Gwynir's rune-eared rabbit. He hops along behind her and turns up the odd shard.
func spawn_mossbit(p: Vector2) -> Unit:
	var u := _make_unit("prop", "compact", p)
	u.unit_name = "Mossbit"
	u.max_hp = 9999.0
	u.hp = u.max_hp
	u.rooted = true
	u.radius = 0.4
	u.data["ghost"] = true
	u.model = PropModel.jelly("res://assets/characters/mossbit/mossbit.glb", 0.75, true)
	u.add_child(u.model)
	return u

## Choirboy, Maura's crocodile. He can't be hurt, he follows whoever is in charge, and he eats censers.
func spawn_choirboy(p: Vector2) -> Unit:
	var u := _make_unit("prop", "compact", p)
	u.unit_name = "Choirboy"
	u.title = "Maura's Crocodile"
	u.max_hp = 9999.0
	u.hp = u.max_hp
	u.rooted = true
	u.radius = 1.1
	u.data["ghost"] = true
	var cpath := "res://assets/characters/choirboy/choirboy.glb"
	u.model = PropModel.rigged(cpath, 3.0) if ResourceLoader.exists(cpath) else PropModel.croc()
	u.add_child(u.model)
	setpieces.choirboy = u
	return u

## Breakable anchor crystal for crystal-ward boss phases.
func spawn_crystal(p: Vector2, faction: String) -> Unit:
	var u := _make_unit("prop", faction, p)
	u.unit_name = "Anchor Crystal"
	u.max_hp = round(500.0 * enemy_hp_mul)
	u.hp = u.max_hp
	u.def = 20.0
	u.rooted = true
	u.radius = 1.0
	u.model = PropModel.crystal(Color("#bfe0ff"))
	u.add_child(u.model)
	return u

func _spawn_keeper(b: Dictionary) -> void:
	var tid: String = b.get("keeper", "compactMilitia" if b.owner == "compact" else mission.get("defaultTroops", {}).get(b.owner, ["havenFootman"])[0])
	var k := spawn_troop(tid, Vector2(b.x, b.z), b.owner, {"home": b, "force": true})
	if k == null:
		return
	k.kind = "officer"
	k.unit_name = ("Allied " if b.owner == "compact" else "") + "Base Captain"
	k.title = b.name
	k.max_hp = round((900.0 if b.owner == "compact" else 650.0) * (1.0 if b.owner == "compact" else enemy_hp_mul) * float(b.get("keeperHp", 1.0)))
	k.hp = k.max_hp
	k.atk *= 1.3
	k.keeper_of = b
	k.ai["aggro"] = 14.0
	k.model.scale *= 1.15
	b["keeper_u"] = k
	_attach_nameplate(k)

func _attach_nameplate(u: Unit) -> void:
	var l := Label3D.new()
	l.text = u.unit_name
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.fixed_size = true
	l.pixel_size = 0.0009
	l.font_size = 30
	l.outline_size = 8
	l.no_depth_test = false
	l.modulate = Color("#9ac8ff") if u.faction == "compact" else Color("#ffb0a0")
	l.position = Vector3(0, 2.4 * u.model.scale.y / 1.03, 0)
	u.add_child(l)
	u.nameplate = l

func _tag(t: String, u: Unit) -> void:
	if not tags.has(t):
		tags[t] = []
	tags[t].append(u)
	u.tag_name = t

func tagged(t: String) -> Array:
	return tags.get(t, [])

func base_by_id(id: String):
	for b in world.bases:
		if b.get("id") == id:
			return b
	return null

# ---------------------------------------------------------------- queries
## People who have reached the place they were being walked to can't be cut down on the doorstep.
func civ_safe(t: Unit) -> bool:
	if t.kind != "civ":
		return false
	var eg: Array = mission.get("escortGoal", [])
	return eg.size() == 3 and t.pos.distance_to(Vector2(eg[0], eg[1])) < float(eg[2])

func hostile(a: Unit, b: Unit) -> bool:
	if b.data.get("ghost", false) or a.data.get("ghost", false):
		return false
	return GameData.hostile(a.faction, b.faction)

func query(c: Vector2, r: float) -> Array:
	var out := []
	var x0 := int(floor((c.x - r) / CELL))
	var x1 := int(floor((c.x + r) / CELL))
	var z0 := int(floor((c.y - r) / CELL))
	var z1 := int(floor((c.y + r) / CELL))
	for i in range(x0, x1 + 1):
		for j in range(z0, z1 + 1):
			var k := Vector2i(i, j)
			if grid.has(k):
				out.append_array(grid[k])
	return out

func _rebuild_grid() -> void:
	grid.clear()
	for u in units:
		if u.dead:
			continue
		var k := Vector2i(int(floor(u.pos.x / CELL)), int(floor(u.pos.y / CELL)))
		if not grid.has(k):
			grid[k] = []
		grid[k].append(u)

func nearest_hostile(u: Unit, r: float, prefer_officers := false, skip_civ := false):
	var best = null
	var bd := r * r
	for t in query(u.pos, r):
		if t.dead or t == u or not hostile(u, t):
			continue
		if skip_civ and t.kind == "civ":
			continue
		var d = (t.pos - u.pos).length_squared()
		if prefer_officers and t.kind in ["officer", "boss"]:
			d *= 0.4
		if d < bd:
			bd = d
			best = t
	return best

func nearest_hostile_pos(p: Vector2, faction: String, r: float):
	var best = null
	var bd := r * r
	for t in query(p, r):
		if t.dead or not GameData.hostile(faction, t.faction):
			continue
		var d = (t.pos - p).length_squared()
		if d < bd:
			bd = d
			best = t
	return best

func auto_target(u: Unit, r: float, cone := 1.2):
	var best = null
	var bs := 1e9
	for t in query(u.pos, r):
		if t.dead or not hostile(u, t):
			continue
		var d = t.pos.distance_to(u.pos)
		if d > r:
			continue
		var a := absf(angle_difference(u.face, atan2(t.pos.x - u.pos.x, t.pos.y - u.pos.y)))
		if a > cone:
			continue
		var s = d + a * 6.0 - (3.0 if t.kind in ["boss", "officer"] else 0.0)
		if s < bs:
			bs = s
			best = t
	return best

func allies_near(u: Unit, r: float) -> Array:
	var out := []
	for a in units:
		if not a.dead and a.faction == u.faction and a.kind in ["player", "hero", "soldier", "civ", "officer"] and a.pos.distance_to(u.pos) < r:
			out.append(a)
	return out

func hero_units() -> Array:
	return units.filter(func(u): return not u.dead and u.kind in ["player", "hero"])

func dmg_mul(att, t: Unit, m: Dictionary) -> float:
	var k := 1.0
	if t.kind == "civ":
		k *= 0.5
	if att is Unit and att.data.get("ember_t", 0.0) > 0.0:
		k *= 1.5
	if att is Unit and att.kind == "player" and att.char_id == "rhyza" and att.hp_pct() < 0.5:
		k *= 1.3
	return k

func zone_attacker(z: Dictionary) -> Unit:
	var u := Unit.new()
	u.atk = float(z.get("atk", 15))
	u.faction = z.faction
	u.kind = "zone"
	u.pos = z.pos
	return u

# ---------------------------------------------------------------- feedback hooks
func sfx(n: String, v := 1.0, at = null) -> void:
	if at != null and player and at != player:
		var d: float = (at.pos if at is Unit else Vector2.ZERO).distance_to(player.pos)
		v *= clampf(1.0 - d / 60.0, 0.0, 1.0)
		if v < 0.03:
			return
	_sfx.play(n, v)

func shake(a: float) -> void:
	shake_a = maxf(shake_a, a * GameData.settings.shake)

func add_combo() -> void:
	combo_n += 1
	combo_t = 2.2
	stats.max_combo = maxi(stats.max_combo, combo_n)
	if combo_n >= 5:
		hud.combo(combo_n)

func dmg_number(t: Unit, n: int, crit: bool, mine: bool, hurt := false) -> void:
	if not GameData.settings.dmg_numbers and not hurt:
		return
	var col := Color("#ff6a6a") if hurt else (Color("#ffe04a") if crit else (Color.WHITE if mine else Color(0.8, 0.8, 0.85)))
	fx.text(t.pos3() + Vector3(randf_range(-0.4, 0.4), 1.9 * t.model.scale.y / 1.03, randf_range(-0.4, 0.4)), str(n), col, 56 if crit else 40)

func pop_text(u: Unit, s: String, c: Color) -> void:
	fx.text(u.pos3() + Vector3(0, 2.6 * u.model.scale.y / 1.03, 0), s, c, 42, 1.0, 1.2)

func bark(who: String, text: String, voice := "", mood := "battle") -> void:
	var c: Dictionary = GameData.characters.get(who, {})
	var nm: String = c.get("name", who)
	var portrait: String = str(c.get("face")) if c.get("face") != null else ""
	if portrait == "":
		# NPCs and bosses: use their painting from assets/art if there is one
		var guess := "assets/art/%s.jpg" % who.to_lower().replace(" ", "_")
		if ResourceLoader.exists("res://" + guess):
			portrait = guess
	var col := GameData.color(c.get("color", "#ffe0c0"), Color("#ffe0c0"))
	hud.bark(nm, text, portrait, col)
	Voice.speak(voice if voice != "" else who, text, mood)

func musou_cut_in(u: Unit, d: Dictionary) -> void:
	if u.kind == "player":
		hud.banner(d.name, "", 1.8)
		Voice.speak(cdef.get("voice", char_id), d.line, "shout")

func on_player_hurt(d: float) -> void:
	stats.dmg_taken += d
	combo_n = 0

# ---------------------------------------------------------------- animation glue
func play_move_anim(u: Unit, m: Dictionary, src: String, idx: int) -> void:
	if u.model == null:
		return
	var dur: float = m.get("dur", 0.5)
	if u.kind in ["player", "hero"] and u.model.has_method("play_slice"):
		var real := -1.0
		var st: Dictionary = _hero_string(u.char_id if u.char_id != "" else "x")
		if src == "normal":
			# each weapon has its own light string; a hero with no table runs the recorded combo in order
			var lc: Array = LIGHT_CLIPS.get(u.char_id, [])
			var e: String = lc[idx % lc.size()] if lc.size() > 0 else "s:combo:%d" % (idx % 6)
			var parts := e.split(":")
			if parts[0] == "c":
				real = u.model.play_clip(parts[1], dur, 0.8, 3.0)
			if real < 0.0:
				real = u.model.play_slice(parts[1] if parts[0] == "s" else "combo", int(parts[2]) if parts.size() > 2 else idx % 6, dur)
		elif src == "charge":
			var q: Array = st.finish[idx % st.finish.size()]
			real = u.model.play_slice(q[0], q[1], dur * 1.15)
		elif src == "heavy":
			real = u.model.play_clip(str(st.heavy[idx % st.heavy.size()]), dur * 1.05)
			if real < 0.0:
				real = u.model.play_slice("special", idx % 4, dur * 1.2)
		else:
			real = u.model.play_slice("combo", randi() % 6, dur)
		# let the hit timing follow the animation a little, so swings connect when they look like they do
		if absf(real - dur) > 0.04 and u.move == m:
			var mm: Dictionary = m.duplicate()
			mm["dur"] = lerpf(dur, real, 0.6)
			u.move = mm
	else:
		u.model.play("attack", dur * 1.15)

## What each hero's body does for held finishers and right-click heavies. Lights are shared (they all
## have the same recorded combo), so this is where the heroes move differently from each other.
## Light strings by weapon. "c:<clip>" is a library clip, "s:<source>:<n>" a piece of the hero's recorded combo.
## Kaede's sabre keeps the recorded combo whole. Rovan's greatsword chops, Gwynir draws and looses,
## Rhyza throws fire from the hand, Brom leads with the hammer's weight, Elias works the spear point.
const LIGHT_CLIPS := {
	"kaede": ["s:combo:0", "s:combo:1", "s:combo:2", "s:combo:3", "s:combo:4", "s:combo:5"],
	"rovan": ["c:sword_b", "c:sword_a", "c:chop", "s:combo:4", "s:special:2"],
	"gwynir": ["c:shoot", "c:shoot", "c:sword_a", "c:shoot", "s:combo:4", "c:cast"],
	"rhyza": ["c:cast", "c:hook", "c:punch", "s:combo:4", "c:throw"],
	"brom": ["c:shield_bash", "c:sword_b", "c:chop", "s:combo:4", "c:leap_land"],
	"elias": ["c:jab", "c:sword_a", "c:punch", "c:sword_b", "s:combo:4", "c:sword_dash"],
}
const HEAVY_CLIPS := {
	"kaede": ["sword_a", "sword_dash", "leap_land"], "rovan": ["sword_cut", "shield_dash", "sword_c"],
	"gwynir": ["hook", "sword_dash", "throw"], "rhyza": ["sword_b", "claw", "leap_land"],
	"brom": ["sword_cut", "shield_dash", "sword_c"], "elias": ["sword_cut", "cast", "leap_land"],
}
var _strings := {}
func _hero_string(cid: String) -> Dictionary:
	if _strings.has(cid):
		return _strings[cid]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(cid)
	# finishers: the four special pieces in an order of the hero's own, then the two big musou pieces
	var sp := [["special", 0], ["special", 1], ["special", 2], ["special", 3]]
	for i in sp.size():
		var j := rng.randi() % sp.size()
		var tmp = sp[i]
		sp[i] = sp[j]
		sp[j] = tmp
	sp.append(["musou", rng.randi() % 2])
	sp.append(["musou", 2])
	_strings[cid] = {"finish": sp, "heavy": HEAVY_CLIPS.get(cid, ["sword_a", "sword_b", "sword_c"])}
	return _strings[cid]

func play_react(u: Unit, st: String) -> void:
	if u.model == null:
		return
	match st:
		"hit":
			u.model.play("hit", 0.5, 0.05)
		"down":
			u.model.play("down", 1.2, 0.05)
		"special":
			if u.model.has_clip("special"):
				u.model.play("special", 1.0)
			else:
				u.model.play("attack", 0.9)

# ---------------------------------------------------------------- deaths, bases, gates
func kill(t: Unit, att) -> void:
	if t.dead:
		return
	if t.kind == "hero" and t.faction == "compact" and t.char_id != "" and t != player:
		# friends don't die in a skirmish. They go down, catch their breath and get back up.
		if not t.data.has("down_until"):
			t.hp = 1.0
			t.data["down_until"] = time + 12.0
			t.inv = 12.5
			t.stun = 12.0
			t.state = "down"
			t.move = null
			play_react(t, "down")
			hud.toast(t.unit_name + " is down. Hold on for them.", "bad")
			var cn: Dictionary = GameData.characters.get(t.char_id, {})
			Voice.speak(cn.get("voice", t.char_id), "I need a minute!", "worried")
		return
	t.dead = true
	t.hp = 0.0
	t.dead_t = 0.0
	t.state = "dead"
	t.move = null
	AI.release_token(self, t)
	if t.model:
		t.model.play("dead" if t.model.has_clip("dead") else "down", 1.1)
	if t.kind in ["soldier", "beast", "officer", "civ"]:
		_start_ragdoll(t, att)
	if t.nameplate:
		t.nameplate.visible = false
	if t == player:
		end(false, "%s has fallen." % player.unit_name)
		return
	var hero_side: bool = att != null and att.faction == "compact"
	if hero_side and t.faction != "compact":
		stats.kos += 1
		if att.kind == "player":
			att.ko_count += 1
		if att.kind == "player" and att.char_id == "elias":
			for a in allies_near(att, 8.0):
				Combat.heal(self, a, a.max_hp * 0.005)
		if stats.kos % 20 == 0:
			add_shards(1)
		if stats.kos % 100 == 0:
			hud.banner("%d KOs" % stats.kos, "", 1.6)
			sfx("capture", 0.7, null)
	if t.kind in ["officer", "hero"]:
		if t.faction != "compact":
			stats.officers += 1
			hud.toast(t.unit_name + " is down", "good")
			add_shards(4)
			if pbonus("officer_heal") > 0.0:
				Combat.heal(self, player, player.max_hp * pbonus("officer_heal"))
			if randf() < 0.04:
				_find_relic()
			sfx("capture", 0.8, null)
			for u in units:
				if u.leader == t and not u.dead:
					u.leader = null
					u.ai.cd += 2.5
					u.atk *= 0.7
					u.spd *= 0.85
			if t.data.get("commander", false):
				stats["commanders"] = int(stats.get("commanders", 0)) + 1
				hud.banner("Enemy commander defeated", t.unit_name, 2.2)
				add_shards(6)
				mission_script.fire("commanderDefeated")
				# their people lose heart: everyone near staggers
				for u2 in query(t.pos, 16.0):
					if not u2.dead and u2.faction == t.faction and u2.kind in ["soldier", "beast"]:
						u2.stun = maxf(u2.stun, 1.2)
		else:
			hud.toast("We lost " + t.unit_name, "bad")
		if t.keeper_of != null:
			_capture_base(t.keeper_of, att.faction if att != null else "neutral")
		if t.officer_id != "":
			mission_script.fire("officerDefeated:" + t.officer_id)
	if t.kind == "boss":
		mission_script.fire("bossDefeated:" + t.boss_id)
		active_boss = null
		add_shards(25)
		if randf() < 0.6:
			_find_relic(2 if t.boss_id in ["aureon", "lensPrime", "zephyrion", "nymra"] else 1)
		hud.banner(t.unit_name + " defeated", t.title, 3.0)
		Music.stinger("victory_sting")
		Music.set_state("battle")
		hitstop = 0.35
		shake(1.0)
		fx.pillar(t.pos3(), 20.0, t.fx_col)
	if t.tag_name != "":
		mission_script.fire("died:" + t.tag_name)
	if t.kind == "civ":
		stats.civ_lost += 1
		if OS.is_debug_build() and autoplay:
			print("[test] refugee lost at %s to %s (%s) t=%.1f" % [t.pos, att.unit_name if att else "?", att.kind if att else "", time])
		mission_script.fire("civLost")
	if hero_side and (t.kind == "officer" or randf() < 0.025):
		_drop_pickup(t.pos, "bun" if randf() < 0.6 else "orb")

func remove_unit(u: Unit) -> void:
	u.dead = true
	u.dead_t = 99.0

func _capture_base(b: Dictionary, by: String) -> void:
	if by == "neutral" or by == "":
		return
	var old: String = b.owner
	world.set_base_owner(b, by)
	b["keeper_u"] = null
	if old != b.owner:
		if b.owner == "compact":
			stats.bases += 1
			add_shards(3)
			hud.toast(b.name + " is ours", "good")
			hud.banner("Base captured", b.name, 2.0)
			sfx("capture", 1.0, null)
		else:
			hud.toast(b.name + " has fallen", "bad")
			sfx("alert", 0.8, null)
		mission_script.fire("baseCaptured:" + b.id)
		mission_script.fire("baseOwner:%s:%s" % [b.id, b.owner])
		schedule(18.0, _respawn_keeper.bind(b))

func _respawn_keeper(b: Dictionary) -> void:
	if b.get("keeper_u") == null and b.owner != "neutral":
		_spawn_keeper(b)

func open_gate(id: String) -> void:
	for w in world.walls:
		if w.get("id") == id and not w.get("open", false):
			world.set_gate_open(id, true)
			hud.toast(w.get("name", "The gate") + " is open", "good")
			sfx("boom", 0.8, null)
			shake(0.3)
			mission_script.fire("gateOpened:" + id)

func schedule(t: float, f: Callable) -> void:
	_scheduled.append([time + t, f])

func _drop_pickup(p: Vector2, type: String) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.28
	sm.height = 0.56
	mi.mesh = sm
	var mat := StandardMaterial3D.new()
	var col := Color(1, 0.8, 0.5) if type == "bun" else Color(0.5, 0.75, 1)
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 1.6
	mi.material_override = mat
	add_child(mi)
	pickups.append({"pos": p, "y": world.height_at(p.x, p.y) + 0.7, "type": type, "t": 0.0, "node": mi})

func objective_target():
	# main objectives first, then optional ones
	var ordered := objectives.filter(func(o): return o.get("main", false))
	ordered.append_array(objectives.filter(func(o): return not o.get("main", false)))
	for o in ordered:
		if o.get("done", false) or o.get("failed", false):
			continue
		var t = o.get("target", null)
		if t is Array and t.size() > 0 and t[0] is String:
			# a list of places: the first base we don't own yet, or the first tag with someone alive
			for item in t:
				var p = _target_of(item)
				if p != null:
					return p
			continue
		if t is Array:
			return Vector2(t[0], t[1])
		if t is String:
			if t.begins_with("base:"):
				var b = base_by_id(t.substr(5))
				if b:
					return Vector2(b.x, b.z)
			# escorts: point at the straggler furthest from safety, not at people already home
			var eg: Array = mission.get("escortGoal", [])
			var best = null
			var bd := -1.0
			for u in tagged(t):
				if u.dead or u.data.get("stilled", false):
					continue
				var d := 0.0
				if eg.size() == 3:
					d = u.pos.distance_to(Vector2(eg[0], eg[1]))
					if d < float(eg[2]):
						continue
				if d > bd:
					bd = d
					best = u.pos
			if best != null:
				return best
	return null

func _target_of(item: String):
	if item.begins_with("base:"):
		var b = base_by_id(item.substr(5))
		if b and b.owner != "compact":
			return Vector2(b.x, b.z)
		return null
	for u in tagged(item):
		if not u.dead:
			return u.pos
	return null

func _find_relic(min_rarity := 1) -> void:
	var id = Progress.roll_relic(min_rarity)
	if id == "" or id in stats.relics:
		return
	stats.relics.append(id)
	var r = Progress.relic(id)
	hud.banner("Relic found", r.get("name", ""), 2.5)
	sfx("capture", 1.0, null)

func end(victory: bool, reason: String) -> void:
	if over or _end_pending:
		return
	for gid in setpieces.gauges:
		print("[test] gauge %s ended at %.0f" % [gid, setpieces.gauges[gid].value])
	if victory and not GameData.scene(mission.get("outro", [])).is_empty():
		_end_pending = true
		await get_tree().create_timer(1.2).timeout
		await play_scene(GameData.scene(mission.outro))
	over = true
	if victory:
		add_shards(10)
	else:
		stats.shards *= 0.5
	stats.shards = floor(stats.shards)
	stats.time = time
	Music.set_state("victory" if victory else "defeat")
	won = victory
	if victory and story_mode and hud.end_hint.begins_with("Enter to play again"):
		hud.end_hint = "Enter for the next chapter, Esc for the title screen" if next_mission() != "" else "Enter or Esc for the title screen"
	hud.show_end(victory, reason, stats)
	finished.emit(victory)

# ---------------------------------------------------------------- main loop
func _physics_process(dt_raw: float) -> void:
	if cine:
		_cine_update(dt_raw)
		for u in units:
			if not u.dead and u.model and not u.data.has("cine_to") and not u.data.has("cine_anim") and u.state != "dead":
				u.model.play("idle")
		return
	if over:
		if Input.is_action_just_pressed("advance"):
			leave.emit(true)
		elif Input.is_action_just_pressed("pause"):
			leave.emit(false)
		_camera(dt_raw)
		return
	var dt := dt_raw
	if hitstop > 0.0:
		hitstop -= dt_raw
		dt = dt_raw * hitstop_scale
	time += dt
	stats.time = time
	for i in range(_scheduled.size() - 1, -1, -1):
		if time >= _scheduled[i][0]:
			var f: Callable = _scheduled[i][1]
			_scheduled.remove_at(i)
			f.call()
	var _pt := Time.get_ticks_usec()
	_rebuild_grid()
	if not player.dead and pbonus("regen") > 0.0 and player.hp < player.max_hp:
		player.hp = minf(player.max_hp, player.hp + player.max_hp * pbonus("regen") * dt)
	mission_script.update(dt)
	setpieces.update(dt)
	if autoplay:
		_autopilot(dt)
	else:
		_player_control(dt)
	_prof("grid+script+player", _pt)
	_pt = Time.get_ticks_usec()
	var cam_p := cam.global_position
	for u in units:
		u.far = u.pos.distance_to(Vector2(cam_p.x, cam_p.z)) > (CROWD_FAR if u.model is CrowdModel else FAR_DIST)
		_tick_status(u, dt)
		if u.dead:
			continue
		if u.kind == "boss":
			BossRunner.update(self, u, dt)
		elif u != player:
			AI.update(self, u, dt)
		if u.state == "atk":
			Combat.update_move(self, u, dt)
		elif u.state == "musou":
			Specials.update_musou(self, u, dt)
	_prof("ai+moves", _pt)
	_pt = Time.get_ticks_usec()
	for u in units:
		_physics(u, dt)
	_prof("physics", _pt)
	_pt = Time.get_ticks_usec()
	_separate()
	_prof("separate", _pt)
	_pt = Time.get_ticks_usec()
	Combat.update_projs(self, dt)
	Combat.update_zones(self, dt)
	_bases(dt)
	_pickups(dt)
	_cleanup(dt)
	_prof("projs+zones+bases", _pt)
	_pt = Time.get_ticks_usec()
	for u in units:
		u.sync_visual(dt)
		if u.model:
			var vis: bool = not u.far or u.kind in ["boss", "officer", "hero", "player"]
			u.model.visible = vis
			u.model.anim.active = vis
	_prof("visuals", _pt)
	combo_t -= dt
	if combo_t <= 0.0:
		combo_n = 0
	_music(dt)
	_camera(dt_raw)

var prof := {}
func _prof(k: String, t0: int) -> void:
	var d := Time.get_ticks_usec() - t0
	var e: Array = prof.get(k, [0, 0])
	prof[k] = [e[0] + d, maxi(e[1], d)]

func _tick_status(u: Unit, dt: float) -> void:
	u.stun = maxf(0.0, u.stun - dt)
	u.inv = maxf(0.0, u.inv - dt)
	u.super_armor = maxf(0.0, u.super_armor - dt)
	u.frozen = maxf(0.0, u.frozen - dt)
	u.art = maxf(0.0, u.art - dt)
	if u.data.has("ember_t"):
		u.data.ember_t -= dt
	if u.burn > 0.0 and not u.dead:
		u.burn -= dt
		u.data["burn_tick"] = u.data.get("burn_tick", 0.0) - dt
		if u.data.burn_tick <= 0.0:
			u.data.burn_tick = 0.5
			Combat.damage_raw(self, u, u.max_hp * 0.012 + 4.0, u.data.get("last_hit_by"))
	if u.dead:
		u.dead_t += dt
		if u.data.has("rag"):
			_ragdoll(u, dt)
		return
	if u.state in ["hit", "down"] and u.stun <= 0.0 and not u.air:
		u.state = "idle"
	if u.state == "dodge":
		u.data["dodge_t"] = u.data.get("dodge_t", 0.0) - dt
		if u.data.dodge_t <= 0.0:
			u.state = "idle"

func _physics(u: Unit, dt: float) -> void:
	var v := u.vel
	if not u.dead and not u.busy() and not u.rooted:
		var k := minf(1.0, dt * 12.0)
		var slow := 1.0
		if u.data.get("slow_t", 0.0) > 0.0:
			u.data.slow_t -= dt
			slow = u.data.get("slow", 0.5)
		u.mv = u.mv.lerp(u.des * slow, k)
		v += u.mv
		if u.face_to != null:
			u.face += angle_difference(u.face, u.face_to) * minf(1.0, dt * 10.0)
		elif u.mv.length() > 0.5:
			u.face += angle_difference(u.face, atan2(u.mv.x, u.mv.y)) * minf(1.0, dt * 10.0)
	else:
		u.mv = Vector2.ZERO
	if u.frozen > 0.0:
		v = u.vel
	u.pos += v * dt
	var fr := minf(1.0, dt * (1.5 if u.air else 7.0))
	u.vel -= u.vel * fr
	var gy := world.height_at(u.pos.x, u.pos.y)
	if u.air or u.y > gy + 0.05 or u.vy > 0.0:
		u.vy -= 30.0 * dt
		u.y += u.vy * dt
		if u.y <= gy:
			u.y = gy
			if u.air and u.vy < -6.0:
				fx.burst(Vector3(u.pos.x, gy + 0.2, u.pos.y), Color(0.55, 0.5, 0.45), 6, 3.0, 6.0)
				if u.kind in ["soldier", "beast"] and not u.dead:
					u.state = "down"
					u.stun = maxf(u.stun, 0.7)
			u.vy = 0.0
			u.air = false
	else:
		u.y = lerpf(u.y, gy, minf(1.0, dt * 20.0))
	if not u.dead:
		world.resolve(u)

func _separate() -> void:
	for u in units:
		if u.dead or u.rooted or u.far:
			continue
		for o in query(u.pos, 2.5):
			if o == u or o.dead:
				continue
			var d: Vector2 = u.pos - o.pos
			var rr: float = u.radius + o.radius
			var d2 := d.length_squared()
			if d2 >= rr * rr or d2 < 0.000001:
				continue
			var dist := sqrt(d2)
			var push := (rr - dist) * (1.0 if o.rooted or o.kind == "boss" else 0.5)
			u.pos += d / dist * push

func _bases(dt: float) -> void:
	for b in world.bases:
		if b.owner == "neutral" or b.get("noSpawn", false):
			continue
		b.spawn_t -= dt
		if b.spawn_t > 0.0:
			continue
		b.spawn_t = float(b.get("rate", 9)) * (1.2 if b.owner == "compact" else 1.0)
		var alive := 0
		for u in units:
			if not u.dead and u.home == b:
				alive += 1
		# the baked crowd can afford a proper musou-sized garrison
		var mx: int = int(int(b.get("max", 8)) * (2.5 * troop_mul() * 0.75 if crowd.ready_ok else 1.0))
		if alive >= mx:
			continue
		var list: Array = b.get("allyTroops", ["compactMilitia", "compactMilitia"]) if b.owner == "compact" else b.get("troops", mission.get("defaultTroops", {}).get(b.owner, ["havenFootman"]))
		for i in mini(int(5 * troop_mul() * 0.6) if crowd.ready_ok else 3, mx - alive):
			var a := randf() * TAU
			var s := spawn_troop(list[randi() % list.size()], Vector2(b.x, b.z) + Vector2(cos(a), sin(a)) * randf_range(2.0, 7.0), b.owner, {"home": b})
			if s:
				var goal = b.get("push", null)
				if goal == null:
					goal = _frontline(b)
				if goal != null:
					s.ai["goal"] = goal + Vector2(randf_range(-5, 5), randf_range(-5, 5))

func _frontline(b: Dictionary):
	var best = null
	var bd := 170.0
	for o in world.bases:
		if o == b or not GameData.hostile(b.owner, o.owner):
			continue
		var d := Vector2(o.x - b.x, o.z - b.z).length()
		if d < bd:
			bd = d
			best = Vector2(o.x, o.z)
	if best == null and b.owner != "compact" and randf() < 0.5:
		return player.pos
	return best

func _pickups(dt: float) -> void:
	for i in range(pickups.size() - 1, -1, -1):
		var k: Dictionary = pickups[i]
		k.t += dt
		var d: float = player.pos.distance_to(k.pos)
		if d < 7.0 and k.t > 0.4:
			k.pos = k.pos.lerp(player.pos, minf(1.0, dt * 6.0))
		if d < 2.4 and k.t > 0.4:
			if k.type == "bun":
				Combat.heal(self, player, player.max_hp * 0.25)
			else:
				player.musou = minf(player.musou_max, player.musou + player.musou_max * 0.5)
			sfx("loot", 0.6, null)
			k.node.queue_free()
			pickups.remove_at(i)
			continue
		if k.t > 40.0:
			k.node.queue_free()
			pickups.remove_at(i)
			continue
		k.node.position = Vector3(k.pos.x, k.y + sin(k.t * 4.0) * 0.15, k.pos.y)

## Death throws the body: it leaves the ground away from whatever killed it, tumbles end over end, bounces
## once and comes to rest lying flat. The crowd has no bones to go limp, so the whole body is what tumbles;
## the knockdown clip runs for a moment first so the limbs are flung out, then holds.
func _start_ragdoll(t: Unit, att) -> void:
	var dir := Vector2(sin(t.face), cos(t.face)) * -1.0
	if att != null and is_instance_valid(att) and att.pos.distance_to(t.pos) > 0.05:
		dir = (t.pos - att.pos).normalized()
	dir = dir.rotated(randf_range(-0.5, 0.5))
	var hard: float = clampf(t.vel.length() / 8.0, 0.0, 1.0)
	var sp := randf_range(3.5, 6.5) + hard * 5.0
	if t.kind in ["soldier", "civ"] and t.model and cam and Ragdoll.can_spawn(t.model, t.pos3(), cam.global_position):
		# near the camera the body is a real one: limbs, weight, the lot
		var tint := Color.WHITE
		if t.model is CrowdModel:
			tint = t.model.tint
		Ragdoll.spawn(self, Ragdoll.body_id(t.model), t.pos3(), t.face, 1.75, tint, Vector3(dir.x * sp, randf_range(3.5, 6.0) + hard * 3.0, dir.y * sp))
		t.model.visible = false
		t.data["rag_body"] = true
		return
	# tumble about the axis across the direction of travel, so it goes head over heels the way it was hit
	var local_dir := dir.rotated(t.face)          # into the unit's own space
	var axis := Vector3(local_dir.y, 0, -local_dir.x).normalized()
	if axis.length() < 0.5:
		axis = Vector3.RIGHT
	t.data["rag"] = {"v": Vector3(dir.x * sp, randf_range(4.0, 7.0) + hard * 3.0, dir.y * sp), "axis": axis,
		"spin": randf_range(5.0, 9.0) * (1.0 if randf() < 0.75 else -1.0), "ang": 0.0, "rest": false, "bounced": false,
		"hold": 0.3, "scale": t.model.scale if t.model else Vector3.ONE}
	t.vy = 0.0
	if t.model:
		if t.model is PropModel:
			t.model.play("down" if t.model.has_clip("down") else "dead", 0.9)
		else:
			# caught mid-flinch and held there: the throw lays the body down, so the falling-over clip must not as well
			t.model.play("hit", 0.5)
			t.data.rag.hold = 0.16
		if t.model is PropModel:
			t.model._down_to = 0.0      # the throw lays it down; no need to tip over as well

func _ragdoll(u: Unit, dt: float) -> void:
	var r: Dictionary = u.data.rag
	if r.hold > 0.0:
		r.hold -= dt
		if r.hold <= 0.0 and u.model and u.model.has_method("set_speed_scale"):
			u.model.set_speed_scale(0.0)
	if not r.rest:
		var v: Vector3 = r.v
		v.y -= 26.0 * dt
		u.pos += Vector2(v.x, v.z) * dt
		u.y += v.y * dt
		r.ang += r.spin * dt
		var gy := world.height_at(u.pos.x, u.pos.y)
		if u.y <= gy:
			u.y = gy
			if not r.bounced and v.y < -4.0:
				r.bounced = true
				v = Vector3(v.x * 0.45, -v.y * 0.28, v.z * 0.45)
				r.spin *= 0.45
				fx.burst(Vector3(u.pos.x, gy + 0.2, u.pos.y), Color(0.55, 0.5, 0.45), 4, 2.5, 4.0)
			else:
				r.rest = true
				# settle onto the nearest way of lying flat
				r["to"] = (roundf((r.ang - PI * 0.5) / PI)) * PI + PI * 0.5
		r.v = v
	else:
		r.ang = lerp_angle(r.ang, r.to, minf(1.0, dt * 10.0))
		u.y = world.height_at(u.pos.x, u.pos.y)
	# turn the body about its middle, not its feet, while it is in the air; about the ground once it lies there
	var lift: float = 0.0 if r.rest else 0.9
	var rot := Basis(r.axis, r.ang)
	var com := Vector3(0, lift * r.scale.y, 0)
	r["basis"] = rot
	r["offset"] = com - rot * com + (Vector3(0, 0.22 * r.scale.y, 0) if r.rest else Vector3.ZERO)
	if u.model and not (u.model is CrowdModel):
		u.model.transform = Transform3D(rot.scaled(r.scale), r.offset)

func _cleanup(_dt: float) -> void:
	for i in range(units.size() - 1, -1, -1):
		var u: Unit = units[i]
		if u.dead and u.dead_t > (6.0 if u.kind in ["boss", "officer", "hero"] else (1.0 if u.data.has("rag_body") else (4.2 if u.data.has("rag") else 2.6))) and u != player:
			units.remove_at(i)
			# AI targets, squads and the mission script may still point at this unit, so keep the
			# (tiny) node and free only the model, which is the expensive part.
			u.visible = false
			u.set_process(false)
			if u.model:
				u.model.queue_free()
				u.model = null

func _music(_dt: float) -> void:
	var threat := 0.0
	for t in query(player.pos, 22.0):
		if not t.dead and hostile(player, t):
			threat += 3.0 if t.kind in ["officer", "boss"] else 1.0
	Music.set_intensity(clampf(threat / 14.0, 0.0, 1.0) + (0.4 if active_boss else 0.0))
	if active_boss == null and Music.state in ["explore", "battle"]:
		# into battle at once, back to the field only after the fighting has been over for a while
		_calm_t = _calm_t + get_physics_process_delta_time() if threat < 1.0 else 0.0
		if threat > 4.0:
			Music.set_state("battle")
		elif _calm_t > 9.0 and mission_script.t > 5.0:
			Music.set_state("explore")

# ---------------------------------------------------------------- player
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not over and not paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		cam_yaw -= e.relative.x * 0.004 * GameData.settings.get("mouse_sens", 1.0)
		cam_h = clampf(cam_h + e.relative.y * 0.01, 1.5, 9.0)
		_mouse_look_t = 1.5

var _mouse_look_t := 0.0

func _input_dir() -> Vector2:
	return Input.get_vector("move_left", "move_right", "move_forward", "move_back")

## You, then the commanders fighting on your side.
func party() -> Array:
	var out := [player]
	for u in units:
		if u != player and not u.dead and u.kind == "hero" and u.faction == "compact" and u.char_id != "":
			out.append(u)
	return out

func _player_control(dt: float) -> void:
	var u := player
	if u.dead:
		return
	var inp := _input_dir()
	cam_yaw += Input.get_axis("cam_left", "cam_right") * dt * 2.4
	# camera-relative movement on the ground plane
	var fwd := Vector2(sin(cam_yaw), cos(cam_yaw))
	var rgt := Vector2(-cos(cam_yaw), sin(cam_yaw))
	var w := rgt * inp.x - fwd * inp.y
	# Tap for lights. Keep the button down and the string ends on the finisher for that step.
	var tap := Input.is_action_just_pressed("attack")
	var fin := false
	if Input.is_action_pressed("attack"):
		_hold_t += dt
		if _hold_t >= HOLD_TIME and not _hold_used:
			_hold_used = true
			fin = true
	else:
		_hold_t = 0.0
		_hold_used = false
	_drive_player(dt, w, tap, fin, Input.is_action_just_pressed("heavy"),
		Input.is_action_just_pressed("dodge"), Input.is_action_pressed("guard"), Input.is_action_just_pressed("musou"),
		Input.is_action_just_pressed("art"))

const HOLD_TIME := 0.24
var _hold_t := 0.0
var _hold_used := false

func _drive_player(dt: float, w: Vector2, atk: bool, fin: bool, hvy: bool, dodge: bool, guard: bool, mus: bool, art: bool) -> void:
	var u := player
	var mag := w.length()
	var ms: Dictionary = cdef.get("moves", {})
	var can_act := not (u.state in ["musou", "hit", "down"] or u.stun > 0.0 or u.frozen > 0.0)
	if dodge and can_act and u.state != "dodge" and (u.state != "atk" or u.atk_p > float(u.move.get("s1", 0.5)) if u.move else true):
		u.state = "dodge"
		u.move = null
		u.data["dodge_t"] = 0.38
		u.inv = 0.32
		var a := atan2(w.x, w.y) if mag > 0.2 else u.face + PI
		if mag > 0.2:
			u.face = a
		u.vel = Vector2(sin(a), cos(a)) * 19.0
		u.model.play("dodge", 0.45, 0.04)
		sfx("dodge", 0.8, null)
		u.combo = 0
		u.data["chain"] = 0
		u.data["hchain"] = 0
		return
	if mus and u.musou >= u.musou_max and u.state != "musou" and u.state != "down":
		Specials.start_musou(self, u, cdef.get("musou", "petalStorm"), u.hp_pct() < 0.2)
		u.stun = 0.0
		return
	if art and can_act and u.art <= 0.0 and u.state != "atk":
		Specials.use_art(self, u, cdef.get("art", ""))
		u.art = u.art_max
		u.model.play_segment("special", 2, 6, 0.4)
		return
	if atk:
		u.queued = "n"
		u.queued_t = 0.0
	if fin:
		u.queued = "c"
		u.queued_t = 0.0
	if hvy:
		u.queued = "h"
		u.queued_t = 0.0
	if u.queued != "":
		u.queued_t += dt
		if u.queued_t > 0.5:
			u.queued = ""
	var in_window: bool = u.state == "atk" and u.move != null and u.atk_p > maxf(0.45, float(u.move.get("s1", 0.5)) - 0.05)
	if u.queued != "" and can_act and (u.state != "atk" or in_window) and u.state != "dodge":
		var tg = auto_target(u, 7.0, 1.4)
		if mag > 0.3:
			u.face = atan2(w.x, w.y)
		elif tg:
			u.face = atan2(tg.pos.x - u.pos.x, tg.pos.y - u.pos.y)
		if u.state != "atk" and u.combo_t <= 0.0:
			u.combo = 0
			u.data["chain"] = 0
			u.data["hchain"] = 0
		var normal: Array = ms.get("normal", [])
		var charge: Array = ms.get("charge", [])
		var heavy: Array = ms.get("heavy", [])
		var chain: int = u.data.get("chain", 0)
		var mv: Dictionary
		var src := "normal"
		var idx := 0
		if u.queued == "h" and not heavy.is_empty():
			# right click: its own three-hit string, and you can cut into it from any light
			idx = int(u.data.get("hchain", 0)) % heavy.size()
			mv = heavy[idx]
			src = "heavy"
			u.data["hchain"] = idx + 1
			u.data["chain"] = 0
			u.combo = 0
		elif u.queued == "c" and not charge.is_empty() and chain > 0:
			# held: the ender that belongs to how many lights you got out first
			idx = clampi(chain - 1, 0, charge.size() - 1)
			mv = charge[idx]
			src = "charge"
			u.combo = 0
			u.data["chain"] = 0
			u.data["hchain"] = 0
			if chain >= normal.size():
				# the whole string, then the ender: it earns a little extra
				mv = mv.duplicate()
				mv["dmg"] = float(mv.get("dmg", 1.0)) * 1.25
		elif u.queued == "c":
			u.queued = ""
			return
		else:
			idx = u.combo % normal.size()
			mv = normal[idx]
			u.combo = (u.combo + 1) % normal.size()
			u.data["chain"] = 1 if idx == 0 else chain + 1
			u.data["hchain"] = 0
		if tg and tg.pos.distance_to(u.pos) > 2.5 and not mv.has("proj"):
			mv = mv.duplicate()
			mv["lunge"] = float(mv.get("lunge", 0.0)) + minf(3.0, tg.pos.distance_to(u.pos) - 2.2)
		Combat.start_move(self, u, mv, src, idx)
		u.queued = ""
		u.guarding = false
		u.combo_t = 0.75
		return
	if u.state == "atk":
		u.combo_t = 0.75
		return
	u.combo_t -= dt
	u.guarding = guard and can_act and u.state != "dodge"
	if not can_act or u.state == "dodge":
		u.des = Vector2.ZERO
		return
	var sp := u.spd * (0.35 if u.guarding else 1.0)
	u.des = w * sp
	u.face_to = null
	if u.guarding:
		var t = auto_target(u, 12.0, 3.2)
		if t:
			u.face_to = atan2(t.pos.x - u.pos.x, t.pos.y - u.pos.y)

## Test pilot used by --autoplay: heads for the current objective and fights whatever is near.
func _autopilot(dt: float) -> void:
	var u := player
	if u.dead:
		return
	var goal = objective_target()
	# a warded boss can't be hurt, so go after whatever is holding the ward up
	if active_boss and is_instance_valid(active_boss) and active_boss.data.get("warded", false):
		for s2 in active_boss.data.get("shield_adds", []):
			if is_instance_valid(s2) and not s2.dead:
				goal = s2.pos
				break
	if goal != null:
		goal = _route_around_walls(u.pos, goal)
	# when parked on the objective (holding a spot), defend the area instead of standing still
	var near = nearest_hostile(u, 24.0 if goal != null and u.pos.distance_to(goal) < 12.0 else 9.0, true)
	if near and near == active_boss and near.data.get("warded", false) and goal != null and u.pos.distance_to(goal) > 3.0:
		near = null
	var w := Vector2.ZERO
	var atk := false
	if near:
		var d: Vector2 = near.pos - u.pos
		if d.length() > 2.8:
			w = d.normalized()
		atk = true
	elif goal != null:
		var d2: Vector2 = goal - u.pos
		if d2.length() > 4.0:
			w = d2.normalized()
	if u.hp_pct() < 0.5:
		u.hp = u.max_hp      # keep the pilot alive so a test run covers the whole mission
	# unstick: if we've barely moved for a few seconds, sidestep
	u.data["pilot_t"] = u.data.get("pilot_t", 0.0) + dt
	if u.data.pilot_t > 3.0:
		if u.pos.distance_to(u.data.get("pilot_p", Vector2.ZERO)) < 1.5 and w.length() > 0.1:
			u.data["pilot_side"] = 1.2
		u.data["pilot_t"] = 0.0
		u.data["pilot_p"] = u.pos
	if u.data.get("pilot_side", 0.0) > 0.0:
		u.data.pilot_side -= dt
		w = w.rotated(PI * 0.5) if int(time) % 2 == 0 else w.rotated(-PI * 0.5)
	var mus := u.musou >= u.musou_max and near != null
	var chain: int = u.data.get("chain", 0)
	var fin := atk and chain >= 3 and randf() < 0.3
	var hvy := atk and not fin and (int(u.data.get("hchain", 0)) in [1, 2] or randf() < 0.012)
	_drive_player(dt, w, atk and not fin and not hvy, fin, hvy, false, false, mus, atk and u.art <= 0.0 and randf() < 0.02)
	if w.length() > 0.1:
		cam_yaw += angle_difference(cam_yaw, atan2(w.x, w.y)) * minf(1.0, dt * 1.5)

# ---------------------------------------------------------------- wall routing
var _wall_rects: Array = []       # closed walls as Rect2, grown a little
var _wall_clusters: Array = []    # Rect2 around each group of touching walls
var _wall_sig := ""

func _refresh_walls() -> void:
	var sig := ""
	for w in world.walls:
		sig += "1" if (w.get("gate", false) and w.get("open_t", 0.0) > 0.6) else "0"
	if sig == _wall_sig and not _wall_rects.is_empty():
		return
	_wall_sig = sig
	_wall_rects.clear()
	for w in world.walls:
		if w.get("gate", false) and w.get("open_t", 0.0) > 0.6:
			continue
		_wall_rects.append(Rect2(Vector2(w.x - w.w * 0.5, w.z - w.d * 0.5), Vector2(w.w, w.d)).grow(0.8))
	# merge walls that touch into one block, so going round one end doesn't walk into the next wall
	_wall_clusters.clear()
	var used := []
	used.resize(_wall_rects.size())
	used.fill(false)
	for i in _wall_rects.size():
		if used[i]:
			continue
		var c: Rect2 = _wall_rects[i]
		used[i] = true
		var grew := true
		while grew:
			grew = false
			for k in _wall_rects.size():
				if not used[k] and c.grow(1.5).intersects(_wall_rects[k]):
					c = c.merge(_wall_rects[k])
					used[k] = true
					grew = true
		_wall_clusters.append(c)

func _seg_blocked(a: Vector2, b: Vector2) -> bool:
	for r in _wall_rects:
		if r.has_point(b):
			return true
		var c := [r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)]
		for i in 4:
			if Geometry2D.segment_intersects_segment(a, b, c[i], c[(i + 1) % 4]) != null:
				return true
	return false

## Where to walk right now to get to `to` without face-planting into a wall.
func route(from: Vector2, to: Vector2) -> Vector2:
	if world.walls.is_empty():
		return to
	_refresh_walls()
	if not _seg_blocked(from, to):
		return to
	var best = null
	var bc := 1e9
	for cl in _wall_clusters:
		var r: Rect2 = cl.grow(2.5)
		for c in [r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)]:
			if from.distance_to(c) < 2.0 or _seg_blocked(from, c):
				continue
			var cost: float = from.distance_to(c) + c.distance_to(to) + (400.0 if _seg_blocked(c, to) else 0.0)
			if cost < bc:
				bc = cost
				best = c
	return best if best != null else to

## AI units cache their detour for a moment so hundreds of them don't all re-plan every frame.
func route_for(u: Unit, to: Vector2) -> Vector2:
	if world.walls.is_empty():
		return to
	var until: float = u.ai.get("wp_until", -1.0)
	var wto = u.ai.get("wp_to", null)
	if time < until and wto != null and (wto as Vector2).distance_to(to) < 5.0:
		var wp: Vector2 = u.ai.wp
		if u.pos.distance_to(wp) > 1.5:
			return wp
	var r := route(u.pos, to)
	u.ai["wp"] = r
	u.ai["wp_to"] = to
	u.ai["wp_until"] = time + 0.5 + randf() * 0.3
	return r

## If a closed wall is in the way, head for the nearest open gate (or the wall's end) first.
func _route_around_walls(from: Vector2, to: Vector2) -> Vector2:
	var rr := route(from, to)
	if rr != to:
		return rr
	for w in world.walls:
		if w.get("gate", false) and w.get("open_t", 0.0) > 0.6:
			continue
		var r := Rect2(Vector2(w.x - w.w * 0.5 - 1.0, w.z - w.d * 0.5 - 1.0), Vector2(w.w + 2.0, w.d + 2.0))
		if not _seg_hits_rect(from, to, r):
			continue
		var best = null
		var bd := 1e9
		for g in world.walls:
			if g.get("gate", false) and g.get("open_t", 0.0) > 0.6:
				var gp := Vector2(g.x, g.z)
				var d := from.distance_to(gp) + gp.distance_to(to)
				if d < bd:
					bd = d
					best = gp
		if best != null:
			# aim a little past the gate so the pilot walks through it
			# aim through the gate to the far side so the pilot never parks in the doorway
			var side := signf(from.y - best.y) if absf(from.y - best.y) > 0.5 else 1.0
			return best - Vector2(0, side * 6.0)
	return to

func _seg_hits_rect(a: Vector2, b: Vector2, r: Rect2) -> bool:
	if r.has_point(a) or r.has_point(b):
		return true
	var c := [r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)]
	for i in 4:
		if Geometry2D.segment_intersects_segment(a, b, c[i], c[(i + 1) % 4]) != null:
			return true
	return false

func _photo_camera() -> bool:
	var u := player
	var f := Vector3(sin(u.face), 0, cos(u.face))
	match photo:
		"hero":
			cam.global_position = u.pos3() + f * 3.2 + Vector3(0.8, 1.5, 0)
			cam.look_at(u.pos3() + Vector3(0, 1.0, 0))
		"crowd":
			cam.global_position = u.pos3() - f * 4.5 + Vector3(0, 3.0, 0)
			cam.look_at(u.pos3() + f * 3.0 + Vector3(0, 1.0, 0))
		"boss":
			cam.global_position = u.pos3() - f * 4.0 + Vector3(-3.5, 3.2, 0)
			cam.look_at(u.pos3() + f * 7.0 + Vector3(0, 1.4, 0))
		"portrait":
			cam.global_position = u.pos3() + f * 1.5 + Vector3(0, 1.5, 0)
			cam.look_at(u.pos3() + Vector3(0, 1.42, 0))
			cam.fov = 34.0
			hud.visible = false
		"who":
			for ou in units:
				if ou.unit_name.begins_with(photo_who):
					var of := Vector3(sin(ou.face), 0, cos(ou.face))
					cam.global_position = ou.pos3() + of * 4.2 + Vector3(1.2, 1.8, 0)
					cam.look_at(ou.pos3() + Vector3(0, 1.0, 0))
					return true
			return false
		"hand":
			var rt := Vector3(f.z, 0, -f.x)
			cam.global_position = u.pos3() + f * 2.0 - rt * 1.6 + Vector3(0, 1.3, 0)
			cam.look_at(u.pos3() + Vector3(0, 1.0, 0))
			cam.fov = 50.0
			hud.visible = false
		"croc":
			var cb: Unit = setpieces.choirboy
			if cb == null:
				return false
			var cf := Vector3(sin(cb.face), 0, cos(cb.face))
			cam.global_position = cb.pos3() + cf * 2.6 + Vector3(cf.z, 0, -cf.x) * 2.6 + Vector3(0, 1.5, 0)
			cam.look_at(cb.pos3() + Vector3(0, 0.4, 0))
		"stilled":
			var st: Array = tagged("__stilled")
			if st.is_empty():
				return false
			var sp: Vector3 = st[st.size() - 1].pos3()
			cam.global_position = sp + Vector3(5.0, 3.0, -7.0)
			cam.look_at(sp + Vector3(0, 1.0, 0))
		"road":
			# stand on a road and look along it: --road=<which> --road-at=<point index>
			var ra := {}
			for a in OS.get_cmdline_user_args():
				if a.begins_with("--road"):
					ra[a.get_slice("=", 0)] = int(a.get_slice("=", 1))
			var rp: PackedVector2Array = world.paths[clampi(ra.get("--road", 0), 0, world.paths.size() - 1)]
			var ri := clampi(ra.get("--road-at", 10), 0, rp.size() - 9)
			var r0 := rp[ri]
			var r1 := rp[ri + 8]
			cam.global_position = Vector3(r0.x, world.height_at(r0.x, r0.y) + 2.6, r0.y)
			cam.look_at(Vector3(r1.x, world.height_at(r1.x, r1.y) + 1.4, r1.y))
			cam.fov = 62.0
			hud.visible = false
		"wide":
			cam.global_position = u.pos3() + Vector3(30, 28, -40)
			cam.look_at(u.pos3() + Vector3(0, 0, -40))
		_:
			return false
	return true

func _camera(dt: float) -> void:
	if photo != "" and _photo_camera():
		world.follow(player.pos3())
		return
	var u := player
	var dist := cam_dist * (0.85 if u.state == "musou" else 1.0)
	var h := cam_h
	if active_boss and not active_boss.dead:
		dist *= 1.25
		h *= 1.2
	# drift behind the player while running forward, like the musou games
	_mouse_look_t -= dt
	if absf(Input.get_axis("cam_left", "cam_right")) < 0.05 and _mouse_look_t <= 0.0 and u.mv.length() > 2.0 and not autoplay:
		cam_yaw += angle_difference(cam_yaw, u.face) * minf(1.0, dt * 0.9)
	if Input.is_action_pressed("lock"):
		cam_yaw += angle_difference(cam_yaw, u.face) * minf(1.0, dt * 8.0)
	var target := Vector3(u.pos.x - sin(cam_yaw) * dist, 0, u.pos.y - cos(cam_yaw) * dist)
	var gy := maxf(world.height_at(target.x, target.z) + 1.5, u.y + h)
	target.y = gy
	cam_pos = cam_pos.lerp(target, minf(1.0, dt * 6.0))
	# never let a bank or a cliff get between the camera and the hero: stay above the ground where the
	# camera is, and lift until the line of sight clears the slope in between
	cam_pos.y = maxf(cam_pos.y, world.height_at(cam_pos.x, cam_pos.z) + 1.4)
	var eye := u.pos3() + Vector3(0, 1.5, 0)
	for k in [0.2, 0.4, 0.6, 0.8]:
		var mid: Vector3 = cam_pos.lerp(eye, k)
		var need: float = world.height_at(mid.x, mid.z) + 0.7
		if mid.y < need:
			cam_pos.y += (need - mid.y) / (1.0 - k)
	shake_a = maxf(0.0, shake_a - dt * 2.2)
	var s := shake_a * shake_a * 0.8
	var off := Vector3(randf_range(-0.5, 0.5) * s, randf_range(-0.5, 0.5) * s, 0)
	cam.global_position = cam_pos + off
	cam.look_at(u.pos3() + Vector3(0, 1.5, 0) + off * 0.5, Vector3.UP)
	world.follow(u.pos3())
