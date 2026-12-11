class_name BossRunner
extends RefCounted
## Port of src/game/boss.js: phases, weighted patterns and telegraphs, driven by data/bosses.json.
## Ported patterns: combo, dash, slam, circles, line, fan, summon, nova, teleport.
## Unported patterns (still, beam, pull, shield, echoes, web, ring) fall back to a slam for now.

static func init_boss(u: Unit, id: String) -> void:
	u.data["def"] = GameData.bosses.get(id, {})
	u.data["phase"] = 0
	u.data["boss_act"] = null
	u.data["boss_cd"] = 2.0
	u.data["adds"] = []

static func _pick(u: Unit, d: float) -> Array:
	var def: Dictionary = u.data.def
	var pats: Dictionary = def.phases[u.data.phase].patterns
	var opts := []
	var alive_adds := 0
	for a in u.data.adds:
		if is_instance_valid(a) and not a.dead:
			alive_adds += 1
	for k in pats:
		var v: Dictionary = pats[k]
		if k == "combo" and d > 14.0 and not u.rooted:
			continue
		if k == "summon" and alive_adds > 12:
			continue
		opts.append([k, v, float(v.get("w", 1))])
	var tot := 0.0
	for o in opts:
		tot += o[2]
	var r := randf() * tot
	for o in opts:
		r -= o[2]
		if r <= 0.0:
			return o
	return opts[0] if opts.size() > 0 else ["combo", {"hits": 2, "dmg": 1.0, "range": 3.4}, 1.0]

static func update(B, u: Unit, dt: float) -> void:
	if u.dead:
		return
	var def: Dictionary = u.data.def
	var t: Unit = B.player if B.player and not B.player.dead else B.nearest_hostile(u, 80.0)
	var phases: Array = def.get("phases", [])
	var ph: int = u.data.phase
	if ph + 1 < phases.size() and u.hp_pct() <= float(phases[ph + 1].get("at", 0.0)):
		u.data.phase = ph + 1
		var np: Dictionary = phases[ph + 1]
		u.data.boss_act = null
		u.move = null
		u.stun = 1.4
		u.inv = 1.6
		u.data.boss_cd = 1.5
		if np.has("bark"):
			B.bark(def.get("name", ""), np.bark, def.get("voice", ""), "angry")
		B.fx.ring(u.pos3(), 14.0, u.fx_col)
		B.shake(0.8)
		B.sfx("boom", 1.0, u)
		Combat.add_zone(B, {"kind": "circle", "pos": u.pos, "y": u.y, "r": 9.0, "delay": 0.7, "dmg": 1.0, "faction": u.faction, "owner": u, "col": u.fx_col, "knock": 10.0, "launch": 7.0})
	if u.stun > 0.0 or u.frozen > 0.0 or u.state == "hit" or u.state == "atk":
		return
	if u.data.boss_act != null:
		_run(B, u, dt, t)
		return
	u.data.boss_cd -= dt
	if t == null:
		return
	var d := u.pos.distance_to(t.pos)
	if not u.rooted:
		if d > 7.0:
			AI.steer(u, t.pos, 0.9, 5.0)
		else:
			var a := atan2(u.pos.x - t.pos.x, u.pos.y - t.pos.y) + 0.6
			AI.steer(u, t.pos + Vector2(sin(a), cos(a)) * 6.0, 0.6, 1.0)
		u.face_to = atan2(t.pos.x - u.pos.x, t.pos.y - u.pos.y)
	if u.data.boss_cd <= 0.0:
		var p := _pick(u, d)
		u.data.boss_act = {"k": p[0], "v": p[1], "t": 0.0, "step": 0}

static func _done(u: Unit, cd := 1.2) -> void:
	u.data.boss_act = null
	u.data.boss_cd = cd * (0.8 if u.data.phase > 0 else 1.0)
	u.state = "idle"

static func _base(u: Unit) -> Dictionary:
	return {"faction": u.faction, "owner": u, "y": u.y}

static func _run(B, u: Unit, dt: float, tg: Unit) -> void:
	var a: Dictionary = u.data.boss_act
	var v: Dictionary = a.v
	a.t += dt
	var S := u.scale.y
	if tg == null:
		_done(u)
		return
	var col: Color = GameData.color(v.get("col", ""), u.fx_col)
	match a.k:
		"combo":
			var rng: float = v.get("range", 3.4)
			var d := u.pos.distance_to(tg.pos)
			if d > rng * 0.9 * S and not u.rooted and a.step == 0 and a.t < 3.0:
				AI.steer(u, tg.pos, 1.25, rng * 0.8)
				u.face_to = atan2(tg.pos.x - u.pos.x, tg.pos.y - u.pos.y)
				return
			if a.step >= int(v.get("hits", 2)):
				_done(u, 1.0)
				return
			u.face = atan2(tg.pos.x - u.pos.x, tg.pos.y - u.pos.y)
			Combat.start_move(B, u, {"anim": "slash", "dmg": v.get("dmg", 1.0), "range": rng * S * 0.8, "arc": 2.4, "dur": 0.6, "s0": 0.45, "s1": 0.65, "knock": 6.0, "lunge": 1.5 * S, "sfx": "heavy", "fx": "slash"})
			a.step += 1
		"dash":
			var dist: float = v.get("dist", 18.0)
			if a.step == 0:
				u.face = atan2(tg.pos.x - u.pos.x, tg.pos.y - u.pos.y)
				a["ang"] = u.face
				a["start"] = u.pos
				var z := _base(u)
				z.merge({"kind": "line", "pos": u.pos, "ang": u.face, "len": dist, "w": float(v.get("width", 2.4)), "delay": 0.75, "dmg": v.get("dmg", 1.4), "col": Color("#ff5a3a"), "knock": 10.0, "launch": 6.0})
				Combat.add_zone(B, z)
				a.step = 1
				B.play_react(u, "special")
				return
			if a.step == 1 and a.t >= 0.75:
				a.step = 2
				a["t0"] = a.t
				B.sfx("dodge", 1.0, u)
				u.model.play("run")
			if a.step == 2:
				var k := minf(1.0, (a.t - a.t0) / 0.28)
				u.pos = a.start + Vector2(sin(a.ang), cos(a.ang)) * dist * k
				B.fx.burst(u.pos3() + Vector3(0, 1, 0), u.fx_col, 3, 2.0)
				if k >= 1.0:
					B.world.resolve(u)
					a["chain"] = a.get("chain", 1)
					if a.chain < int(v.get("chain", 1)):
						a.chain += 1
						a.step = 0
						a.t = 0.0
					else:
						_done(u, 1.4)
		"slam", "nova", "still", "beam", "pull", "shield", "echoes", "web", "ring":
			if a.step == 0:
				var z := _base(u)
				z.merge({"kind": "circle", "pos": u.pos, "r": float(v.get("radius", 7.0)) * maxf(1.0, S * 0.6), "delay": float(v.get("delay", 1.0)), "dmg": v.get("dmg", 1.6), "col": Color("#ff5a3a"), "knock": 12.0, "launch": 8.0})
				Combat.add_zone(B, z)
				B.play_react(u, "special")
				a.step = 1
			if a.t > float(v.get("delay", 1.0)) + 0.2:
				_done(u, 1.2)
		"circles":
			if a.step == 0:
				a.step = 1
				B.play_react(u, "special")
				for i in int(v.get("n", 4)):
					var r := 0.0 if i == 0 else 3.0 + randf() * float(v.get("spread", 11.0))
					var an := randf() * TAU
					var c: Vector2 = tg.pos + Vector2(cos(an), sin(an)) * r
					var z := _base(u)
					z.merge({"kind": "circle", "pos": c, "y": B.world.height_at(c.x, c.y), "r": float(v.get("radius", 2.6)), "delay": float(v.get("delay", 1.0)) + i * 0.08, "dmg": v.get("dmg", 1.5), "col": col, "knock": 5.0, "launch": 9.0})
					Combat.add_zone(B, z)
			if a.t > float(v.get("delay", 1.0)) * 0.6:
				_done(u, 1.0)
		"line":
			if a.step == 0:
				a.step = 1
				var n: int = int(v.get("count", 1))
				var b0 := atan2(tg.pos.x - u.pos.x, tg.pos.y - u.pos.y)
				for i in n:
					var ang := b0 + ((float(i) / (n - 1) - 0.5) * 0.9 if n > 1 else 0.0)
					var z := _base(u)
					z.merge({"kind": "line", "pos": u.pos, "ang": ang, "len": float(v.get("len", 20)), "w": float(v.get("width", 2)), "delay": float(v.get("delay", 1)), "dmg": v.get("dmg", 1.4), "col": Color("#fff1b8"), "knock": 6.0, "launch": 8.0})
					Combat.add_zone(B, z)
				B.play_react(u, "special")
			if a.t > float(v.get("delay", 1.0)):
				_done(u, 1.0)
		"fan":
			if a.step == 0:
				a.step = 1
				u.face = atan2(tg.pos.x - u.pos.x, tg.pos.y - u.pos.y)
				B.play_react(u, "special")
			if a.step == 1 and a.t >= 0.45:
				a.step = 2
				Combat.spawn_proj(B, u, {"dmg": v.get("dmg", 1.0), "range": 40.0, "proj": {"speed": v.get("speed", 20.0), "count": v.get("n", 5), "spread": float(v.get("spread", 1.0)) * 0.5, "kind": v.get("kind", "bolt"), "noAim": true, "size": 1.4}})
			if a.t > 0.9:
				_done(u, 0.9)
		"summon":
			if a.step == 0:
				a.step = 1
				B.play_react(u, "special")
				var n: int = int(v.get("n", 4))
				for i in n:
					var an := float(i) / n * TAU
					var s = B.spawn_troop(v.get("troop", "revenant"), u.pos + Vector2(cos(an), sin(an)) * 6.0, u.faction, {})
					if s:
						u.data.adds.append(s)
				B.fx.ring(u.pos3(), 7.0, u.fx_col)
				B.sfx("alert", 0.6, u)
			if a.t > 1.0:
				_done(u, 1.2)
		"teleport":
			if a.step == 0:
				a.step = 1
				B.fx.burst(u.pos3() + Vector3(0, 1, 0), u.fx_col, 24, 8.0)
				var an := randf() * TAU
				u.pos = tg.pos + Vector2(cos(an), sin(an)) * (8.0 + randf() * 5.0)
				B.world.resolve(u)
				B.fx.burst(u.pos3() + Vector3(0, 1, 0), u.fx_col, 24, 8.0)
			if a.t > 0.4:
				_done(u, 0.6)
		_:
			_done(u, 0.5)
