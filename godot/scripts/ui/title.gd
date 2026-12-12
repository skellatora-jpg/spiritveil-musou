class_name TitleScreen
extends CanvasLayer
## Title, hero select and settings. Emits start(mission_id, hero_id) when the player is ready.

signal start(mission_id: String, hero_id: String)

const ROSTER := ["kaede", "rovan", "gwynir", "rhyza", "elias", "brom"]

var root: Control
var pages := {}
var mode := "story"
var picked := "kaede"
var _detail_name: Label
var _detail_title: Label
var _detail_bio: Label
var _detail_art: TextureRect
var _cards := {}
var _start_btn: Button
var mission_id := "m1"
var _campaign_grid: VBoxContainer

static func cleared() -> Array:
	return Progress.cleared()

static func mark_cleared(id: String) -> void:
	Progress.mark_cleared(id)

static func unlocked(id: String) -> bool:
	if id == "m1" or GameData.settings.get("unlock_all", false):
		return true
	var num := int(GameData.mission(id).get("num", 0))
	for cid in cleared():
		var c: Dictionary = GameData.mission(cid)
		if id in c.get("unlocks", []) or int(c.get("num", -1)) == num - 1:
			return true
	return false

func _ready() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	# two layers that take turns, so the paintings drift and dissolve along with the main theme
	for i in 2:
		var bg := TextureRect.new()
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.modulate.a = 1.0 if i == 0 else 0.0
		root.add_child(bg)
		_bgs.append(bg)
	_bgs[0].texture = load("res://assets/art/" + SLIDES[0] + ".jpg")
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.03, 0.02, 0.06, 0.62)
	root.add_child(shade)
	pages["title"] = _title_page()
	pages["select"] = _select_page()
	pages["settings"] = _settings_page()
	pages["campaign"] = _campaign_page()
	pages["camp"] = _camp_page()
	pages["run"] = _run_page()
	pages["music"] = _music_page()
	_show("title")
	_now = _label("", 18, Color(1, 0.9, 0.95, 0.9))
	_now.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_now.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_now.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_now.custom_minimum_size = Vector2(300, 0)
	_now.position = Vector2(-340, -50)
	root.add_child(_now)
	Music.track_changed.connect(func(t): _now.text = "Now playing: " + t)
	Music.duck(0.0)
	Music.set_theme("common")
	Music.set_state("menu")
	if Music.title_of(Music.track_for("menu")) != "":
		_now.text = "Now playing: " + Music.title_of(Music.track_for("menu"))
	_load_settings()

const SLIDES := ["cover_vol1", "kaede", "rovan", "gwynir", "rhyza", "cover_vol2", "brom", "orphion", "nymra", "cover_vol3", "aureon", "map_nareth"]
var _bgs: Array[TextureRect] = []
var _slide := 0
var _slide_t := 0.0
var _now: Label

func _slideshow(dt: float) -> void:
	_slide_t += dt
	var front := _bgs[_slide % 2]
	# a slow push in on whichever painting is up
	front.pivot_offset = front.size * 0.5
	front.scale = Vector2.ONE * (1.03 + 0.05 * clampf(_slide_t / 14.0, 0.0, 1.0))
	if _slide_t >= 14.0:
		_slide_t = 0.0
		_slide += 1
		var nxt := _bgs[_slide % 2]
		nxt.texture = load("res://assets/art/" + SLIDES[_slide % SLIDES.size()] + ".jpg")
		nxt.scale = Vector2.ONE * 1.03
		root.move_child(nxt, 1)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(nxt, "modulate:a", 1.0, 2.5)
		tw.tween_property(front, "modulate:a", 0.0, 2.5)

# ---------------------------------------------------------------- music room
func _music_page() -> Control:
	var page := Control.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(page)
	var head := _label("Music Room", 46, Color("#fff0f6"))
	head.position = Vector2(110, 50)
	page.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(110, 120)
	scroll.size = Vector2(1100, 820)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	scroll.add_child(box)
	var order: Array = []
	if FileAccess.file_exists("res://data/soundtrack.json"):
		order = JSON.parse_string(FileAccess.get_file_as_string("res://data/soundtrack.json")).get("ORDER", [])
	var n := 0
	for f in order:
		if not ResourceLoader.exists("res://assets/music/%s.mp3" % f):
			continue
		n += 1
		var info: Dictionary = Music.tracks.get(f, {})
		var b := Button.new()
		b.text = "%02d   %s      %s" % [n, info.get("title", f), info.get("where", "")]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(1060, 46)
		b.add_theme_font_size_override("font_size", 20)
		var file: String = f
		b.pressed.connect(func(): Music.play_file(file))
		box.add_child(b)
	if n == 0:
		box.add_child(_label("No music has been added to this build yet.", 22, Color(1, 1, 1, 0.7)))
	var back := _button("Back", func():
		Music.state = ""
		Music.set_state("menu")
		_show("title"))
	back.custom_minimum_size = Vector2(200, 54)
	back.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	back.position = Vector2(110, -90)
	page.add_child(back)
	return page

func _label(text: String, size: int, col := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("outline_size", maxi(4, size / 6))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	return l

func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(420, 58)
	b.add_theme_font_size_override("font_size", 26)
	var n := StyleBoxFlat.new()
	n.bg_color = Color(0.08, 0.06, 0.12, 0.75)
	n.border_color = Color(1, 0.85, 0.9, 0.25)
	n.set_border_width_all(1)
	n.set_corner_radius_all(6)
	var h: StyleBoxFlat = n.duplicate()
	h.bg_color = Color(0.45, 0.18, 0.32, 0.9)
	h.border_color = Color(1, 0.75, 0.85, 0.8)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("focus", h)
	b.add_theme_stylebox_override("pressed", h)
	b.pressed.connect(cb)
	return b

func _show(page: String) -> void:
	for k in pages:
		if pages[k] is CanvasItem:
			pages[k].visible = k == page or (k == "foot" and page == "title")
	var first = pages[page].find_children("*", "Button", true, false)
	if first.size() > 0:
		(first[0] as Button).grab_focus.call_deferred()

# ---------------------------------------------------------------- title
func _title_page() -> Control:
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	v.position = Vector2(110, -330)
	v.add_theme_constant_override("separation", 14)
	root.add_child(v)
	v.add_child(_label("Spiritveil", 96, Color("#fff0f6")))
	v.add_child(_label("Musou of the Open Sky", 34, Color("#ffc8dc")))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 40)
	v.add_child(gap)
	v.add_child(_button("Campaign", func():
		mode = "story"
		_open_campaign()))
	v.add_child(_button("Free Battle", func():
		mode = "free"
		_open_campaign()))
	v.add_child(_button("Veilstorm Run", func(): open_run()))
	v.add_child(_button("Camp", func(): _open_camp()))
	v.add_child(_button("Music Room", func(): _show("music")))
	v.add_child(_button("Settings", func(): _show("settings")))
	v.add_child(_button("Quit", func(): get_tree().quit()))
	var foot := _label("Based on the Spiritveil novels by Stephen M Marsh", 18, Color(1, 1, 1, 0.6))
	foot.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	foot.position = Vector2(110, -60)
	root.add_child(foot)
	pages["foot"] = foot
	return v

# ---------------------------------------------------------------- campaign
func _campaign_page() -> Control:
	var page := Control.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(page)
	var head := _label("Campaign", 46, Color("#fff0f6"))
	head.position = Vector2(110, 50)
	page.add_child(head)
	page.set_meta("head", head)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(110, 130)
	scroll.size = Vector2(1700, 820)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	_campaign_grid = VBoxContainer.new()
	_campaign_grid.add_theme_constant_override("separation", 14)
	scroll.add_child(_campaign_grid)
	var back := _button("Back", func(): _show("title"))
	back.custom_minimum_size = Vector2(200, 54)
	back.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	back.position = Vector2(110, -90)
	page.add_child(back)
	return page

func _open_campaign() -> void:
	var head: Label = pages.campaign.get_meta("head")
	head.text = "Campaign" if mode == "story" else "Free Battle: pick a battlefield"
	for c in _campaign_grid.get_children():
		c.queue_free()
	var done := cleared()
	var grid: GridContainer = null
	var cur_vol := -1
	for m in GameData.missions:
		var id: String = m.id
		if int(m.get("vol", 1)) != cur_vol:
			cur_vol = int(m.get("vol", 1))
			var names := ["I", "II", "III", "IV"]
			var vt := "Volume %s" % names[clampi(cur_vol - 1, 0, 3)]
			if cur_vol - 1 < GameData.volumes.size():
				vt += ": " + str(GameData.volumes[cur_vol - 1])
			var vh := _label(vt, 30, Color("#ffc0dc"))
			_campaign_grid.add_child(vh)
			grid = GridContainer.new()
			grid.columns = 4
			grid.add_theme_constant_override("h_separation", 16)
			grid.add_theme_constant_override("v_separation", 16)
			_campaign_grid.add_child(grid)
		var open := unlocked(id) if mode == "story" else (unlocked(id) or id in done)
		var b := Button.new()
		b.custom_minimum_size = Vector2(400, 190)
		b.disabled = not open
		b.clip_text = true
		var n := StyleBoxFlat.new()
		n.bg_color = Color(0.06, 0.05, 0.1, 0.82)
		n.border_color = Color(1, 1, 1, 0.15)
		n.set_border_width_all(2)
		n.set_corner_radius_all(8)
		var h: StyleBoxFlat = n.duplicate()
		h.border_color = Color("#ff8ac4")
		h.set_border_width_all(3)
		b.add_theme_stylebox_override("normal", n)
		b.add_theme_stylebox_override("disabled", n)
		b.add_theme_stylebox_override("hover", h)
		b.add_theme_stylebox_override("focus", h)
		b.add_theme_stylebox_override("pressed", h)
		var v := VBoxContainer.new()
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.offset_left = 14
		v.offset_top = 10
		v.offset_right = -14
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)
		var num := _label("%d. %s%s" % [int(m.num), m.title, "  (cleared)" if id in done else ""], 22, Color.WHITE if open else Color(1, 1, 1, 0.35))
		num.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(num)
		var ch := _label(str(m.get("chapter", "")), 15, Color(1, 0.8, 0.9, 0.8 if open else 0.3))
		ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(ch)
		var d := _label(str(m.get("desc", "")) if open else "Locked. Clear the mission before this one.", 16, Color(0.9, 0.9, 0.95, 0.9 if open else 0.35))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(370, 0)
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(d)
		b.pressed.connect(func():
			mission_id = id
			_open_select())
		grid.add_child(b)
	_show("campaign")

# ---------------------------------------------------------------- hero select (carousel)
var _wheel := 0.0          # where the wheel is drawn, eases toward _wheel_to
var _wheel_to := 0
var _wheel_cards := []
var _wheel_box: Control
var _locked := ""
var _detail_stats: Label

func _select_page() -> Control:
	var page := Control.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(page)
	var head := _label("Pick your fighter", 46, Color("#fff0f6"))
	head.position = Vector2(110, 50)
	page.add_child(head)
	page.set_meta("head", head)
	_wheel_box = Control.new()
	_wheel_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wheel_box.mouse_filter = Control.MOUSE_FILTER_PASS
	page.add_child(_wheel_box)
	for i in ROSTER.size():
		var id: String = ROSTER[i]
		var c: Dictionary = GameData.characters.get(id, {})
		var card := Button.new()
		card.custom_minimum_size = Vector2(300, 400)
		card.size = Vector2(300, 400)
		card.pivot_offset = Vector2(150, 200)
		card.focus_mode = Control.FOCUS_NONE
		var n := StyleBoxFlat.new()
		n.bg_color = Color(0.06, 0.05, 0.1, 0.9)
		n.border_color = GameData.color(c.get("color", "#ff8ac4"), Color("#ff8ac4"))
		n.set_border_width_all(3)
		n.set_corner_radius_all(10)
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			card.add_theme_stylebox_override(st, n)
		var v := VBoxContainer.new()
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.offset_left = 10
		v.offset_right = -10
		v.offset_top = 10
		v.offset_bottom = -10
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(v)
		var art := _portrait(c, Vector2(280, 300))
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(art)
		var nm := _label(c.get("name", id), 24)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(nm)
		var lv := _label("", 16, Color(1, 0.85, 0.6))
		lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(lv)
		card.set_meta("lv", lv)
		card.pressed.connect(func():
			if _wheel_index(i) == 0:
				_go()
			else:
				_spin_to(i))
		_wheel_box.add_child(card)
		_wheel_cards.append(card)
	for d in [-1, 1]:
		var arrow := _button("<" if d < 0 else ">", func(): _spin(d))
		arrow.custom_minimum_size = Vector2(70, 90)
		arrow.focus_mode = Control.FOCUS_NONE
		arrow.add_theme_font_size_override("font_size", 40)
		arrow.set_anchors_preset(Control.PRESET_CENTER)
		arrow.position = Vector2(-560 if d < 0 else 490, -300)
		page.add_child(arrow)
	# detail panel under the wheel
	var dpanel := VBoxContainer.new()
	dpanel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dpanel.position = Vector2(-560, -390)
	dpanel.custom_minimum_size = Vector2(1120, 0)
	dpanel.add_theme_constant_override("separation", 6)
	page.add_child(dpanel)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 20)
	dpanel.add_child(top)
	_detail_name = _label("", 40)
	top.add_child(_detail_name)
	_detail_title = _label("", 22, Color("#ffc8dc"))
	_detail_title.size_flags_vertical = Control.SIZE_SHRINK_END
	top.add_child(_detail_title)
	_detail_bio = _label("", 20, Color(0.92, 0.92, 0.96))
	_detail_bio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_bio.custom_minimum_size = Vector2(1120, 0)
	dpanel.add_child(_detail_bio)
	_detail_stats = _label("", 18, Color(1, 0.85, 0.6))
	dpanel.add_child(_detail_stats)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	dpanel.add_child(row)
	_start_btn = _button("Into battle", func(): _go())
	_start_btn.custom_minimum_size = Vector2(290, 58)
	row.add_child(_start_btn)
	var back := _button("Back", func(): _back_from_select())
	back.custom_minimum_size = Vector2(160, 58)
	row.add_child(back)
	var tip := _label("Left and right to turn the wheel", 16, Color(1, 1, 1, 0.55))
	tip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(tip)
	_detail_art = TextureRect.new()   # kept for older callers, not shown
	return page

func _back_from_select() -> void:
	if mode == "run":
		_show("title")
	else:
		_open_campaign()

## Signed distance from the front of the wheel, wrapped so the wheel goes round forever.
func _wheel_index(i: int) -> int:
	var n := ROSTER.size()
	return posmod(i - _wheel_to + n / 2, n) - n / 2

func _spin(d: int) -> void:
	if _locked != "":
		return
	_wheel_to = posmod(_wheel_to + d, ROSTER.size())
	_pick(ROSTER[_wheel_to])

func _spin_to(i: int) -> void:
	if _locked != "":
		return
	_wheel_to = i
	_pick(ROSTER[i])

func _process(dt: float) -> void:
	if not _bgs.is_empty():
		_slideshow(dt)
	if pages.is_empty() or not pages.select.visible:
		return
	var n := ROSTER.size()
	# ease the drawn angle toward the target, taking the short way round
	var diff := fposmod(float(_wheel_to) - _wheel + n * 0.5, float(n)) - n * 0.5
	_wheel = fposmod(_wheel + diff * minf(1.0, dt * 9.0), float(n))
	var vp := root.get_viewport_rect().size
	var cx := vp.x * 0.5
	var cy := vp.y * 0.36
	var order := []
	for i in n:
		var rel := fposmod(float(i) - _wheel + n * 0.5, float(n)) - n * 0.5
		var a := rel / n * TAU
		var card: Button = _wheel_cards[i]
		var depth := (cos(a) + 1.0) * 0.5          # 1 at the front, 0 at the back
		var sc := lerpf(0.42, 1.0, pow(depth, 1.4))
		card.scale = Vector2(sc, sc)
		card.position = Vector2(cx + sin(a) * 520.0 - 150.0, cy + (1.0 - depth) * -40.0 - 200.0)
		var locked_out = _locked != "" and ROSTER[i] != _locked
		var shade := lerpf(0.35, 1.0, depth) * (0.35 if locked_out else 1.0)
		card.modulate = Color(shade, shade, shade, lerpf(0.5, 1.0, depth))
		order.append([depth, card])
	order.sort_custom(func(x, y): return x[0] < y[0])
	for k in order.size():
		_wheel_box.move_child(order[k][1], k)

func _unhandled_input(e: InputEvent) -> void:
	if pages.is_empty() or not pages.select.visible:
		return
	if e.is_action_pressed("ui_left") or e.is_action_pressed("move_left") or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP):
		_spin(-1)
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("ui_right") or e.is_action_pressed("move_right") or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN):
		_spin(1)
		get_viewport().set_input_as_handled()

func _portrait(c: Dictionary, size: Vector2) -> Control:
	var p: String = str(c.get("portrait", "")) if c.get("portrait") != null else ""
	if p != "" and ResourceLoader.exists("res://" + p):
		var t := TextureRect.new()
		t.texture = load("res://" + p)
		t.custom_minimum_size = size
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		return t
	# no painted portrait yet: a coloured plate with initials
	var pc := PanelContainer.new()
	pc.custom_minimum_size = size
	var sb := StyleBoxFlat.new()
	sb.bg_color = GameData.color(c.get("color", "#8a8aa0"), Color("#8a8aa0")).darkened(0.55)
	sb.set_corner_radius_all(6)
	pc.add_theme_stylebox_override("panel", sb)
	var words: PackedStringArray = str(c.get("name", "?")).split(" ")
	var ini := ""
	for w in words:
		if w.length() > 0:
			ini += w[0]
	var l := _label(ini, int(size.y * 0.3), Color(1, 1, 1, 0.8))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pc.add_child(l)
	return pc

func _open_select() -> void:
	var head: Label = pages.select.get_meta("head")
	_locked = ""
	if mode == "run":
		head.text = "Veilstorm Run: who's going in?"
	else:
		var m: Dictionary = GameData.mission(mission_id)
		var req: Array = m.get("party", {}).get("required", [])
		if mode == "story" and req.size() > 0 and req[0] in ROSTER:
			_locked = req[0]
			head.text = "%s leads this one" % GameData.characters.get(req[0], {}).get("name", "")
		else:
			head.text = "Pick your fighter"
	for i in ROSTER.size():
		(_wheel_cards[i].get_meta("lv") as Label).text = "Level %d" % Progress.level(ROSTER[i])
	var target := _locked if _locked != "" else picked
	_wheel_to = ROSTER.find(target)
	_wheel = float(_wheel_to)
	_pick(target)
	_show("select")
	_start_btn.grab_focus.call_deferred()

func _pick(id: String) -> void:
	if _locked != "" and id != _locked:
		return
	picked = id
	var c: Dictionary = GameData.characters.get(id, {})
	_detail_name.text = c.get("name", id)
	_detail_title.text = c.get("title", "")
	var musou: String = Specials.MUSOU.get(c.get("musou", ""), {}).get("name", "")
	var art_name: String = Specials.ARTS.get(c.get("art", ""), {}).get("name", "")
	_detail_bio.text = c.get("bio", "")
	var bits := ["Level %d" % Progress.level(id)]
	if musou != "":
		bits.append("Musou: " + musou)
	if art_name != "":
		bits.append("Veil Art: " + art_name)
	_detail_stats.text = "   ".join(bits)

func _go() -> void:
	if mode == "run":
		var r := Progress.new_run(picked)
		mission_id = r.stages[0]
	start.emit(mission_id, picked)

# ---------------------------------------------------------------- camp: levels and relics
var _camp_box: VBoxContainer

func _camp_page() -> Control:
	var page := Control.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(page)
	var head := _label("Camp", 46, Color("#fff0f6"))
	head.position = Vector2(110, 50)
	page.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(110, 120)
	scroll.size = Vector2(1700, 820)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	_camp_box = VBoxContainer.new()
	_camp_box.add_theme_constant_override("separation", 12)
	scroll.add_child(_camp_box)
	var back := _button("Back", func(): _show("title"))
	back.custom_minimum_size = Vector2(200, 54)
	back.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	back.position = Vector2(110, -90)
	page.add_child(back)
	return page

func _open_camp() -> void:
	for c in _camp_box.get_children():
		c.queue_free()
	_camp_box.add_child(_label("Veil shards: %d" % Progress.shards(), 30, Color("#a8e0ff")))
	_camp_box.add_child(_label("Train your people. Each level adds health, attack and defence.", 18, Color(1, 1, 1, 0.7)))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 30)
	grid.add_theme_constant_override("v_separation", 8)
	_camp_box.add_child(grid)
	for id in ROSTER:
		var c: Dictionary = GameData.characters.get(id, {})
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		var l := _label("%s  Lv %d" % [c.get("name", id), Progress.level(id)], 22)
		l.custom_minimum_size = Vector2(300, 0)
		h.add_child(l)
		var maxed := Progress.level(id) >= Progress.MAX_LEVEL
		var b := _button("Maxed" if maxed else "Train (%d)" % Progress.level_cost(id), func():
			if Progress.level_up(id):
				_open_camp())
		b.custom_minimum_size = Vector2(180, 44)
		b.add_theme_font_size_override("font_size", 20)
		b.disabled = maxed or Progress.shards() < Progress.level_cost(id)
		h.add_child(b)
		grid.add_child(h)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 16)
	_camp_box.add_child(gap)
	_camp_box.add_child(_label("Relics (%d of %d found, wear up to %d)" % [Progress.owned().size(), Progress.relics().size(), Progress.MAX_EQUIP], 30, Color("#ffd38a")))
	var rg := GridContainer.new()
	rg.columns = 4
	rg.add_theme_constant_override("h_separation", 14)
	rg.add_theme_constant_override("v_separation", 14)
	_camp_box.add_child(rg)
	for r in Progress.relics():
		var have: bool = r.id in Progress.owned()
		var worn: bool = r.id in Progress.equipped()
		var b := Button.new()
		b.custom_minimum_size = Vector2(400, 120)
		b.disabled = not have
		var n := StyleBoxFlat.new()
		n.bg_color = Color(0.2, 0.14, 0.05, 0.9) if worn else Color(0.06, 0.05, 0.1, 0.82)
		n.border_color = Color("#ffd38a") if worn else Color(1, 1, 1, 0.15)
		n.set_border_width_all(3 if worn else 2)
		n.set_corner_radius_all(8)
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			b.add_theme_stylebox_override(st, n)
		var v := VBoxContainer.new()
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.offset_left = 12
		v.offset_top = 8
		v.offset_right = -12
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)
		var nm := _label((r.name + ("  (worn)" if worn else "")) if have else "???", 20, Color("#ffe6b0") if have else Color(1, 1, 1, 0.3))
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(nm)
		var d := _label(r.desc if have else "Not found yet. Bosses drop most of them.", 15, Color(0.9, 0.9, 0.95, 0.9 if have else 0.35))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(370, 0)
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(d)
		b.pressed.connect(func():
			Progress.toggle_equip(r.id)
			_open_camp())
		rg.add_child(b)
	_show("camp")

# ---------------------------------------------------------------- Veilstorm run
var _run_box: VBoxContainer

func _run_page() -> Control:
	_run_box = VBoxContainer.new()
	_run_box.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_run_box.position = Vector2(110, -330)
	_run_box.add_theme_constant_override("separation", 14)
	root.add_child(_run_box)
	return _run_box

func open_run() -> void:
	mode = "run"
	for c in _run_box.get_children():
		c.queue_free()
	var r := Progress.run()
	_run_box.add_child(_label("Veilstorm Run", 64, Color("#fff0f6")))
	var info := _label("", 22, Color(0.92, 0.92, 0.96))
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size = Vector2(900, 0)
	_run_box.add_child(info)
	if r.is_empty():
		var last: Dictionary = Progress.get_v("last_run", {})
		info.text = "%d battles back to back on battlefields you've already fought on. Every win lets you pick a boon that lasts for the rest of the run. Enemies get tougher each stage. Lose once and the run is over, but you keep your shards." % Progress.RUN_STAGES
		if not last.is_empty():
			info.text += "\n\nLast run: %s, reached stage %d of %d." % [last.get("result", ""), int(last.get("stage", 0)), Progress.RUN_STAGES]
		_run_box.add_child(_button("Start a run", func(): _open_select()))
	else:
		var hero: String = r.hero
		var bl := []
		for b in r.boons:
			bl.append(Progress.relic(b).get("name", b))
		info.text = "%s, stage %d of %d.\nBoons so far: %s" % [GameData.characters.get(hero, {}).get("name", hero), int(r.stage) + 1, Progress.RUN_STAGES, ", ".join(bl) if bl.size() > 0 else "none yet"]
		var offer: Array = r.get("offer", [])
		if offer.size() > 0:
			_run_box.add_child(_label("Pick a boon", 30, Color("#ffd38a")))
			for bid in offer:
				var b := Progress.relic(bid)
				var btn := _button("%s: %s" % [b.get("name", bid), b.get("desc", "")], func():
					r.boons.append(bid)
					r.offer = []
					Progress.set_run(r)
					_next_stage(r))
				btn.custom_minimum_size = Vector2(900, 58)
				btn.add_theme_font_size_override("font_size", 22)
				_run_box.add_child(btn)
		else:
			_run_box.add_child(_button("Next battle", func(): _next_stage(r)))
		_run_box.add_child(_button("Give up the run", func():
			Progress.set_v("last_run", {"result": "gave up", "stage": int(r.stage)})
			Progress.set_run({})
			open_run()))
	_run_box.add_child(_button("Back", func(): _show("title")))
	_show("run")

func _next_stage(r: Dictionary) -> void:
	mission_id = r.stages[int(r.stage)]
	picked = r.hero
	start.emit(mission_id, picked)

# ---------------------------------------------------------------- settings
func _settings_page() -> Control:
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	v.position = Vector2(110, -300)
	v.add_theme_constant_override("separation", 16)
	root.add_child(v)
	v.add_child(_label("Settings", 56, Color("#fff0f6")))
	var q := OptionButton.new()
	for item in ["Low", "High", "Ultra"]:
		q.add_item(item)
	q.add_theme_font_size_override("font_size", 22)
	q.custom_minimum_size = Vector2(420, 48)
	q.item_selected.connect(func(i): GameData.settings.quality = ["low", "high", "ultra"][i]; _save_settings())
	v.add_child(_row("Graphics", q))
	v.set_meta("quality", q)
	var mv := HSlider.new()
	mv.min_value = 0.0
	mv.max_value = 1.0
	mv.step = 0.05
	mv.custom_minimum_size = Vector2(420, 32)
	mv.value_changed.connect(func(x): GameData.settings.music_volume = x; Music.refresh_volume(); _save_settings())
	v.add_child(_row("Music volume", mv))
	v.set_meta("music", mv)
	var vv := HSlider.new()
	vv.min_value = 0.0
	vv.max_value = 1.0
	vv.step = 0.05
	vv.custom_minimum_size = Vector2(420, 32)
	vv.value_changed.connect(func(x): GameData.settings.voice_volume = x; _save_settings())
	v.add_child(_row("Voice volume", vv))
	v.set_meta("voice_vol", vv)
	var sh := HSlider.new()
	sh.min_value = 0.0
	sh.max_value = 1.5
	sh.step = 0.1
	sh.custom_minimum_size = Vector2(420, 32)
	sh.value_changed.connect(func(x): GameData.settings.shake = x; _save_settings())
	v.add_child(_row("Screen shake", sh))
	v.set_meta("shake", sh)
	var dn := CheckButton.new()
	dn.add_theme_font_size_override("font_size", 22)
	dn.toggled.connect(func(on): GameData.settings.dmg_numbers = on; _save_settings())
	v.add_child(_row("Damage numbers", dn))
	v.set_meta("dmg", dn)
	var voice := CheckButton.new()
	voice.add_theme_font_size_override("font_size", 22)
	voice.toggled.connect(func(on): Voice.enabled = on; GameData.settings["voice"] = on; _save_settings())
	v.add_child(_row("Spoken lines", voice))
	v.set_meta("voice", voice)
	var at := CheckButton.new()
	at.add_theme_font_size_override("font_size", 22)
	at.toggled.connect(func(on): GameData.settings["auto_text"] = on; _save_settings())
	v.add_child(_row("Story text moves on by itself", at))
	v.set_meta("autotext", at)
	var ua := CheckButton.new()
	ua.add_theme_font_size_override("font_size", 22)
	ua.toggled.connect(func(on): GameData.settings["unlock_all"] = on; _save_settings())
	v.add_child(_row("Unlock all missions (for testing)", ua))
	v.set_meta("unlock", ua)
	v.add_child(_button("Back", func(): _show("title")))
	return v

func _row(text: String, ctl: Control) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 24)
	var l := _label(text, 24)
	l.custom_minimum_size = Vector2(460, 0)
	h.add_child(l)
	h.add_child(ctl)
	return h

const CFG := "user://settings.cfg"

func _save_settings() -> void:
	var cf := ConfigFile.new()
	for k in GameData.settings:
		cf.set_value("game", k, GameData.settings[k])
	cf.save(CFG)

func _load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(CFG) == OK:
		for k in cf.get_section_keys("game"):
			GameData.settings[k] = cf.get_value("game", k)
	var s: Control = pages.settings
	(s.get_meta("quality") as OptionButton).select(["low", "high", "ultra"].find(GameData.settings.quality))
	(s.get_meta("music") as HSlider).value = GameData.settings.music_volume
	(s.get_meta("voice_vol") as HSlider).value = GameData.settings.get("voice_volume", 1.0)
	(s.get_meta("shake") as HSlider).value = GameData.settings.shake
	(s.get_meta("dmg") as CheckButton).button_pressed = GameData.settings.dmg_numbers
	Voice.enabled = GameData.settings.get("voice", true)
	(s.get_meta("voice") as CheckButton).button_pressed = Voice.enabled
	(s.get_meta("autotext") as CheckButton).button_pressed = GameData.settings.get("auto_text", false)
	(s.get_meta("unlock") as CheckButton).button_pressed = GameData.settings.get("unlock_all", false)
