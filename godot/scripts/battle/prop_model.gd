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

## Choirboy. Long, low, green and far too interested in ankles. Nose points down +Z.
static func croc() -> PropModel:
	var p := PropModel.new()
	p._spin = 0.0
	p._mat = _make_mat(Color("#3a4f2c"), 0.0, 1.0, 0.0, 0.85)
	var belly := _make_mat(Color("#9a9466"), 0.0, 1.0, 0.0, 0.9)
	var dark := _make_mat(Color("#232f1c"), 0.0, 1.0, 0.0, 0.9)
	var tooth := _make_mat(Color("#efe9d2"), 0.35, 1.0, 0.0, 0.6)
	var root := Node3D.new()
	p.add_child(root)
	p._body = root
	# a mesh lying along +Z: capsules and cones are built upright, so tip them over
	var lay := func(mesh: Mesh, pos: Vector3, scl: Vector3, mat: Material, parent: Node3D) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.rotation.x = PI * 0.5
		mi.position = pos
		mi.scale = scl      # x = width, y = length, z = height once tipped over
		mi.material_override = mat
		parent.add_child(mi)
		return mi
	var cone := func(r0: float, r1: float, h: float) -> CylinderMesh:
		var cm := CylinderMesh.new()
		cm.bottom_radius = r0
		cm.top_radius = r1
		cm.height = h
		cm.radial_segments = 10
		cm.rings = 1
		return cm
	var cap := CapsuleMesh.new()
	cap.radius = 0.46
	cap.height = 2.3
	cap.radial_segments = 12
	cap.rings = 4
	lay.call(cap, Vector3(0, 0.46, 0), Vector3(1.2, 1.0, 0.62), p._mat, root)
	lay.call(cap, Vector3(0, 0.34, 0), Vector3(1.05, 0.92, 0.42), belly, root)
	# two rows of ridges down the back
	for i in 7:
		for sx in [-0.17, 0.17]:
			var r := MeshInstance3D.new()
			var pm := PrismMesh.new()
			pm.size = Vector3(0.14, 0.13, 0.2)
			r.mesh = pm
			r.position = Vector3(sx, 0.76 - absf(i - 3.0) * 0.012, -0.84 + i * 0.28)
			r.material_override = dark
			root.add_child(r)
	# head: a fixed lower jaw and an upper one that opens
	var head := Node3D.new()
	head.position = Vector3(0, 0.46, 1.0)
	root.add_child(head)
	lay.call(cone.call(0.36, 0.15, 1.15), Vector3(0, -0.1, 0.55), Vector3(1.0, 1.0, 0.3), belly, head)
	var jaw := Node3D.new()
	jaw.position = Vector3(0, 0.02, 0.05)
	head.add_child(jaw)
	p._jaw = jaw
	lay.call(cone.call(0.4, 0.17, 1.2), Vector3(0, 0.08, 0.55), Vector3(1.0, 1.0, 0.36), p._mat, jaw)
	# nostril bump and brow bumps with the eyes on them
	lay.call(cone.call(0.12, 0.1, 0.2), Vector3(0, 0.13, 1.08), Vector3(1.2, 1.0, 0.5), dark, jaw)
	for sx in [-1.0, 1.0]:
		var brow := MeshInstance3D.new()
		var bs := SphereMesh.new()
		bs.radius = 0.13
		bs.height = 0.22
		brow.mesh = bs
		brow.position = Vector3(sx * 0.2, 0.2, 0.12)
		brow.material_override = p._mat
		jaw.add_child(brow)
		var eye := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.06
		sm.height = 0.12
		eye.mesh = sm
		eye.position = Vector3(sx * 0.27, 0.24, 0.17)
		eye.material_override = _make_mat(Color("#d8b040"), 0.6)
		jaw.add_child(eye)
		for i in 5:
			var t := MeshInstance3D.new()
			var tm := CylinderMesh.new()
			tm.top_radius = 0.0
			tm.bottom_radius = 0.028
			tm.height = 0.1
			tm.radial_segments = 5
			t.mesh = tm
			t.rotation.x = PI
			t.position = Vector3(sx * (0.3 - i * 0.03), -0.03, 0.28 + i * 0.19)
			t.material_override = tooth
			jaw.add_child(t)
	# tail in three tapering pieces so it can swing, taller than it is wide
	var prev: Node3D = root
	var at := Vector3(0, 0.44, -1.05)
	var radii := [0.36, 0.26, 0.16, 0.03]
	for i in 3:
		var seg := Node3D.new()
		seg.position = at
		prev.add_child(seg)
		var tmesh: CylinderMesh = cone.call(radii[i + 1], radii[i], 0.85)
		lay.call(tmesh, Vector3(0, 0, -0.4), Vector3(0.75, 1.0, 0.95), p._mat, seg)
		var fin := MeshInstance3D.new()
		var fm := PrismMesh.new()
		fm.size = Vector3(0.06, 0.16, 0.5)
		fin.mesh = fm
		fin.position = Vector3(0, radii[i] * 0.8 + 0.03, -0.4)
		fin.material_override = dark
		seg.add_child(fin)
		p._tail.append(seg)
		prev = seg
		at = Vector3(0, 0, -0.8)
	# short legs, splayed out
	for i in 4:
		var sx := -1.0 if i % 2 == 0 else 1.0
		var leg := Node3D.new()
		leg.position = Vector3(sx * 0.5, 0.36, 0.62 if i < 2 else -0.62)
		root.add_child(leg)
		var lm := MeshInstance3D.new()
		var lc := CapsuleMesh.new()
		lc.radius = 0.12
		lc.height = 0.5
		lm.mesh = lc
		lm.rotation.z = sx * 0.9
		lm.position = Vector3(sx * 0.16, -0.14, 0)
		lm.material_override = p._mat
		leg.add_child(lm)
		var foot := MeshInstance3D.new()
		var fb := SphereMesh.new()
		fb.radius = 0.15
		fb.height = 0.14
		foot.mesh = fb
		foot.position = Vector3(sx * 0.34, -0.31, 0.06)
		foot.scale = Vector3(1.0, 1.0, 1.4)
		foot.material_override = dark
		leg.add_child(foot)
		p._legs.append(leg)
	return p

## A finished model from a GLB, standing still: a slow breath and a sway are all it does.
static func statue(path: String, height: float) -> PropModel:
	var p := PropModel.new()
	p._spin = 0.0
	var inst: Node3D = (load(path) as PackedScene).instantiate()
	var holder := Node3D.new()
	p.add_child(holder)
	holder.add_child(inst)
	var box := _bounds(inst)
	var s := height / maxf(0.01, box.size.y)
	inst.scale = Vector3.ONE * s
	inst.position.y = -box.position.y * s
	p._alive(inst, box)
	p._breath = holder
	return p

## A rigged GLB that brings its own walk and run (the crocodile). Clips loop and the gait picks the speed.
static func rigged(path: String, length: float, lift := 0.0) -> PropModel:
	var p := PropModel.new()
	p._spin = 0.0
	var inst: Node3D = (load(path) as PackedScene).instantiate()
	var holder := Node3D.new()
	p.add_child(holder)
	holder.add_child(inst)
	var box := _bounds(inst)
	var s := length / maxf(0.01, box.size.z)
	inst.scale = Vector3.ONE * s
	inst.position.y = (lift - box.position.y) * s
	_matte(inst, 0.35)
	p._body = holder
	var aps := inst.find_children("*", "AnimationPlayer", true, false)
	if aps.size() > 0:
		p._anim = aps[0]
		for n in p._anim.get_animation_list():
			p._anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		p._walk = _find_clip(p._anim, "walk")
		p._run = _find_clip(p._anim, "run")
		if p._walk != "":
			p._anim.play(p._walk)
			p._anim.speed_scale = 0.0
	return p

## Meshy materials come fully metallic, which goes black under our sky. Make them matte and let the
## painted colours carry a little of their own light so the model still reads at dusk.
static func _matte(n: Node, glow := 0.3) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for i in m.mesh.get_surface_count():
			var base: Material = m.get_active_material(i)
			if base is StandardMaterial3D:
				var mat: StandardMaterial3D = base.duplicate()
				mat.metallic = 0.0
				mat.metallic_texture = null
				mat.roughness = 0.85
				mat.roughness_texture = null
				mat.albedo_color = Color(1.0 + glow, 1.0 + glow, 1.0 + glow)
				m.set_surface_override_material(i, mat)

static func _find_clip(ap: AnimationPlayer, word: String) -> String:
	for n in ap.get_animation_list():
		if str(n).to_lower().contains(word):
			return n
	return ""

static func _bounds(n: Node) -> AABB:
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (mi as MeshInstance3D).get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out

## Bring a model with no skeleton to life in the vertex shader: whatever reaches out from the trunk
## (arms, thorns, hanging roots) sways on its own rhythm, the chest breathes, and on an attack the
## limbs whip forward. Hits flash it white.
const ALIVE_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform bool use_normal = false;
uniform float half_width = 0.9;
uniform float height = 1.9;
uniform float mid_x = 0.0;
uniform float base_y = 0.0;
uniform float strike = 0.0;
uniform float flash = 0.0;
uniform float sway = 1.0;
void vertex() {
	float x = (VERTEX.x - mid_x) / half_width;          // -1..1 across
	float y = (VERTEX.y - base_y) / height;             // 0..1 up
	float reach = smoothstep(0.14, 0.8, abs(x));        // how far out from the trunk
	float roots = smoothstep(0.5, 0.05, y) * 0.7;       // the hanging lower half
	float crown = smoothstep(0.8, 1.0, y) * 0.5;        // the petals round the head
	float w = clamp(reach + roots + crown, 0.0, 1.4) * sway;
	float t = TIME;
	VERTEX.x += sin(t * 1.3 + y * 7.0 + x * 2.0) * 0.035 * w * height;
	VERTEX.z += cos(t * 1.05 + x * 5.0 + y * 4.0) * 0.05 * w * height;
	VERTEX.y += sin(t * 1.7 + x * 6.0) * 0.018 * reach * height;
	// breathing in the trunk
	float trunk = (1.0 - reach) * smoothstep(0.35, 0.6, y) * smoothstep(0.95, 0.7, y);
	VERTEX.z += sin(t * 1.4) * 0.012 * trunk * height;
	// an attack throws the limbs forward and in
	VERTEX.z += strike * reach * 0.42 * height * (0.6 + 0.4 * y);
	VERTEX.x -= strike * sign(x) * reach * 0.12 * height;
}
void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	ALBEDO = c;
	if (use_normal) { NORMAL_MAP = texture(normal_tex, UV).rgb; }
	ROUGHNESS = 0.8;
	METALLIC = 0.0;
	EMISSION = c * 0.55 + vec3(flash);
}
"""
var _alive_mat: ShaderMaterial

func _alive(inst: Node, box: AABB) -> void:
	var sh := Shader.new()
	sh.code = ALIVE_SHADER
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var base: Material = m.get_active_material(0)
		var sm := ShaderMaterial.new()
		sm.shader = sh
		if base is BaseMaterial3D:
			sm.set_shader_parameter("albedo_tex", (base as BaseMaterial3D).albedo_texture)
			if (base as BaseMaterial3D).normal_texture != null:
				sm.set_shader_parameter("normal_tex", (base as BaseMaterial3D).normal_texture)
				sm.set_shader_parameter("use_normal", true)
		sm.set_shader_parameter("half_width", maxf(0.01, box.size.x * 0.5))
		sm.set_shader_parameter("height", maxf(0.01, box.size.y))
		sm.set_shader_parameter("mid_x", box.position.x + box.size.x * 0.5)
		sm.set_shader_parameter("base_y", box.position.y)
		for i in m.mesh.get_surface_count():
			m.set_surface_override_material(i, sm)
		# the shader moves vertices well outside the resting bounds
		m.extra_cull_margin = box.size.y
		_alive_mat = sm

## A jelly body from a GLB with no skeleton: it wobbles at rest, hops along when it moves, flattens
## and springs forward to hit, and puddles when it goes down. All in the vertex shader.
const JELLY_SHADER := """
shader_type spatial;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform float height = 1.9;
uniform float base_y = 0.0;
uniform float hop = 0.0;      // 0..1, how hard it is travelling
uniform float strike = 0.0;   // 0..1 across one attack
uniform float puddle = 0.0;     // 1 when knocked down
uniform float flash = 0.0;
uniform float gloss = 1.0;
uniform float wobble = 1.0;
void vertex() {
	float y = (VERTEX.y - base_y) / height;
	float t = TIME;
	// idle wobble: the top lags behind the bottom
	float wob = (sin(t * 2.6) * 0.035 + sin(t * 4.1 + 1.3) * 0.015) * wobble;
	// travelling: squash on landing, stretch in the air, twice a second
	float ph = fract(t * 2.2);
	float air = sin(ph * 3.14159);
	float sq = mix(wob, (air - 0.45) * 0.34, hop);
	// an attack: crouch, then spring up and forward
	float wind = smoothstep(0.0, 0.35, strike) * (1.0 - smoothstep(0.35, 0.6, strike));
	float spring = smoothstep(0.35, 0.6, strike) * (1.0 - smoothstep(0.6, 1.0, strike));
	sq += -0.3 * wind + 0.32 * spring;
	sq = mix(sq, -0.62, puddle);
	float wide = 1.0 / sqrt(max(0.25, 1.0 + sq));       // keep the volume
	VERTEX.y = base_y + (VERTEX.y - base_y) * (1.0 + sq);
	VERTEX.x *= wide;
	VERTEX.z *= wide;
	VERTEX.y += air * 0.28 * height * hop + spring * 0.25 * height;
	VERTEX.z += spring * 0.5 * height * y;
	// the crown end sways
	VERTEX.x += sin(t * 3.1 + y * 3.0) * 0.03 * y * height * (1.0 - puddle) * wobble;
	VERTEX.z += cos(t * 2.3 + y * 2.0) * 0.025 * y * height * (1.0 - puddle) * wobble;
}
void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	ALBEDO = c;
	ROUGHNESS = mix(0.9, 0.18, gloss);
	METALLIC = 0.0;
	SPECULAR = mix(0.2, 0.7, gloss);
	RIM = 0.6 * gloss;
	RIM_TINT = 0.4;
	EMISSION = c * mix(0.15, 0.3, gloss) + vec3(flash);
}
"""
var _jelly: ShaderMaterial
var _hop := 0.0
var _hop_to := 0.0
var _flat_to := 0.0
var _flat := 0.0

static func jelly(path: String, height: float, furry := false) -> PropModel:
	var p := PropModel.new()
	p._spin = 0.0
	var inst: Node3D = (load(path) as PackedScene).instantiate()
	p.add_child(inst)
	var box := _bounds(inst)
	var s := height / maxf(0.01, box.size.y)
	inst.scale = Vector3.ONE * s
	inst.position.y = -box.position.y * s
	var sh := Shader.new()
	sh.code = JELLY_SHADER
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var base: Material = m.get_active_material(0)
		var sm := ShaderMaterial.new()
		sm.shader = sh
		if base is BaseMaterial3D:
			sm.set_shader_parameter("albedo_tex", (base as BaseMaterial3D).albedo_texture)
		sm.set_shader_parameter("height", maxf(0.01, box.size.y))
		sm.set_shader_parameter("base_y", box.position.y)
		if furry:
			# a small animal, not a slime: matte, barely wobbles, but hops the same way
			sm.set_shader_parameter("gloss", 0.0)
			sm.set_shader_parameter("wobble", 0.25)
		for i in m.mesh.get_surface_count():
			m.set_surface_override_material(i, sm)
		m.extra_cull_margin = box.size.y
		p._jelly = sm
	return p

## The calls a hero model answers, so a jelly or a statue can stand in for one.
func play_clip(_clip: String, dur: float, _lo := 0.75, _hi := 2.4) -> float:
	_kick = 1.0
	return dur

func play_slice(_src: String, _idx: int, dur: float) -> float:
	_kick = 1.0
	return dur

func set_tint(_c: Color, _strength := 0.6, _emission := Color.BLACK) -> void:
	pass

func attach_weapon(node: Node3D, _offset := Transform3D.IDENTITY) -> void:
	node.queue_free()

var _breath: Node3D
var beast := false          # driven by play() like a soldier, not by gait from outside
var _down := 0.0
var _down_to := 0.0
var _anim: AnimationPlayer
var _walk := ""
var _run := ""
var gait := 0.0
var _body: Node3D
var _jaw: Node3D
var _tail: Array = []
var _legs: Array = []
var _glow: OmniLight3D

func kick() -> void:
	_kick = 1.0

func glow(col: Color) -> void:
	if _mat:
		_mat.emission_enabled = true
		_mat.emission = col
		_mat.emission_energy_multiplier = 1.4
	if _glow == null:
		_glow = OmniLight3D.new()
		_glow.light_color = col
		_glow.light_energy = 1.2
		_glow.omni_range = 6.0
		_glow.position.y = 1.2
		add_child(_glow)

var _spin := 0.6
var _kick := 0.0
var _orbit: Node3D
var _sway := []      # [node, phase, amount]
var _t := 0.0

static func _make_mat(col: Color, emit: float, alpha := 1.0, metal := 0.2, rough := 0.4) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.metallic = metal
	m.roughness = rough
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emit
	return m

static func _shard(r: float, h: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 5
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	return mi

## A soul-engine or memory anchor: a big floating crystal, a crown of shards and a slow ring.
static func relic(col: Color, col2: Color, size: float, engine := false) -> PropModel:
	var p := PropModel.new()
	p._mat = _make_mat(col, 1.4, 0.85, 0.3, 0.1)
	var core := _shard(0.9 * size, 3.4 * size, p._mat)
	core.position.y = 2.6 * size
	p.add_child(core)
	var low := _shard(0.9 * size, 1.4 * size, p._mat)
	low.rotation.x = PI
	low.position.y = 0.2 * size + 0.7 * size
	p.add_child(low)
	p._orbit = Node3D.new()
	p.add_child(p._orbit)
	var m2 := _make_mat(col2, 2.0, 0.9, 0.5, 0.2)
	for i in 6:
		var a := TAU * i / 6.0
		var sh := _shard(0.22 * size, 1.1 * size, m2)
		sh.position = Vector3(cos(a) * 2.2 * size, 2.4 * size + (0.4 if i % 2 == 0 else -0.3) * size, sin(a) * 2.2 * size)
		sh.rotation.z = 0.35 * (1 if i % 2 == 0 else -1)
		p._orbit.add_child(sh)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 2.6 * size
	tm.outer_radius = 2.8 * size
	tm.rings = 48
	ring.mesh = tm
	ring.material_override = m2
	ring.position.y = 2.4 * size
	ring.rotation.x = 0.35
	p._orbit.add_child(ring)
	if engine:
		# Gravenchant's version is bolted into a forge frame: four copper pylons and a base plate
		var cu := _make_mat(Color("#8a5a30"), 0.0, 1.0, 0.9, 0.35)
		for i in 4:
			var a := TAU * i / 4.0 + PI / 4.0
			var py := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.5, 4.2, 0.5) * size
			py.mesh = bm
			py.material_override = cu
			py.position = Vector3(cos(a) * 1.6 * size, 2.1 * size, sin(a) * 1.6 * size)
			p.add_child(py)
		var base := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = 2.3 * size
		cy.bottom_radius = 2.5 * size
		cy.height = 0.4 * size
		base.mesh = cy
		base.material_override = cu
		base.position.y = 0.2 * size
		p.add_child(base)
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = 2.0
	l.omni_range = 10.0 * size
	l.position.y = 2.6 * size
	p.add_child(l)
	p._spin = 0.0
	return p

## Vilebloom: a swollen rose-bulb with a glowing maw and thorned vines that never stop moving.
static func bloom(body: Color, body2: Color, petal: Color, maw: Color, size: float) -> PropModel:
	var p := PropModel.new()
	p._spin = 0.0
	p._mat = _make_mat(body, 0.15, 1.0, 0.0, 0.7)
	var stem := _make_mat(body2, 0.0, 1.0, 0.0, 0.85)
	var pm := _make_mat(petal, 0.25, 1.0, 0.0, 0.55)
	pm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var bulb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.3 * size
	sm.height = 2.2 * size
	bulb.mesh = sm
	bulb.material_override = p._mat
	bulb.position.y = 2.0 * size
	p.add_child(bulb)
	p._sway.append([bulb, 0.0, 0.05])
	var mw := MeshInstance3D.new()
	var ms := SphereMesh.new()
	ms.radius = 0.55 * size
	ms.height = 0.8 * size
	mw.mesh = ms
	mw.material_override = _make_mat(maw, 3.0)
	mw.position = Vector3(0, 2.3 * size, 1.0 * size)
	p.add_child(mw)
	for i in 8:
		var a := TAU * i / 8.0
		var pt := MeshInstance3D.new()
		var ps := SphereMesh.new()
		ps.radius = 0.8 * size
		ps.height = 0.35 * size
		pt.mesh = ps
		pt.material_override = pm
		pt.position = Vector3(cos(a) * 1.2 * size, 1.1 * size, sin(a) * 1.2 * size)
		pt.rotation = Vector3(0, -a, 0.5)
		p.add_child(pt)
	# vines: chains of tapering segments, each joint sways on its own phase
	for i in 6:
		var a := TAU * i / 6.0 + 0.3
		var root := Node3D.new()
		root.position = Vector3(cos(a) * 1.0 * size, 1.0 * size, sin(a) * 1.0 * size)
		root.rotation.y = -a + PI * 0.5
		p.add_child(root)
		var parent := root
		for k in 5:
			var seg := Node3D.new()
			seg.rotation.z = -0.35
			parent.add_child(seg)
			var mi := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.16 * size * (1.0 - k * 0.17)
			cm.bottom_radius = 0.2 * size * (1.0 - k * 0.17)
			cm.height = 0.9 * size
			mi.mesh = cm
			mi.material_override = stem
			mi.position.y = 0.45 * size
			seg.add_child(mi)
			var thorn := _shard(0.07 * size, 0.3 * size, pm)
			thorn.position = Vector3(0.18 * size, 0.5 * size, 0)
			thorn.rotation.z = -1.2
			seg.add_child(thorn)
			p._sway.append([seg, i * 1.3 + k * 0.6, 0.22])
			var nxt := Node3D.new()
			nxt.position.y = 0.9 * size
			seg.add_child(nxt)
			parent = nxt
	var l := OmniLight3D.new()
	l.light_color = maw
	l.light_energy = 1.4
	l.omni_range = 9.0 * size
	l.position = Vector3(0, 2.4 * size, 1.2 * size)
	p.add_child(l)
	return p

func play(n: String, _d := -1.0, _b := -1.0) -> void:
	if n in ["attack", "special", "charge", "skill", "musou"]:
		_kick = 1.0
	if beast:
		gait = 2.0 if n == "run" else (1.0 if n == "walk" else 0.0)
		_down_to = 1.0 if n in ["dead", "down"] else 0.0
		if n == "hit":
			_kick = 0.4
	_hop_to = 1.0 if n in ["run", "walk", "dodge"] else 0.0
	_flat_to = 1.0 if n in ["dead", "down"] else 0.0

func play_segment(_n: String, _s: int, _ss: int, _d: float) -> void:
	_kick = 1.0

func has_clip(_n: String) -> bool:
	return false

func set_speed_scale(_s: float) -> void:
	pass

func flash(on: bool) -> void:
	if _jelly:
		_jelly.set_shader_parameter("flash", 0.4 if on else 0.0)
	if _alive_mat:
		_alive_mat.set_shader_parameter("flash", 0.5 if on else 0.0)
	if _mat:
		_mat.emission_energy_multiplier = 4.0 if on else 1.6

func _process(dt: float) -> void:
	_t += dt
	_kick = maxf(0.0, _kick - dt * 1.5)
	rotation.y += dt * _spin
	if _jelly:
		_hop = lerpf(_hop, _hop_to, minf(1.0, dt * 8.0))
		_flat = lerpf(_flat, _flat_to, minf(1.0, dt * 6.0))
		_jelly.set_shader_parameter("hop", _hop)
		_jelly.set_shader_parameter("puddle", _flat)
		_jelly.set_shader_parameter("strike", 1.0 - _kick if _kick > 0.0 else 0.0)
		return
	if _breath:
		# she hangs a hand's breadth off the ground, turning slowly from side to side
		_breath.position.y = 0.18 + sin(_t * 0.9) * 0.1
		_breath.rotation.y = sin(_t * 0.5) * 0.12
		_breath.rotation.x = -_kick * 0.16
		if _alive_mat:
			_alive_mat.set_shader_parameter("strike", sin(clampf(_kick, 0.0, 1.0) * PI) if _kick < 1.0 else 0.0)
	if _anim:
		# walk when ambling, run when hurrying, hold the pose when still; a bite is a short lunge
		var want := _run if gait > 1.5 and _run != "" else _walk
		if want != "" and _anim.current_animation != want:
			_anim.play(want, 0.2)
		_anim.speed_scale = lerpf(_anim.speed_scale, clampf(gait, 0.0, 1.2), minf(1.0, dt * 6.0))
		_body.position.z = _kick * 0.5
		_body.rotation.x = -_kick * 0.12
		if beast:
			# dying: over onto its side and still
			_down = lerpf(_down, _down_to, minf(1.0, dt * 7.0))
			_body.rotation.z = _down * 1.45
			_body.position.y = -_down * 0.15
			if _down > 0.5:
				_anim.speed_scale = 0.0
		return
	if _jaw:
		_jaw.rotation.x = -_kick * 0.7 - 0.03 * (1.0 + sin(_t * 1.1))
		for i in _tail.size():
			_tail[i].rotation.y = sin(_t * (2.0 + gait * 5.0) - i * 0.8) * (0.18 + gait * 0.22)
		for i in _legs.size():
			_legs[i].rotation.x = sin(_t * 9.0 + (PI if i in [1, 2] else 0.0)) * 0.6 * gait
		_body.rotation.y = sin(_t * 9.0) * 0.06 * gait
	if _orbit:
		_orbit.rotation.y += dt * (0.5 + _kick * 4.0)
		_orbit.position.y = sin(_t * 1.3) * 0.15
	for sw in _sway:
		var n: Node3D = sw[0]
		if n is MeshInstance3D:
			n.scale = Vector3.ONE * (1.0 + sin(_t * 2.0) * sw[2] + _kick * 0.12)
		else:
			n.rotation.x = sin(_t * 1.7 + sw[1]) * sw[2] * (1.0 + _kick * 2.5)
