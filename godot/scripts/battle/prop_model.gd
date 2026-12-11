class_name PropModel
extends Node3D
## Visual for things that aren't characters (anchor crystals). Answers the same calls as
## CharModel so a Unit can carry it.

var active := true
var anim: PropModel:
	get:
		return self
var _mat: StandardMaterial3D

static func crystal(col: Color) -> PropModel:
	var p := PropModel.new()
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = 0.9
	cm.height = 3.6
	cm.radial_segments = 5
	cm.rings = 1
	mi.mesh = cm
	mi.position.y = 1.8 + 0.6
	p._mat = StandardMaterial3D.new()
	p._mat.albedo_color = Color(col.r, col.g, col.b, 0.8)
	p._mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	p._mat.metallic = 0.3
	p._mat.roughness = 0.1
	p._mat.emission_enabled = true
	p._mat.emission = col
	p._mat.emission_energy_multiplier = 1.6
	mi.material_override = p._mat
	p.add_child(mi)
	var low := mi.duplicate() as MeshInstance3D
	low.rotation.x = PI
	low.scale = Vector3(1, 0.35, 1)
	low.position.y = 0.6
	p.add_child(low)
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = 1.5
	l.omni_range = 8.0
	l.position.y = 2.0
	p.add_child(l)
	return p

func play(_n: String, _d := -1.0, _b := -1.0) -> void:
	pass

func play_segment(_n: String, _s: int, _ss: int, _d: float) -> void:
	pass

func has_clip(_n: String) -> bool:
	return false

func set_speed_scale(_s: float) -> void:
	pass

func flash(on: bool) -> void:
	if _mat:
		_mat.emission_energy_multiplier = 4.0 if on else 1.6

func _process(dt: float) -> void:
	rotation.y += dt * 0.6
