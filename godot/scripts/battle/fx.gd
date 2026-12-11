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
	_build_shapes()
	for i in POOL_SHAPED:
		_shaped.append(_make_shaped())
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

# ---------------------------------------------------------------- hero-themed particles
## Each hero's attacks throw something of their own: Kaede sheds blossom, Rhyza spits flame and embers,
## Gwynir cracks off ice, Rovan's swings leave claw marks, Brom strikes forge sparks, Elias trails gold motes.
const POOL_SHAPED := 36
var _shaped: Array[GPUParticles3D] = []
var _shaped_i := 0
var _shapes := {}
var _hit_budget := 0

func _shape_tex(fn: Callable) -> ImageTexture:
	var n := 48
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var u := (x + 0.5) / n * 2.0 - 1.0
			var v := (y + 0.5) / n * 2.0 - 1.0
			var c: Color = fn.call(u, v)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

func _build_shapes() -> void:
	# a petal: a leaning almond, paler down the middle
	_shapes["petal"] = _shape_tex(func(u: float, v: float) -> Color:
		var a := u * 0.8 + v * 0.6
		var b := -u * 0.6 + v * 0.8
		var d := (a * a) / 0.85 + (b * b) / (0.2 * (1.05 - a * 0.6))
		var k := clampf((1.0 - d) * 3.0, 0.0, 1.0)
		var mid := clampf(1.0 - absf(b) * 5.0, 0.0, 1.0) * 0.35
		return Color(1.0, 0.86 + mid * 0.14, 0.92 + mid * 0.08, k))
	# a flame: teardrop, hot at the base
	_shapes["flame"] = _shape_tex(func(u: float, v: float) -> Color:
		var w := 0.55 * clampf((v + 1.0) * 0.5, 0.0, 1.0)
		var d := absf(u) / maxf(0.05, w) + maxf(0.0, v - 0.55) * 2.5 + maxf(0.0, -v - 0.85) * 6.0
		var k := clampf((1.0 - d) * 1.6, 0.0, 1.0)
		return Color(1.0, 1.0, 1.0, k * k))
	# an ice shard: a long diamond with a bright edge
	_shapes["shard"] = _shape_tex(func(u: float, v: float) -> Color:
		var d := absf(u) / 0.32 + absf(v) / 0.95
		var k := clampf((1.0 - d) * 6.0, 0.0, 1.0)
		var edge := clampf(1.0 - absf(1.0 - d - 0.12) * 9.0, 0.0, 1.0)
		return Color(1.0, 1.0, 1.0, k * (0.55 + edge * 0.45)))
	# a four-point glint
	_shapes["star"] = _shape_tex(func(u: float, v: float) -> Color:
		var k := clampf(0.06 / (absf(u * v) * 6.0 + 0.05) - (u * u + v * v) * 0.9, 0.0, 1.0)
		return Color(1.0, 1.0, 1.0, k))
	# a spark: a short hot streak
	_shapes["spark"] = _shape_tex(func(u: float, v: float) -> Color:
		var d := (u * u) / 0.02 + (v * v) / 0.8
		return Color(1.0, 1.0, 1.0, clampf((1.0 - d) * 2.0, 0.0, 1.0)))
	# a soft mote
	_shapes["mote"] = _shape_tex(func(u: float, v: float) -> Color:
		var k := clampf(1.0 - sqrt(u * u + v * v), 0.0, 1.0)
		return Color(1.0, 1.0, 1.0, k * k))
	# a droplet
	_shapes["drop"] = _shape_tex(func(u: float, v: float) -> Color:
		var w := 0.5 * clampf((1.0 - v) * 0.5, 0.0, 1.0)
		var d := absf(u) / maxf(0.05, w) + maxf(0.0, v - 0.7) * 3.0 + maxf(0.0, -v - 0.9) * 8.0
		var k := clampf((1.0 - d) * 2.0, 0.0, 1.0)
		return Color(0.9, 0.97, 1.0, k))
	# a little disc with holes, for Pip
	_shapes["button"] = _shape_tex(func(u: float, v: float) -> Color:
		var r := sqrt(u * u + v * v)
		var k := clampf((0.85 - r) * 8.0, 0.0, 1.0)
		var hole := 0.0
		for h in [Vector2(-0.22, -0.22), Vector2(0.22, -0.22), Vector2(-0.22, 0.22), Vector2(0.22, 0.22)]:
			hole = maxf(hole, clampf((0.12 - Vector2(u, v).distance_to(h)) * 20.0, 0.0, 1.0))
		var rim := clampf(1.0 - absf(r - 0.7) * 8.0, 0.0, 1.0) * 0.3
		return Color(1.0 - rim, 1.0 - rim, 1.0 - rim, k * (1.0 - hole)))

func _make_shaped() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = 20
	p.lifetime = 0.8
	p.explosiveness = 0.92
	p.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.spread = 70.0
	pm.damping_min = 1.0
	pm.damping_max = 3.0
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.hue_variation_min = -0.03
	pm.hue_variation_max = 0.03
	var curve := CurveTexture.new()
	var c := Curve.new()
	c.add_point(Vector2(0, 0.6))
	c.add_point(Vector2(0.15, 1.0))
	c.add_point(Vector2(0.7, 0.9))
	c.add_point(Vector2(1, 0))
	curve.curve = c
	pm.scale_curve = curve
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.3, 0.3)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	q.material = m
	p.draw_pass_1 = q
	p.visibility_aabb = AABB(Vector3(-10, -10, -10), Vector3(20, 20, 20))
	add_child(p)
	return p

## One puff of shaped particles. o: dir, spread, grav, life, size, spin, add (glow), up (start lift).
func shaped(at: Vector3, shape: String, col: Color, n: int, speed: float, o := {}) -> void:
	var p := _shaped[_shaped_i]
	_shaped_i = (_shaped_i + 1) % _shaped.size()
	p.global_position = at
	p.amount_ratio = clampf(n / 20.0, 0.1, 1.0)
	p.lifetime = float(o.get("life", 0.8))
	var pm: ParticleProcessMaterial = p.process_material
	var add: bool = o.get("add", true)
	pm.color = col * (1.9 if add else 1.0)
	pm.color.a = 1.0
	pm.direction = o.get("dir", Vector3.UP)
	pm.spread = float(o.get("spread", 70.0))
	pm.initial_velocity_min = speed * 0.35
	pm.initial_velocity_max = speed
	pm.gravity = o.get("grav", Vector3(0, -6, 0))
	var sz := float(o.get("size", 1.0))
	pm.scale_min = sz * 0.6
	pm.scale_max = sz * 1.25
	var spin := float(o.get("spin", 0.0))
	pm.angular_velocity_min = -spin
	pm.angular_velocity_max = spin
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = float(o.get("radius", 0.5))
	var m: StandardMaterial3D = (p.draw_pass_1 as QuadMesh).material
	m.albedo_texture = _shapes.get(shape, _shapes.mote)
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if add else BaseMaterial3D.BLEND_MODE_MIX
	p.restart()
	p.emitting = true

func _process(_dt: float) -> void:
	_hit_budget = 5

static func element_of(u: Unit) -> String:
	if u.char_id == "":
		return ""
	if not u.data.has("element"):
		u.data["element"] = str(GameData.characters.get(u.char_id, {}).get("element", ""))
	return u.data.element

## What flies off the weapon on a swing. big = held finishers and the last heavy.
func themed_swing(u: Unit, m: Dictionary, big: bool) -> void:
	var el := element_of(u)
	if el == "":
		return
	var R: float = minf(float(m.get("range", 3.0)), 5.0)
	var fwd := Vector3(sin(u.face), 0, cos(u.face))
	var wide: bool = float(m.get("arc", 2.0)) >= 6.0 or m.has("aoe")
	var at := u.pos3() + Vector3(0, 1.1 * u.scale.y, 0) + (Vector3.ZERO if wide else fwd * R * 0.45)
	var dir := Vector3.UP if wide else (fwd + Vector3(0, 0.35, 0)).normalized()
	var spr := 180.0 if wide else 55.0
	var k := 2 if big else 1
	match el:
		"petal":
			shaped(at, "petal", Color("#ff9fd0"), 9 * k, 5.5 + R, {"dir": dir, "spread": spr, "grav": Vector3(0.6, -2.2, 0.3), "life": 1.25, "size": 1.0, "spin": 260.0, "add": false, "radius": R * 0.35})
			shaped(at, "petal", Color("#ffe3f1"), 5 * k, 3.5 + R, {"dir": dir, "spread": spr, "grav": Vector3(-0.4, -1.6, 0.2), "life": 1.5, "size": 0.75, "spin": 320.0, "add": false, "radius": R * 0.4})
			if big:
				shaped(at, "star", Color("#ffc4e2"), 10, 7.0, {"spread": 180.0, "grav": Vector3.ZERO, "life": 0.5, "size": 1.3})
		"fire":
			shaped(at, "flame", Color("#ff7a1e"), 9 * k, 4.0 + R * 0.6, {"dir": dir, "spread": spr, "grav": Vector3(0, 5.5, 0), "life": 0.6, "size": 1.5, "radius": R * 0.3})
			shaped(at, "spark", Color("#ffd75a"), 8 * k, 9.0 + R, {"dir": dir, "spread": spr + 10.0, "grav": Vector3(0, -7, 0), "life": 0.7, "size": 0.55, "radius": R * 0.25})
			if big:
				shaped(at - Vector3(0, 0.8, 0), "flame", Color("#ffb03a"), 18, 6.0, {"spread": 180.0, "grav": Vector3(0, 8, 0), "life": 0.8, "size": 2.1, "radius": R * 0.6})
		"ice":
			shaped(at, "shard", Color("#cfefff"), 8 * k, 8.0 + R, {"dir": dir, "spread": spr, "grav": Vector3(0, -11, 0), "life": 0.7, "size": 1.1, "spin": 90.0, "radius": R * 0.25})
			shaped(at, "mote", Color("#e8f8ff"), 6 * k, 2.0, {"dir": dir, "spread": 180.0, "grav": Vector3(0, 0.6, 0), "life": 1.1, "size": 1.8, "radius": R * 0.4})
			if big:
				shaped(at, "star", Color("#ffffff"), 10, 6.0, {"spread": 180.0, "grav": Vector3.ZERO, "life": 0.45, "size": 1.2})
		"wolf":
			# three claw marks instead of one clean arc
			if not m.has("proj"):
				for i in 3:
					var mi := _slashes[_slash_i]
					_slash_i = (_slash_i + 1) % _slashes.size()
					mi.visible = true
					mi.global_position = u.pos3() + Vector3(0, (0.75 + i * 0.32) * u.scale.y, 0)
					mi.rotation = Vector3(0.0, u.face, -0.5)
					mi.scale = Vector3(R * 0.62, 1, R * 0.74)
					var mat: StandardMaterial3D = mi.material_override
					mat.albedo_color = Color(0.75, 1.5, 2.4, 0.9)
					var tw := create_tween()
					tw.tween_property(mat, "albedo_color:a", 0.0, 0.24)
					tw.tween_callback(func(): mi.visible = false)
			shaped(at, "mote", Color("#7fd0ff"), 6 * k, 3.5, {"dir": dir, "spread": spr, "grav": Vector3(0, 1.5, 0), "life": 0.9, "size": 1.5, "radius": R * 0.35})
			if big:
				shaped(at, "shard", Color("#a8dcff"), 12, 9.0, {"spread": 180.0, "grav": Vector3(0, -6, 0), "life": 0.6, "size": 0.9})
		"forge":
			shaped(at, "spark", Color("#ffb347"), 12 * k, 11.0 + R, {"dir": dir, "spread": spr, "grav": Vector3(0, -15, 0), "life": 0.75, "size": 0.6, "radius": 0.3})
			shaped(at, "star", Color("#fff0c0"), 3 * k, 2.0, {"dir": dir, "spread": 40.0, "grav": Vector3.ZERO, "life": 0.25, "size": 1.6, "radius": 0.2})
			if big:
				shaped(at - Vector3(0, 0.9, 0), "mote", Color("#8a7a6a"), 12, 4.0, {"spread": 180.0, "grav": Vector3(0, 2, 0), "life": 1.0, "size": 2.4, "add": false, "radius": R * 0.5})
		"light":
			shaped(at, "star", Color("#fff0b0"), 7 * k, 3.0, {"dir": dir, "spread": spr, "grav": Vector3(0, 2.5, 0), "life": 0.9, "size": 1.1, "radius": R * 0.4})
			shaped(at, "mote", Color("#ffe9a0"), 6 * k, 1.5, {"spread": 180.0, "grav": Vector3(0, 3.2, 0), "life": 1.2, "size": 0.9, "radius": R * 0.45})
		"steel":
			shaped(at, "spark", Color("#f4f0e0"), 8 * k, 10.0, {"dir": dir, "spread": spr, "grav": Vector3(0, -12, 0), "life": 0.5, "size": 0.5})
		"luck":
			shaped(at, "button", Color("#ffd75a"), 6 * k, 7.0, {"dir": dir, "spread": spr, "grav": Vector3(0, -10, 0), "life": 0.9, "size": 0.8, "spin": 400.0, "add": false})
			shaped(at, "star", Color("#fff2a8"), 4 * k, 3.0, {"spread": 180.0, "grav": Vector3.ZERO, "life": 0.4, "size": 1.0})
		"blast":
			shaped(at, "flame", Color("#ffb04a"), 8 * k, 6.0, {"dir": dir, "spread": spr, "grav": Vector3(0, 4, 0), "life": 0.5, "size": 1.6})
			shaped(at, "mote", Color("#5a5048"), 6 * k, 3.0, {"spread": 180.0, "grav": Vector3(0, 2.5, 0), "life": 1.1, "size": 2.2, "add": false})
		"stew":
			shaped(at, "mote", Color("#b8e07a"), 8 * k, 2.5, {"spread": 180.0, "grav": Vector3(0, 3, 0), "life": 1.1, "size": 1.6, "add": false})
			shaped(at, "drop", Color("#d8c070"), 5 * k, 7.0, {"dir": dir, "spread": spr, "grav": Vector3(0, -12, 0), "life": 0.7, "size": 0.8, "add": false})
		"hex":
			shaped(at, "mote", Color("#c79aff"), 8 * k, 3.0, {"dir": dir, "spread": spr, "grav": Vector3(0, 1.5, 0), "life": 1.0, "size": 1.4})
			shaped(at, "star", Color("#9affc0"), 4 * k, 4.0, {"spread": 180.0, "grav": Vector3.ZERO, "life": 0.5, "size": 1.0})
		"time":
			shaped(at, "shard", Color("#cfe2ff"), 7 * k, 5.0, {"dir": dir, "spread": spr, "grav": Vector3.ZERO, "life": 0.7, "size": 0.9, "spin": 200.0})
			shaped(at, "star", Color("#ffffff"), 4 * k, 2.0, {"spread": 180.0, "grav": Vector3.ZERO, "life": 0.5, "size": 0.9})
		"silk":
			shaped(at, "spark", Color("#f0e0ff"), 10 * k, 8.0, {"dir": dir, "spread": spr, "grav": Vector3(0, -1.5, 0), "life": 0.9, "size": 0.7})
		"tide":
			shaped(at, "drop", Color("#8aa8ff"), 10 * k, 8.0, {"dir": dir, "spread": spr, "grav": Vector3(0, -13, 0), "life": 0.8, "size": 1.0, "add": false})
			shaped(at, "mote", Color("#b0a0ff"), 5 * k, 2.0, {"spread": 180.0, "grav": Vector3(0, 1, 0), "life": 0.9, "size": 1.6})

## What comes off the enemy when a hero's blow lands. Returns false for anyone without a theme.
func themed_hit(att: Unit, at: Vector3, crit: bool) -> bool:
	var el := element_of(att)
	if el == "":
		return false
	if _hit_budget <= 0:
		return true
	_hit_budget -= 1
	var n := 9 if crit else 4
	match el:
		"petal":
			shaped(at, "petal", Color("#ffa6d4"), n, 5.0, {"spread": 180.0, "grav": Vector3(0, -2.5, 0), "life": 1.0, "size": 0.8, "spin": 300.0, "add": false})
		"fire":
			shaped(at, "spark", Color("#ffc040"), n + 2, 8.0, {"spread": 180.0, "grav": Vector3(0, -6, 0), "life": 0.5, "size": 0.5})
			shaped(at, "flame", Color("#ff6a1a"), n - 1, 2.5, {"spread": 180.0, "grav": Vector3(0, 6, 0), "life": 0.45, "size": 1.2})
		"ice":
			shaped(at, "shard", Color("#d8f2ff"), n, 7.0, {"spread": 180.0, "grav": Vector3(0, -10, 0), "life": 0.55, "size": 0.8, "spin": 120.0})
		"wolf":
			shaped(at, "mote", Color("#7fd0ff"), n, 5.0, {"spread": 180.0, "grav": Vector3(0, 1, 0), "life": 0.6, "size": 1.1})
		"forge", "steel":
			shaped(at, "spark", Color("#ffb347") if el == "forge" else Color("#f4f0e0"), n + 3, 10.0, {"spread": 180.0, "grav": Vector3(0, -15, 0), "life": 0.55, "size": 0.5})
		"light":
			shaped(at, "star", Color("#fff0b0"), n, 4.0, {"spread": 180.0, "grav": Vector3(0, 2, 0), "life": 0.6, "size": 0.9})
		"luck":
			shaped(at, "button", Color("#ffd75a"), n, 6.0, {"spread": 180.0, "grav": Vector3(0, -10, 0), "life": 0.7, "size": 0.7, "spin": 400.0, "add": false})
		"tide", "stew":
			shaped(at, "drop", Color("#8aa8ff") if el == "tide" else Color("#c8d070"), n, 6.0, {"spread": 180.0, "grav": Vector3(0, -12, 0), "life": 0.6, "size": 0.8, "add": false})
		"blast":
			shaped(at, "flame", Color("#ffb04a"), n, 4.0, {"spread": 180.0, "grav": Vector3(0, 4, 0), "life": 0.4, "size": 1.3})
		_:
			shaped(at, "mote", att.fx_col, n, 5.0, {"spread": 180.0, "grav": Vector3(0, 1, 0), "life": 0.6, "size": 1.0})
	return true

# ---------------------------------------------------------------- per-move visuals
func move_fx(u: Unit, m: Dictionary) -> void:
	var kind: String = m.get("fx", "slash")
	var col: Color = ELEMENT_COL.get(kind, u.fx_col)
	var R: float = m.get("range", 3.0)
	var arc: float = m.get("arc", 2.0)
	var anim: String = m.get("anim", "")
	var dir := -1 if anim == "slashR" else 1
	if u.char_id != "":
		themed_swing(u, m, u.data.get("move_src", "") == "charge" or int(m.get("heavy", 0)) == 3)
		if kind == "slash":
			col = u.fx_col      # plain cuts take the hero's own colour instead of white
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
