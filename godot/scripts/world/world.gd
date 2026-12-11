class_name BattleWorld
extends Node3D
## Builds a mission's battlefield from data: heightmap terrain with a PBR splat material,
## curtain walls and gates, bases with banners, setpieces, and scattered CC0 props.
## Also answers height queries and pushes units out of walls and big props.

const RES := 192
const TEX := "res://assets/textures/"
const ENV := "res://assets/env/"

var mission: Dictionary
var biome: Dictionary
var size := 380.0
var half := 190.0
var step := 1.0
var hills := 7.0
var heights := PackedFloat32Array()
var paths: Array = []         # Array of PackedVector2Array
var walls: Array = []         # dicts from mission data + runtime "node", "open_t"
var bases: Array = []         # dicts + runtime "flag", "ring"
var obstacles: Array = []     # [Vector2 pos, radius]
var _obs_grid := {}           # Vector2i cell -> obstacle list, built once after props are placed
const OBS_CELL := 8.0
var noise := FastNoiseLite.new()
var detail := FastNoiseLite.new()
var env: WorldEnvironment
var sun: DirectionalLight3D
var terrain_mat: ShaderMaterial
var _base_flag_mats := {}
var grass: MultiMeshInstance3D
var grass_tall: MultiMeshInstance3D
var _splat_tex: ImageTexture
const GRASS_SPACING := 0.24

func build(m: Dictionary) -> void:
	mission = m
	biome = GameData.biomes.get(m.get("biome", "thornward"), {})
	size = float(m.get("size", 380))
	half = size * 0.5
	step = size / RES
	hills = float(biome.get("hills", 6))
	noise.seed = hash(m.get("id", "x"))
	noise.frequency = 0.012
	noise.fractal_octaves = 4
	detail.seed = noise.seed + 7
	detail.frequency = 0.06
	for p in m.get("paths", []):
		var pv := PackedVector2Array()
		for q in p:
			pv.append(Vector2(q[0], q[1]))
		paths.append(pv)
	for w in m.get("walls", []):
		walls.append(w.duplicate())
	for b in m.get("bases", []):
		var bd: Dictionary = b.duplicate()
		bd["r"] = float(b.get("r", 12))
		bases.append(bd)
	_build_heights()
	_build_terrain()
	_build_environment()
	_build_walls()
	_build_bases()
	_build_setpieces()
	_scatter_props()
	_build_grass_field()
	_build_obstacle_grid()

# ---------------------------------------------------------------- height field
func path_amount(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var best := 1e9
	for pv in paths:
		for i in pv.size() - 1:
			var c := Geometry2D.get_closest_point_to_segment(p, pv[i], pv[i + 1])
			best = minf(best, c.distance_to(p))
	return clampf(1.0 - (best - 3.5) / 4.0, 0.0, 1.0)

func _flat_amount(x: float, z: float) -> float:
	var k := path_amount(x, z)
	for b in bases:
		var d := Vector2(x - b.x, z - b.z).length()
		k = maxf(k, clampf(1.0 - (d - b.r) / 10.0, 0.0, 1.0))
	for w in walls:
		var dx = absf(x - w.x) - w.w * 0.5
		var dz = absf(z - w.z) - w.d * 0.5
		var d := maxf(dx, dz)
		k = maxf(k, clampf(1.0 - (d - 4.0) / 8.0, 0.0, 1.0))
	return k

func _raw_height(x: float, z: float) -> float:
	var h := noise.get_noise_2d(x, z) * hills * 1.6
	# rim the map with higher ground so the battlefield reads as a valley
	var edge := maxf(absf(x), absf(z)) / half
	h += pow(clampf((edge - 0.78) / 0.22, 0.0, 1.0), 2.0) * hills * 3.0
	h += detail.get_noise_2d(x, z) * 0.35
	var gentle := noise.get_noise_2d(x * 0.35, z * 0.35) * hills * 0.35
	return lerpf(h, gentle, _flat_amount(x, z))

func _build_heights() -> void:
	heights.resize((RES + 1) * (RES + 1))
	for j in RES + 1:
		for i in RES + 1:
			heights[j * (RES + 1) + i] = _raw_height(-half + i * step, -half + j * step)

func height_at(x: float, z: float) -> float:
	var fx := (x + half) / step
	var fz := (z + half) / step
	var i := clampi(int(floor(fx)), 0, RES - 1)
	var j := clampi(int(floor(fz)), 0, RES - 1)
	var tx := clampf(fx - i, 0.0, 1.0)
	var tz := clampf(fz - j, 0.0, 1.0)
	var w := RES + 1
	var a := heights[j * w + i]
	var b := heights[j * w + i + 1]
	var c := heights[(j + 1) * w + i]
	var d := heights[(j + 1) * w + i + 1]
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), tz)

func normal_at(x: float, z: float) -> Vector3:
	var e := step
	return Vector3(height_at(x - e, z) - height_at(x + e, z), 2.0 * e, height_at(x, z - e) - height_at(x, z + e)).normalized()

# ---------------------------------------------------------------- terrain mesh
func _tex(name: String, kind: String) -> Texture2D:
	return load(TEX + name + "/" + kind + ".jpg")

func _build_terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := RES + 1
	for j in w:
		for i in w:
			var x := -half + i * step
			var z := -half + j * step
			st.set_normal(normal_at(x, z))
			st.set_uv(Vector2(float(i) / RES, float(j) / RES))
			st.add_vertex(Vector3(x, heights[j * w + i], z))
	for j in RES:
		for i in RES:
			var a := j * w + i
			st.add_index(a); st.add_index(a + 1); st.add_index(a + w)
			st.add_index(a + 1); st.add_index(a + w + 1); st.add_index(a + w)
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.name = "Terrain"
	terrain_mat = ShaderMaterial.new()
	terrain_mat.shader = load("res://shaders/terrain.gdshader")
	for pair in [["grass", "leafy_grass"], ["forest", "forest_ground_04"], ["path", "brown_mud_leaves_01"], ["rock", "mossy_rock"]]:
		terrain_mat.set_shader_parameter(pair[0] + "_albedo", _tex(pair[1], "albedo"))
		terrain_mat.set_shader_parameter(pair[0] + "_normal", _tex(pair[1], "normal"))
		terrain_mat.set_shader_parameter(pair[0] + "_arm", _tex(pair[1], "arm"))
	terrain_mat.set_shader_parameter("map_size", size)
	_splat_tex = _make_splat()
	terrain_mat.set_shader_parameter("splat", _splat_tex)
	var e: Dictionary = biome.get("env", {})
	terrain_mat.set_shader_parameter("veil_color", GameData.color(e.get("veil", "#d070ff")))
	terrain_mat.set_shader_parameter("veil_glow", 0.35)
	terrain_mat.set_shader_parameter("grass_tint", Color(0.92, 0.95, 0.85))
	mi.material_override = terrain_mat
	add_child(mi)

func _make_splat() -> ImageTexture:
	var n := 256
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var rot := FastNoiseLite.new()
	rot.seed = noise.seed + 3
	rot.frequency = 0.02
	for j in n:
		for i in n:
			var x := -half + (i + 0.5) / n * size
			var z := -half + (j + 0.5) / n * size
			var p := path_amount(x, z)
			for b in bases:
				var d := Vector2(x - b.x, z - b.z).length()
				p = maxf(p, clampf(1.0 - (d - b.r * 0.7) / 4.0, 0.0, 1.0) * 0.8)
			var f := clampf(detail.get_noise_2d(x * 0.4, z * 0.4) * 1.4 + 0.35, 0.0, 1.0)
			# rot creeps out of veil-held bases and the southern grave country
			var r := clampf(rot.get_noise_2d(x, z) * 0.8 + (-z / half) * 0.55 - 0.1, 0.0, 1.0)
			for b in bases:
				if b.owner == "veil":
					r = maxf(r, clampf(1.0 - Vector2(x - b.x, z - b.z).length() / 45.0, 0.0, 1.0))
			img.set_pixel(i, j, Color(p, f, r))
	return ImageTexture.create_from_image(img)

# ---------------------------------------------------------------- sky, light, fog
func _build_environment() -> void:
	var e: Dictionary = biome.get("env", {})
	env = WorldEnvironment.new()
	var en := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = GameData.color(e.get("zenith", "#3a4a7a"))
	sm.sky_horizon_color = GameData.color(e.get("horizon", "#c8c0d0"))
	sm.ground_horizon_color = sm.sky_horizon_color.darkened(0.2)
	sm.ground_bottom_color = GameData.color(e.get("ground", "#404040"))
	sm.sun_angle_max = 20.0
	sm.sky_curve = 0.12
	sky.sky_material = sm
	en.background_mode = Environment.BG_SKY
	en.sky = sky
	en.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	en.ambient_light_energy = 0.8
	en.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	en.tonemap_mode = Environment.TONE_MAPPER_ACES
	en.tonemap_exposure = 1.05
	en.tonemap_white = 6.0
	en.glow_enabled = true
	en.glow_intensity = 0.7
	en.glow_bloom = 0.08
	en.glow_hdr_threshold = 1.1
	en.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	en.ssao_enabled = true
	en.ssao_radius = 1.6
	en.ssao_intensity = 1.6
	en.ssil_enabled = GameData.settings.quality == "ultra"
	en.sdfgi_enabled = GameData.settings.quality == "ultra"
	en.fog_enabled = true
	en.fog_light_color = GameData.color(e.get("fog", "#8a8098"))
	en.fog_density = 0.0045
	en.fog_aerial_perspective = 0.55
	en.fog_sky_affect = 0.4
	en.volumetric_fog_enabled = GameData.settings.quality != "low"
	en.volumetric_fog_density = 0.012
	en.volumetric_fog_albedo = GameData.color(e.get("fog", "#8a8098")).lightened(0.3)
	en.volumetric_fog_emission = GameData.color(e.get("veil", "#d070ff")) * 0.004
	en.volumetric_fog_length = 120.0
	en.adjustment_enabled = true
	en.adjustment_saturation = 1.12
	en.adjustment_contrast = 1.06
	env.environment = en
	add_child(env)
	sun = DirectionalLight3D.new()
	var sd: Array = e.get("sun", [0.3, 0.6, 0.5])
	var dir := Vector3(sd[0], sd[1], sd[2]).normalized()
	sun.look_at_from_position(Vector3.ZERO, -dir, Vector3.UP)
	sun.light_color = GameData.color(e.get("sunCol", "#fff0e0"))
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 140.0
	sun.shadow_blur = 1.2
	sun.light_angular_distance = 1.0
	add_child(sun)

# ---------------------------------------------------------------- walls & gates
func _stone_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _tex("castle_brick_07", "albedo")
	m.normal_enabled = true
	m.normal_texture = _tex("castle_brick_07", "normal")
	m.roughness_texture = _tex("castle_brick_07", "arm")
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.ao_enabled = true
	m.ao_texture = _tex("castle_brick_07", "arm")
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.35, 0.35, 0.35)
	m.albedo_color = Color(1.35, 1.3, 1.25)
	return m

func _build_walls() -> void:
	var mat := _stone_mat()
	var door_scene: PackedScene = load(ENV + "large_castle_door/large_castle_door.gltf")
	for w in walls:
		var root := Node3D.new()
		var y := height_at(w.x, w.z)
		root.position = Vector3(w.x, y, w.z)
		add_child(root)
		w["node"] = root
		w["open_t"] = 1.0 if w.get("open", false) else 0.0
		var h := float(w.get("h", 8))
		if w.get("gate", false):
			# two flanking gatehouse towers and a door that lowers into the ground
			for side in [-1, 1]:
				var t := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(4.5, h + 3.5, w.d + 2.5)
				t.mesh = bm
				t.material_override = mat
				t.position = Vector3(side * (w.w * 0.5 + 1.5), (h + 3.5) * 0.5 - 1.0, 0)
				root.add_child(t)
			var door := door_scene.instantiate() as Node3D
			var aabb := _scene_aabb(door)
			var s := Vector3(w.w / maxf(0.1, aabb.size.x), h / maxf(0.1, aabb.size.y), 1.0)
			s.z = s.x
			door.scale = s
			door.position = Vector3(0, -aabb.position.y * s.y - 0.5, 0)
			if w.d > w.w:
				door.rotation.y = PI * 0.5
			root.add_child(door)
			w["door"] = door
			w["door_y"] = door.position.y
		else:
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(w.w, h + 2.0, w.d)
			mi.mesh = bm
			mi.material_override = mat
			mi.position.y = (h + 2.0) * 0.5 - 2.0
			root.add_child(mi)
			# battlements
			var long_x: bool = w.w >= w.d
			var length: float = w.w if long_x else w.d
			var n := int(length / 2.4)
			for k in n:
				var c := MeshInstance3D.new()
				var cb := BoxMesh.new()
				cb.size = Vector3(1.2, 1.1, w.d + 0.3) if long_x else Vector3(w.w + 0.3, 1.1, 1.2)
				c.mesh = cb
				c.material_override = mat
				var off := -length * 0.5 + (k + 0.5) * length / n
				c.position = Vector3(off if long_x else 0.0, h + 0.55 - 1.0, 0.0 if long_x else off)
				root.add_child(c)

func set_gate_open(id: String, open: bool) -> void:
	for w in walls:
		if w.get("id") == id:
			w["open"] = open

func _process(dt: float) -> void:
	for w in walls:
		if not w.get("gate", false):
			continue
		var target := 1.0 if w.get("open", false) else 0.0
		w["open_t"] = move_toward(w["open_t"], target, dt * 0.35)
		if w.has("door"):
			w["door"].position.y = w["door_y"] - w["open_t"] * (float(w.get("h", 8)) + 0.5)
	for b in bases:
		if b.has("flag"):
			b["flag"].rotation.y += dt * 0.0
	if terrain_mat:
		pass

func _scene_aabb(n: Node) -> AABB:
	var out := AABB()
	var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var t := Transform3D.IDENTITY
		var p: Node = mi
		while p != n and p != null:
			if p is Node3D:
				t = (p as Node3D).transform * t
			p = p.get_parent()
		var a := t * mi.get_aabb()
		out = a if first else out.merge(a)
		first = false
	return out

func _build_obstacle_grid() -> void:
	_obs_grid.clear()
	for o in obstacles:
		var p: Vector2 = o[0]
		var r: float = o[1] + 1.5
		for i in range(int(floor((p.x - r) / OBS_CELL)), int(floor((p.x + r) / OBS_CELL)) + 1):
			for j in range(int(floor((p.y - r) / OBS_CELL)), int(floor((p.y + r) / OBS_CELL)) + 1):
				var k := Vector2i(i, j)
				if not _obs_grid.has(k):
					_obs_grid[k] = []
				_obs_grid[k].append(o)

## Push a unit out of solid walls (closed gates included) and big props.
func resolve(u) -> void:
	var r: float = u.radius
	for w in walls:
		if w.get("gate", false) and w.get("open_t", 0.0) > 0.6:
			continue
		var hx: float = w.w * 0.5 + r
		var hz: float = w.d * 0.5 + r
		var dx: float = u.pos.x - w.x
		var dz: float = u.pos.y - w.z
		if absf(dx) < hx and absf(dz) < hz:
			var px := hx - absf(dx)
			var pz := hz - absf(dz)
			if px < pz:
				u.pos.x = w.x + signf(dx) * hx
			else:
				u.pos.y = w.z + signf(dz) * hz
	var cell := Vector2i(int(floor(u.pos.x / OBS_CELL)), int(floor(u.pos.y / OBS_CELL)))
	for o in _obs_grid.get(cell, []):
		var d: Vector2 = u.pos - o[0]
		var rr: float = o[1] + r
		if d.length_squared() < rr * rr and d.length_squared() > 0.0001:
			u.pos = o[0] + d.normalized() * rr
	u.pos.x = clampf(u.pos.x, -half + 4, half - 4)
	u.pos.y = clampf(u.pos.y, -half + 4, half - 4)

# ---------------------------------------------------------------- bases
const OWNER_COL := {"compact": Color("#4a9dff"), "veil": Color("#e0e8ff"), "neutral": Color("#c8b070"), "haven": Color("#ffd24a")}

func owner_color(o: String) -> Color:
	return OWNER_COL.get(o, Color("#d04040"))

func _build_bases() -> void:
	var crate: PackedScene = load(ENV + "wooden_crate_01/wooden_crate_01.gltf")
	var barrels: PackedScene = load(ENV + "wooden_barrels_01/wooden_barrels_01.gltf")
	var pit: PackedScene = load(ENV + "stone_fire_pit/stone_fire_pit.gltf")
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("#5a4632")
	wood.roughness = 0.9
	for b in bases:
		var root := Node3D.new()
		root.position = Vector3(b.x, height_at(b.x, b.z), b.z)
		add_child(root)
		b["node"] = root
		# low stone wall ring with an opening facing the map centre
		var gap_ang := atan2(-b.x, -b.z)
		var stone := _stone_mat()
		var n := maxi(10, int(TAU * b.r / 4.2))
		for k in n:
			var a0 := TAU * k / n
			var a1 := TAU * (k + 1) / n
			var am := (a0 + a1) * 0.5
			if absf(angle_difference(am, gap_ang)) < 0.42:
				continue
			var p0 = Vector2(sin(a0), cos(a0)) * b.r
			var p1 = Vector2(sin(a1), cos(a1)) * b.r
			var mid = (p0 + p1) * 0.5
			var seg := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(p0.distance_to(p1) + 0.7, 1.5, 0.7)
			seg.mesh = bm
			seg.material_override = stone
			seg.position = Vector3(mid.x, height_at(b.x + mid.x, b.z + mid.y) - root.position.y + 0.35, mid.y)
			seg.rotation.y = am  # local X runs along the ring
			root.add_child(seg)
			obstacles.append([Vector2(b.x + mid.x, b.z + mid.y), 1.0])
		# flag pole + banner in the owner's colour
		var pole := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.07
		pm.bottom_radius = 0.1
		pm.height = 9.0
		pole.mesh = pm
		pole.material_override = wood
		pole.position.y = 4.5
		root.add_child(pole)
		var flag := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(2.6, 1.7)
		flag.mesh = qm
		var fm := StandardMaterial3D.new()
		fm.cull_mode = BaseMaterial3D.CULL_DISABLED
		fm.albedo_color = owner_color(b.owner)
		fm.emission_enabled = true
		fm.emission = owner_color(b.owner) * 0.25
		flag.material_override = fm
		flag.position = Vector3(1.35, 7.9, 0)
		root.add_child(flag)
		b["flag_mat"] = fm
		# camp clutter
		for k in 4:
			var s: PackedScene = [crate, barrels, crate, pit][k]
			var p := s.instantiate() as Node3D
			var a2 := gap_ang + PI + (k - 1.5) * 0.7
			var rr: float = b.r * 0.55
			p.position = Vector3(sin(a2) * rr, height_at(b.x + sin(a2) * rr, b.z + cos(a2) * rr) - root.position.y, cos(a2) * rr)
			p.rotation.y = randf() * TAU
			root.add_child(p)

func set_base_owner(b: Dictionary, o: String) -> void:
	b["owner"] = o
	if b.has("flag_mat"):
		var c := owner_color(o)
		b["flag_mat"].albedo_color = c
		b["flag_mat"].emission = c * 0.25

# ---------------------------------------------------------------- setpieces
func _build_setpieces() -> void:
	var stone := _stone_mat()
	for sp in mission.get("setpieces", []):
		var x: float = sp.x
		var z: float = sp.z
		var y := height_at(x, z)
		match sp.get("type"):
			"tower":
				var s: float = sp.get("s", 1.0)
				var t := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 3.2 * s
				cm.bottom_radius = 3.8 * s
				cm.height = 22.0 * s
				t.mesh = cm
				t.material_override = stone
				t.position = Vector3(x, y + cm.height * 0.5 - 1.0, z)
				add_child(t)
				var roof := MeshInstance3D.new()
				var rm := CylinderMesh.new()
				rm.top_radius = 0.05
				rm.bottom_radius = 4.4 * s
				rm.height = 6.0 * s
				roof.mesh = rm
				var rmat := StandardMaterial3D.new()
				rmat.albedo_color = Color("#3a2f3a")
				rmat.roughness = 0.7
				roof.material_override = rmat
				roof.position = Vector3(x, y + 22.0 * s - 1.0 + 3.0 * s, z)
				add_child(roof)
				obstacles.append([Vector2(x, z), 3.8 * s])
			"bell":
				add_child(_make_bell(Vector3(x, y, z)))
				obstacles.append([Vector2(x, z), 2.6])

func _make_bell(at: Vector3) -> Node3D:
	var root := Node3D.new()
	root.position = at
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("#4a3626")
	wood.roughness = 0.85
	for side in [-1, 1]:
		var post := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.5, 7.0, 0.5)
		post.mesh = bm
		post.material_override = wood
		post.position = Vector3(side * 2.2, 3.5, 0)
		root.add_child(post)
	var beam := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(5.4, 0.55, 0.6)
	beam.mesh = bb
	beam.material_override = wood
	beam.position.y = 7.0
	root.add_child(beam)
	# lathe a bell profile
	var prof := [Vector2(0.15, 0.0), Vector2(0.55, -0.15), Vector2(0.75, -0.6), Vector2(0.85, -1.2), Vector2(1.05, -1.8), Vector2(1.35, -2.25), Vector2(1.3, -2.35), Vector2(0.0, -2.2)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 32
	for i in prof.size() - 1:
		for s in segs:
			var a0 := TAU * s / segs
			var a1 := TAU * (s + 1) / segs
			var p := [prof[i], prof[i + 1]]
			var v := [
				Vector3(cos(a0) * p[0].x, p[0].y, sin(a0) * p[0].x), Vector3(cos(a1) * p[0].x, p[0].y, sin(a1) * p[0].x),
				Vector3(cos(a0) * p[1].x, p[1].y, sin(a0) * p[1].x), Vector3(cos(a1) * p[1].x, p[1].y, sin(a1) * p[1].x)]
			for idx in [0, 2, 1, 1, 2, 3]:
				st.add_vertex(v[idx])
	st.generate_normals()
	var bell := MeshInstance3D.new()
	bell.mesh = st.commit()
	var bronze := StandardMaterial3D.new()
	bronze.albedo_color = Color("#a8743a")
	bronze.metallic = 0.9
	bronze.roughness = 0.32
	bell.material_override = bronze
	bell.position.y = 6.75
	bell.name = "Bell"
	root.add_child(bell)
	return root

# ---------------------------------------------------------------- grass field
func _blade_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var a := k * PI / 3.0 + 0.3
		var side := Vector3(cos(a), 0, sin(a)) * 0.026
		var lean := Vector3(-sin(a), 0, cos(a)) * 0.09
		var h := 0.48
		var pts := [-side, side, side * 0.5 + Vector3(0, h * 0.55, 0) + lean * 0.3, -side * 0.5 + Vector3(0, h * 0.55, 0) + lean * 0.3, Vector3(0, h, 0) + lean]
		var uvs := [0.0, 0.0, 0.55, 0.55, 1.0]
		for tri in [[0, 1, 2], [0, 2, 3], [3, 2, 4]]:
			for i in tri:
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(0.5, uvs[i]))
				st.add_vertex(pts[i])
	return st.commit()

func _build_grass_field() -> void:
	var q: String = GameData.settings.quality
	var img := Image.create(RES + 1, RES + 1, false, Image.FORMAT_RF)
	for j in RES + 1:
		for i in RES + 1:
			img.set_pixel(i, j, Color(heights[j * (RES + 1) + i], 0, 0))
	var htex := ImageTexture.create_from_image(img)
	var n := 160 if q == "low" else (250 if q == "high" else 320)
	grass = _grass_layer(n, GRASS_SPACING, 1.0, 0.92, htex)
	# a sparser layer of tall grass and seed heads breaks up the even height
	if q != "low":
		grass_tall = _grass_layer(110, 0.62, 2.1, 0.35, htex)

func _grass_layer(n: int, spacing: float, hmul: float, density: float, htex: Texture2D) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _blade_mesh()
	mm.instance_count = n * n
	var half_n := n * 0.5
	for j in n:
		for i in n:
			var t := Transform3D(Basis(Vector3.UP, randf() * TAU), Vector3((i - half_n) * spacing, 0, (j - half_n) * spacing))
			mm.set_instance_transform(j * n + i, t)
	var g := MultiMeshInstance3D.new()
	g.multimesh = mm
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.custom_aabb = AABB(Vector3(-n * spacing, -50, -n * spacing), Vector3(n * spacing * 2, 200, n * spacing * 2))
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/grass_field.gdshader")
	mat.set_shader_parameter("heightmap", htex)
	mat.set_shader_parameter("splat", _splat_tex)
	mat.set_shader_parameter("map_size", size)
	mat.set_shader_parameter("radius", n * spacing * 0.5)
	mat.set_shader_parameter("spacing", spacing)
	mat.set_shader_parameter("height_mul", hmul)
	mat.set_shader_parameter("density", density)
	if hmul > 1.5:
		mat.set_shader_parameter("tip_col", Color(0.72, 0.66, 0.42))
	g.material_override = mat
	g.set_meta("spacing", spacing)
	add_child(g)
	return g

## Keep the grass patch centred on the camera, snapped to the blade grid so it never swims.
func follow(p: Vector3) -> void:
	for g in [grass, grass_tall]:
		if g:
			var sp: float = g.get_meta("spacing")
			g.position = Vector3(snappedf(p.x, sp), 0, snappedf(p.z, sp))

# ---------------------------------------------------------------- props
func _variants(path: String) -> Array:
	var scene: PackedScene = load(path)
	var inst := scene.instantiate()
	var out := []
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var t := Transform3D.IDENTITY
		var p: Node = mi
		while p != inst and p != null:
			if p is Node3D:
				t = (p as Node3D).transform * t
			p = p.get_parent()
		# each mesh in a "set" file is its own variant; keep its rotation/scale, drop its offset
		var mats := []
		for s in mi.mesh.get_surface_count():
			mats.append(mi.get_active_material(s))
		out.append({"mesh": mi.mesh, "basis": t.basis, "mats": mats, "radius": maxf(mi.get_aabb().size.x, mi.get_aabb().size.z) * 0.5 * t.basis.get_scale().x})
	inst.free()
	return out

func _scatter(path: String, count: int, scale_range: Vector2, avoid_paths := true, obstacle := 0.0, max_slope := 0.75, cluster := 0.0, cull := 0.0, near_bases := false) -> void:
	var vars := _variants(path)
	if vars.is_empty():
		return
	var buckets := []
	for v in vars:
		buckets.append([])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(path) ^ noise.seed
	var tries := 0
	var placed := 0
	while placed < count and tries < count * 12:
		tries += 1
		var x := rng.randf_range(-half + 6, half - 6)
		var z := rng.randf_range(-half + 6, half - 6)
		if cluster > 0.0 and detail.get_noise_2d(x * 0.3, z * 0.3) < cluster:
			continue
		if avoid_paths and path_amount(x, z) > 0.05:
			continue
		var bad := false
		for b in bases:
			if Vector2(x - b.x, z - b.z).length() < (b.r - 2.0 if near_bases else b.r + 3.0):
				bad = true
				break
		for w in walls:
			if absf(x - w.x) < w.w * 0.5 + 4 and absf(z - w.z) < w.d * 0.5 + 4:
				bad = true
				break
		if bad or normal_at(x, z).y < max_slope:
			continue
		var vi := rng.randi() % vars.size()
		var s := rng.randf_range(scale_range.x, scale_range.y)
		var basis = Basis(Vector3.UP, rng.randf() * TAU) * vars[vi].basis.scaled(Vector3.ONE * s)
		buckets[vi].append(Transform3D(basis, Vector3(x, height_at(x, z) - 0.05, z)))
		if obstacle > 0.0:
			obstacles.append([Vector2(x, z), vars[vi].radius * s * obstacle])
		placed += 1
	if OS.get_cmdline_user_args().has("--debug-scatter"):
		print("[scatter] %s variants=%d placed=%d tries=%d" % [path.get_file(), vars.size(), placed, tries])
	# split into tiles so far-away foliage can be culled tile by tile
	const TILE := 48.0
	for vi in vars.size():
		var tiles := {}
		for tr in buckets[vi]:
			var key := Vector2i(int(floor(tr.origin.x / TILE)), int(floor(tr.origin.z / TILE)))
			if not tiles.has(key):
				tiles[key] = []
			tiles[key].append(tr)
		for key in tiles:
			var list: Array = tiles[key]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = vars[vi].mesh
			mm.instance_count = list.size()
			for k in list.size():
				mm.set_instance_transform(k, list[k])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cull <= 0.0 or cull > 100.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if cull > 0.0:
				mmi.visibility_range_end = cull
				mmi.visibility_range_end_margin = 12.0
				mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			add_child(mmi)

func _scatter_props() -> void:
	var p: Dictionary = biome.get("props", {})
	var q: String = GameData.settings.quality
	var dens := 0.4 if q == "low" else (1.0 if q == "high" else 1.6)
	var dead := int(p.get("deadTree", 40))
	var rock := int(p.get("rock", 60))
	_scatter(ENV + "dead_tree_trunk/dead_tree_trunk.gltf", dead * 2, Vector2(1.0, 1.9), true, 0.25)
	_scatter(ENV + "dead_tree_trunk_02/dead_tree_trunk_02.gltf", dead * 2, Vector2(1.0, 1.9), true, 0.25)
	_scatter(ENV + "dead_quiver_trunk/dead_quiver_trunk.gltf", dead / 2, Vector2(1.0, 1.8), true, 0.3)
	_scatter(ENV + "quiver_tree_01/quiver_tree_01.gltf", int(p.get("tree", 30)) * 2, Vector2(1.5, 2.6), true, 0.25)
	_scatter(ENV + "boulder_01/boulder_01.gltf", rock / 2, Vector2(0.8, 2.4), true, 0.7, 0.6)
	_scatter(ENV + "rock_moss_set_01/rock_moss_set_01.gltf", rock * 3, Vector2(0.8, 2.8), true, 0.0, 0.5, 0.0, 220.0)
	_scatter(ENV + "tree_stump_01/tree_stump_01.gltf", 60, Vector2(0.8, 1.3), true, 0.0, 0.75, 0.0, 160.0)
	_scatter(ENV + "root_cluster_01/root_cluster_01.gltf", 50, Vector2(0.8, 1.6), true, 0.0, 0.75, 0.0, 160.0)
	_scatter(ENV + "shrub_01/shrub_01.gltf", int(500 * dens), Vector2(0.7, 1.5), true, 0.0, 0.7, -0.3, 150.0)
	_scatter(ENV + "shrub_02/shrub_02.gltf", int(500 * dens), Vector2(0.7, 1.5), true, 0.0, 0.7, -0.3, 150.0)
	_scatter(ENV + "shrub_04/shrub_04.gltf", int(350 * dens), Vector2(0.7, 1.4), true, 0.0, 0.7, 0.0, 150.0)
	_scatter(ENV + "fern_02/fern_02.gltf", int(1400 * dens), Vector2(0.8, 1.6), true, 0.0, 0.7, -0.25, 110.0)
	_scatter(ENV + "grass_medium_01/grass_medium_01.gltf", int(30000 * dens), Vector2(1.6, 2.8), true, 0.0, 0.72, -0.5, 85.0, true)
