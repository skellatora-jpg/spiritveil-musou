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
	_t += dt
	_kick = maxf(0.0, _kick - dt * 1.5)
	rotation.y += dt * _spin
	if _orbit:
		_orbit.rotation.y += dt * (0.5 + _kick * 4.0)
		_orbit.position.y = sin(_t * 1.3) * 0.15
	for sw in _sway:
		var n: Node3D = sw[0]
		if n is MeshInstance3D:
			n.scale = Vector3.ONE * (1.0 + sin(_t * 2.0) * sw[2] + _kick * 0.12)
		else:
			n.rotation.x = sin(_t * 1.7 + sw[1]) * sw[2] * (1.0 + _kick * 2.5)
