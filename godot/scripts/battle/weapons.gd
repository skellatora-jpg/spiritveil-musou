class_name Weapons
extends RefCounted
## Hand props. Meshy characters come without weapons by design, so each one is attached to the
## right-hand bone here. Kaede's sabre is a scanned CC0 model; the rest are built meshes with
## PBR metal until dedicated Meshy prop models exist (see docs/HANDOFF.md).
## Every prop is built with its blade/shaft pointing along +Y and the grip at the origin.

static func _metal(c: Color, rough := 0.28, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = 0.85
	m.roughness = rough
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	return m

static func _wood() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#4a3424")
	m.roughness = 0.8
	return m

static func _box(size: Vector3, mat: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	return mi

static func _cyl(r: float, h: float, mat: Material, pos := Vector3.ZERO, r2 := -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r if r2 < 0.0 else r2
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 12
	mi.mesh = c
	mi.material_override = mat
	mi.position = pos
	return mi

## A tapered, slightly curved blade as a real mesh (not a stretched box).
static func _blade(length: float, width: float, curve: float, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 16
	var thick := width * 0.12
	var rows := []
	for i in segs + 1:
		var t := float(i) / segs
		var w := width * (1.0 - pow(t, 3.0) * 0.95)
		var y := t * length
		var off := sin(t * PI * 0.5) * curve
		rows.append([Vector3(off - w * 0.5, y, 0), Vector3(off + w * 0.5, y, 0), Vector3(off - w * 0.2, y, thick), Vector3(off - w * 0.2, y, -thick)])
	for i in segs:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		# front and back faces, meeting at the edge (index 1) and the spine (index 0)
		for face in [[0, 2, 1], [0, 1, 3]]:
			var p0: Vector3 = a[face[0]]
			var p1: Vector3 = a[face[1]]
			var p2: Vector3 = a[face[2]]
			var q0: Vector3 = b[face[0]]
			var q1: Vector3 = b[face[1]]
			var q2: Vector3 = b[face[2]]
			for tri in [[p0, q0, p1], [p1, q0, q1], [p1, q1, p2], [p2, q1, q2]]:
				for v in tri:
					st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	return mi

## Meshy-made props (tools/prep_weapon.py): grip at the origin, pointing +Y, untextured.
## Each gets a two-tone material: [split_y, band, handle colour, metal is the character's weapon colour].
const MESHY := {
	"greatsword": [0.12, 0.0, Color("#3a2a20")],
	"spear": [1.0, 0.0, Color("#d8cfc0")],
	"hammer": [0.68, 0.0, Color("#5a4030")],
	"bow": [-9.0, 0.11, Color("#e6eef2")],
}

static func _meshy(type: String, col: Color, glow: float, length_mul: float) -> Node3D:
	var path := "res://assets/weapons/%s.glb" % type
	if not ResourceLoader.exists(path):
		return null
	var inst := (load(path) as PackedScene).instantiate() as Node3D
	var cfg: Array = MESHY[type]
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/weapon_twotone.gdshader")
	mat.set_shader_parameter("split_y", cfg[0])
	mat.set_shader_parameter("split_band", cfg[1])
	mat.set_shader_parameter("handle_col", cfg[2])
	mat.set_shader_parameter("metal_col", col.lightened(0.15))
	mat.set_shader_parameter("glow_col", col)
	mat.set_shader_parameter("glow", glow * 1.5)
	if type == "bow":
		mat.set_shader_parameter("metal_metallic", 0.2)
		mat.set_shader_parameter("metal_rough", 0.5)
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).material_override = mat
	inst.scale = Vector3.ONE * length_mul
	return inst

static func make(type: String, col: Color, glow: float, length_mul := 1.0) -> Node3D:
	var root := Node3D.new()
	root.name = "Weapon"
	root.set_meta("wtype", type)
	root.set_meta("wlen", length_mul)
	if MESHY.has(type):
		var w := _meshy(type, col, glow, length_mul)
		if w:
			root.add_child(w)
			return root
	match type:
		"sabre":
			var s: PackedScene = load("res://assets/env/wooden_handle_saber/wooden_handle_saber.gltf")
			var inst := s.instantiate() as Node3D
			# The scan lies along X with the grip at the origin side; stand it up along +Y.
			var holder := Node3D.new()
			holder.add_child(inst)
			holder.set_meta("needs_fit", 1.0 * length_mul)
			root.add_child(holder)
			if glow > 0.0:
				var edge := _blade(0.82 * length_mul, 0.03, 0.06, _metal(col, 0.2, glow * 2.0))
				edge.position.y = 0.12
				root.add_child(edge)
		"greatsword":
			root.add_child(_cyl(0.022, 0.34, _wood(), Vector3(0, 0.0, 0)))
			root.add_child(_box(Vector3(0.36, 0.05, 0.07), _metal(Color("#3a3a40"), 0.4), Vector3(0, 0.18, 0)))
			var b := _blade(1.25 * length_mul, 0.17, 0.0, _metal(col.lightened(0.25), 0.32, glow))
			b.position.y = 0.2
			root.add_child(b)
		"hammer":
			root.add_child(_cyl(0.026, 0.95 * length_mul, _wood(), Vector3(0, 0.3, 0)))
			root.add_child(_box(Vector3(0.38, 0.22, 0.22), _metal(col, 0.45), Vector3(0, 0.78 * length_mul, 0)))
			root.add_child(_box(Vector3(0.42, 0.06, 0.26), _metal(Color("#b87333"), 0.35), Vector3(0, 0.78 * length_mul, 0)))
		"spear":
			root.add_child(_cyl(0.02, 1.9 * length_mul, _wood(), Vector3(0, 0.55, 0)))
			var tip := _blade(0.42, 0.09, 0.0, _metal(col, 0.22, glow))
			tip.position.y = 0.55 + 0.95 * length_mul
			root.add_child(tip)
		"bow":
			var limb := _metal(col, 0.5, glow)
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_LINE_STRIP)
			for i in 25:
				var t := float(i) / 24.0
				st.add_vertex(Vector3(0, (t - 0.5) * 1.4, -0.02))
			var string := MeshInstance3D.new()
			string.mesh = st.commit()
			var sm := StandardMaterial3D.new()
			sm.albedo_color = Color(0.9, 0.9, 0.85)
			sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			string.material_override = sm
			root.add_child(string)
			for side in [-1, 1]:
				var arm := _blade(0.72, 0.05, -0.18, limb)
				arm.rotation.z = 0.0 if side > 0 else PI
				arm.position = Vector3(0, 0, 0)
				root.add_child(arm)
		"orb":
			var mi := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.16
			sp.height = 0.32
			mi.mesh = sp
			var m := StandardMaterial3D.new()
			m.albedo_color = col
			m.emission_enabled = true
			m.emission = col
			m.emission_energy_multiplier = maxf(1.5, glow * 2.0)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color.a = 0.85
			mi.material_override = m
			mi.position = Vector3(0, 0.12, 0.12)
			root.add_child(mi)
			var l := OmniLight3D.new()
			l.light_color = col
			l.light_energy = 0.4
			l.omni_range = 3.0
			l.position = mi.position + Vector3(0, 0.35, 0.45)
			root.add_child(l)
		_:
			root.add_child(_blade(0.8 * length_mul, 0.08, 0.04, _metal(col, 0.3, glow)))
	return root

## Make the prop the right real-world size regardless of the armature's import scale.
static func fit_to_hand(w: Node3D, hand_scale: float) -> void:
	w.scale = Vector3.ONE / maxf(0.0001, hand_scale)
	for c in w.get_children():
		if c.has_meta("needs_fit"):
			var target: float = c.get_meta("needs_fit")
			var aabb := AABB()
			var first := true
			for m in c.find_children("*", "MeshInstance3D", true, false):
				var a: AABB = (m as MeshInstance3D).get_aabb()
				aabb = a if first else aabb.merge(a)
				first = false
			var longest := maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
			var k := target / maxf(0.001, longest)
			c.scale = Vector3.ONE * k
			# point the longest axis up +Y with the grip end near the hand
			if aabb.size.x >= aabb.size.y and aabb.size.x >= aabb.size.z:
				c.rotation.z = PI * 0.5
				c.position = Vector3(aabb.end.x * k, 0, 0).rotated(Vector3.FORWARD, -PI * 0.5) * 0.0
			elif aabb.size.z >= aabb.size.y:
				c.rotation.x = -PI * 0.5
