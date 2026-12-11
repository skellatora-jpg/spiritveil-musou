class_name CrowdModel
extends Node3D
## Animation state for one crowd soldier. Same calls as CharModel (play, has_clip, flash...)
## so units don't care which one they have; the Crowd node does the drawing.

const CLIP_FOR := {"idle": "idle", "walk": "walk", "run": "run", "hit": "hit", "dodge": "hit",
	"dead": "dead", "down": "knockdown", "attack": "attack", "special": "attack", "combo": "attack", "musou": "attack", "cast": "attack"}

var crowd_kind := "footman"
var clips: Dictionary
var clip := ""
var t := 0.0
var speed := 1.0
var speed_scale := 1.0
var hold := false
var tint := Color.WHITE
var emission := 0.0
var weapon := true
var flashing := false
var row_a := 0.0
var row_b := 0.0
var blend := 0.0
var current := ""
var active := true
var anim: CrowdModel:
	get:
		return self

func has_clip(n: String) -> bool:
	return clips.has(CLIP_FOR.get(n, n))

func play(n: String, dur := -1.0, _blend := -1.0) -> void:
	var c: String = CLIP_FOR.get(n, n)
	if not clips.has(c):
		c = "idle"
	var info: Array = clips[c]
	var length: float = float(info[1]) / float(info[2])
	if c == clip and info[3] and dur < 0.0:
		return
	clip = c
	current = c
	t = 0.0
	speed = 1.0 if dur <= 0.0 else length / dur
	hold = false

func play_segment(n: String, _seg: int, _segs: int, dur: float) -> void:
	play(n, dur)

func set_speed_scale(s: float) -> void:
	speed_scale = s

func flash(on: bool) -> void:
	flashing = on

func _anime_look(_c := Color.WHITE) -> void:
	pass

func attach_weapon(_n: Node3D, _o := Transform3D.IDENTITY) -> void:
	pass

func advance(dt: float) -> void:
	if not active or clip == "":
		return
	var info: Array = clips[clip]
	var start: int = info[0]
	var nf: int = info[1]
	var fps: float = info[2]
	var loop: bool = info[3]
	t += dt * speed * speed_scale
	var f := t * fps
	if loop:
		f = fmod(f, float(nf))
		var a := int(f)
		row_a = start + a
		row_b = start + (a + 1) % nf
		blend = f - a
	else:
		f = minf(f, float(nf - 1))
		var a2 := int(f)
		row_a = start + a2
		row_b = start + mini(a2 + 1, nf - 1)
		blend = f - a2
