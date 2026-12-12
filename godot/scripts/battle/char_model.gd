class_name CharModel
extends Node3D
## Wraps a Meshy GLB: scales it to the character's height, strips horizontal root motion
## (the game moves the unit, not the clip), maps gameplay animation names onto the clips,
## adds an anime rim + outline on heroes, and attaches the weapon prop to the right hand.

static var _prepared := {}      # glb path -> true once its animations are cleaned
static var _ual := {}           # model id -> AnimationLibrary of retargeted Quaternius clips (or null)
static var _slices := {}        # glb path -> {"lib": AnimationLibrary, "combo": [names], "special": [...], "musou": [...]}
const SLICE_COUNT := {"combo": 6, "special": 4, "musou": 3}
var _slice_info: Dictionary = {}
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

var body_height := 1.75

func setup(id: String, height: float, opts := {}) -> void:
	body_height = height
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
	if not _ual.has(id):
		_ual[id] = _load_ual(id)
	if _ual[id] != null and not anim.has_animation_library("ual"):
		anim.add_animation_library("ual", _ual[id])
	if opts.get("hero", false) and anim.has_animation("combo"):
		if not _slices.has(path):
			_slices[path] = _build_slices()
		_slice_info = _slices[path]
		if not anim.has_animation_library("sv"):
			anim.add_animation_library("sv", _slice_info.lib)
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

# ---------------------------------------------------------------- extra clips (cutscene acting)
## tools/retarget_ual.py bakes the CC0 Universal Animation Library onto each character's own rig.
## Here those keyframes become Animation resources on the same skeleton tracks the GLB uses.
func _load_ual(id: String):
	var base := "res://assets/anim/%s" % id
	if not FileAccess.file_exists(base + ".json"):
		return null
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
	var data := FileAccess.get_file_as_bytes(base + ".bin")
	# find how this GLB's tracks address the skeleton, e.g. "Armature/Skeleton3D:mixamorig_Hips"
	var prefix := ""
	for an in anim.get_animation_list():
		var a: Animation = anim.get_animation(an)
		for t in a.get_track_count():
			var pth := str(a.track_get_path(t))
			if ":" in pth:
				prefix = pth.split(":")[0]
				break
		if prefix != "":
			break
	if prefix == "":
		return null
	var lib := AnimationLibrary.new()
	var bones: Array = meta.bones
	var nb := bones.size()
	var hips: String = meta.hips
	var floats := data.to_float32_array()
	for c in meta.clips:
		var a := Animation.new()
		var fps := float(c.fps)
		var nf := int(c.frames)
		a.length = maxf(0.05, (nf - 1) / fps)
		a.loop_mode = Animation.LOOP_LINEAR if c.loop else Animation.LOOP_NONE
		var tracks := []
		for b in bones:
			var tr := a.add_track(Animation.TYPE_ROTATION_3D)
			a.track_set_path(tr, NodePath(prefix + ":" + str(b)))
			tracks.append(tr)
		var hp := a.add_track(Animation.TYPE_POSITION_3D)
		a.track_set_path(hp, NodePath(prefix + ":" + hips))
		var stride := nb * 4 + 3
		var base_i := int(c.offset) / 4
		for f in nf:
			var o := base_i + f * stride
			var tt := f / fps
			for k in nb:
				var q := Quaternion(floats[o + k * 4], floats[o + k * 4 + 1], floats[o + k * 4 + 2], floats[o + k * 4 + 3])
				a.rotation_track_insert_key(tracks[k], tt, q)
			var po := o + nb * 4
			a.position_track_insert_key(hp, tt, Vector3(floats[po], floats[po + 1], floats[po + 2]))
		lib.add_animation(str(c.name), a)
	return lib

# ---------------------------------------------------------------- combo slicing
## Meshy gives one long combo clip. Cut it where the body actually pauses between swings, so each
## hit is a whole motion, and keep the pieces as real animations so they cross-fade into each other.
func _build_slices() -> Dictionary:
	var lib := AnimationLibrary.new()
	var out := {"lib": lib}
	for src in SLICE_COUNT:
		var clip := _resolve(src)
		out[src] = []
		if clip == "":
			continue
		var a: Animation = anim.get_animation(clip)
		var cuts := _cut_points(a, SLICE_COUNT[src])
		if OS.get_cmdline_user_args().has("--debug-models"):
			print("[slices] %s %s len=%.2f cuts=%s" % [model_id, src, a.length, cuts])
		for i in cuts.size() - 1:
			var piece := _slice(a, cuts[i], cuts[i + 1])
			var nm := "%s_%d" % [src, i]
			lib.add_animation(nm, piece)
			out[src].append(nm)
	return out

func _cut_points(a: Animation, n: int) -> Array:
	var length := a.length
	var fps := 30.0
	var steps := int(length * fps)
	var energy := PackedFloat32Array()
	energy.resize(steps + 1)
	for t in a.get_track_count():
		if a.track_get_type(t) != Animation.TYPE_ROTATION_3D:
			continue
		var prev := a.rotation_track_interpolate(t, 0.0)
		for i in range(1, steps + 1):
			var q := a.rotation_track_interpolate(t, i / fps)
			energy[i] += prev.angle_to(q)
			prev = q
	# smooth so a single twitchy frame can't win
	var sm := PackedFloat32Array()
	sm.resize(energy.size())
	for i in energy.size():
		var acc := 0.0
		var c := 0
		for k in range(i - 3, i + 4):
			if k >= 0 and k < energy.size():
				acc += energy[k]
				c += 1
		sm[i] = acc / maxf(1.0, c)
	var cuts := [0.0]
	for k in range(1, n):
		var target := length * k / n
		var win := length / n * 0.35
		var best := target
		var bv := INF
		for i in range(int((target - win) * fps), int((target + win) * fps) + 1):
			if i <= 0 or i >= sm.size():
				continue
			if sm[i] < bv:
				bv = sm[i]
				best = i / fps
		cuts.append(maxf(best, cuts[-1] + 0.12))
	cuts.append(length)
	return cuts

func _slice(a: Animation, t0: float, t1: float) -> Animation:
	var b := Animation.new()
	b.length = maxf(0.05, t1 - t0)
	b.loop_mode = Animation.LOOP_NONE
	for t in a.get_track_count():
		var ty := a.track_get_type(t)
		if not ty in [Animation.TYPE_ROTATION_3D, Animation.TYPE_POSITION_3D, Animation.TYPE_SCALE_3D]:
			continue
		var nt := b.add_track(ty)
		b.track_set_path(nt, a.track_get_path(t))
		b.track_set_interpolation_type(nt, a.track_get_interpolation_type(t))
		var times := [t0]
		for k in a.track_get_key_count(t):
			var kt := a.track_get_key_time(t, k)
			if kt > t0 + 0.001 and kt < t1 - 0.001:
				times.append(kt)
		times.append(t1)
		for kt in times:
			match ty:
				Animation.TYPE_ROTATION_3D:
					b.rotation_track_insert_key(nt, kt - t0, a.rotation_track_interpolate(t, kt))
				Animation.TYPE_POSITION_3D:
					b.position_track_insert_key(nt, kt - t0, a.position_track_interpolate(t, kt))
				Animation.TYPE_SCALE_3D:
					b.scale_track_insert_key(nt, kt - t0, a.scale_track_interpolate(t, kt))
	return b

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
	if current.begins_with("sv/") and blend < 0.0:
		blend = 0.22      # settle out of an attack instead of snapping
	current = clip + ("_idle" if idle_sub else "")
	_seg_end = -1.0
	var length := anim.get_animation(clip).length
	var speed := 1.0 if dur <= 0 else length / dur
	if idle_sub:
		speed = 0.18
	anim.play(clip, blend, speed)

## Play one piece of a sliced clip, cross-fading from whatever was playing. Returns how long it
## will actually take, so the move's hit timing can follow the animation.
func play_slice(src: String, idx: int, dur: float) -> float:
	var names: Array = _slice_info.get(src, [])
	if names.is_empty():
		play_segment(src, idx, SLICE_COUNT.get(src, 6), dur)
		return dur
	var nm: String = "sv/" + names[idx % names.size()]
	var length := anim.get_animation(nm).length
	var speed := clampf(length / maxf(0.05, dur), 0.8, 2.3)
	current = nm
	_seg_end = -1.0
	anim.play(nm, 0.09, speed)
	if anim.current_animation == nm:
		anim.seek(0.0, false)
	return length / speed

## Play one of the retargeted library clips ("sword_a", "cast"...) squeezed or stretched toward dur.
## Returns how long it will really take, or -1 if this model has no such clip.
func play_clip(clip: String, dur: float, lo := 0.75, hi := 2.4) -> float:
	var nm := "ual/" + clip
	if anim == null or not anim.has_animation(nm):
		return -1.0
	var length := anim.get_animation(nm).length
	var speed := clampf(length / maxf(0.05, dur), lo, hi)
	current = nm
	_seg_end = -1.0
	anim.play(nm, 0.1, speed)
	if anim.current_animation == nm:
		anim.seek(0.0, false)
	return length / speed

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
