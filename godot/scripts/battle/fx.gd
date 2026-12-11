class_name FX
extends Node3D
## Pooled combat effects. Everything here is additive/unshaded so it reads well against the
## ACES-tonemapped scene and blooms through the glow pass.

const POOL_PARTICLES := 40
const POOL_SLASH := 16
const POOL_RING := 12
const POOL_TEXT := 48

var _parts: Array[GPUParticles3D] = []
var _part_i := 0
var _slashes: Array[MeshInstance3D] = []
var _slash_i := 0
var _rings: Array[MeshInstance3D] = []
var _ring_i := 0
var _texts: Array[Label3D] = []
var _text_i := 0
var _arc_mesh: ArrayMesh
var _cam: Camera3D

const ELEMENT_COL := {"petals": Color("#ff8ac4"), "petalBurst": Color("#ff8ac4"), "petalLine": Color("#ff8ac4"),
	"wolfSpin": Color("#6ac8ff"), "wolfLine": Color("#6ac8ff"), "frost": Color("#bfe8ff"), "iceBloom": Color("#bfe8ff"),
	"iceRain": Color("#bfe8ff"), "flameArc": Color("#ff7a2a"), "flameRing": Color("#ff7a2a"), "eruption": Color("#ff8a2a"),
	"explosion": Color("#ffb04a"), "light": Color("#fff1b8"), "lightLine": Color("#fff1b8"), "lightPillar": Color("#fff1b8"),
	"quake": Color("#ffd9a0"), "sparks": Color("#ffcc66"), "hex": Color("#c79aff"), "hexBurst": Color("#c79aff")}

func _ready() -> void:
	_arc_mesh = _build_arc(2.2, 24)
	for i in POOL_PARTICLES:
		_parts.append(_make_emitter())
	for i in POOL_SLASH:
		var mi := MeshInstance3D.new()
		mi.mesh = _arc_mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = _add_mat(Color.WHITE)
		mi.visible = false
		add_child(mi)
		_slashes.append(mi)
	for i in POOL_RING:
		var mi := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.92
		tm.outer_radius = 1.0
		tm.rings = 48
		tm.ring_segments = 4
		mi.mesh = tm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = _add_mat(Color.WHITE)
		mi.visible = false
		add_child(mi)
		_rings.append(mi)
	for i in POOL_TEXT:
		var l := Label3D.new()
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.fixed_size = true
		l.pixel_size = 0.0011
		l.font_size = 46
		l.outline_size = 10
		l.outline_modulate = Color(0, 0, 0, 0.85)
		l.visible = false
		add_child(l)
		_texts.append(l)

func _add_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = c
	m.no_depth_test = false
	return m

func _build_arc(arc: float, segs: int) -> ArrayMesh:
	# A crescent ribbon in the XZ plane, facing +Z, radius 1. Vertex alpha fades toward the tail.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in segs:
		var t0 := float(i) / segs
		var t1 := float(i + 1) / segs
		var a0 := -arc * 0.5 + arc * t0
		var a1 := -arc * 0.5 + arc * t1
		var w0 := sin(t0 * PI) * 0.45
		var w1 := sin(t1 * PI) * 0.45
		var pts := [
			[Vector3(sin(a0), 0, cos(a0)) * (1.0 - w0), Color(1, 1, 1, t0 * 0.3)],
			[Vector3(sin(a0), 0, cos(a0)) * (1.0 + w0 * 0.25), Color(1, 1, 1, t0)],
			[Vector3(sin(a1), 0, cos(a1)) * (1.0 - w1), Color(1, 1, 1, t1 * 0.3)],
			[Vector3(sin(a1), 0, cos(a1)) * (1.0 + w1 * 0.25), Color(1, 1, 1, t1)]]
		for idx in [0, 1, 2, 2, 1, 3]:
			st.set_color(pts[idx][1])
			st.add_vertex(pts[idx][0])
	return st.commit()

func _make_emitter() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = 24
	p.lifetime = 0.55
	p.explosiveness = 1.0
	p.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 180.0
	pm.initial_velocity_min = 3.0
	pm.initial_velocity_max = 8.0
	pm.gravity = Vector3(0, -12, 0)
	pm.damping_min = 2.0
	pm.damping_max = 4.0
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	var curve := CurveTexture.new()
	var c := Curve.new()
	c.add_point(Vector2(0, 1))
	c.add_point(Vector2(1, 0))
	curve.curve = c
	pm.scale_curve = curve
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.18, 0.18)
	var m := _add_mat(Color.WHITE)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	var g := GradientTexture2D.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	g.gradient = grad
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	m.albedo_texture = g
	q.material = m
	p.draw_pass_1 = q
	p.visibility_aabb = AABB(Vector3(-8, -8, -8), Vector3(16, 16, 16))
	add_child(p)
	return p

# ---------------------------------------------------------------- primitives
func burst(at: Vector3, col: Color, n := 10, speed := 6.0, up := 0.0) -> void:
	var p := _parts[_part_i]
	_part_i = (_part_i + 1) % _parts.size()
	p.global_position = at
	p.amount_ratio = clampf(n / 24.0, 0.1, 1.0)
	var pm: ParticleProcessMaterial = p.process_material
	pm.color = col * 2.2
	pm.initial_velocity_min = speed * 0.4
	pm.initial_velocity_max = speed
	pm.gravity = Vector3(0, -12.0 + up, 0)
	p.restart()
	p.emitting = true

func slash(u: Unit, radius: float, col: Color, arc := 2.2, dir := 1) -> void:
	var mi := _slashes[_slash_i]
	_slash_i = (_slash_i + 1) % _slashes.size()
	mi.visible = true
	mi.global_position = u.pos3() + Vector3(0, 1.05 * u.scale.y, 0)
	mi.rotation = Vector3(randf_range(-0.25, 0.25), u.face, randf_range(-0.35, 0.35) * dir)
	var sx := radius * maxf(0.5, arc / 2.2)
	mi.scale = Vector3(sx * dir, 1, radius)
	var mat: StandardMaterial3D = mi.material_override
	mat.albedo_color = Color(col.r * 2.5, col.g * 2.5, col.b * 2.5, 1.0)
	var tw := create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.2)
	tw.parallel().tween_property(mi, "scale", mi.scale * 1.12, 0.2)
	tw.tween_callback(func(): mi.visible = false)

func ring(at: Vector3, radius: float, col: Color, dur := 0.45) -> void:
	var mi := _rings[_ring_i]
	_ring_i = (_ring_i + 1) % _rings.size()
	mi.visible = true
	mi.global_position = at + Vector3(0, 0.25, 0)
	mi.scale = Vector3.ONE * radius * 0.3
	var mat: StandardMaterial3D = mi.material_override
	mat.albedo_color = Color(col.r * 2.0, col.g * 2.0, col.b * 2.0, 0.9)
	var tw := create_tween()
	tw.tween_property(mi, "scale", Vector3(radius, 1.5, radius), dur).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, dur)
	tw.tween_callback(func(): mi.visible = false)

func explosion(at: Vector3, r: float, col: Color) -> void:
	burst(at + Vector3(0, 0.4, 0), col, 24, 12.0, 6.0)
	burst(at + Vector3(0, 0.8, 0), Color(1, 0.9, 0.6), 16, 6.0, 10.0)
	ring(at, r, col, 0.5)
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = 6.0
	l.omni_range = r * 3.0
	l.position = at + Vector3(0, 1.5, 0)
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.4)
	tw.tween_callback(l.queue_free)

func pillar(at: Vector3, h: float, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.9
	cm.bottom_radius = 1.4
	cm.height = h
	mi.mesh = cm
	var mat := _add_mat(Color(col.r * 3, col.g * 3, col.b * 3, 0.7))
	mat.vertex_color_use_as_albedo = false
	mi.material_override = mat
	mi.position = at + Vector3(0, h * 0.5, 0)
	add_child(mi)
	var tw := create_tween()
	tw.tween_property(mi, "scale", Vector3(0.1, 1.0, 0.1), 0.7)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.7)
	tw.tween_callback(mi.queue_free)

func text(at: Vector3, s: String, col: Color, size := 46, rise := 1.4, dur := 0.9) -> void:
	var l := _texts[_text_i]
	_text_i = (_text_i + 1) % _texts.size()
	l.visible = true
	l.text = s
	l.font_size = size
	l.modulate = col
	l.global_position = at
	var tw := create_tween()
	tw.tween_property(l, "global_position", at + Vector3(0, rise, 0), dur).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(l, "modulate:a", 0.0, dur).set_delay(dur * 0.5)
	tw.tween_callback(func(): l.visible = false)

func projectile(kind: String, col: Color, size: float) -> Node3D:
	var mi := MeshInstance3D.new()
	var mat := _add_mat(Color(col.r * 3, col.g * 3, col.b * 3, 1))
	mat.vertex_color_use_as_albedo = false
	if kind in ["fireball", "bigFire", "lightOrb", "hexbolt"]:
		var sm := SphereMesh.new()
		sm.radius = 0.28 * size
		sm.height = 0.56 * size
		mi.mesh = sm
	else:
		var cm := CapsuleMesh.new()
		cm.radius = 0.05 * size
		cm.height = 1.1 * size
		mi.mesh = cm
		mi.rotation.x = PI * 0.5
		var holder := Node3D.new()
		holder.add_child(mi)
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(holder)
		return holder
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

# ---------------------------------------------------------------- zones
func zone_marker(z: Dictionary) -> Node3D:
	var root := Node3D.new()
	var y: float = z.get("y", 0.0)
	root.position = Vector3(z.pos.x, y + 0.12, z.pos.y)
	var col: Color = z.col
	var outline := MeshInstance3D.new()
	var fill := MeshInstance3D.new()
	if z.kind == "ring":
		var tm := TorusMesh.new()
		tm.inner_radius = 0.93
		tm.outer_radius = 1.0
		tm.rings = 64
		tm.ring_segments = 4
		outline.mesh = tm
		outline.scale = Vector3(1, 1.2, 1)
		fill.mesh = TorusMesh.new()
		fill.visible = false
	elif z.kind == "line" or z.kind == "beam":
		var bm := BoxMesh.new()
		bm.size = Vector3(z.w * 2.0, 0.05, z.len)
		outline.mesh = bm
		outline.position = Vector3(0, 0, z.len * 0.5)
		var bm2 := BoxMesh.new()
		bm2.size = Vector3(z.w * 2.0, 0.06, z.len)
		fill.mesh = bm2
		fill.position = outline.position
		root.rotation.y = z.ang
	else:
		var cm := CylinderMesh.new()
		cm.top_radius = z.r
		cm.bottom_radius = z.r
		cm.height = 0.05
		outline.mesh = cm
		var cm2 := CylinderMesh.new()
		cm2.top_radius = z.r
		cm2.bottom_radius = z.r
		cm2.height = 0.06
		fill.mesh = cm2
	var m1 := _add_mat(Color(col.r, col.g, col.b, 0.25))
	m1.vertex_color_use_as_albedo = false
	m1.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	var m2 := _add_mat(Color(col.r * 1.5, col.g * 1.5, col.b * 1.5, 0.45))
	m2.vertex_color_use_as_albedo = false
	outline.material_override = m1
	fill.material_override = m2
	fill.scale = Vector3(0.01, 1, 0.01) if z.kind != "line" else Vector3(1, 1, 0.01)
	root.add_child(outline)
	root.add_child(fill)
	root.set_meta("fill", fill)
	add_child(root)
	return root

func update_zone_marker(z: Dictionary, k: float) -> void:
	var fill: MeshInstance3D = z.node.get_meta("fill")
	if z.kind == "ring":
		return
	if z.kind == "line" or z.kind == "beam":
		fill.scale = Vector3(1, 1, maxf(0.01, k))
		fill.position.z = z.len * 0.5 * k
	else:
		fill.scale = Vector3(maxf(0.01, k), 1, maxf(0.01, k))

func zone_burst(z: Dictionary) -> void:
	var at := Vector3(z.pos.x, z.get("y", 0.0), z.pos.y)
	if z.kind == "line":
		var f := Vector3(sin(z.ang), 0, cos(z.ang))
		var k := 1.0
		while k < z.len:
			burst(at + f * k + Vector3(0, 0.4, 0), z.col, 6, 7.0, 8.0)
			k += 3.0
	else:
		burst(at + Vector3(0, 0.4, 0), z.col, 24, 10.0, 6.0)
		ring(at, z.r, z.col, 0.4)

# ---------------------------------------------------------------- per-move visuals
func move_fx(u: Unit, m: Dictionary) -> void:
	var kind: String = m.get("fx", "slash")
	var col: Color = ELEMENT_COL.get(kind, u.fx_col)
	var R: float = m.get("range", 3.0)
	var arc: float = m.get("arc", 2.0)
	var anim: String = m.get("anim", "")
	var dir := -1 if anim == "slashR" else 1
	match kind:
		"slash", "frost", "flameArc", "light", "hex":
			if not m.has("proj"):
				slash(u, R * 0.8, col, minf(arc, 3.2), dir)
		"petals", "wolfSpin":
			slash(u, R * 0.85, col, minf(arc, 6.2), dir)
			burst(u.pos3() + Vector3(0, 1.1, 0), col, 18, R * 2.0)
		"petalBurst", "flameRing", "hexBurst", "iceBloom", "iceRain", "sealField":
			var c := u.forward(R * 0.6) if R > float(m.get("aoe", 0.0)) + 1.0 else u.pos
			var at := Vector3(c.x, u.y, c.y)
			ring(at, float(m.get("aoe", R)), col)
			burst(at + Vector3(0, 0.6, 0), col, 24, 8.0, 6.0)
		"quake", "eruption", "explosion":
			var c2 := u.pos if arc >= 6.2 else u.forward(R * 0.6)
			var at2 := Vector3(c2.x, u.y, c2.y)
			ring(at2, float(m.get("aoe", 5.0)), col)
			burst(at2 + Vector3(0, 0.3, 0), col, 24, 9.0, 4.0)
			burst(at2 + Vector3(0, 0.2, 0), Color(0.55, 0.48, 0.4), 16, 5.0, 8.0)
		"petalLine", "wolfLine", "lightLine":
			var k := 1.0
			while k < R:
				var c3 := u.forward(k)
				burst(Vector3(c3.x, u.y + 1.0, c3.y), col, 6, 4.0)
				k += 1.6
		"lightPillar":
			pillar(u.pos3(), 9.0, col)
			ring(u.pos3(), float(m.get("aoe", 6.0)), col)
		"sparks":
			burst(u.pos3() + Vector3(0, 1.1, 0), col, 16, 9.0)
		_:
			if not m.has("proj"):
				slash(u, R * 0.8, col, minf(arc, 3.0), dir)
