class_name Specials
extends RefCounted
## Musou (screen-clearing specials) and Veil Arts for the playable roster.
## Port of src/game/specials.js, trimmed to the six heroes who have Meshy models so far.

const MUSOU := {
	"petalStorm": {"name": "Petal Oath: Thousand Cuts", "fx": "petal", "col": Color(1, 0.55, 0.78), "lunge": 6.0, "spin": true, "radius": 7.0, "hits": 8, "dmg": 1.4, "line": "Every vow has an edge!"},
	"howlingPack": {"name": "Dire Pact: Howling Pack", "fx": "wolf", "col": Color(0.4, 0.8, 1), "radius": 8.0, "hits": 8, "dmg": 1.5, "line": "Hunt with me!"},
	"winterWitness": {"name": "Winter Witness", "fx": "ice", "col": Color(0.75, 0.92, 1), "radius": 10.0, "hits": 6, "dmg": 1.4, "freeze": 4.0, "line": "Remember this. All of it."},
	"purgation": {"name": "Purgation Pyre", "fx": "fire", "col": Color(1, 0.5, 0.15), "radius": 9.0, "hits": 10, "dmg": 1.3, "burn": 6.0, "line": "I'll name what burns!"},
	"earthshaker": {"name": "Load-Bearing Truth", "fx": "quake", "col": Color(1, 0.75, 0.4), "radius": 10.0, "hits": 5, "dmg": 2.0, "line": "Honest joinery holds!"},
	"measuredHand": {"name": "The Measured Hand, Opened", "fx": "light", "col": Color(1, 0.95, 0.7), "radius": 9.0, "hits": 8, "dmg": 1.4, "heal": 0.35, "line": "Triage is done. Let it go."},
}
const FIN := {"radius": 9.0, "dmg": 4.0, "launch": 10.0, "knock": 12.0}
const DUR := 2.6

const ARTS := {
	"oathCut": {"name": "Oath Cut", "cd": 12.0},
	"wolfShadows": {"name": "Wolf Shadows", "cd": 18.0},
	"truthIce": {"name": "Truth-ice", "cd": 15.0},
	"emberDebt": {"name": "Ember Debt", "cd": 16.0},
	"forgeTurret": {"name": "Forge Barrage", "cd": 16.0},
	"triage": {"name": "Triage", "cd": 18.0},
}

static func start_musou(B, u: Unit, id: String, full := false) -> void:
	var d: Dictionary = MUSOU.get(id, MUSOU.petalStorm)
	u.musou = 0.0
	u.state = "musou"
	u.move = {"dur": DUR}
	u.atk_p = 0.0
	u.move_t = 0.0
	u.inv = DUR + 0.4
	u.data["musou_def"] = d
	u.data["musou_ticks"] = 0
	u.data["musou_fin"] = false
	u.data["musou_mul"] = 1.35 if full else 1.0
	u.model.play("musou", DUR)
	B.musou_cut_in(u, d)
	B.sfx("musou", 1.0, u)
	B.shake(0.3)
	if d.has("heal"):
		for a in B.allies_near(u, 30.0):
			Combat.heal(B, a, a.max_hp * float(d.heal))

static func update_musou(B, u: Unit, dt: float) -> void:
	var d: Dictionary = u.data.musou_def
	u.move_t += dt
	u.atk_p = u.move_t / DUR
	var c: Color = d.col
	if d.has("lunge") and u.atk_p < 0.8:
		u.pos += Vector2(sin(u.face), cos(u.face)) * float(d.lunge) * dt
	var hits: int = d.hits
	var every := 0.8 / hits
	while u.data.musou_ticks < hits and u.atk_p >= 0.1 + u.data.musou_ticks * every:
		u.data.musou_ticks += 1
		var k: int = u.data.musou_ticks
		var R: float = d.radius
		aoe(B, u, u.pos, R, {"dmg": float(d.dmg) * u.data.musou_mul, "knock": 4.0, "launch": 6.0 if k % 3 == 0 else 2.0,
			"freeze": d.get("freeze", 0.0), "burn": d.get("burn", 0.0), "musouGain": 0.0})
		var at := u.pos3()
		match d.fx:
			"petal":
				B.fx.slash(u, R * 0.8, c, 6.2, 1 if k % 2 == 0 else -1)
				B.fx.burst(at + Vector3(0, 1.2, 0), c, 24, R * 1.5, 4.0)
			"wolf", "ice", "light":
				B.fx.ring(at, R, c)
				B.fx.burst(at + Vector3(0, 1.0, 0), c, 20, 10.0, 6.0)
				if d.fx == "light" and k == 1:
					B.fx.pillar(at, 14.0, c)
			"fire":
				for j in 3:
					var a := randf() * TAU
					var r := randf() * R
					B.fx.burst(at + Vector3(cos(a) * r, 0.5, sin(a) * r), c, 18, 9.0, 8.0)
			"quake":
				B.fx.ring(at, R * (0.4 + k * 0.15), c)
				B.fx.burst(at + Vector3(0, 0.3, 0), Color(0.55, 0.48, 0.4), 20, 6.0, 8.0)
				B.shake(0.5)
				B.sfx("boom", 0.7, u)
	if not u.data.musou_fin and u.atk_p >= 0.9:
		u.data.musou_fin = true
		aoe(B, u, u.pos, FIN.radius, {"dmg": FIN.dmg * u.data.musou_mul, "knock": FIN.knock, "launch": FIN.launch, "musouGain": 0.0,
			"freeze": d.get("freeze", 0.0), "burn": d.get("burn", 0.0)})
		B.fx.ring(u.pos3(), FIN.radius, c)
		B.fx.ring(u.pos3(), FIN.radius * 0.6, c, 0.6)
		B.fx.explosion(u.pos3(), FIN.radius * 0.6, c)
		B.shake(0.6)
		B.sfx("boom", 1.0, u)
	if u.atk_p >= 1.0:
		u.state = "idle"
		u.move = null
		u.data.erase("musou_def")

static func aoe(B, u: Unit, c: Vector2, r: float, m: Dictionary) -> void:
	var of := u.face
	for t in B.query(c, r + 1.0):
		if t.dead or not B.hostile(u, t):
			continue
		if (t.pos - c).length() > r + t.radius:
			continue
		u.face = atan2(t.pos.x - c.x, t.pos.y - c.y)
		Combat.apply_hit(B, u, t, m, 1.0)
	u.face = of

static func use_art(B, u: Unit, id: String) -> void:
	var c := u.fx_col
	var at := u.pos3()
	match id:
		"oathCut":
			var start := u.pos
			var tg = B.auto_target(u, 14.0, 0.9)
			if tg:
				u.face = atan2(tg.pos.x - u.pos.x, tg.pos.y - u.pos.y)
			u.pos = u.forward(12.0)
			u.inv = 0.5
			B.world.resolve(u)
			var f := Vector2(sin(u.face), cos(u.face))
			for t in B.query((start + u.pos) * 0.5, 9.0):
				if t.dead or not B.hostile(u, t):
					continue
				var dd: Vector2 = t.pos - start
				var al := dd.dot(f)
				if al > -1.0 and al < 13.0 and absf(dd.x * f.y - dd.y * f.x) < 2.6:
					Combat.apply_hit(B, u, t, {"dmg": 3.2, "knock": 6.0, "launch": 7.0, "musouGain": 2.0}, 1.0)
			for z in B.zones:
				if z.kind in ["still", "pollen", "web"]:
					var dz: Vector2 = z.pos - start
					var al2 := dz.dot(f)
					if al2 > -z.r and al2 < 12.0 + z.r and absf(dz.x * f.y - dz.y * f.x) < z.r:
						z["shattered"] = true
						B.fx.burst(Vector3(z.pos.x, u.y + 1.0, z.pos.y), Color("#eef2ff"), 24, 9.0)
						B.pop_text(u, "Shattered", Color("#eef2ff"))
			var i := 0.0
			while i < 12.0:
				var p := start + f * i
				B.fx.burst(Vector3(p.x, u.y + 1.0, p.y), c, 6, 4.0)
				i += 1.5
			B.sfx("heavy", 1.0, u)
		"wolfShadows":
			aoe(B, u, u.pos, 7.0, {"dmg": 2.2, "knock": 9.0, "launch": 5.0, "musouGain": 1.0})
			B.fx.ring(at, 7.0, c)
			B.fx.burst(at + Vector3(0, 1, 0), c, 24, 10.0)
			B.sfx("howl", 1.0, u)
		"truthIce":
			for t in B.query(u.pos, 10.0):
				if not t.dead and B.hostile(u, t) and t.pos.distance_to(u.pos) < 9.0:
					t.frozen = 1.2 if t.kind == "boss" else 3.5
					Combat.apply_hit(B, u, t, {"dmg": 1.5, "knock": 0.0, "musouGain": 1.0}, 1.0)
			B.fx.ring(at, 9.0, Color(0.75, 0.92, 1))
			B.fx.burst(at + Vector3(0, 1, 0), Color(0.75, 0.92, 1), 24, 10.0)
			B.sfx("ice", 1.0, u)
		"emberDebt":
			u.hp = maxf(1.0, u.hp - u.max_hp * 0.15)
			u.data["ember_t"] = 10.0
			B.fx.ring(at, 4.0, Color(1, 0.5, 0.1))
			B.fx.burst(at + Vector3(0, 1, 0), Color(1, 0.5, 0.1), 24, 6.0, 8.0)
			B.pop_text(u, "Ember Debt", Color("#ff7a2a"))
			B.sfx("fire", 1.0, u)
		"forgeTurret":
			var v := u.forward(8.0)
			Combat.add_zone(B, {"kind": "circle", "pos": v, "y": B.world.height_at(v.x, v.y), "r": 7.0, "delay": 0.6, "dmg": 2.4, "faction": u.faction, "owner": u, "col": Color("#ffb35a"), "knock": 4.0, "launch": 4.0})
			B.sfx("clang", 1.0, u)
		"triage":
			for a in B.allies_near(u, 14.0):
				Combat.heal(B, a, a.max_hp * 0.3)
			u.inv = 1.2
			B.fx.pillar(at, 6.0, Color(1, 0.95, 0.7))
			B.sfx("still", 1.0, u)
