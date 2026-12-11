class_name Unit
extends Node3D
## One combatant. Simulation state is kept in plain fields (pos is X/Z on the ground plane,
## y is height) and the battle moves everything by hand, which is much cheaper than physics
## bodies when there are hundreds of soldiers on the field.

static var _next_id := 1

var id := 0
var kind := "soldier"     # player | hero | officer | soldier | beast | boss | civ
var faction := "veil"
var unit_name := ""
var title := ""
var pos := Vector2.ZERO
var y := 0.0
var vel := Vector2.ZERO   # knockback / dodge impulse
var vy := 0.0
var mv := Vector2.ZERO    # smoothed walking velocity
var des := Vector2.ZERO   # desired walking velocity from AI / input
var face := 0.0
var face_to = null
var max_hp := 100.0
var hp := 100.0
var atk := 10.0
var def := 0.0
var spd := 5.5
var radius := 0.55

var state := "idle"       # idle | atk | hit | down | dodge | musou | cast | dead
var move = null           # Dictionary of the move being performed
var move_t := 0.0
var atk_p := 0.0
var hits_done := 0
var combo := 0
var combo_t := 0.0
var queued := ""
var queued_t := 0.0
var stun := 0.0
var inv := 0.0
var air := false
var down_t := 0.0
var dead := false
var dead_t := 0.0
var guarding := false
var guard_hp := 100.0
var guard_rate := 0.0
var musou := 0.0
var musou_max := 100.0
var art := 0.0
var art_max := 14.0
var poise := 0.0
var super_armor := 0.0
var rooted := false
var frozen := 0.0
var burn := 0.0
var flash_t := 0.0
var far := false

var ai := {}
var data := {}
var moves: Array = []
var char_id := ""
var troop_id := ""
var officer_id := ""
var boss_id := ""
var tag_name := ""
var leader: Unit = null
var home = null           # base dictionary
var keeper_of = null      # base dictionary when this unit is a base captain
var fx_col := Color.WHITE
var ko_count := 0
var model: Node3D   # CharModel (skinned) or CrowdModel (baked crowd)
var nameplate: Label3D

func _init() -> void:
	id = _next_id
	_next_id += 1
	ai = {"t": randf(), "target": null, "cd": 1.0 + randf() * 2.0, "token": false, "strafe": 1 if randf() < 0.5 else -1, "mi": 0}

func busy() -> bool:
	return state in ["atk", "musou", "hit", "down", "dodge", "cast"] or stun > 0.0 or frozen > 0.0

func hp_pct() -> float:
	return hp / max_hp

func pos3() -> Vector3:
	return Vector3(pos.x, y, pos.y)

func forward(d: float) -> Vector2:
	return pos + Vector2(sin(face), cos(face)) * d

func sync_visual(dt: float) -> void:
	position = Vector3(pos.x, y, pos.y)
	rotation.y = face
	if model == null:
		return
	if flash_t > 0.0:
		flash_t -= dt
		model.flash(flash_t > 0.0)
	if dead:
		return
	match state:
		"idle":
			var sp := mv.length()
			if sp > spd * 0.6 and model.has_clip("run"):
				model.play("run")
				model.set_speed_scale(clampf(sp / 7.0, 0.7, 1.5))
			elif sp > 0.6:
				model.play("walk")
				model.set_speed_scale(clampf(sp / 2.2, 0.7, 2.0))
			else:
				model.play("idle")
				model.set_speed_scale(1.0)
		_:
			model.set_speed_scale(1.0)
