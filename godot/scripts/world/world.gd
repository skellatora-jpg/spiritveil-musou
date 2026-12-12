class_name BattleWorld
extends Node3D
## Builds a mission's battlefield from data: heightmap terrain with a PBR splat material,
## curtain walls and gates, bases with banners, setpieces, and scattered CC0 props.
## Also answers height queries and pushes units out of walls and big props.

const RES := 256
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
	_base_list = m.get("bases", [])
	_wind_roads(0)
	_add_side_roads()
	_wind_roads(main_paths)
	_build_seg_grid()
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
	_build_ground_body()

## Ground that physics bodies can land on. Only the fallen use it; everything else walks by height_at().
func _build_ground_body() -> void:
	var n := int(size) + 1
	var data := PackedFloat32Array()
	data.resize(n * n)
	for j in n:
		for i in n:
			data[j * n + i] = height_at(-half + i * size / (n - 1), -half + j * size / (n - 1))
	var hm := HeightMapShape3D.new()
	hm.map_width = n
	hm.map_depth = n
	hm.map_data = data
	var cs := CollisionShape3D.new()
	cs.shape = hm
	var body := StaticBody3D.new()
	body.collision_layer = Ragdoll.TERRAIN_LAYER
	body.collision_mask = 0
	body.add_child(cs)
	# the height map is one unit per cell; stretch the little that is left over
	body.scale = Vector3(size / (n - 1), 1.0, size / (n - 1))
	add_child(body)

# ---------------------------------------------------------------- height field
func path_amount(x: float, z: float) -> float:
	return clampf(1.0 - (path_dist(x, z) - 2.4) / 3.2, 0.0, 1.0)

var _base_list: Array = []
var main_paths := 0

## Every base should be on a road. Any that the mission's own roads miss gets a track to the nearest road,
## and neighbouring bases get a footpath between them, so the map reads as a place people travel through.
func _add_side_roads() -> void:
	main_paths = paths.size()
	var pts := []
	for b in _base_list:
		pts.append(Vector2(b.x, b.z))
	for p in pts:
		if paths.is_empty():
			break
		var best := 1e9
		var hit := Vector2.ZERO
		for pv in paths:
			for i in pv.size() - 1:
				var c := Geometry2D.get_closest_point_to_segment(p, pv[i], pv[i + 1])
				if c.distance_to(p) < best:
					best = c.distance_to(p)
					hit = c
		if best > 10.0 and best < 140.0:
			# a gentle dog-leg, not a ruler line
			var mid: Vector2 = (Vector2(p) + hit) * 0.5 + (hit - Vector2(p)).orthogonal().normalized() * minf(12.0, best * 0.15)
			paths.append(PackedVector2Array([p, mid, hit]))
	for i in pts.size():
		var near := -1
		var nd := 1e9
		for j in pts.size():
			if j != i and pts[i].distance_to(pts[j]) < nd:
				nd = pts[i].distance_to(pts[j])
				near = j
		if near > i and nd > 30.0 and nd < 130.0:
			var a: Vector2 = pts[i]
			var c2: Vector2 = pts[near]
			var linked := false
			for pv in paths:
				var ha := false
				var hc := false
				for q in pv:
					ha = ha or q.distance_to(a) < 12.0
					hc = hc or q.distance_to(c2) < 12.0
				linked = linked or (ha and hc)
			if not linked:
				var bend: Vector2 = (a + c2) * 0.5 + (c2 - a).orthogonal().normalized() * nd * 0.12
				paths.append(PackedVector2Array([a, bend, c2]))

## How close a spot is to any road, in metres. Anything further than about 28 m reports as far away.
func path_dist(x: float, z: float) -> float:
	var segs = _seg_grid.get(Vector2i(int(floor(x / SEG_CELL)), int(floor(z / SEG_CELL))))
	if segs == null:
		return 999.0
	var p := Vector2(x, z)
	var best := 999.0
	var i := 0
	while i < segs.size():
		best = minf(best, Geometry2D.get_closest_point_to_segment(p, segs[i], segs[i + 1]).distance_to(p))
		i += 2
	return best

const SEG_CELL := 16.0
const SEG_REACH := 28.0
var _seg_grid := {}

func _build_seg_grid() -> void:
	_seg_grid.clear()
	for pv in paths:
		for i in pv.size() - 1:
			var a: Vector2 = pv[i]
			var b: Vector2 = pv[i + 1]
			var x0 := int(floor((minf(a.x, b.x) - SEG_REACH) / SEG_CELL))
			var x1 := int(floor((maxf(a.x, b.x) + SEG_REACH) / SEG_CELL))
			var z0 := int(floor((minf(a.y, b.y) - SEG_REACH) / SEG_CELL))
			var z1 := int(floor((maxf(a.y, b.y) + SEG_REACH) / SEG_CELL))
			for cz in range(z0, z1 + 1):
				for cx in range(x0, x1 + 1):
					var key := Vector2i(cx, cz)
					if not _seg_grid.has(key):
						_seg_grid[key] = PackedVector2Array()
					_seg_grid[key].append(a)
					_seg_grid[key].append(b)

## How far a road may wander at this spot: not at all inside a camp or at a wall gate, freely in open country.
func _wander_room(p: Vector2) -> float:
	var k := 1.0
	for b in _base_list:
		var r := float(b.get("r", 12))
		k = minf(k, smoothstep(r + 3.0, r + 32.0, p.distance_to(Vector2(b.x, b.z))))
	for w in walls:
		var d := maxf(absf(p.x - w.x) - w.w * 0.5, absf(p.y - w.z) - w.d * 0.5)
		k = minf(k, smoothstep(5.0, 30.0, d))
	var edge := maxf(absf(p.x), absf(p.y))
	return k * (1.0 - smoothstep(half - 34.0, half - 14.0, edge))

## Roads in the mission data are a few straight legs. Nobody builds a road like that over hills, so each leg
## is bent into one or more sweeping curves. The ends of every leg stay where the mission put them, which
## keeps junctions, gates and camps on the road.
func _wind_roads(from: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(mission.get("id", "x")) + "roads") + from
	for pi in range(from, paths.size()):
		var src: PackedVector2Array = paths[pi]
		var out := PackedVector2Array()
		for i in src.size() - 1:
			var a: Vector2 = src[i]
			var b: Vector2 = src[i + 1]
			var len := a.distance_to(b)
			var nrm := (b - a).orthogonal().normalized()
			var waves := maxi(1, int(round(len / 55.0)))
			var amp := minf(15.0, len * 0.17) * rng.randf_range(0.65, 1.0) * (1.0 if rng.randf() < 0.5 else -1.0)
			if pi >= main_paths and from > 0:
				amp *= 0.6
			var n := maxi(2, int(ceil(len / 4.0)))
			for k in n:
				var t := float(k) / n
				var q := a.lerp(b, t)
				out.append(q + nrm * amp * sin(PI * waves * t) * _wander_room(q))
		out.append(src[src.size() - 1])
		# round off what is left of the corners
		for pass_i in 3:
			var sm := PackedVector2Array([out[0]])
			for k in range(1, out.size() - 1):
				sm.append(out[k - 1] * 0.25 + out[k] * 0.5 + out[k + 1] * 0.25)
			sm.append(out[out.size() - 1])
			out = sm
		paths[pi] = out

func _flat_amount(x: float, z: float) -> float:
	# the ground eases down to a road over twenty metres, so there is never a bank or a trench beside it
	var k := smoothstep(0.0, 1.0, clampf(1.0 - (path_dist(x, z) - 3.0) / 13.0, 0.0, 1.0))
	for b in bases:
		var d := Vector2(x - b.x, z - b.z).length()
		k = maxf(k, smoothstep(0.0, 1.0, clampf(1.0 - (d - b.r - 4.0) / 16.0, 0.0, 1.0)))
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
## What each land is made of: open ground, second ground (under trees and in hollows), road, bare rock, and a
## tint for the open ground. All CC0 from Poly Haven.
const GROUND := {
	"thornward": ["leafy_grass", "forest_ground_04", "stony_dirt_path", "mossy_rock", "#ebf2d9"],
	"thornwardBloom": ["withered_grass", "forest_ground_04", "brown_mud_leaves_01", "mossy_rock", "#f0d8e0"],
	"mire": ["mud_forest", "forest_floor", "muddy_tracks", "mossy_rock", "#d8e8d8"],
	"sable": ["grassy_cobblestone", "sparse_grass", "cobblestone_floor_08", "mossy_rock", "#f0ece0"],
	"highlands": ["sparse_grass", "rocky_terrain_02", "gravel_road", "rock_ground", "#e4ecf0"],
	"haven": ["grass_ground", "dry_ground_01", "cobblestone_floor_08", "rock_ground", "#fff0b8"],
	"basin": ["aerial_sand", "dry_ground_01", "gravel_road", "rock_ground", "#fff4e0"],
	"karthan": ["rocky_terrain_02", "rock_ground", "gravel_road", "rock_ground", "#d8c8c0"],
	"slimeSea": ["coral_ground_02", "coral_mud_01", "aerial_sand", "mossy_rock", "#e0e8ff"],
	"archive": ["monastery_stone_floor", "cobblestone_floor_08", "cobblestone_floor_08", "rock_ground", "#f4f0e8"],
	"caldera": ["rock_ground", "mud_cracked_dry_03", "gravel_road", "rock_ground", "#e8c8b8"],
}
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
	var gnd: Array = GROUND.get(mission.get("biome", "thornward"), GROUND.thornward)
	for pair in [["grass", gnd[0]], ["forest", gnd[1]], ["path", gnd[2]], ["rock", gnd[3]]]:
		if not ResourceLoader.exists(TEX + str(pair[1]) + "/albedo.jpg"):
			pair[1] = {"grass": "leafy_grass", "forest": "forest_ground_04", "path": "brown_mud_leaves_01", "rock": "mossy_rock"}[pair[0]]
		terrain_mat.set_shader_parameter(pair[0] + "_albedo", _tex(pair[1], "albedo"))
		terrain_mat.set_shader_parameter(pair[0] + "_normal", _tex(pair[1], "normal"))
		terrain_mat.set_shader_parameter(pair[0] + "_arm", _tex(pair[1], "arm"))
	terrain_mat.set_shader_parameter("map_size", size)
	_splat_tex = _make_splat()
	terrain_mat.set_shader_parameter("splat", _splat_tex)
	var e: Dictionary = biome.get("env", {})
	terrain_mat.set_shader_parameter("veil_color", GameData.color(e.get("veil", "#d070ff")))
	terrain_mat.set_shader_parameter("veil_glow", 0.35)
	terrain_mat.set_shader_parameter("grass_tint", Color(gnd[4]))
	mi.material_override = terrain_mat
	add_child(mi)

func _make_splat() -> ImageTexture:
	var n := 512
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var rot := FastNoiseLite.new()
	rot.seed = noise.seed + 3
	rot.frequency = 0.02
	for j in n:
		for i in n:
			var x := -half + (i + 0.5) / n * size
			var z := -half + (j + 0.5) / n * size
			# wobble the edge so a road looks trodden, not ruled
			var wob := detail.get_noise_2d(x * 1.7, z * 1.7) * 1.6
			var p := clampf(1.0 - (path_dist(x, z) + wob - 2.3) / 2.4, 0.0, 1.0)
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
		var wooden: bool = not OS.get_cmdline_user_args().has("--no-dress") and b.owner in ["compact", "neutral", "traitor"] and not _prop_set("palisade").is_empty() and not mission.get("biome", "") in ["archive", "karthan"]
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
			var seg_y: float = height_at(b.x + mid.x, b.z + mid.y) - root.position.y
			if wooden:
				# a camp on the road is fenced with stakes, not masonry
				_piece(root, "palisade", 0, (p0.distance_to(p1) + 0.9) / 1.89, Vector3(mid.x, seg_y - 0.15, mid.y), am)
			else:
				var seg := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(p0.distance_to(p1) + 0.7, 1.5, 0.7)
				seg.mesh = bm
				seg.material_override = stone
				seg.position = Vector3(mid.x, seg_y + 0.35, mid.y)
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
		var dressed := not _prop_set("supplies").is_empty() and not OS.get_cmdline_user_args().has("--no-dress")
		if dressed:
			_dress_base(b, root, gap_ang, not _first_camp_done and b.owner == "compact")
			if b.owner == "compact":
				_first_camp_done = true
		for k in 4:
			if dressed and k != 3:
				continue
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
			var t := Transform3D(Basis.IDENTITY, Vector3((i - half_n) * spacing, 0, (j - half_n) * spacing))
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
# ---------------------------------------------------------------- Meshy scenery
const MESHY := "res://assets/env/meshy/"
var _set_cache := {}
var _first_camp_done := false

func _prop_set(n: String) -> Array:
	if not _set_cache.has(n):
		_set_cache[n] = _variants(MESHY + n + ".glb") if ResourceLoader.exists(MESHY + n + ".glb") else []
	return _set_cache[n]

## One piece of a set, placed by hand. `at` is in the parent's space; returns null if the set is missing.
func _piece(parent: Node3D, set_name: String, idx: int, scl: float, at: Vector3, rot_y := 0.0) -> MeshInstance3D:
	var vars := _prop_set(set_name)
	if vars.is_empty():
		return null
	var v: Dictionary = vars[idx % vars.size()]
	var mi := MeshInstance3D.new()
	mi.mesh = v.mesh
	for i in v.mats.size():
		mi.set_surface_override_material(i, v.mats[i])
	mi.transform = Transform3D(Basis(Vector3.UP, rot_y) * v.basis.scaled(Vector3.ONE * scl), at)
	parent.add_child(mi)
	return mi

## What grows and what lies about in each land. [set, how many, smallest scale, largest scale, how solid, cull distance]
## Scales turn a sheet of models into real sizes: pines about 10 m, broadleaf trees about 7 m, grass under a metre.
const SCENERY := {
	"thornward": [["realistic", 40, 8.0, 12.0, 0.2, 0.0], ["treeevo", 60, 17.0, 23.0, 0.25, 0.0], ["hollowhaunt", 3, 5.0, 6.5, 0.35, 0.0],
		["ringedruin", 3, 7.0, 9.0, 0.45, 0.0], ["crossing", 2, 6.0, 7.5, 0.4, 0.0], ["timberstone", 14, 2.2, 2.8, 0.0, 150.0], ["tallgrass", 260, 0.6, 0.9, 0.0, 80.0], ["grasstuft", 160, 0.6, 0.85, 0.0, 80.0]],
	"thornwardBloom": [["realistic", 50, 8.0, 12.0, 0.2, 0.0], ["crates", 30, 14.0, 20.0, 0.25, 0.0], ["hollowhaunt", 5, 5.0, 6.5, 0.35, 0.0], ["lonelygrass", 200, 0.55, 0.8, 0.0, 80.0]],
	"mire": [["crossing", 2, 6.0, 7.5, 0.4, 0.0], ["crates", 70, 14.0, 20.0, 0.25, 0.0], ["sunken", 16, 3.5, 5.0, 0.4, 150.0], ["hollowhaunt", 2, 5.0, 6.0, 0.35, 0.0], ["group5a", 220, 0.5, 0.75, 0.0, 80.0]],
	"sable": [["treeevo", 50, 17.0, 22.0, 0.25, 0.0], ["goldgrass", 300, 0.5, 0.75, 0.0, 80.0], ["fence", 10, 5.0, 6.0, 0.0, 170.0]],
	"highlands": [["crossing", 2, 6.0, 7.5, 0.4, 0.0], ["conifers", 160, 26.0, 36.0, 0.2, 0.0], ["treeevo", 30, 16.0, 20.0, 0.25, 0.0], ["ringedruin", 3, 7.0, 9.0, 0.45, 0.0], ["grasstuft", 200, 0.6, 0.85, 0.0, 80.0]],
	"haven": [["treeevo", 70, 18.0, 22.0, 0.25, 0.0], ["goldgrass", 500, 0.5, 0.8, 0.0, 80.0], ["tallgrass", 200, 0.6, 0.9, 0.0, 80.0]],
	"basin": [["dgrass", 300, 0.4, 0.6, 0.0, 80.0], ["lonelygrass", 200, 0.55, 0.8, 0.0, 80.0], ["ringedruin", 2, 7.0, 9.0, 0.45, 0.0]],
	"karthan": [["realistic", 60, 8.0, 12.0, 0.2, 0.0], ["lonelygrass", 150, 0.55, 0.8, 0.0, 80.0]],
	"slimeSea": [["crates", 60, 12.0, 18.0, 0.25, 0.0]],
	"caldera": [["dgrass", 200, 0.4, 0.6, 0.0, 80.0], ["realistic", 20, 8.0, 11.0, 0.2, 0.0]],
}

func _scatter_scenery() -> void:
	if OS.get_cmdline_user_args().has("--no-scenery"):
		return
	var q: String = GameData.settings.quality
	var dens := 0.5 if q == "low" else 1.0
	for row in SCENERY.get(mission.get("biome", "thornward"), []):
		if not ResourceLoader.exists(MESHY + str(row[0]) + ".glb"):
			continue
		var small: bool = float(row[5]) > 0.0 and float(row[5]) < 100.0
		var is_tree: bool = float(row[4]) >= 0.15 and float(row[4]) <= 0.3
		_scatter(MESHY + str(row[0]) + ".glb", int(int(row[1]) * (dens if small else (1.7 if is_tree else 1.0))), Vector2(row[2], row[3]), true, float(row[4]), 0.6 if float(row[4]) > 0.3 else 0.72, -0.08 if is_tree else 0.0, float(row[5]))

## Dress a base for whoever holds it when the battle starts, and for the land it stands in.
func _dress_base(b: Dictionary, root: Node3D, gap_ang: float, first_camp: bool) -> void:
	var back := gap_ang + PI
	var here := func(ang: float, dist: float) -> Vector3:
		var x := sin(ang) * dist
		var z := cos(ang) * dist
		return Vector3(x, height_at(b.x + x, b.z + z) - root.position.y, z)
	# Dressing is for the eye only. Camps are where troops muster and refugees shelter, and anything solid
	# in the middle of one jams them, so nothing here blocks movement.
	var block := func(_ang: float, _dist: float, _r: float) -> void:
		pass
	var owner: String = b.owner
	var land: String = mission.get("biome", "thornward")
	# stores every camp keeps: a crate, a barrel, a sack, a coil of rope, a weapon rack
	_piece(root, "supplies", 1, 2.2, here.call(back - 0.95, b.r * 0.62), 0.4)
	_piece(root, "supplies", 2, 2.2, here.call(back - 0.78, b.r * 0.66), 1.1)
	_piece(root, "supplies", 3, 2.0, here.call(back - 1.1, b.r * 0.56), 2.0)
	_piece(root, "supplies", 0, 2.0, here.call(back - 0.6, b.r * 0.52), 0.0)
	_piece(root, "rack", 0, 2.0, here.call(back + 0.95, b.r * 0.66), back + 0.95 + PI)
	if owner in ["compact", "neutral", "traitor", "unmoored", "web"]:
		# people on the road sleep under canvas
		_piece(root, "survtent", 0, 2.6, here.call(back + 0.35, b.r * 0.6), back + 0.35 + PI * 0.5)
		block.call(back + 0.35, b.r * 0.6, 2.2)
		_piece(root, "kittent", 5, 11.0, here.call(back - 0.35, b.r * 0.62), back)
		block.call(back - 0.35, b.r * 0.62, 2.0)
		_piece(root, "supplies", 4, 2.2, here.call(back, b.r * 0.3), 0.0)
	if owner == "haven":
		# Haven builds to watch: a tower on the wall and its colours beside the pole
		_piece(root, "watchtower", 0, 4.6, here.call(back + 0.5, b.r * 0.7), back + 0.5 + PI)
		block.call(back + 0.5, b.r * 0.7, 2.6)
		_piece(root, "redshield", 10, 6.5, here.call(back - 0.2, b.r * 0.25), back + PI)
		_piece(root, "kittent", 4, 11.0, here.call(back - 0.45, b.r * 0.62), back)
		block.call(back - 0.45, b.r * 0.62, 2.0)
	if owner in ["veil", "rot"]:
		# what the dead and the Rot hold is whatever was left behind
		_piece(root, "sunken", 0, 4.0, here.call(back + 0.4, b.r * 0.6), 0.7)
		_piece(root, "sunken", 4, 3.5, here.call(back - 0.3, b.r * 0.5), 2.1)
		_piece(root, "sunken", 3, 4.0, here.call(back + 1.3, b.r * 0.55), 4.0)
	if land == "sable":
		# the Republic sells things everywhere, even on a battlefield
		_piece(root, "redshield", 2, 6.5, here.call(gap_ang + 1.25, b.r * 0.68), gap_ang + 1.25 + PI)
		block.call(gap_ang + 1.25, b.r * 0.68, 1.8)
		_piece(root, "redshield", 3, 6.5, here.call(gap_ang + 0.6, b.r * 0.86), 0.0)
		_piece(root, "redshield", 3, 6.5, here.call(gap_ang - 0.6, b.r * 0.86), 0.0)
		_piece(root, "redshield", 7, 6.0, here.call(gap_ang - 1.25, b.r * 0.72), gap_ang - 1.25 + PI)
	elif land == "haven":
		# the Sunspire's own ground: a saint in stone and running water
		_piece(root, "redshield", 9, 6.5, here.call(gap_ang + 1.2, b.r * 0.6), gap_ang + 1.2 + PI)
		block.call(gap_ang + 1.2, b.r * 0.6, 1.2)
		_piece(root, "redshield", 5, 6.0, here.call(gap_ang - 1.2, b.r * 0.6), 0.0)
		block.call(gap_ang - 1.2, b.r * 0.6, 1.6)
	elif land in ["thornward", "thornwardBloom", "highlands", "mire"]:
		# a wayside shrine and a signpost where the road comes in
		_piece(root, "redshield", 8, 6.0, here.call(gap_ang + 0.55, b.r * 1.12), gap_ang)
		if b.get("id", "") != "" and (hash(str(b.id)) % 3) == 0:
			_piece(root, "redshield", 6, 6.0, here.call(gap_ang - 0.62, b.r * 1.18), gap_ang + PI)
			block.call(gap_ang - 0.62, b.r * 1.18, 1.4)
	# a place with a town's name gets the town: timber houses standing back from the wall
	var nm: String = str(b.get("name", "")).to_lower()
	var town := false
	for w in ["town", "village", "market", "exchange", "square", "plaza", "district", "mill", "orchard", "granar", "hall", "house", "oakhaven", "lantern oak", "lane", "quarter", "arch", "keep"]:
		town = town or nm.contains(w)
	town = town or (land in ["sable", "haven"] and not land == "archive")
	if town and not land in ["archive", "karthan", "caldera", "slimeSea"]:
		var houses := ["hearth", "eldor", "manor", "cottage"]
		var seed_i: int = absi(hash(str(b.get("id", nm))))
		for k in 3:
			var ang: float = back + (k - 1) * 0.62 + 0.08 * ((seed_i >> k) % 3 - 1)
			var dist: float = b.r * (1.75 + 0.18 * ((seed_i >> (k + 3)) % 3))
			var hx: float = b.x + sin(ang) * dist
			var hz: float = b.z + cos(ang) * dist
			var clear := path_dist(hx, hz) > 9.0 and absf(hx) < half - 14.0 and absf(hz) < half - 14.0
			for ob in bases:
				if ob != b and Vector2(hx - ob.x, hz - ob.z).length() < ob.r + 10.0:
					clear = false
			for wl in walls:
				if absf(hx - wl.x) < wl.w * 0.5 + 8.0 and absf(hz - wl.z) < wl.d * 0.5 + 8.0:
					clear = false
			if clear and normal_at(hx, hz).y > 0.9:
				_piece(root, houses[(seed_i + k) % houses.size()], 0, 4.6, here.call(ang, dist) - Vector3(0, 0.25, 0), ang + PI)
				obstacles.append([Vector2(hx, hz), 4.2])
	# a place named for a crossing gets one: a timber footbridge over a pool beside the road in
	var crossing := false
	for w in ["bridge", "ford", "pier", "ferry", "causeway", "creek", "canal", "bank", "steps", "landing", "docks"]:
		crossing = crossing or nm.contains(w)
	if crossing and not _prop_set("bridge").is_empty():
		var ang2: float = gap_ang + 1.15
		var dist2: float = b.r * 1.55
		var bx: float = b.x + sin(ang2) * dist2
		var bz: float = b.z + cos(ang2) * dist2
		if path_dist(bx, bz) > 7.0:
			var at: Vector3 = here.call(ang2, dist2)
			var pool := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 7.5
			cyl.bottom_radius = 7.5
			cyl.height = 0.08
			cyl.radial_segments = 28
			pool.mesh = cyl
			var wm := StandardMaterial3D.new()
			wm.albedo_color = Color(0.1, 0.2, 0.24, 0.82)
			wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			wm.roughness = 0.08
			wm.metallic = 0.3
			pool.material_override = wm
			pool.position = at + Vector3(0, 0.12, 0)
			pool.scale = Vector3(1.0, 1.0, 0.55)
			pool.rotation.y = ang2
			root.add_child(pool)
			_piece(root, "bridge", 0, 6.5, at + Vector3(0, 0.05, 0), ang2 + PI * 0.5)
			obstacles.append([Vector2(bx, bz), 4.0])
	if first_camp and not _prop_set("gate").is_empty():
		# the company's own camp gets a proper gate across the way in
		var chord: float = 2.0 * b.r * sin(0.42)
		var gs: float = (chord + 2.4) / 1.74
		_piece(root, "gate", 0, gs, here.call(gap_ang, b.r * 0.98), gap_ang)
		for side in [-1.0, 1.0]:
			block.call(gap_ang + side * 0.47, b.r * 0.98, 1.5)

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

## Things people put beside a road, and what grows where carts do not go: trees crowding in on some stretches,
## a run of fence on others, a lantern post now and then, a signpost where a track turns off.
func _dress_roads() -> void:
	if OS.get_cmdline_user_args().has("--no-scenery"):
		return
	var land: String = mission.get("biome", "thornward")
	var trees := []
	for row in SCENERY.get(land, []):
		if float(row[4]) >= 0.15 and float(row[4]) <= 0.3 and not _prop_set(str(row[0])).is_empty():
			trees.append(row)
	var settled: bool = not land in ["slimeSea", "caldera", "archive", "mire"]
	var root := Node3D.new()
	root.name = "RoadDress"
	add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(mission.get("id", "x")) + "roadside")
	var zone := FastNoiseLite.new()
	zone.seed = rng.seed & 0xffff
	zone.frequency = 0.011
	var free_at := func(q: Vector2, margin: float) -> bool:
		if absf(q.x) > half - 8.0 or absf(q.y) > half - 8.0:
			return false
		for b in bases:
			if q.distance_to(Vector2(b.x, b.z)) < b.r + margin:
				return false
		for w in walls:
			if absf(q.x - w.x) < w.w * 0.5 + 5.0 and absf(q.y - w.z) < w.d * 0.5 + 5.0:
				return false
		return true
	var put := func(set_name: String, idx: int, scl: float, q: Vector2, rot: float, far: float) -> void:
		var mi := _piece(root, set_name, idx, scl, Vector3(q.x, height_at(q.x, q.y) - 0.06, q.y), rot)
		if mi != null and far > 0.0:
			mi.visibility_range_end = far
			mi.visibility_range_end_margin = 14.0
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	for pi in paths.size():
		var pv: PackedVector2Array = paths[pi]
		var walked := 0.0
		var next_at := 6.0
		var posts := 0
		var fence_side := 1.0 if rng.randf() < 0.5 else -1.0
		if pi >= main_paths and settled and pv.size() > 3 and free_at.call(pv[2], 4.0):
			# a track turns off here
			var t0: Vector2 = (pv[3] - pv[1]).normalized()
			put.call("redshield", 8, 6.0, pv[2] + t0.orthogonal() * 3.4, atan2(t0.x, t0.y), 200.0)
		for i in pv.size() - 1:
			var seg := pv[i].distance_to(pv[i + 1])
			walked += seg
			if walked < next_at:
				continue
			next_at = walked + rng.randf_range(8.0, 12.0)
			var p := pv[i]
			var tan := (pv[i + 1] - pv[i]).normalized()
			var nrm := tan.orthogonal()
			var z := zone.get_noise_2d(p.x + pi * 311.0, p.y)
			if z > -0.04 and not trees.is_empty():
				# wooded stretch: trunks close on both sides, thicker the deeper into the wood
				for side in [-1.0, 1.0]:
					var count := 1 + int(z > 0.22) + int(rng.randf() < 0.5)
					for c in count:
						var q: Vector2 = p + nrm * side * rng.randf_range(5.0, 7.0 + c * 6.0) + tan * rng.randf_range(-4.5, 4.5)
						if free_at.call(q, 5.0) and path_dist(q.x, q.y) > 4.2 and normal_at(q.x, q.y).y > 0.6:
							var tree: Array = trees[rng.randi() % trees.size()]
							var sc := rng.randf_range(float(tree[2]), float(tree[3])) * rng.randf_range(0.8, 1.1)
							put.call(str(tree[0]), rng.randi(), sc, q, rng.randf() * TAU, 0.0)
							obstacles.append([q, 0.55])
			elif z < -0.16 and settled and not _prop_set("fence").is_empty():
				# farmed or claimed land: a fence keeps to one side
				for k in 2:
					var q: Vector2 = p + tan * (k * 5.2) + nrm * fence_side * 4.4
					if free_at.call(q, 3.0) and path_dist(q.x, q.y) > 3.4:
						put.call("fence", rng.randi(), 5.4, q, atan2(tan.x, tan.y) + PI * 0.5, 190.0)
			elif rng.randf() < 0.4 and not _prop_set("timberstone").is_empty():
				var q: Vector2 = p + nrm * (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(4.2, 7.5)
				if free_at.call(q, 3.0) and path_dist(q.x, q.y) > 3.6:
					put.call("timberstone", rng.randi(), rng.randf_range(1.8, 2.8), q, rng.randf() * TAU, 170.0)
			posts += 1
			if settled and pi < main_paths and posts % 7 == 3:
				var q: Vector2 = p + nrm * (1.0 if (posts / 7) % 2 == 0 else -1.0) * 3.3
				if free_at.call(q, 2.0):
					put.call("redshield", 0, 6.0, q, atan2(tan.x, tan.y), 200.0)

func _scatter_props() -> void:
	_scatter_scenery()
	_dress_roads()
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
