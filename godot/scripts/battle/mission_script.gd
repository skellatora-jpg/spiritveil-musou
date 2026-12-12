class_name MissionScript
extends RefCounted
## Port of src/game/objectives.js. Runs the trigger -> action script stored in data/missions.json.

var B
var events: Array = []
var signals := {}
var fired := {}
var t := 0.0
var acc := 0.0

func _init(battle, evs: Array) -> void:
	B = battle
	var i := 0
	for e in evs:
		var d: Dictionary = e.duplicate(true)
		if not d.has("id"):
			d["id"] = "e%d" % i
		d["once"] = d.get("once", true)
		d["fired"] = false
		events.append(d)
		i += 1

func fire(sig: String) -> void:
	signals[sig] = true
	# a beaten boss or officer closes any objective that was pointing at it
	var tgt := ""
	if sig.begins_with("bossDefeated:"):
		tgt = "boss:" + sig.substr(13)
	if tgt != "":
		for o in B.objectives:
			if o.get("target", null) is String and o.target == tgt and not o.get("done", false):
				o["done"] = true
				B.hud.toast("Done: " + o.text, "good")
				signals["objectiveDone:" + o.id] = true

func update(dt: float) -> void:
	t += dt
	acc += dt
	if acc < 0.2:
		return
	acc = 0.0
	for e in events:
		# delayed events: wait out the delay even though they're already marked as fired
		if e.get("pending_at", 0.0) > 0.0:
			if t >= e.pending_at:
				e.pending_at = 0.0
				_run(e)
			continue
		if e.fired and e.once:
			continue
		if not e.once and e.get("cool", 0.0) > t:
			continue
		if check(e.get("when", {})):
			if e.has("delay"):
				e["pending_at"] = t + float(e.delay)
			else:
				_run(e)
			if e.once:
				e.fired = true
			else:
				e["cool"] = t + float(e.get("every", 10))

func _run(e: Dictionary) -> void:
	fired[e.id] = t
	signals["event:" + e.id] = true
	for a in e.get("do", []):
		exec(a)
	B.hud.refresh_objectives()

func _sig(s: String) -> bool:
	return signals.has(s)

func check(w: Dictionary) -> bool:
	if w.is_empty():
		return false
	if w.get("start", false):
		return true
	if w.has("time") and t < float(w.time):
		return false
	if w.has("kos") and B.stats.kos < int(w.kos):
		return false
	if w.has("signal") and not _sig(w.signal):
		return false
	if w.has("all"):
		for s in w.all:
			if not _sig(s):
				return false
	if w.has("any"):
		var ok := false
		for s in w.any:
			ok = ok or _sig(s)
		if not ok:
			return false
	if w.has("after"):
		if not fired.has(w.after) or t < fired[w.after] + float(w.get("wait", 0)):
			return false
	if w.has("reach"):
		var r: Array = w.reach
		if B.player.pos.distance_to(Vector2(r[0], r[1])) > float(r[2]):
			return false
	if w.has("tagDead"):
		var us: Array = B.tagged(w.tagDead)
		if us.is_empty():
			return false
		for u in us:
			if not u.dead:
				return false
	if w.has("tagCount"):
		var tc: Array = w.tagCount
		var c := 0
		for u in B.tagged(tc[0]):
			if not u.dead:
				c += 1
		if (tc[1] == "<=" and c > int(tc[2])) or (tc[1] != "<=" and c < int(tc[2])):
			return false
	if w.has("civArrived"):
		var ca: Dictionary = w.civArrived
		var at: Array = ca.at
		var c2 := 0
		for u in B.tagged(ca.tag):
			if not u.dead and u.pos.distance_to(Vector2(at[0], at[1])) < float(at[2]):
				c2 += 1
		if c2 < int(ca.n):
			return false
	if w.has("civLost") and B.stats.civ_lost < int(w.civLost):
		return false
	if w.has("bossHp"):
		var bh: Array = w.bossHp
		var bs: Array = B.tagged("boss:" + bh[0])
		if bs.is_empty() or bs[0].hp_pct() > float(bh[1]):
			return false
	if w.has("basesOwned"):
		var n := 0
		for b in B.world.bases:
			if b.owner == "compact":
				n += 1
		if n < int(w.basesOwned):
			return false
	if w.has("baseOwner"):
		var bo: Array = w.baseOwner
		var b = B.base_by_id(bo[0])
		if b == null or b.owner != bo[1]:
			return false
	if w.has("unitHp"):
		var uh: Array = w.unitHp
		var us2: Array = B.tagged(uh[0])
		if us2.is_empty() or us2[0].dead or us2[0].hp_pct() > float(uh[1]):
			return false
	if w.has("playerHp") and B.player.hp_pct() > float(w.playerHp):
		return false
	return true

func exec(a: Dictionary) -> void:
	if a.has("say"):
		var s: Array = a.say
		B.bark(s[0], s[1], s[0], s[2] if s.size() > 2 else "battle")
	if a.has("objective"):
		var o: Dictionary = a.objective.duplicate()
		B.objectives.append(o)
		if o.get("main", false):
			B.hud.toast("New objective: " + o.text, "obj")
		B.sfx("ui", 1.0, null)
	if a.has("complete"):
		for o in B.objectives:
			if o.id == a.complete and not o.get("done", false):
				o["done"] = true
				B.hud.toast("Done: " + o.text, "good")
				B.sfx("capture", 0.8, null)
				fire("objectiveDone:" + o.id)
	if a.has("fail"):
		for o in B.objectives:
			if o.id == a.fail:
				o["failed"] = true
	if a.has("spawnOfficer"):
		var so: Dictionary = a.spawnOfficer
		B.spawn_officer(so.id, Vector2(so.x, so.z), so)
	if a.has("spawnTroops"):
		_spawn_troops(a.spawnTroops)
	if a.has("spawnBoss"):
		var sb: Dictionary = a.spawnBoss
		B.spawn_boss(sb.id, Vector2(sb.x, sb.z), sb)
		for tr in sb.get("troops", []):
			_spawn_troops(tr)
	if a.has("openGate"):
		B.open_gate(a.openGate)
	if a.has("closeGate"):
		B.world.set_gate_open(a.closeGate, false)
	if a.has("setBase"):
		var b = B.base_by_id(a.setBase[0])
		if b:
			B.world.set_base_owner(b, a.setBase[1])
			fire("baseOwner:%s:%s" % [b.id, a.setBase[1]])
			if a.setBase[1] == "compact":
				B.hud.toast(b.name + " is with us", "good")
	if a.has("basePush"):
		var b2 = B.base_by_id(a.basePush[0])
		if b2:
			b2["push"] = Vector2(a.basePush[1], a.basePush[2])
	if a.has("banner"):
		var bn: Array = a.banner
		B.hud.banner(bn[0], bn[1] if bn.size() > 1 else "", float(bn[2]) if bn.size() > 2 else 3.0)
	if a.has("scene"):
		B.play_scene(GameData.scene(a.scene))
	if a.has("hint"):
		B.hud.hint(a.hint)
	if a.has("music"):
		Music.set_state("battle")
	if a.has("signal"):
		fire(a.signal)
	if a.has("heal"):
		for u in B.hero_units():
			u.hp = minf(u.max_hp, u.hp + u.max_hp * float(a.heal))
	if a.has("killTag"):
		for u in B.tagged(a.killTag):
			if not u.dead:
				B.kill(u, null)
	if a.has("retreatTag"):
		for u in B.tagged(a.retreatTag):
			if not u.dead:
				B.fx.burst(u.pos3() + Vector3(0, 1, 0), Color.WHITE, 12, 6.0)
				B.remove_unit(u)
	if a.has("victory"):
		B.end(true, "Mission complete" if a.victory is bool else str(a.victory))
	if a.has("gauge"):
		B.setpieces.add_gauge(a.gauge)
	if a.has("gaugeRate"):
		var g = B.setpieces.gauges.get(str(a.gaugeRate[0]))
		if g:
			g.rate = float(a.gaugeRate[1])
	if a.has("gaugeAdd"):
		var g2 = B.setpieces.gauges.get(str(a.gaugeAdd[0]))
		if g2:
			g2.value = clampf(g2.value + float(a.gaugeAdd[1]), 0.0, g2.max)
	if a.has("gaugeOff"):
		B.setpieces.remove_gauge(str(a.gaugeOff))
	if a.has("noise"):
		var nz: Array = a.noise
		B.setpieces.noise(Vector2(nz[0], nz[1]), float(nz[3]) if nz.size() > 3 else 99.0, float(nz[2]))
		B.fx.ring(Vector3(nz[0], B.world.height_at(nz[0], nz[1]) + 0.5, nz[1]), float(nz[2]), Color("#ffe9a8"))
		B.sfx("boom", 0.8, null)
		B.shake(0.5)
	if a.has("choirboy"):
		B.spawn_choirboy(Vector2(a.choirboy[0], a.choirboy[1]))
	if a.has("layToRest"):
		# the bell counts them, and the counted dead lie down
		for u in B.units:
			if not u.dead and u.faction == str(a.layToRest) and u.kind in ["soldier", "beast"]:
				B.fx.burst(u.pos3() + Vector3(0, 1.0, 0), Color("#cfe4ff"), 6, 4.0)
				B.kill(u, null)
		for b in B.world.bases:
			if b.owner == str(a.layToRest):
				B.world.set_base_owner(b, "compact")
				fire("baseOwner:%s:compact" % b.id)
	if a.has("stunFaction"):
		for u in B.units:
			if not u.dead and u.faction == str(a.stunFaction[0]):
				u.stun = maxf(u.stun, float(a.stunFaction[1]) * (0.5 if u.kind == "boss" else 1.0))
	if a.has("defeat"):
		B.end(false, str(a.defeat))
	if a.has("teleportPlayer"):
		B.player.pos = Vector2(a.teleportPlayer[0], a.teleportPlayer[1])

func _spawn_troops(s: Dictionary) -> void:
	var n: int = int(s.get("n", 1))
	var mul := 1.0
	var first = s.troop[0] if s.troop is Array else s.troop
	var role: String = GameData.troops.get(first, {}).get("role", "soldier")
	# soldiers come in musou numbers; townsfolk, escorts and the stilled keep the count the mission wrote
	if role in ["soldier", "archer"] and n > 1 and not s.has("stilled") and not s.has("needEscort") and not s.has("route"):
		mul = Battle.troop_mul()
	n = int(n * mul)
	for i in n:
		var ang := float(i) / n * TAU * (1.0 if mul == 1.0 else 2.6)
		var r := sqrt(float(i) / n) * float(s.get("spread", 6.0)) * sqrt(mul)
		var troop = s.troop[i % s.troop.size()] if s.troop is Array else s.troop
		var o := {}
		for k in ["tag", "force", "elite"]:
			if s.has(k):
				o[k] = s[k]
		if s.has("stilled"):
			o["stilled"] = s.stilled
		if s.has("needEscort"):
			o["need_escort"] = s.needEscort
		if s.has("route"):
			o["route"] = s.route
		if s.has("goal"):
			o["goal"] = s.goal
		B.spawn_troop(troop, Vector2(s.x, s.z) + Vector2(cos(ang), sin(ang)) * r, s.get("faction", ""), o)

## Progress text for an objective, e.g. "arrived:refugees:18".
func progress(spec: String) -> String:
	var p := spec.split(":")
	match p[0]:
		"kos":
			return "%d/%s" % [mini(B.stats.kos, int(p[1])), p[1]]
		"tag":
			var us: Array = B.tagged(p[1])
			var d := 0
			for u in us:
				if u.dead:
					d += 1
			return "%d/%d" % [d, us.size()]
		"alive":
			var c := 0
			for u in B.tagged(p[1]):
				if not u.dead:
					c += 1
			return "%d left" % c
		"woken":
			return "%d/%s" % [mini(int(B.setpieces.woken.get(p[1], 0)), int(p[2])), p[2]]
		"arrived":
			var at: Array = B.mission.get("escortGoal", [0, 0, 16])
			var c2 := 0
			for u in B.tagged(p[1]):
				if not u.dead and u.pos.distance_to(Vector2(at[0], at[1])) < float(at[2]):
					c2 += 1
			return "%d/%s" % [c2, p[2] if p.size() > 2 else "?"]
	return ""
