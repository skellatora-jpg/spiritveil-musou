class_name AI
extends RefCounted
## Port of src/game/ai.js. Musou crowd feel: soldiers ring the player, but only a few
## hold an "attack token" at once, so the player gets swarmed without getting stun-locked.

const MAX_TOKENS := 4

static var Bref = null

static func steer(u: Unit, target: Vector2, mul := 1.0, stop := 0.6) -> float:
	if Bref != null and u.kind != "civ" and u.pos.distance_squared_to(target) > 9.0:
		target = Bref.route_for(u, target)
	var d := target - u.pos
	var dist := d.length()
	if dist < stop:
		u.des = Vector2.ZERO
		return dist
	u.des = d / dist * u.spd * mul
	u.face_to = atan2(d.x, d.y)
	return dist

static func face_target(u: Unit, t: Unit) -> void:
	u.face = atan2(t.pos.x - u.pos.x, t.pos.y - u.pos.y)

static func pick_target(B, u: Unit, r: float):
	var p: Unit = B.player
	if p and not p.dead and B.hostile(u, p) and p.pos.distance_to(u.pos) < minf(r, 16.0):
		return p
	var t = B.nearest_hostile(u, r, false, true)
	if t == null:
		# refugees are only fair game up close, so escorts are winnable
		var c = B.nearest_hostile(u, minf(r, 9.0))
		if c != null and c.kind == "civ" and B.player.pos.distance_to(c.pos) < 45.0:
			return c
	return t

static func release_token(B, u: Unit) -> void:
	if u.ai.token:
		u.ai.token = false
		B.tokens -= 1

static func update(B, u: Unit, dt: float) -> void:
	Bref = B
	u.des = Vector2.ZERO
	u.face_to = null
	if u.data.has("down_until") and B.time >= float(u.data.down_until):
		u.data.erase("down_until")
		u.hp = u.max_hp * 0.5
		u.stun = 0.0
		u.state = "idle"
		u.inv = 2.0
		B.hud.toast(u.unit_name + " is back on their feet", "good")
	if u.busy() or u.dead or u.data.get("stilled", false):
		release_token(B, u)
		return
	u.ai.t -= dt
	u.ai.cd -= dt
	match u.kind:
		"soldier", "beast":
			_soldier(B, u, dt)
		"officer":
			_officer(B, u, dt)
		"hero":
			_hero(B, u, dt)
		"civ":
			_civilian(B, u, dt)

static func _soldier(B, u: Unit, dt: float) -> void:
	var ai := u.ai
	var archer: bool = u.data.get("role", "") == "archer"
	if ai.t <= 0.0:
		ai.t = 0.4 + randf() * 0.4
		ai.target = pick_target(B, u, 28.0 if archer else (14.0 if u.far else 20.0))
	var t = ai.target
	if t == null or t.dead:
		release_token(B, u)
		_march(B, u)
		return
	var d: float = u.pos.distance_to(t.pos)
	var mv: Dictionary = GameData.enemy_moves.get(u.moves[ai.mi % u.moves.size()] if u.moves.size() > 0 else "soldierSlash", GameData.enemy_moves.get("soldierSlash", {}))
	if archer:
		if d > 22.0:
			steer(u, t.pos, 0.9)
		elif d < 9.0:
			steer(u, u.pos - (t.pos - u.pos), 0.7)
		else:
			face_target(u, t)
			if ai.cd <= 0.0:
				ai.cd = 2.6 + randf() * 2.2
				Combat.start_move(B, u, mv)
		return
	var vs_player: bool = t.kind == "player"
	if vs_player and not ai.token:
		if B.tokens < MAX_TOKENS and ai.cd <= 0.0 and d < 9.0:
			ai.token = true
			B.tokens += 1
			ai["token_t"] = 3.0 + randf() * 2.0
		else:
			# circle at a respectful distance: the musou crowd ring
			var ring := 4.5 + (u.id % 5) * 0.6
			var ang = atan2(u.pos.x - t.pos.x, u.pos.y - t.pos.y) + ai.strafe * 0.6 * dt * 3.0
			steer(u, t.pos + Vector2(sin(ang), cos(ang)) * ring, 0.55, 0.4)
			u.face_to = atan2(t.pos.x - u.pos.x, t.pos.y - u.pos.y)
			return
	if ai.token:
		ai.token_t -= dt
		if ai.token_t <= 0.0:
			release_token(B, u)
			ai.cd = 1.5 + randf() * 2.0
	var rng: float = mv.get("range", 2.5)
	if d > rng * 0.85:
		steer(u, t.pos, 1.0)
		return
	face_target(u, t)
	if ai.cd <= 0.0:
		ai.cd = (1.4 if vs_player else 1.8) + randf() * 1.8
		Combat.start_move(B, u, mv)
		ai.mi += 1

static func _march(B, u: Unit) -> void:
	var ai := u.ai
	if u.leader and not u.leader.dead:
		var k := u.id % 12
		var a := k / 12.0 * TAU
		var r := 3.0 + (k % 3) * 1.5
		steer(u, u.leader.pos + Vector2(sin(a), cos(a)) * r, 0.9, 1.0)
		return
	if ai.has("goal") and ai.goal != null:
		var d := steer(u, ai.goal, 0.75, 3.0)
		if d < 4.0 and ai.has("route") and ai.route.size() > 0:
			ai.goal = ai.route.pop_front()
		return
	if u.home != null:
		var h: Dictionary = u.home
		var k := float(u.id % 9)
		steer(u, Vector2(h.x, h.z) + Vector2(sin(k), cos(k)) * h.r * 0.6, 0.5, 1.5)

static func _officer(B, u: Unit, dt: float) -> void:
	var ai := u.ai
	if ai.t <= 0.0:
		ai.t = 0.5
		ai.target = pick_target(B, u, ai.get("aggro", 24.0))
	var t = ai.target
	if t == null or t.dead:
		if ai.has("post"):
			steer(u, ai.post, 0.8, 2.0)
		else:
			_march(B, u)
		return
	var d: float = u.pos.distance_to(t.pos)
	ai["sp_t"] = ai.get("sp_t", 6.0 + randf() * 4.0) - dt
	if ai.sp_t <= 0.0 and d < 7.0:
		ai.sp_t = 8.0 + randf() * 5.0
		face_target(u, t)
		Combat.start_move(B, u, GameData.enemy_moves.get("officerSpecial", {}))
		B.pop_text(u, "!", Color("#ff6a4a"))
		return
	var combo: Array = GameData.enemy_moves.get("officerCombo", [])
	if combo.is_empty():
		combo = [GameData.enemy_moves.get("soldierSlash", {})]
	var chain: int = ai.get("chain", 0)
	if chain > 0 and chain < combo.size() and d < 5.0:
		face_target(u, t)
		Combat.start_move(B, u, combo[chain])
		ai.chain = chain + 1
		return
	ai.chain = 0
	if d > 3.2:
		steer(u, t.pos, 1.0)
		return
	face_target(u, t)
	if ai.cd <= 0.0:
		ai.cd = 1.0 + randf() * 1.4
		ai.chain = 1
		Combat.start_move(B, u, combo[0])
		u.guarding = false
	else:
		u.guarding = randf() < 0.6 and t.state == "atk"

static func _hero(B, u: Unit, dt: float) -> void:
	var ai := u.ai
	var ms: Dictionary = u.data.get("moveset", GameData.movesets.get("sabre", {}))
	if ai.t <= 0.0:
		ai.t = 0.5
		ai.target = B.nearest_hostile(u, 26.0 if ai.has("post") else 30.0, true)
	u.musou = minf(u.musou_max, u.musou + dt * 2.5)
	var p: Unit = B.player
	var t = ai.target
	var anchor = ai.post if ai.has("post") else (p.pos if p and not p.dead else null)
	if not ai.has("post") and u.data.get("role", "") == "assault":
		# the vanguard commander goes for the objective instead of standing behind you
		ai["obj_t"] = ai.get("obj_t", 0.0) - 0.5 if ai.t >= 0.49 else ai.get("obj_t", 0.0)
		if ai.get("obj_t", 0.0) <= 0.0:
			ai["obj_t"] = 2.0
			var g = B.objective_target()
			ai["obj"] = g if g is Vector2 else null
		if ai.get("obj") != null:
			# stay within shouting distance of you, so the fight is shared
			var og: Vector2 = ai.obj
			if p and not p.dead and og.distance_to(p.pos) > 45.0:
				og = p.pos + (og - p.pos).normalized() * 45.0
			anchor = og
	if anchor != null and (t == null or t.dead or t.pos.distance_to(anchor) > 30.0):
		if u.pos.distance_to(anchor) > 9.0:
			steer(u, anchor, 1.1, 6.0)
		return
	if t == null or t.dead:
		return
	var d: float = u.pos.distance_to(t.pos)
	var normal: Array = ms.get("normal", [])
	if normal.is_empty():
		return
	var ranged: bool = normal[0].has("proj")
	if (ranged and d > 16.0) or (not ranged and d > 3.0):
		steer(u, t.pos, 1.0)
		return
	face_target(u, t)
	if ai.cd <= 0.0:
		var n: int = ai.get("combo", 0)
		var charge: Array = ms.get("charge", [])
		var heavy: Array = ms.get("heavy", [])
		var hn: int = ai.get("hchain", 0)
		if hn > 0 and hn < heavy.size():
			Combat.start_move(B, u, heavy[hn], "heavy", hn)
			ai["hchain"] = hn + 1
			ai.cd = 0.1 if hn + 1 < heavy.size() else 1.2 + randf()
			if hn + 1 >= heavy.size():
				ai["hchain"] = 0
		elif n == 0 and heavy.size() > 0 and randf() < 0.2:
			Combat.start_move(B, u, heavy[0], "heavy", 0)
			ai["hchain"] = 1
			ai.cd = 0.1
		elif n >= ai.get("fin_at", 3) and charge.size() > 0:
			var ci := clampi(n - 1, 0, charge.size() - 1)
			Combat.start_move(B, u, charge[ci], "charge", ci)
			ai.combo = 0
			ai["fin_at"] = 2 + randi() % maxi(1, normal.size() - 1)
			ai.cd = 0.9 + randf()
		else:
			Combat.start_move(B, u, normal[n % normal.size()], "normal", n % normal.size())
			ai.combo = n + 1
			ai.cd = 0.05
			if ai.combo >= normal.size():
				ai.combo = 0
				ai.cd = 1.0

static func _civilian(B, u: Unit, dt: float) -> void:
	var ai := u.ai
	var p: Unit = B.player
	if ai.get("cower", 0.0) > 0.0:
		ai.cower -= dt
		return
	if B.nearest_hostile(u, 6.0) != null:
		ai["cower"] = 0.8
		return
	if ai.has("route") and ai.route.size() > 0:
		var near: bool = not ai.get("need_escort", true) or (p != null and p.pos.distance_to(u.pos) < 26.0)
		if not near:
			return
		var g: Vector2 = ai.route[0]
		var off := Vector2((u.id % 5 - 2) * 1.2, (u.id % 3 - 1) * 1.2)
		if steer(u, g + off, 1.0, 2.0) < 3.0:
			ai.route.pop_front()
	elif ai.has("goal") and ai.goal != null:
		steer(u, ai.goal, 0.6, 3.0)
