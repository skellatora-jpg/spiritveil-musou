class_name SetPieces
extends RefCounted
## Mission mechanics that are more than "take the base": gauges you have to manage, people the
## Stillness has frozen who wake up to noise, and creatures that follow you about.
##
## Mission actions (data/campaign.json):
##   {"gauge": {"id","label","value":0,"max":100,"rate":0.0,"color":"#ff8ac4",
##              "zone":[x,z,r],"zoneRate":3.0,     standing in the zone adds zoneRate per second
##              "show":"time"}}                    show the seconds left instead of a percentage
##   {"gaugeRate": [id, rate]}   {"gaugeAdd": [id, amount]}   {"gaugeOff": id}
##   {"noise": [x, z, radius, amount]}             wake the stilled around a point (bells, explosions)
##   {"follower": tag}                             units with this tag trail the player
## Signals: gauge:<id>:full, gauge:<id>:empty, woken:<tag>:<n>, and "near:<tagA>:<tagB>" via {"near":[a,b,dist]}.

var B
var gauges := {}          # id -> dict
var order: Array = []
var followers: Array = []
var woken := {}           # tag -> count
var _rings := {}
var any_stilled := false
var choirboy: Unit
var _bite := 0.0
var _chomp_cd := 0.0
const WAKE_AT := 10.0
const NAMES := ["Liss", "Torin", "Harl", "Mara", "Leo", "Kael", "Anselm", "Edda", "Wren", "Tobin", "Iris", "Orla", "Bram", "Nessa"]

func _init(b) -> void:
	B = b

func add_gauge(g: Dictionary) -> void:
	var keep: float = gauges[str(g.id)].value if gauges.has(str(g.id)) and not g.has("value") else float(g.get("value", 0.0))
	if _rings.has(str(g.id)):
		_rings[str(g.id)].queue_free()
		_rings.erase(str(g.id))
	var d := {"id": str(g.id), "label": str(g.get("label", "")), "value": keep,
		"max": float(g.get("max", 100.0)), "rate": float(g.get("rate", 0.0)), "color": str(g.get("color", "#ff8ac4")),
		"zone": g.get("zone", []), "zoneRate": float(g.get("zoneRate", 0.0)), "show": str(g.get("show", "")),
		"done": false, "in_zone": false}
	gauges[d.id] = d
	if not d.id in order:
		order.append(d.id)
	if d.zone.size() >= 3:
		_ring(d)
	B.hud.set_gauges(self)

func remove_gauge(id: String) -> void:
	gauges.erase(id)
	order.erase(id)
	if _rings.has(id):
		_rings[id].queue_free()
		_rings.erase(id)
	B.hud.set_gauges(self)

## A glowing ring on the ground showing where to stand.
func _ring(d: Dictionary) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = float(d.zone[2]) - 0.35
	tm.outer_radius = float(d.zone[2])
	mi.mesh = tm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(d.color)
	m.albedo_color.a = 0.75
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mi.material_override = m
	mi.scale.y = 0.15
	B.add_child(mi)
	var p := Vector2(d.zone[0], d.zone[1])
	mi.global_position = Vector3(p.x, B.world.height_at(p.x, p.y) + 0.25, p.y)
	_rings[d.id] = mi

func update(dt: float) -> void:
	var p: Unit = B.player
	for id in order:
		var g: Dictionary = gauges[id]
		if g.done:
			continue
		var r: float = g.rate
		g.in_zone = false
		if g.zone.size() >= 3 and p and not p.dead and p.pos.distance_to(Vector2(g.zone[0], g.zone[1])) <= float(g.zone[2]):
			r += g.zoneRate
			g.in_zone = true
		g.value = clampf(g.value + r * dt, 0.0, g.max)
		if g.value >= g.max:
			g.done = true
			print("[test] gauge %s full t=%.1f" % [id, B.time])
			B.mission_script.fire("gauge:%s:full" % id)
		elif g.value <= 0.0 and r < 0.0 and g.zone.size() < 3:
			g.done = true
			B.mission_script.fire("gauge:%s:empty" % id)
		if _rings.has(id):
			_rings[id].rotation.y += dt * (1.6 if g.in_zone else 0.4)
	# followers keep to your heel
	if p and not p.dead:
		for u in followers:
			if is_instance_valid(u) and not u.dead:
				var back := Vector2(-sin(p.face), -cos(p.face)) * 4.0
				u.ai["post"] = p.pos + back
	_choirboy(dt)
	_mossbit(dt)
	# the stilled stay exactly where they are
	for u in B.tagged("__stilled"):
		if is_instance_valid(u) and not u.dead and u.data.get("stilled", false):
			u.inv = 1.0
			u.vel = Vector2.ZERO

var mossbit: Unit
var _moss_owner: Unit
var _moss_t := 35.0
var _moss_look := 0.0

## Mossbit turns up wherever Gwynir is, keeps to her left heel, and every so often comes back with a shard
## that definitely belonged to somebody.
func _mossbit(dt: float) -> void:
	if mossbit == null:
		_moss_look -= dt
		if _moss_look > 0.0 or not ResourceLoader.exists("res://assets/characters/mossbit/mossbit.glb"):
			return
		_moss_look = 2.0
		for u in B.units:
			if not u.dead and u.char_id == "gwynir":
				_moss_owner = u
				mossbit = B.spawn_mossbit(u.pos + Vector2(1.5, 0))
				break
		return
	var o := _moss_owner
	if not is_instance_valid(o) or not is_instance_valid(mossbit):
		return
	var m := mossbit
	m.inv = 1.0
	m.hp = m.max_hp
	var goal: Vector2 = o.pos + Vector2(-sin(o.face), -cos(o.face)) * 1.2 - Vector2(cos(o.face), -sin(o.face)) * 2.2
	var d: Vector2 = goal - m.pos
	var moving := d.length() > 0.8
	if moving:
		var spd := 9.0 if d.length() < 25.0 else 30.0
		m.pos += d.normalized() * minf(spd * dt, d.length() - 0.7)
		m.face = lerp_angle(m.face, atan2(d.x, d.y), minf(1.0, dt * 8.0))
	else:
		m.face = lerp_angle(m.face, o.face, minf(1.0, dt * 3.0))
	m.y = B.world.height_at(m.pos.x, m.pos.y)
	m.model.play("run" if moving else "idle")
	_moss_t -= dt
	if _moss_t <= 0.0 and o == B.player and not o.dead:
		_moss_t = 40.0
		B.stats.shards += 2
		m.model.kick()
		B.fx.text(m.pos3() + Vector3(0, 1.2, 0), "Mossbit found 2 shards", Color("#a8e0ff"), 34, 1.2, 1.6)

## Choirboy trails whoever is in charge. Near a Saint with a censer he stops following and starts eating.
func _choirboy(dt: float) -> void:
	var c := choirboy
	if c == null or not is_instance_valid(c) or B.player == null:
		return
	c.inv = 1.0
	c.hp = c.max_hp
	var p: Unit = B.player
	# off the right shoulder, so he never sits between the camera and the hero
	var goal: Vector2 = p.pos + Vector2(-sin(p.face), -cos(p.face)) * 1.5 + Vector2(cos(p.face), -sin(p.face)) * 4.0
	var boss: Unit = B.active_boss if B.active_boss and is_instance_valid(B.active_boss) and not B.active_boss.dead and B.active_boss.data.get("censer", false) else null
	if boss and c.pos.distance_to(boss.pos) < 22.0:
		goal = boss.pos
	var d: Vector2 = goal - c.pos
	var stop := 3.0 if boss and goal == boss.pos else 1.5
	var moving := d.length() > stop
	if moving:
		# he is quick over a short distance and sulks over a long one
		var spd := 7.5 if d.length() < 30.0 else 14.0
		c.pos += d.normalized() * minf(spd * dt, d.length() - stop + 0.01)
		c.face = lerp_angle(c.face, atan2(d.x, d.y), minf(1.0, dt * 6.0))
	c.y = B.world.height_at(c.pos.x, c.pos.y)
	c.model.gait = (2.0 if d.length() > 14.0 else 1.0) if moving else 0.0
	_chomp_cd -= dt
	if boss and c.pos.distance_to(boss.pos) < 4.2:
		_bite += dt
		if _chomp_cd <= 0.0:
			_chomp_cd = 0.7
			c.model.kick()
			B.fx.text(boss.pos3() + Vector3(0, 2.6, 0), "CHOMP", Color("#b8ff7a"), 46, 1.2, 0.7)
			B.sfx("hit", 0.8, c)
		if _bite >= 2.4:
			boss.data["censer"] = false
			boss.data["warded"] = false
			boss.stun = 3.5
			boss.hp = maxf(boss.max_hp * 0.42, boss.hp - boss.max_hp * 0.12)
			c.model.glow(Color("#ffd86a"))
			B.fx.ring(boss.pos3(), 10.0, Color("#ffd86a"))
			B.fx.burst(boss.pos3() + Vector3(0, 1.4, 0), Color("#ffd86a"), 24, 9.0)
			B.shake(0.7)
			B.sfx("boom", 1.0, boss)
			B.hud.banner("The censer is gone", "Choirboy looks very pleased", 2.4)
			print("[test] censer eaten t=%.1f" % B.time)
			B.mission_script.fire("censer:eaten")
	elif _chomp_cd <= 0.0 and not moving:
		# between jobs he snaps at whatever wanders close
		var near = B.nearest_hostile(p, 4.0)
		if near and near.kind in ["soldier", "beast"] and c.pos.distance_to(near.pos) < 5.0:
			_chomp_cd = 2.2
			c.model.kick()
			c.face = atan2(near.pos.x - c.pos.x, near.pos.y - c.pos.y)
			near.stun = maxf(near.stun, 1.2)
			B.fx.text(near.pos3() + Vector3(0, 2.2, 0), "snap", Color("#b8ff7a"), 34, 1.0, 0.6)

## Something loud happened here. The stilled nearby stir, and wake once they have heard enough.
func noise(at: Vector2, amount: float, radius := 12.0) -> void:
	for u in B.tagged("__stilled"):
		if not is_instance_valid(u) or u.dead or not u.data.get("stilled", false):
			continue
		if u.pos.distance_to(at) > radius:
			continue
		u.data["wake"] = float(u.data.get("wake", 0.0)) + amount
		if float(u.data.wake) >= WAKE_AT:
			_wake(u)
		elif randf() < 0.15:
			B.fx.text(u.pos3() + Vector3(0, 2.2, 0), "...", Color(1, 1, 0.9), 30, 0.8, 0.8)

func _wake(u: Unit) -> void:
	u.data["stilled"] = false
	u.data["ghost"] = false
	u.inv = 1.5
	if u.model and u.model.has_method("set_tint"):
		u.model.set_tint(Color("#8a6a4a"), 0.85)
	if u.model and u.model.has_method("set_speed_scale"):
		u.model.set_speed_scale(1.0)
	var nm: String = NAMES[u.id % NAMES.size()]
	B.fx.text(u.pos3() + Vector3(0, 2.4, 0), nm + "!", Color("#ffd9ea"), 40, 1.2, 1.4)
	B.fx.burst(u.pos3() + Vector3(0, 1.2, 0), Color("#ffd9ea"), 10, 5.0)
	var tag: String = u.data.get("wake_tag", "")
	woken[tag] = int(woken.get(tag, 0)) + 1
	print("[test] woken %s %d t=%.1f" % [tag, woken[tag], B.time])
	for i in range(1, int(woken[tag]) + 1):
		B.mission_script.signals["woken:%s:%d" % [tag, i]] = true
	B.hud.refresh_objectives()

func still(u: Unit, tag: String) -> void:
	u.data["stilled"] = true
	u.data["wake_tag"] = tag
	u.data["wake"] = 0.0
	B._tag("__stilled", u)
	u.tag_name = tag
	u.data["ghost"] = true
	any_stilled = true
	u.ai["need_escort"] = false
	if u.model and u.model.has_method("set_speed_scale"):
		u.model.set_speed_scale(0.0)
	if u.model and u.model.has_method("set_tint"):
		u.model.set_tint(Color(1.0, 0.97, 0.8), 0.85, Color(0.5, 0.45, 0.25))
