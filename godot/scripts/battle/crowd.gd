class_name Crowd
extends Node3D
## Draws every rank-and-file soldier with one MultiMesh, animated from baked vertex textures.
## Officers, heroes and bosses keep their full skinned CharModel; troops get a CrowdModel,
## which looks like a CharModel to the rest of the game but only holds animation state.

const MAX := 1500

var meta: Dictionary
var mmi: MultiMeshInstance3D
var B
var ready_ok := false
var kind := ""

static var _shared: Dictionary = {}   # id -> {mesh, meta} so restarts don't reload

func setup(battle, id := "footman") -> void:
	B = battle
	var dir := "res://assets/crowd/%s/" % id
	if not FileAccess.file_exists(dir + "vat.json"):
		push_warning("No baked crowd for %s, run tools/bake_vat.py" % id)
		return
	if not _shared.has(id):
		_shared[id] = _load(dir)
	var s: Dictionary = _shared[id]
	meta = s.meta
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = s.mesh
	kind = id
	mm.instance_count = MAX
	mm.visible_instance_count = 0
	mmi = MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.custom_aabb = AABB(Vector3(-400, -60, -400), Vector3(800, 200, 800))
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if GameData.settings.quality == "low" else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mmi)
	ready_ok = true

static func _load(dir: String) -> Dictionary:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "vat.json"))
	var nv: int = meta.verts
	var nf: int = meta.frames
	var pos_bytes := FileAccess.get_file_as_bytes(dir + "vat_pos.bin")
	var nrm_bytes := FileAccess.get_file_as_bytes(dir + "vat_nrm.bin")
	var pos_img := Image.create_from_data(nv, nf, false, Image.FORMAT_RGBH, pos_bytes)
	var nrm_img := Image.create_from_data(nv, nf, false, Image.FORMAT_RGB8, nrm_bytes)
	var pos_tex := ImageTexture.create_from_image(pos_img)
	var nrm_tex := ImageTexture.create_from_image(nrm_img)
	# rest mesh: frame 0 positions, UVs, indices
	var mb := FileAccess.get_file_as_bytes(dir + "mesh.bin")
	var nb: int = meta.body_verts
	var uv := mb.slice(0, nb * 8).to_float32_array()
	var off := nb * 8
	var bi := mb.slice(off, off + int(meta.body_indices) * 4).to_int32_array()
	off += int(meta.body_indices) * 4
	var wi := mb.slice(off, off + int(meta.weapon_indices) * 4).to_int32_array()
	var verts := PackedVector3Array()
	verts.resize(nv)
	for i in nv:
		var c := pos_img.get_pixel(i, 0)
		verts[i] = Vector3(c.r, c.g, c.b)
	var uvs := PackedVector2Array()
	uvs.resize(nb)
	for i in nb:
		uvs[i] = Vector2(uv[i * 2], uv[i * 2 + 1])
	var albedo: Texture2D = load(dir + "albedo.png") if ResourceLoader.exists(dir + "albedo.png") else null
	if albedo == null:
		var img := Image.load_from_file(ProjectSettings.globalize_path(dir + "albedo.png"))
		img.generate_mipmaps()
		albedo = ImageTexture.create_from_image(img)
	var mesh := ArrayMesh.new()
	# body
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = verts.slice(0, nb)
	a[Mesh.ARRAY_TEX_UV] = uvs
	a[Mesh.ARRAY_INDEX] = bi
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var body := ShaderMaterial.new()
	body.shader = load("res://shaders/vat_crowd.gdshader")
	body.set_shader_parameter("vat_pos", pos_tex)
	body.set_shader_parameter("vat_nrm", nrm_tex)
	body.set_shader_parameter("albedo_tex", albedo)
	mesh.surface_set_material(0, body)
	# weapon (its own vertices; the shader offsets VERTEX_ID into the texture)
	if wi.size() > 0:
		var wverts := verts.slice(nb)
		var wid := PackedInt32Array()
		for k in wi:
			wid.append(k - nb)
		var w := []
		w.resize(Mesh.ARRAY_MAX)
		w[Mesh.ARRAY_VERTEX] = wverts
		w[Mesh.ARRAY_INDEX] = wid
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, w)
		var wm: ShaderMaterial = body.duplicate()
		wm.set_shader_parameter("id_offset", nb)
		wm.set_shader_parameter("is_weapon", true)
		match str(meta.get("weapon_kind", "sword")):
			"bow":
				wm.set_shader_parameter("weapon_col", Color("#6b4528"))
				wm.set_shader_parameter("weapon_metal", 0.0)
			"sack":
				wm.set_shader_parameter("weapon_col", Color("#a8916a"))
				wm.set_shader_parameter("weapon_metal", 0.0)
		mesh.surface_set_material(1, wm)
	return {"mesh": mesh, "meta": meta}

func make_model(height: float, tint: Color, emission: float, weapon: bool) -> CrowdModel:
	var m := CrowdModel.new()
	m.clips = meta.clips
	m.scale = Vector3.ONE * (height / 1.7)
	m.tint = tint
	m.emission = emission
	m.weapon = weapon
	m.crowd_kind = kind
	m.play("idle")
	m.t = randf() * 2.0
	return m

func _process(dt: float) -> void:
	if not ready_ok or B == null:
		return
	var mm := mmi.multimesh
	var n := 0
	for u in B.units:
		var m = u.model
		if not (m is CrowdModel) or not m.visible or m.crowd_kind != kind:
			continue
		if n >= MAX:
			break
		m.advance(dt * (B.hitstop_scale if B.hitstop > 0.0 else 1.0))
		var basis := Basis(Vector3.UP, u.face).scaled(m.scale)
		var at := Vector3(u.pos.x, u.y, u.pos.y)
		if u.dead and u.data.has("rag") and u.data.rag.has("basis"):
			# a body thrown by the blow that killed it
			var yaw := Basis(Vector3.UP, u.face)
			basis = (yaw * u.data.rag.basis).scaled(m.scale)
			at += yaw * u.data.rag.offset
		mm.set_instance_transform(n, Transform3D(basis, at))
		mm.set_instance_color(n, Color(m.tint.r, m.tint.g, m.tint.b, 1.0 if m.flashing else 0.0))
		mm.set_instance_custom_data(n, Color(m.row_a, m.row_b, m.blend, m.emission + (2.0 if m.weapon else 0.0)))
		n += 1
	mm.visible_instance_count = n
