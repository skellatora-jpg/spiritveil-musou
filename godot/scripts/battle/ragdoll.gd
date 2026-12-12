class_name Ragdoll
extends Node3D
## A fallen soldier as a real physics body: the skinned model with a simulated bone for each limb, thrown by
## the blow that killed it and left to fold up on the ground. Rank and file are drawn as one baked crowd with
## no bones, so a kill near the camera swaps that soldier for one of these. Far-off kills keep the cheap throw.

const MAX_ACTIVE := 18
const PER_FRAME := 5
const NEAR := 48.0
const LIFE := 4.6
const TERRAIN_LAYER := 1 << 9
## bone, bone its far end points at, radius, mass
const PARTS := [
	["Hips", "Spine1", 0.15, 9.0], ["Spine2", "Neck", 0.16, 10.0], ["Head", "HeadTop_End", 0.11, 3.5],
	["LeftArm", "LeftForeArm", 0.055, 1.6], ["LeftForeArm", "LeftHand", 0.05, 1.2],
	["RightArm", "RightForeArm", 0.055, 1.6], ["RightForeArm", "RightHand", 0.05, 1.2],
	["LeftUpLeg", "LeftLeg", 0.08, 5.0], ["LeftLeg", "LeftFoot", 0.065, 3.0],
	["RightUpLeg", "RightLeg", 0.08, 5.0], ["RightLeg", "RightFoot", 0.065, 3.0],
]

static var active := 0
static var _frame := -1
static var _this_frame := 0
static var _scenes := {}

var sim: PhysicalBoneSimulator3D
var bones: Array[PhysicalBone3D] = []
var age := 0.0
var _mats: Array = []

static func body_id(model) -> String:
	if model is CrowdModel:
		return str(model.crowd_kind).get_slice("_", 0)
	if model is CharModel:
		return model.model_id
	return ""

## Whether this death can be a physics body right now.
static func can_spawn(model, at: Vector3, cam_at: Vector3) -> bool:
	var id := body_id(model)
	if id == "" or not ResourceLoader.exists("res://assets/characters/%s/%s.glb" % [id, id]):
		return false
	var f := Engine.get_process_frames()
	if f != _frame:
		_frame = f
		_this_frame = 0
	return active < MAX_ACTIVE and _this_frame < PER_FRAME and at.distance_to(cam_at) < NEAR

static func spawn(parent: Node, id: String, at: Vector3, face: float, height: float, tint: Color, vel: Vector3) -> Ragdoll:
	var path := "res://assets/characters/%s/%s.glb" % [id, id]
	if not _scenes.has(path):
		_scenes[path] = load(path)
	var r := Ragdoll.new()
	parent.add_child(r)
	r.global_transform = Transform3D(Basis(Vector3.UP, face), at)
	r._build(_scenes[path], tint, vel)
	_this_frame += 1
	active += 1
	return r

func _build(scene: PackedScene, tint: Color, vel: Vector3) -> void:
	var inst: Node3D = scene.instantiate()
	add_child(inst)
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for i in m.mesh.get_surface_count():
			var base: Material = m.get_active_material(i)
			if base is StandardMaterial3D:
				var mat: StandardMaterial3D = base.duplicate()
				mat.metallic = 0.0
				mat.metallic_texture = null
				mat.roughness = 0.85
				mat.roughness_texture = null
				mat.albedo_color = tint
				m.set_surface_override_material(i, mat)
				_mats.append(mat)
	var sk: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
	var aps := inst.find_children("*", "AnimationPlayer", true, false)
	if not aps.is_empty():
		# start from a body that has just been struck, not from a parade-ground pose
		var ap: AnimationPlayer = aps[0]
		for n in ["hit", "knockdown", "idle_loop"]:
			if ap.has_animation(n):
				ap.play(n)
				ap.seek(minf(0.12, ap.get_animation(n).length * 0.5), true)
				break
		ap.pause()
		ap.active = false
	sim = PhysicalBoneSimulator3D.new()
	sk.add_child(sim)
	for part in PARTS:
		var bi := _find(sk, part[0])
		var ci := _find(sk, part[1])
		if bi < 0:
			continue
		var pb := PhysicalBone3D.new()
		pb.bone_name = sk.get_bone_name(bi)
		pb.joint_type = PhysicalBone3D.JOINT_TYPE_PIN
		pb.mass = part[3]
		pb.linear_damp = 0.15
		pb.angular_damp = 2.2
		pb.collision_layer = 0
		pb.collision_mask = TERRAIN_LAYER
		pb.friction = 0.9
		pb.bounce = 0.05
		var cs := CollisionShape3D.new()
		var to := Vector3(0, 0.2, 0)
		if ci >= 0:
			# where the next bone sits, in this bone's own space
			to = (sk.get_bone_global_rest(bi).affine_inverse() * sk.get_bone_global_rest(ci)).origin
		var rad: float = part[2]
		if to.length() > rad * 2.2:
			var cap := CapsuleShape3D.new()
			cap.radius = rad
			cap.height = to.length()
			cs.shape = cap
			var y := to.normalized()
			var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
			cs.transform = Transform3D(Basis(x, y, x.cross(y)), to * 0.5)
		else:
			var sph := SphereShape3D.new()
			sph.radius = rad
			cs.shape = sph
			cs.position = to * 0.5
		pb.add_child(cs)
		sim.add_child(pb)
		bones.append(pb)
	if bones.is_empty():
		return
	sk.force_update_all_bone_transforms()
	for pb in bones:
		pb.global_transform = (sk.global_transform * sk.get_bone_global_pose(pb.get_bone_id())).orthonormalized()
	sim.physical_bones_start_simulation()
	# the blow lands high on the body: the chest leaves first and the legs trail after it
	var spin := Vector3(randf_range(-1, 1), randf_range(-0.4, 0.4), randf_range(-1, 1)) * 5.0
	for pb in bones:
		var up: float = clampf((pb.global_position.y - global_position.y) / 1.5, 0.0, 1.0)
		pb.linear_velocity = vel * (0.7 + 0.5 * up) + Vector3(randf_range(-1, 1), randf_range(0, 1.2), randf_range(-1, 1)) * 0.8
		pb.angular_velocity = spin * randf_range(0.5, 1.2)

func _find(sk: Skeleton3D, short: String) -> int:
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i)
		if n == short or n.ends_with(":" + short) or n.ends_with("_" + short):
			return i
	return -1

func _process(dt: float) -> void:
	age += dt
	if age > LIFE - 0.7:
		# sink into the ground rather than blink out
		position.y -= dt * 0.9
		for pb in bones:
			pb.collision_mask = 0
			pb.gravity_scale = 0.0
			pb.linear_velocity = Vector3(0, -0.9, 0)
			pb.angular_velocity = Vector3.ZERO
	if age >= LIFE:
		queue_free()

func _exit_tree() -> void:
	active = maxi(0, active - 1)
