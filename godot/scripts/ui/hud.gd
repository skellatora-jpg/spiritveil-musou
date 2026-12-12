class_name HUD
extends CanvasLayer
## Battle HUD, built in code so it scales with the window. Player-facing text in here is
## kept short and plain on purpose.

var B
var root: Control
var portrait: TextureRect
var name_lbl: Label
var hp_bar: ProgressBar
var musou_bar: ProgressBar
var art_lbl: Label
var ko_lbl: Label
var combo_lbl: Label
var obj_box: VBoxContainer
var toast_box: VBoxContainer
var banner_title: Label
var banner_sub: Label
var banner_panel: Control
var hint_lbl: Label
var bark_panel: PanelContainer
var bark_portrait: TextureRect
var bark_name: Label
var bark_text: Label
var boss_panel: Control
var boss_name: Label
var boss_bar: ProgressBar
var minimap: Minimap
var end_panel: PanelContainer
var _bark_queue: Array = []
var _bark_t := 0.0
var _banner_t := 0.0
var _hint_t := 0.0
var _combo_t := 0.0

func _init(battle) -> void:
	B = battle
	layer = 5

var now_lbl: Label

func _now_playing(title: String) -> void:
	if now_lbl == null:
		now_lbl = _label(18, Color(1, 0.9, 0.95, 0.95), 4)
		now_lbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		now_lbl.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		now_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		now_lbl.position = Vector2(-330, -40)
		now_lbl.custom_minimum_size = Vector2(300, 0)
		root.add_child(now_lbl)
	now_lbl.text = "Now playing: " + title
	now_lbl.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(now_lbl, "modulate:a", 1.0, 0.6)
	tw.tween_interval(5.0)
	tw.tween_property(now_lbl, "modulate:a", 0.0, 1.5)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Music.track_changed.connect(_now_playing)
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_build_player_panel()
	_build_right()
	_build_center()
	_build_bark()
	_build_boss()

func _style(c: Color, radius := 6, border := Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	if border.a > 0:
		s.border_color = border
		s.set_border_width_all(2)
	return s

func _bar(fill: Color, h := 16) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(340, h)
	b.add_theme_stylebox_override("background", _style(Color(0, 0, 0, 0.55), 3, Color(1, 1, 1, 0.18)))
	b.add_theme_stylebox_override("fill", _style(fill, 3))
	b.max_value = 1.0
	b.step = 0.0001
	return b

func _label(size: int, col := Color.WHITE, outline := 6) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("outline_size", outline)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	return l

func _build_player_panel() -> void:
	var box := HBoxContainer.new()
	box.position = Vector2(28, 24)
	box.add_theme_constant_override("separation", 14)
	root.add_child(box)
	portrait = TextureRect.new()
	portrait.custom_minimum_size = Vector2(96, 96)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	box.add_child(portrait)
	var pframe := Panel.new()
	pframe.set_anchors_preset(Control.PRESET_FULL_RECT)
	pframe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pframe.add_theme_stylebox_override("panel", _style(Color(0, 0, 0, 0), 4, Color(1, 0.9, 0.7, 0.55)))
	portrait.add_child(pframe)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	box.add_child(v)
	name_lbl = _label(24)
	name_lbl.add_theme_font_override("font", UIKit.display(700))
	v.add_child(name_lbl)
	hp_bar = _bar(Color("#4ad07a"), 18)
	v.add_child(hp_bar)
	musou_bar = _bar(Color("#ff9a3a"), 12)
	v.add_child(musou_bar)
	art_lbl = _label(16, Color("#d8d0ff"), 4)
	v.add_child(art_lbl)
	chain_lbl = _label(16, Color("#ffd9ea"), 4)
	v.add_child(chain_lbl)
	party_box = HBoxContainer.new()
	party_box.position = Vector2(480, 30)
	party_box.add_theme_constant_override("separation", 10)
	root.add_child(party_box)

# ---------------------------------------------------------------- pause
var pause_panel: PanelContainer

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("pause") and B and not B.over and not B.cine and B.photo == "" and not B.autoplay:
		set_paused(not B.paused)
		get_viewport().set_input_as_handled()

func set_paused(on: bool) -> void:
	B.paused = on
	get_tree().paused = on
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED
	if pause_panel:
		pause_panel.queue_free()
		pause_panel = null
	if not on:
		return
	pause_panel = PanelContainer.new()
	pause_panel.add_theme_stylebox_override("panel", UIKit.box("frame", 22, 8))
	pause_panel.theme = UIKit.theme()
	pause_panel.set_anchors_preset(Control.PRESET_CENTER)
	pause_panel.position = Vector2(-360, -290)
	pause_panel.custom_minimum_size = Vector2(720, 580)
	root.add_child(pause_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	var mg := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		mg.add_theme_constant_override("margin_" + side, 28)
	pause_panel.add_child(mg)
	mg.add_child(v)
	var hd := UIKit.header("Paused", 640)
	v.add_child(hd)
	var normal: Array = B.cdef.get("moves", {}).get("normal", [])
	var lines := [
		["Left click, tapped", "Light attacks. %d in a row." % normal.size()],
		["Left click, held", "Finisher. Which one you get depends on how many lights came first."],
		["Right click", "Heavy attacks. Three in a row. Slow, hard to block, and the third lifts the crowd."],
		["Space", "Dodge"], ["Shift", "Guard"], ["E", "Art"], ["L or middle click", "Musou, when the gauge is full"],
		["W A S D and mouse", "Move and look"], ["Tab", "Lock on"], ["Esc", "Pause"],
	]
	for ln in lines:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 16)
		var k := _label(18, UIKit.GOLD_HI, 4)
		k.add_theme_font_override("font", UIKit.body("bold"))
		k.text = ln[0]
		k.custom_minimum_size = Vector2(190, 0)
		h.add_child(k)
		var d := _label(18, Color(0.92, 0.92, 0.96), 4)
		d.text = ln[1]
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(450, 0)
		h.add_child(d)
		v.add_child(h)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	v.add_child(gap)
	v.move_child(gap, v.get_child_count() - 2)
	for def in [["Resume", 0], ["Restart", 1], ["Leave", 2]]:
		var b := Button.new()
		b.text = def[0]
		b.custom_minimum_size = Vector2(210, 54)
		b.add_theme_font_size_override("font_size", 20)
		var what: int = def[1]
		b.pressed.connect(func():
			set_paused(false)
			if what == 1:
				B.won = false
				B.leave.emit(true)
			elif what == 2:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				B.leave.emit(false))
		row.add_child(b)

var chain_lbl: Label
var party_box: HBoxContainer
var _party_bars := []

## The little row of commanders fighting on your side, with their health.
func party_changed() -> void:
	if party_box == null:
		return
	for c in party_box.get_children():
		c.queue_free()
	_party_bars.clear()
	var p: Array = B.party()
	if p.size() < 2:
		return
	for i in range(1, p.size()):
		var u: Unit = p[i]
		var cd: Dictionary = GameData.characters.get(u.char_id, {})
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		party_box.add_child(v)
		var pic := Panel.new()
		pic.custom_minimum_size = Vector2(52, 52)
		pic.add_theme_stylebox_override("panel", _style(Color(0.1, 0.08, 0.14, 0.8), 4, Color(1, 1, 1, 0.25)))
		v.add_child(pic)
		var path: String = str(cd.get("face")) if cd.get("face") != null else ""
		if path != "" and ResourceLoader.exists("res://" + path):
			var tr := TextureRect.new()
			tr.texture = load("res://" + path)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			tr.set_anchors_preset(Control.PRESET_FULL_RECT)
			pic.add_child(tr)
		else:
			var ini := _label(22)
			ini.text = str(cd.get("name", "?")).substr(0, 1)
			ini.set_anchors_preset(Control.PRESET_CENTER)
			ini.position = Vector2(18, 10)
			pic.add_child(ini)
		var b := _bar(Color("#4ad07a"), 6)
		b.custom_minimum_size = Vector2(52, 6)
		v.add_child(b)
		_party_bars.append([u, b])
	var k := _label(14, Color(1, 1, 1, 0.7), 4)
	k.text = "Commanders"
	k.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	party_box.add_child(k)

func _build_right() -> void:
	minimap = Minimap.new()
	minimap.B = B
	minimap.custom_minimum_size = Vector2(250, 250)
	minimap.size = Vector2(250, 250)
	minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	minimap.position = Vector2(-278, 24)
	root.add_child(minimap)
	ko_lbl = _label(34, Color("#ffe6a0"), 8)
	ko_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	ko_lbl.position = Vector2(-278, 284)
	ko_lbl.custom_minimum_size = Vector2(250, 0)
	ko_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ko_lbl.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	root.add_child(ko_lbl)
	combo_lbl = _label(54, Color("#fff4d0"), 10)
	combo_lbl.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	combo_lbl.position = Vector2(-320, -60)
	combo_lbl.custom_minimum_size = Vector2(290, 0)
	combo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	combo_lbl.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	root.add_child(combo_lbl)
	toast_box = VBoxContainer.new()
	toast_box.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	toast_box.position = Vector2(-460, 20)
	toast_box.custom_minimum_size = Vector2(430, 0)
	toast_box.alignment = BoxContainer.ALIGNMENT_END
	root.add_child(toast_box)

func _build_center() -> void:
	obj_box = VBoxContainer.new()
	obj_box.position = Vector2(28, 150)
	obj_box.add_theme_constant_override("separation", 4)
	root.add_child(obj_box)
	banner_panel = VBoxContainer.new()
	banner_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	banner_panel.position = Vector2(-500, 150)
	banner_panel.custom_minimum_size = Vector2(1000, 0)
	banner_panel.modulate.a = 0.0
	root.add_child(banner_panel)
	banner_title = _label(64, Color("#fff0d8"), 12)
	banner_title.add_theme_font_override("font", UIKit.display(700))
	banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_panel.add_child(banner_title)
	banner_sub = _label(26, Color("#d8c8e8"), 6)
	banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_panel.add_child(banner_sub)
	hint_lbl = _label(20, Color("#e8f0ff"), 5)
	hint_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint_lbl.position = Vector2(-600, -70)
	hint_lbl.custom_minimum_size = Vector2(1200, 0)
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(hint_lbl)

func _build_bark() -> void:
	bark_panel = PanelContainer.new()
	bark_panel.add_theme_stylebox_override("panel", UIKit.box("frame", 22, 14))
	bark_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bark_panel.position = Vector2(28, -290)
	bark_panel.custom_minimum_size = Vector2(640, 120)
	bark_panel.visible = false
	root.add_child(bark_panel)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	bark_panel.add_child(h)
	bark_portrait = TextureRect.new()
	bark_portrait.custom_minimum_size = Vector2(104, 104)
	bark_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bark_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	h.add_child(bark_portrait)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	bark_name = _label(22, Color("#ffb8d8"))
	v.add_child(bark_name)
	bark_text = _label(22, Color.WHITE, 4)
	bark_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bark_text.custom_minimum_size = Vector2(480, 0)
	v.add_child(bark_text)

func _build_boss() -> void:
	boss_panel = VBoxContainer.new()
	boss_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	boss_panel.position = Vector2(-450, -150)
	boss_panel.custom_minimum_size = Vector2(900, 0)
	boss_panel.visible = false
	root.add_child(boss_panel)
	boss_name = _label(23, Color("#ffe0e0"))
	boss_name.add_theme_font_override("font", UIKit.display(700))
	boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_panel.add_child(boss_name)
	boss_bar = _bar(Color("#d83a4a"), 18)
	boss_bar.custom_minimum_size = Vector2(900, 18)
	boss_panel.add_child(boss_bar)

# ---------------------------------------------------------------- API used by the battle
func set_hero(cdef: Dictionary) -> void:
	name_lbl.text = cdef.get("name", "")
	var p: String = str(cdef.get("face")) if cdef.get("face") != null else ""
	if p != "":
		portrait.texture = load("res://" + p)

func toast(text: String, kind := "") -> void:
	var col: Color = {"good": Color("#a8ffb8"), "bad": Color("#ff9a9a"), "enemy": Color("#ffb070"), "obj": Color("#ffe6a0")}.get(kind, Color.WHITE)
	var l := _label(20, col, 5)
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(430, 0)
	toast_box.add_child(l)
	if toast_box.get_child_count() > 6:
		toast_box.get_child(0).queue_free()
	var tw := create_tween()
	tw.tween_interval(4.0)
	tw.tween_property(l, "modulate:a", 0.0, 0.6)
	tw.tween_callback(l.queue_free)

func banner(title: String, sub := "", dur := 3.0) -> void:
	banner_title.text = title
	banner_sub.text = sub
	_banner_t = dur
	banner_panel.modulate.a = 1.0

func hint(text: String) -> void:
	hint_lbl.text = text
	_hint_t = 7.0
	hint_lbl.modulate.a = 1.0

func bark(who: String, text: String, portrait_path: String, col: Color) -> void:
	_bark_queue.append([who, text, portrait_path, col])
	if not bark_panel.visible:
		_next_bark()

func _next_bark() -> void:
	if _bark_queue.is_empty():
		bark_panel.visible = false
		return
	var b = _bark_queue.pop_front()
	bark_name.text = b[0]
	bark_name.add_theme_color_override("font_color", b[3])
	bark_text.text = b[1]
	bark_portrait.texture = load("res://" + b[2]) if b[2] != "" else null
	bark_portrait.visible = b[2] != ""
	bark_panel.visible = true
	_bark_t = clampf(1.6 + b[1].length() * 0.055, 2.5, 7.0)

func combo(n: int) -> void:
	combo_lbl.text = "%d hits" % n
	combo_lbl.modulate.a = 1.0
	combo_lbl.scale = Vector2.ONE * 1.15
	_combo_t = 2.0

func refresh_objectives() -> void:
	for c in obj_box.get_children():
		c.queue_free()
	var found_current := false
	var head := _label(15, UIKit.GOLD, 4)
	head.add_theme_font_override("font", UIKit.display(700))
	head.text = "OBJECTIVES"
	obj_box.add_child(head)
	for o in B.objectives:
		if o.get("done", false) and not o.get("main", false):
			continue
		var txt: String = o.text
		if o.has("prog") and B.mission_script:
			var p: String = B.mission_script.progress(o.prog)
			if p != "":
				txt += "  (" + p + ")"
		# the first main objective still open is the one the waypoint is pointing at: give it the lit diamond
		var is_done: bool = o.get("done", false)
		var is_main: bool = o.get("main", false)
		var current: bool = is_main and not is_done and not found_current
		if current:
			found_current = true
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var icon := UIKit.image("ic_check" if is_done else ("node_on" if current else "node"), Vector2(22, 22), Color(1, 1, 1, 0.55) if is_done else Color.WHITE)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)
		var l := _label(21 if current else 18, Color("#9aa0a8") if is_done else (Color("#fff0c0") if current else (Color("#ffe6a0") if is_main else Color("#e0e0e0"))), 5)
		if current:
			l.add_theme_font_override("font", UIKit.body("bold"))
		l.text = txt + ("" if is_main or is_done else "  (optional)")
		row.add_child(l)
		obj_box.add_child(row)

var end_hint := "Enter to play again, Esc for the title screen"

func show_end(victory: bool, reason: String, stats: Dictionary) -> void:
	end_panel = PanelContainer.new()
	end_panel.add_theme_stylebox_override("panel", UIKit.box("frame_sel" if victory else "frame", 22, 34))
	end_panel.set_anchors_preset(Control.PRESET_CENTER)
	end_panel.position = Vector2(-330, -200)
	end_panel.custom_minimum_size = Vector2(660, 400)
	root.add_child(end_panel)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 10)
	end_panel.add_child(v)
	var t := _label(56, Color("#ffe6a0") if victory else Color("#ff9a9a"), 10)
	t.text = "Victory" if victory else "Defeat"
	t.add_theme_font_override("font", UIKit.logo())
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var orn := UIKit.divider(560)
	orn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(orn)
	var r := _label(22)
	r.text = reason
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(r)
	for line in ["KOs: %d" % stats.kos, "Best combo: %d" % stats.max_combo, "Officers beaten: %d" % stats.officers,
			"Bases taken: %d" % stats.bases, "Time: %d:%02d" % [int(stats.time) / 60, int(stats.time) % 60],
			"Shards: %d%s" % [int(stats.shards), "" if victory else " (half kept)"]]:
		var l := _label(22, Color("#e0e0e8"), 4)
		l.text = line
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	for rid in stats.get("relics", []):
		var rl := _label(22, Color("#ffd38a"), 4)
		rl.text = "Relic found: " + str(Progress.relic(rid).get("name", rid))
		rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(rl)
	var hintl := _label(18, Color("#a8a8c0"), 4)
	hintl.text = end_hint
	hintl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hintl)

## The waypoint: a gold diamond over wherever the current objective is, with the distance under it. When the
## place is off screen it slides to the edge and an arrow points the way. A pillar of light marks the spot in
## the world itself, so it can be seen over hills.
var _way: Control
var _way_arrow: Polygon2D
var _way_dist: Label
var _way_t := 0.0
var _way_tgt = null
var _beam: MeshInstance3D
var _beam_ring: MeshInstance3D

func _build_waypoint() -> void:
	_way = Control.new()
	_way.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_way.visible = false
	root.add_child(_way)
	var d := UIKit.image("node_on", Vector2(46, 46))
	d.position = Vector2(-23, -23)
	_way.add_child(d)
	_way_arrow = Polygon2D.new()
	_way_arrow.polygon = PackedVector2Array([Vector2(34, 0), Vector2(22, -9), Vector2(22, 9)])
	_way_arrow.color = UIKit.GOLD_HI
	_way.add_child(_way_arrow)
	_way_dist = _label(17, UIKit.GOLD_HI, 5)
	_way_dist.add_theme_font_override("font", UIKit.body("bold"))
	_way_dist.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_way_dist.custom_minimum_size = Vector2(120, 0)
	_way_dist.position = Vector2(-60, 24)
	_way.add_child(_way_dist)
	# the pillar of light
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(1.0, 0.86, 0.45, 0.22)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = false
	_beam = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.25
	cm.bottom_radius = 0.55
	cm.height = 46.0
	cm.radial_segments = 10
	cm.rings = 1
	_beam.mesh = cm
	_beam.material_override = mat
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.visible = false
	B.add_child(_beam)
	_beam_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 2.2
	tm.outer_radius = 2.6
	_beam_ring.mesh = tm
	var rm: StandardMaterial3D = mat.duplicate()
	rm.albedo_color = Color(1.0, 0.86, 0.45, 0.6)
	_beam_ring.material_override = rm
	_beam_ring.scale.y = 0.12
	_beam_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam_ring.visible = false
	B.add_child(_beam_ring)

func _tick_waypoint(dt: float) -> void:
	if _way == null:
		_build_waypoint()
	_way_t -= dt
	if _way_t <= 0.0:
		_way_t = 0.2
		_way_tgt = B.objective_target() if not B.over else null
	var p: Unit = B.player
	if _way_tgt == null or p == null or B.photo != "":
		_way.visible = false
		_beam.visible = false
		_beam_ring.visible = false
		return
	var tgt: Vector2 = _way_tgt
	var dist := p.pos.distance_to(tgt)
	var gy: float = B.world.height_at(tgt.x, tgt.y)
	var close := dist < 9.0
	_beam.visible = not close
	_beam_ring.visible = not close
	_beam.global_position = Vector3(tgt.x, gy + 23.0, tgt.y)
	_beam_ring.global_position = Vector3(tgt.x, gy + 0.3, tgt.y)
	var pulse := 1.0 + 0.12 * sin(Time.get_ticks_msec() * 0.005)
	_beam_ring.scale = Vector3(pulse, 0.12, pulse)
	_way.visible = not close
	if close:
		return
	var cam: Camera3D = B.cam
	var world := Vector3(tgt.x, gy + 3.0, tgt.y)
	var vp := root.get_viewport_rect().size
	var sp: Vector2 = get_viewport().get_stretch_transform().affine_inverse() * cam.unproject_position(world)
	var behind := cam.is_position_behind(world)
	var centre := vp * 0.5
	var margin := Vector2(90, 110)
	var inside := not behind and sp.x > margin.x and sp.x < vp.x - margin.x and sp.y > margin.y and sp.y < vp.y - margin.y
	if inside:
		_way.position = sp
		_way_arrow.visible = false
	else:
		var dir := sp - centre
		if behind:
			dir = -dir
		if dir.length() < 1.0:
			dir = Vector2(0, 1)
		dir = dir.normalized()
		# slide out to the edge of the screen along that direction
		var half := centre - margin
		var k := minf(half.x / maxf(0.001, absf(dir.x)), half.y / maxf(0.001, absf(dir.y)))
		_way.position = centre + dir * k
		_way_arrow.visible = true
		_way_arrow.rotation = dir.angle()
	_way_dist.text = "%d m" % int(dist)

## Mission gauges (engine pressure, a bell being rung) sit in a column under the boss bar.
var _gauge_box: VBoxContainer
var _gauge_rows := {}
var _gauge_sp

func set_gauges(sp) -> void:
	_gauge_sp = sp
	if _gauge_box == null:
		_gauge_box = VBoxContainer.new()
		_gauge_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_gauge_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_gauge_box.position = Vector2(0, 128)
		_gauge_box.add_theme_constant_override("separation", 6)
		add_child(_gauge_box)
	for c in _gauge_box.get_children():
		c.queue_free()
	_gauge_rows.clear()
	for id in sp.order:
		var g: Dictionary = sp.gauges[id]
		var row := VBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		var l := _label(18, Color("#ffe6a0"), 5)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(l)
		var bar := _bar(Color(g.color), 12)
		bar.custom_minimum_size = Vector2(420, 12)
		bar.max_value = 1.0
		row.add_child(bar)
		_gauge_box.add_child(row)
		_gauge_rows[id] = [l, bar]

func _tick_gauges() -> void:
	if _gauge_sp == null:
		return
	for id in _gauge_rows:
		if not _gauge_sp.gauges.has(id):
			continue
		var g: Dictionary = _gauge_sp.gauges[id]
		var f: float = g.value / g.max
		_gauge_rows[id][1].value = f
		var txt: String = g.label
		if g.show == "time" and g.rate != 0.0:
			txt += "  %ds" % ceili((g.max - g.value) / absf(g.rate) if g.rate > 0.0 else g.value / absf(g.rate))
		else:
			txt += "  %d%%" % roundi(f * 100.0)
		if g.zone.size() >= 3 and not g.done:
			txt += "   (in the ring)" if g.in_zone else "   (stand in the ring)"
		var l: Label = _gauge_rows[id][0]
		l.text = txt
		var hot: bool = g.rate > 0.0 and g.zone.size() < 3 and f > 0.75
		l.add_theme_color_override("font_color", Color("#ff6a5a") if hot and fmod(Time.get_ticks_msec() * 0.004, 1.0) < 0.5 else Color("#ffe6a0"))

func _process(dt: float) -> void:
	if B == null or B.player == null:
		return
	_tick_gauges()
	_tick_waypoint(dt)
	var p: Unit = B.player
	hp_bar.value = p.hp_pct()
	var hp_fill: StyleBoxFlat = hp_bar.get_theme_stylebox("fill")
	hp_fill.bg_color = Color("#4ad07a") if p.hp_pct() > 0.3 else Color("#e8503a")
	musou_bar.value = p.musou / p.musou_max
	var mf: StyleBoxFlat = musou_bar.get_theme_stylebox("fill")
	mf.bg_color = Color("#ffd04a").lerp(Color.WHITE, 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012)) if p.musou >= p.musou_max else Color("#ff9a3a")
	art_lbl.text = "Art ready (E)" if p.art <= 0.0 else "Art in %ds" % ceili(p.art)
	ko_lbl.text = "%d KOs   %d shards" % [B.stats.kos, int(B.stats.shards)]
	var ch: int = p.data.get("chain", 0)
	var hc: int = p.data.get("hchain", 0)
	if p.combo_t > 0.0 and ch > 0:
		chain_lbl.text = "Light %d of %d. Hold for the finisher." % [ch, B.cdef.get("moves", {}).get("normal", []).size()]
	elif p.combo_t > 0.0 and hc > 0:
		chain_lbl.text = "Heavy %d of 3" % hc
	else:
		chain_lbl.text = ""
	var stale := false
	for pb in _party_bars:
		if not is_instance_valid(pb[0]) or pb[0].dead or pb[0] == p:
			stale = true
		else:
			pb[1].value = pb[0].hp_pct()
	if stale:
		party_changed()
	if _combo_t > 0.0:
		_combo_t -= dt
		combo_lbl.scale = combo_lbl.scale.lerp(Vector2.ONE, dt * 10.0)
		if _combo_t < 0.5:
			combo_lbl.modulate.a = _combo_t / 0.5
	if _banner_t > 0.0:
		_banner_t -= dt
		if _banner_t < 0.6:
			banner_panel.modulate.a = _banner_t / 0.6
	if _hint_t > 0.0:
		_hint_t -= dt
		if _hint_t < 1.0:
			hint_lbl.modulate.a = _hint_t
	if bark_panel.visible:
		_bark_t -= dt
		if _bark_t <= 0.0:
			_next_bark()
	var boss: Unit = B.active_boss
	boss_panel.visible = boss != null and not boss.dead
	if boss_panel.visible:
		boss_name.text = boss.unit_name + ", " + boss.title
		boss_bar.value = boss.hp_pct()
	minimap.queue_redraw()


class Minimap extends Control:
	var B
	const RANGE := 70.0

	func _draw() -> void:
		var s := size
		var c := s * 0.5
		draw_circle(c, s.x * 0.5, Color(0.03, 0.03, 0.06, 0.72))
		var p: Unit = B.player
		var yaw: float = B.cam_yaw
		var k := (s.x * 0.5) / RANGE
		# camera forward points up on the map
		var fw := Vector2(sin(yaw), cos(yaw))
		var rg := Vector2(-cos(yaw), sin(yaw))
		var to_map := func(w: Vector2) -> Vector2:
			var d := w - p.pos
			return c + Vector2(d.dot(rg), -d.dot(fw)) * k
		for w in B.world.walls:
			if w.get("gate", false) and w.get("open", false):
				continue
			var a: Vector2 = to_map.call(Vector2(w.x, w.z))
			if a.distance_to(c) < s.x * 0.5:
				draw_circle(a, maxf(2.0, maxf(w.w, w.d) * k * 0.25), Color(0.6, 0.58, 0.62, 0.8))
		for b in B.world.bases:
			var a2: Vector2 = to_map.call(Vector2(b.x, b.z))
			if a2.distance_to(c) < s.x * 0.5 - 6:
				var col: Color = B.world.owner_color(b.owner)
				draw_rect(Rect2(a2 - Vector2(7, 7), Vector2(14, 14)), col)
				draw_rect(Rect2(a2 - Vector2(7, 7), Vector2(14, 14)), Color.BLACK, false, 1.5)
		for u in B.units:
			if u.dead or u == p:
				continue
			var a3: Vector2 = to_map.call(u.pos)
			if a3.distance_to(c) > s.x * 0.5 - 3:
				continue
			var col2 := Color("#5aa8ff") if u.faction == "compact" else Color("#ff5a5a")
			if u.kind == "civ":
				col2 = Color("#a8ffb0")
			var r2 := 2.0
			if u.kind in ["officer", "hero"]:
				r2 = 4.5
			elif u.kind == "boss":
				r2 = 7.0
			draw_circle(a3, r2, col2)
		var tgt = B.objective_target()
		if tgt != null:
			var a4: Vector2 = to_map.call(tgt)
			var edge := c + (a4 - c).limit_length(s.x * 0.5 - 8)
			draw_circle(edge, 6.0, Color("#ffe04a"))
			draw_arc(edge, 9.0, 0, TAU, 20, Color.BLACK, 1.5)
		# player arrow
		var g := Vector2(sin(p.face), cos(p.face))
		var dir := Vector2(g.dot(rg), -g.dot(fw))
		var pts := PackedVector2Array([c + dir * 10.0, c + dir.rotated(2.5) * 7.0, c + dir.rotated(-2.5) * 7.0])
		draw_colored_polygon(pts, Color.WHITE)
		draw_arc(c, s.x * 0.5 - 1, 0, TAU, 64, Color(1, 1, 1, 0.35), 2.0)
