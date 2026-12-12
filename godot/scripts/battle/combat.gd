class_name Combat
extends RefCounted
## Port of src/game/combat.js. All functions take the Battle (B) so they can query units and
## spawn effects. Move dictionaries use the prototype's fields:
##   dmg, range, arc, dur, s0/s1 (strike window), knock, launch, lunge, hits, aoe, line, proj{}, super, freeze...

const FXCOL := {"petal": Color("#ff8ac4"), "wolf": Color("#6ac8ff"), "ice": Color("#bfe8ff"), "fire": Color("#ff7a2a"),
	"forge": Color("#ffb35a"), "light": Color("#fff1b8")}

static func start_move(B, u: Unit, m: Dictionary, src := "", idx := 0) -> void:
	u.state = "atk"
	u.move = m
	u.atk_p = 0.0
	u.move_t = 0.0
	u.hits_done = 0
	u.data["move_src"] = src
	if int(m.get("heavy", 0)) > 0:
		# a heavy swing is committed: light hits will not knock you out of it
		u.super_armor = maxf(u.super_armor, float(m.get("dur", 0.6)) * 0.8)
	B.play_move_anim(u, m, src, idx)
	if m.get("telegraph", false):
		B.fx.ring(u.pos3(), float(m.get("aoe", m.get("range", 3))), Color(1, 0.3, 0.2), float(m.dur) * float(m.get("s0", 0.3)))

static func update_move(B, u: Unit, dt: float) -> void:
	var m = u.move
	if m == null:
		u.state = "idle"
		return
	u.move_t += dt
	var dur: float = maxf(0.05, float(m.get("dur", 0.4)))
	u.atk_p = u.move_t / dur
	var s0: float = m.get("s0", 0.3)
	var s1: float = m.get("s1", 0.55)
	var lunge: float = m.get("lunge", 0.0)
	if lunge != 0.0 and u.atk_p >= s0 * 0.7 and u.atk_p <= s1 and not u.rooted:
		var sp: float = lunge / (dur * (s1 - s0 * 0.7))
		u.pos += Vector2(sin(u.face), cos(u.face)) * sp * dt
	var hits: int = int(m.get("hits", 1))
	while u.hits_done < hits:
		var tick: float = s0 + (s1 - s0) * (float(u.hits_done) / (hits - 1) if hits > 1 else 0.0)
		if u.atk_p >= tick:
			_strike(B, u, m, u.hits_done)
			u.hits_done += 1
		else:
			break
	if u.atk_p >= 1.0:
		u.state = "idle"
		u.move = null

static func _strike(B, u: Unit, m: Dictionary, idx: int) -> void:
	if idx == 0:
		B.sfx(m.get("sfx", "swing"), 1.0 if u.kind == "player" else 0.4, u)
		B.fx.move_fx(u, m)
	if m.has("heal") and idx == 0:
		for a in B.allies_near(u, float(m.get("aoe", 6))):
			heal(B, a, a.max_hp * float(m.heal))
	if m.has("proj"):
		spawn_proj(B, u, m)
		return
	if m.has("line"):
		_line_hit(B, u, m)
		return
	var arc: float = m.get("arc", 2.0)
	var aoe_all := arc >= 6.2
	var c := u.pos
	var R: float = m.get("range", 3.0)
	if m.has("aoe") and not aoe_all:
		c = u.forward(R - float(m.aoe) * 0.5)
		R = m.aoe
	elif m.has("aoe") and aoe_all and R > float(m.aoe) + 1.0:
		c = u.forward(R - float(m.aoe))
		R = m.aoe
	for t in B.query(c, R + 2.0):
		if t.dead or t == u or not B.hostile(u, t):
			continue
		var d2 = (t.pos - c).length_squared()
		var rr: float = R + t.radius
		if d2 > rr * rr and d2 > (R + 1.2) * (R + 1.2):
			continue
		if not aoe_all and not m.has("aoe"):
			var ang := atan2(t.pos.x - u.pos.x, t.pos.y - u.pos.y)
			if absf(angle_difference(u.face, ang)) > arc * 0.5 + 0.25 and d2 > 1.5:
				continue
		if absf(t.y - u.y) > 4.0 + R * 0.3:
			continue
		apply_hit(B, u, t, m, 1.0 / maxf(1.0, float(m.get("hits", 1)) * 0.55))

static func _line_hit(B, u: Unit, m: Dictionary) -> void:
	var length: float = m.line
	var w: float = m.get("aoe", 2.5)
	var f := Vector2(sin(u.face), cos(u.face))
	for t in B.query(u.pos + f * length * 0.5, length * 0.5 + w):
		if t.dead or not B.hostile(u, t):
			continue
		var d: Vector2 = t.pos - u.pos
		var along := d.dot(f)
		var side := absf(d.x * f.y - d.y * f.x)
		if along > -1.0 and along < length and side < w:
			apply_hit(B, u, t, m, 1.0)

static func is_hero_side(u) -> bool:
	return u.kind in ["player", "hero", "summon", "pet"]

## Returns true if the hit landed (not blocked / not immune).
static func apply_hit(B, att, t: Unit, m: Dictionary, mult := 1.0) -> bool:
	if t.dead or t.inv > 0.0:
		return false
	var hero_att := is_hero_side(att)
	var att_face: float = att.face
	# frontal guard
	var wants_guard := t.guarding or (t.guard_rate > 0.0 and t.state != "atk" and t.stun <= 0.0 and randf() < t.guard_rate * (0.5 if t.kind == "boss" else 1.0))
	if wants_guard:
		var ang := atan2(att.pos.x - t.pos.x, att.pos.y - t.pos.y)
		if absf(angle_difference(t.face, ang)) < 1.2 and not m.get("unblockable", false):
			var gd: float = att.atk * float(m.get("dmg", 1.0)) * mult * (1.6 if m.get("super", 0) else 1.0)
			t.guard_hp -= gd * (0.6 if t.kind == "player" else 0.35)
			B.fx.burst(t.pos3() + Vector3(sin(t.face) * 0.6, 1.2, cos(t.face) * 0.6), Color(1, 0.95, 0.7), 8, 5.0)
			B.sfx("clang", 0.8 if hero_att or t.kind == "player" else 0.3, t)
			if t.guard_hp <= 0.0 and not (t.kind == "player" and t.data.get("unbreakable_guard", false)):
				t.guard_hp = 100.0
				t.guarding = false
				t.stun = 1.1
				t.state = "hit"
				B.pop_text(t, "Guard break", Color("#ffd060"))
			else:
				t.vel += Vector2(sin(att_face), cos(att_face)) * 2.0
				return false
	var dmg: float = att.atk * float(m.get("dmg", 1.0)) * mult * randf_range(0.92, 1.08)
	dmg *= B.dmg_mul(att, t, m)
	if att.faction == "compact" and att != B.player and B.player and att.pos.distance_to(B.player.pos) < 12.0:
		dmg *= 1.0 + B.pbonus("ally_atk")
	var crit := false
	var crit_ch: float = att.data.get("crit", 0.05) + (0.25 if t.frozen > 0.0 else 0.0)
	if hero_att and randf() < crit_ch:
		crit = true
		dmg *= 1.75
	dmg *= 60.0 / (60.0 + t.def)
	if not hero_att and t.kind in ["player", "hero"]:
		dmg *= B.enemy_dmg_mul
	if t.kind == "player":
		dmg *= maxf(0.3, 1.0 + B.pbonus("dmg_taken"))
	dmg = maxf(1.0, round(dmg))
	if B.civ_safe(t):
		dmg = 0.0
	t.hp -= dmg
	t.flash_t = 0.09
	if B.setpieces.any_stilled:
		B.setpieces.noise(t.pos, 3.0 if str(att.data.get("move_src", "")) == "musou" else 1.2)
	t.data["last_hit_by"] = att
	if m.has("freeze"):
		t.frozen = maxf(t.frozen, float(m.freeze) * (0.3 if t.kind == "boss" else 1.0))
	if m.has("burn"):
		t.burn = maxf(t.burn, float(m.burn))
	if m.get("stagger", 0) and t.kind != "boss":
		t.stun = maxf(t.stun, 0.5)
	# reactions
	var knock: float = m.get("knock", 2.0)
	var launch: float = m.get("launch", 0.0)
	var heavy := knock >= 7.0 or launch > 0.0
	var armored = t.super_armor > 0.0 or t.kind == "boss" or (t.kind == "player" and t.state == "atk" and t.data.get("super_armor", false) and not heavy)
	if not armored and t.hp > 0.0:
		var kb := knock * (0.5 if t.kind in ["officer", "hero"] else 1.0) * (0.0 if t.rooted else 1.0)
		t.vel = Vector2(sin(att_face), cos(att_face)) * kb * 1.5
		if launch > 0.0 and t.kind != "officer" and not t.rooted:
			t.vy = launch
			t.air = true
		elif launch > 0.0 and t.kind == "officer":
			t.vy = launch * 0.45
			t.air = true
		if t.state == "atk" and t.kind not in ["soldier", "beast"]:
			t.poise += dmg
			if t.poise >= t.max_hp * 0.04:
				t.poise = 0.0
				t.move = null
				t.state = "hit"
				t.stun = 0.35
				B.play_react(t, "hit")
		else:
			t.move = null
			var down := heavy and t.kind in ["soldier", "beast", "civ"]
			t.state = "down" if down else "hit"
			t.stun = 0.9 if heavy else 0.32
			t.down_t = 0.0
			B.play_react(t, t.state)
	elif t.kind == "boss":
		t.poise += dmg
		if t.poise > t.max_hp * 0.05 and not t.rooted:
			t.poise = 0.0
			t.move = null
			t.state = "hit"
			t.stun = 0.7
			t.data["boss_act"] = null
			B.play_react(t, "hit")
			B.pop_text(t, "Stagger", Color.WHITE)
	# feedback
	var hp3 := t.pos3() + Vector3(0, 1.2 * t.scale.y, 0)
	if hero_att:
		if not (att is Unit and B.fx.themed_hit(att, hp3, crit)) or crit:
			B.fx.burst(hp3, Color(1, 0.9, 0.5) if crit else att.fx_col, 12 if crit else 6, 7.0)
		if att.kind == "player":
			B.add_combo()
			att.musou = minf(att.musou_max, att.musou + float(m.get("musouGain", 1.2)) * (1.0 + B.pbonus("musou_gain")))
			B.hitstop = maxf(B.hitstop, 0.06 if crit else 0.028)
			if crit:
				B.shake(0.15)
		if att.kind == "player" or t.kind != "soldier":
			B.dmg_number(t, int(dmg), crit, att.kind == "player")
		B.sfx("crit" if crit else "hit", 0.9 if att.kind == "player" else 0.25, t)
	elif t.kind == "player":
		t.musou = minf(t.musou_max, t.musou + dmg * 0.04)
		B.dmg_number(t, int(dmg), false, false, true)
		B.shake(minf(0.4, dmg / 150.0))
		B.sfx("hurt", 0.8, t)
		B.on_player_hurt(dmg)
	if t.hp <= 0.0:
		B.kill(t, att)
	return true

static func damage_raw(B, t: Unit, dmg: float, att = null) -> void:
	if t.dead or t.inv > 0.0 or B.civ_safe(t):
		return
	dmg = maxf(1.0, round(dmg * 60.0 / (60.0 + t.def)))
	t.hp -= dmg
	t.flash_t = 0.06
	if t.kind == "player":
		B.dmg_number(t, int(dmg), false, false, true)
	if t.hp <= 0.0:
		B.kill(t, att)

static func heal(B, u: Unit, amt: float) -> void:
	if u.dead:
		return
	var h := minf(u.max_hp - u.hp, amt)
	if h <= 0.0:
		return
	u.hp += h
	if u.kind in ["player", "hero"]:
		B.pop_text(u, "+%d" % int(h), Color("#8aff9a"))

# ---------------------------------------------------------------- projectiles
const PCOL := {"arrow": Color(1, 0.95, 0.85), "iceArrow": Color(0.7, 0.9, 1), "fireball": Color(1, 0.5, 0.15),
	"bigFire": Color(1, 0.45, 0.1), "bolt": Color(1, 0.9, 0.6), "hexbolt": Color(0.75, 0.5, 1), "lightOrb": Color(1, 0.95, 0.7)}

static func spawn_proj(B, u: Unit, m: Dictionary) -> void:
	var p: Dictionary = m.proj
	var n: int = int(p.get("count", 1))
	var spread: float = p.get("spread", 0.0)
	var aim := u.face
	if u.kind == "player" and not p.get("noAim", false):
		var tg = B.auto_target(u, float(m.get("range", 20)), 0.7)
		if tg:
			aim = atan2(tg.pos.x - u.pos.x, tg.pos.y - u.pos.y)
	for i in n:
		var a := aim + ((float(i) / (n - 1) - 0.5) * spread * 2.0 if n > 1 else 0.0)
		if not is_hero_side(u):
			a += randf_range(-0.04, 0.04)
		var speed: float = p.get("speed", 30.0)
		var pr := {
			"pos": u.pos + Vector2(sin(a), cos(a)) * 0.8, "y": u.y + 1.3 * u.scale.y,
			"vel": Vector2(sin(a), cos(a)) * speed, "vy": 7.0 if p.get("arc", false) else 0.0,
			"grav": 16.0 if p.get("arc", false) else 0.0, "owner": u, "faction": u.faction, "m": m,
			"kind": p.get("kind", "arrow"), "life": float(m.get("range", 20)) / speed * 1.15 + (0.6 if p.get("arc", false) else 0.0),
			"size": float(p.get("size", 1.0)), "pierce": int(p.get("pierce", 0)), "hit": {}, "explode": float(p.get("explode", 0.0)),
			"homing": float(p.get("homing", 0.0)),
		}
		pr["node"] = B.fx.projectile(pr.kind, PCOL.get(pr.kind, Color.WHITE), pr.size)
		B.projs.append(pr)

static func update_projs(B, dt: float) -> void:
	for i in range(B.projs.size() - 1, -1, -1):
		var p: Dictionary = B.projs[i]
		p.life -= dt
		if p.homing > 0.0:
			var tg = B.nearest_hostile_pos(p.pos, p.faction, 14.0)
			if tg:
				var cur := atan2(p.vel.x, p.vel.y)
				var want := atan2(tg.pos.x - p.pos.x, tg.pos.y - p.pos.y)
				var na := cur + clampf(angle_difference(cur, want), -3.0 * dt, 3.0 * dt)
				p.vel = Vector2(sin(na), cos(na)) * p.vel.length()
		p.vy -= p.grav * dt
		p.pos += p.vel * dt
		p.y += p.vy * dt
		var gy: float = B.world.height_at(p.pos.x, p.pos.y)
		var done: bool = p.life <= 0.0 or (p.grav > 0.0 and p.y < gy + 0.2)
		if not done and p.grav == 0.0:
			for t in B.query(p.pos, 2.5):
				if t.dead or p.hit.has(t.id) or not GameData.hostile(p.faction, t.faction):
					continue
				var rr: float = t.radius + 0.4 * p.size
				if (t.pos - p.pos).length_squared() > rr * rr or absf(p.y - t.y - 1.0) > 2.2 * t.scale.y:
					continue
				p.hit[t.id] = true
				var att: Unit = p.owner
				var of := att.face
				att.face = atan2(p.vel.x, p.vel.y)
				apply_hit(B, att, t, p.m, 1.0)
				att.face = of
				if p.explode > 0.0 or p.pierce <= 0:
					done = true
					break
				p.pierce -= 1
		var node: Node3D = p.node
		if done:
			if p.explode > 0.0:
				_explode(B, p)
			else:
				B.fx.burst(Vector3(p.pos.x, p.y, p.pos.y), PCOL.get(p.kind, Color.WHITE), 4, 3.0)
			node.queue_free()
			B.projs.remove_at(i)
			continue
		node.position = Vector3(p.pos.x, p.y, p.pos.y)
		node.rotation.y = atan2(p.vel.x, p.vel.y)

static func _explode(B, p: Dictionary) -> void:
	var r: float = p.explode
	var at := Vector3(p.pos.x, p.y, p.pos.y)
	B.fx.explosion(at, r, Color(1, 0.6, 0.2))
	B.shake(0.3)
	B.sfx("boom", 0.6, null)
	var att: Unit = p.owner
	var of := att.face
	var m: Dictionary = p.m.duplicate()
	m["knock"] = 7.0
	m["launch"] = 6.0
	for t in B.query(p.pos, r + 1.0):
		if t.dead or not GameData.hostile(p.faction, t.faction):
			continue
		if (t.pos - p.pos).length() > r + t.radius:
			continue
		att.face = atan2(t.pos.x - p.pos.x, t.pos.y - p.pos.y)
		apply_hit(B, att, t, m, 1.0)
	att.face = of

# ---------------------------------------------------------------- telegraphed zones (bosses)
static func add_zone(B, z: Dictionary) -> void:
	z["t"] = 0.0
	if not z.has("col"):
		z["col"] = Color(1, 0.35, 0.25)
	elif z.col is String:
		z["col"] = Color.html(z.col)
	z["hit"] = {}
	z["node"] = B.fx.zone_marker(z)
	B.zones.append(z)

static func _in_zone(z: Dictionary, t: Unit) -> bool:
	if z.kind == "line" or z.kind == "beam":
		var f := Vector2(sin(z.ang), cos(z.ang))
		var d: Vector2 = t.pos - z.pos
		var al := d.dot(f)
		return al > -1.0 and al < z.len and absf(d.x * f.y - d.y * f.x) < z.w + t.radius
	return (t.pos - z.pos).length() < z.r + t.radius

const PERSIST := ["still", "pollen", "web", "pull", "beam"]

static func update_zones(B, dt: float) -> void:
	for i in range(B.zones.size() - 1, -1, -1):
		var z: Dictionary = B.zones[i]
		z.t += dt
		var delay: float = z.get("delay", 0.0)
		B.fx.update_zone_marker(z, clampf(z.t / maxf(0.01, delay), 0.0, 1.0))
		if z.t < delay:
			continue
		var kind: String = z.kind
		if kind in PERSIST:
			_persist(B, z, dt)
			if z.t > delay + float(z.get("dur", 3.0)) or z.get("shattered", false):
				z.node.queue_free()
				B.zones.remove_at(i)
			continue
		if kind == "ring":
			if _ring(B, z, dt):
				z.node.queue_free()
				B.zones.remove_at(i)
			continue
		if not z.get("done", false):
			z["done"] = true
			for t in B.query(z.pos, float(z.get("r", z.get("len", 10.0))) + 4.0):
				if t.dead or not GameData.hostile(z.faction, t.faction) or t.inv > 0.0 or not _in_zone(z, t):
					continue
				_zone_hit(B, z, t, z.pos, {"dmg": z.get("dmg", 1.0), "knock": z.get("knock", 6.0), "launch": z.get("launch", 5.0), "unblockable": z.get("unblockable", false)})
			B.fx.zone_burst(z)
			B.shake(0.18)
			B.sfx("heavy", 0.5, null)
		if z.t > delay + 0.15:
			z.node.queue_free()
			B.zones.remove_at(i)

static func _zone_hit(B, z: Dictionary, t: Unit, from: Vector2, m: Dictionary) -> void:
	var att = z.get("owner")
	if att == null or not is_instance_valid(att) or att.dead:
		att = B.zone_attacker(z)
	var of: float = att.face
	att.face = atan2(t.pos.x - from.x, t.pos.y - from.y)
	apply_hit(B, att, t, m, 1.0)
	att.face = of

## Fields that last a while: stillness (slow + drain Musou), pollen, webs (heavy slow), pulls, sweeping beams.
static func _persist(B, z: Dictionary, dt: float) -> void:
	var kind: String = z.kind
	z["tick"] = z.get("tick", 0.0) - dt
	var tick: bool = z.tick <= 0.0
	if tick:
		z.tick = 0.5
	if kind == "beam":
		z.ang += float(z.get("turn", 1.0)) * dt
		z.node.rotation.y = z.ang
	var R: float = z.get("r", z.get("len", 10.0))
	for t in B.query(z.pos, R + 3.0):
		if t.dead or not GameData.hostile(z.faction, t.faction) or not _in_zone(z, t):
			continue
		match kind:
			"still", "pollen":
				t.data["slow_t"] = 0.25
				t.data["slow"] = 0.45
				t.musou = maxf(0.0, t.musou - 7.0 * dt)
				if tick and t.inv <= 0.0:
					damage_raw(B, t, float(z.get("dmg", 8.0)), z.get("owner"))
			"web":
				t.data["slow_t"] = 0.25
				t.data["slow"] = 0.2
			"pull":
				var d: Vector2 = z.pos - t.pos
				if d.length() > 1.0 and not t.rooted:
					t.pos += d.normalized() * float(z.get("force", 8.0)) * dt
			"beam":
				var last: float = t.data.get("beam_hit", -9.0)
				if B.time - last > 0.4 and t.inv <= 0.0:
					t.data["beam_hit"] = B.time
					_zone_hit(B, z, t, z.pos, {"dmg": z.get("dmg", 0.5), "knock": 3.0, "launch": 0.0, "unblockable": true})

## An expanding shockwave: anything on the wavefront gets launched unless it's dodging (i-frames).
static func _ring(B, z: Dictionary, _dt: float) -> bool:
	var r: float = (z.t - float(z.get("delay", 0.5))) * float(z.get("speed", 12.0))
	var maxr: float = z.get("maxR", 30.0)
	z.node.scale = Vector3(maxf(0.1, r), 1.0, maxf(0.1, r))
	for t in B.query(z.pos, r + 2.0):
		if t.dead or not GameData.hostile(z.faction, t.faction) or z.hit.has(t.id) or t.inv > 0.0 or t.air:
			continue
		var d: float = t.pos.distance_to(z.pos)
		if d > r - 1.2 and d < r + 0.6:
			z.hit[t.id] = true
			_zone_hit(B, z, t, z.pos, {"dmg": z.get("dmg", 1.2), "knock": z.get("knock", 8.0), "launch": z.get("launch", 6.0), "unblockable": true})
	return r >= maxr
