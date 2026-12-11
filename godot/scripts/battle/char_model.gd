class_name CharModel
extends Node3D
## Wraps a Meshy GLB: scales it to the character's height, strips horizontal root motion
## (the game moves the unit, not the clip), maps gameplay animation names onto the clips,
## adds an anime rim + outline on heroes, and attaches the weapon prop to the right hand.

static var _prepared := {}      # glb path -> true once its animations are cleaned
static var _outline_mat: ShaderMaterial

var anim: AnimationPlayer
var skeleton: Skeleton3D
var meshes: Array[MeshInstance3D] = []
var model_id := ""
var current := ""
var _seg_end := -1.0
var _flash_mat: StandardMaterial3D
var _tint_mats: Array = []
var weapon: Node3D

const CLIP_FOR := {
	"idle": "idle", "walk": "walk", "run": "run", "hit": "hit", "dodge": "dodge",
	"dead": "dead", "down": "knockdown", "musou": "musou", "special": "special",
	"combo": "combo", "attack": "attack", "cast": "special",
}

func setup(id: String, height: float, opts := {}) -> void:
	model_id = id
	var path := "res://assets/characters/%s/%s.glb" % [id, id]
	var scene: PackedScene = load(path)
	var inst := scene.instantiate()
	add_child(inst)
	anim = inst.find_children("*", "AnimationPlayer", true, false)[0]
	skeleton = inst.find_children("*", "Skeleton3D", true, false)[0]
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		meshes.append(m)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if not _prepared.has(path):
		_prepared[path] = true
		_strip_root_motion()
	# Meshy humanoids come out 1.7 m tall; anything else is measured
	var s := height / 1.7
	if opts.get("normalize", false):
		# measure the skeleton in scene space (rig units vary): the highest bone at rest
		var chain := Transform3D.IDENTITY
		var p: Node = skeleton
		while p != inst and p != null:
			if p is Node3D:
				chain = (p as Node3D).transform * chain
			p = p.get_parent()
		var top := 0.0
		var bottom := 1e9
		for b in skeleton.get_bone_count():
			var y := (chain * skeleton.get_bone_global_rest(b)).origin.y
			top = maxf(top, y)
			bottom = minf(bottom, y)
		s = height / maxf(0.01, top - minf(bottom, 0.0))
		# some rigs put their origin mid-body; stand the paws on the ground instead
		if bottom < 0.0:
			position.y = -bottom * s
		if OS.get_cmdline_user_args().has("--debug-models"):
			print("[model] %s bones=%d top=%.3f bottom=%.3f scale=%.3f clips=%s" % [id, skeleton.get_bone_count(), top, bottom, s, anim.get_animation_list()])
	scale = Vector3.ONE * s
	if opts.get("hero", false):
		_anime_look(opts.get("rim", Color(1, 0.9, 0.95)))
	if opts.has("tint"):
		set_tint(opts["tint"], opts.get("tint_strength", 0.6), opts.get("emission", Color.BLACK))
	anim.playback_default_blend_time = 0.12
	play("idle")

func _strip_root_motion() -> void:
	# Keep the hips' vertical motion (crouches, jumps) but drop drift on X/Z.
	for lib_name in anim.get_animation_library_list():
		var lib := anim.get_animation_library(lib_name)
		for an_name in lib.get_animation_list():
			var a := lib.get_animation(an_name)
			for t in a.get_track_count():
				if a.track_get_type(t) != Animation.TYPE_POSITION_3D:
					continue
				if not str(a.track_get_path(t)).to_lower().ends_with("hips"):
					continue
				var first: Vector3 = a.track_get_key_value(t, 0)
				for k in a.track_get_key_count(t):
					var v: Vector3 = a.track_get_key_value(t, k)
					a.track_set_key_value(t, k, Vector3(first.x, v.y, first.z))

func _anime_look(rim: Color) -> void:
	if _outline_mat == null:
		_outline_mat = ShaderMaterial.new()
		_outline_mat.shader = load("res://shaders/outline.gdshader")
	for m in meshes:
		for i in m.mesh.get_surface_count():
			var base: Material = m.get_active_material(i)
			if base is StandardMaterial3D:
				var mat: StandardMaterial3D = base.duplicate()
				mat.rim_enabled = true
				mat.rim = 0.55
				mat.rim_tint = 0.35
				mat.roughness = clampf(mat.roughness, 0.45, 1.0)
				mat.next_pass = _outline_mat
				m.set_surface_override_material(i, mat)

func set_tint(c: Color, strength := 0.6, emission := Color.BLACK) -> void:
	for m in meshes:
		for i in m.mesh.get_surface_count():
			var base: Material = m.get_active_material(i)
			if base is StandardMaterial3D:
				var mat: StandardMaterial3D = base.duplicate()
				mat.albedo_color = Color.WHITE.lerp(c, strength)
				if emission != Color.BLACK:
					mat.emission_enabled = true
					mat.emission = emission
					mat.emission_energy_multiplier = 0.6
				m.set_surface_override_material(i, mat)
				_tint_mats.append(mat)

## Fallbacks for rigs that don't have every clip (the wolf has no idle, hit or knockdown).
const FALLBACK := {
	"idle": ["idle", "walk"], "walk": ["walk", "run"], "run": ["run", "walk"],
	"hit": ["hit", "special", "idle", "walk"], "knockdown": ["knockdown", "hit", "dead"],
	"dead": ["dead", "knockdown", "hit"], "special": ["special", "attack", "combo"],
	"attack": ["attack", "combo", "special"], "combo": ["combo", "attack"], "musou": ["musou", "special", "attack"],
	"dodge": ["dodge", "run", "walk"],
}

func _resolve(n: String) -> String:
	var c: String = CLIP_FOR.get(n, n)
	for k in FALLBACK.get(c, [c]):
		if anim.has_animation(k):
			return k
	return ""

func has_clip(n: String) -> bool:
	return anim.has_animation(CLIP_FOR.get(n, n))

## Play a whole clip, optionally stretched to `dur` seconds.
func play(n: String, dur := -1.0, blend := -1.0) -> void:
	var clip := _resolve(n)
	if clip == "":
		return
	# a walk standing in for an idle plays slowly so the creature just shifts its weight
	var idle_sub := (n == "idle" and clip != "idle")
	if clip == current and not idle_sub and anim.get_animation(clip).loop_mode != Animation.LOOP_NONE and dur < 0:
		return
	if idle_sub and current == clip + "_idle":
		return
	current = clip + ("_idle" if idle_sub else "")
	_seg_end = -1.0
	var length := anim.get_animation(clip).length
	var speed := 1.0 if dur <= 0 else length / dur
	if idle_sub:
		speed = 0.18
	anim.play(clip, blend, speed)

## Play part of a clip (used to cut the long Meshy combo clip into a DW normal string).
func play_segment(n: String, seg: int, segs: int, dur: float) -> void:
	var clip := _resolve(n)
	if clip == "":
		return
	var length := anim.get_animation(clip).length
	var seg_len := length / segs
	var start := seg_len * (seg % segs)
	current = clip + str(seg)
	anim.play(clip, 0.06, seg_len / maxf(0.05, dur))
	anim.seek(start, true)
	_seg_end = start + seg_len

func set_speed_scale(s: float) -> void:
	anim.speed_scale = s

static var _flash_overlay: StandardMaterial3D
var _flashing := false

## White hit-flash using a shared overlay material (cheap enough for crowds).
func flash(on: bool) -> void:
	if on == _flashing:
		return
	_flashing = on
	if _flash_overlay == null:
		_flash_overlay = StandardMaterial3D.new()
		_flash_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_flash_overlay.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_flash_overlay.albedo_color = Color(1, 0.95, 0.9, 0.55)
	for m in meshes:
		m.material_overlay = _flash_overlay if on else null

func _process(_dt: float) -> void:
	if _seg_end > 0.0 and anim.is_playing() and anim.current_animation_position >= _seg_end:
		anim.pause()
		_seg_end = -1.0

# ---------------------------------------------------------------- weapons
func hand_bone() -> int:
	return skeleton.find_bone("mixamorig_RightHand")

func attach_weapon(node: Node3D, offset := Transform3D.IDENTITY) -> void:
	var ba := BoneAttachment3D.new()
	ba.bone_name = "mixamorig_RightHand"
	skeleton.add_child(ba)
	node.transform = offset
	ba.add_child(node)
	weapon = node
