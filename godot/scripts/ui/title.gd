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
var _campaign_grid: GridContainer

const SAVE := "user://save.cfg"

static func cleared() -> Array:
	var cf := ConfigFile.new()
	if cf.load(SAVE) != OK:
		return []
	return cf.get_value("progress", "cleared", [])

static func mark_cleared(id: String) -> void:
	var cf := ConfigFile.new()
	cf.load(SAVE)
	var c: Array = cf.get_value("progress", "cleared", [])
	if not id in c:
		c.append(id)
	cf.set_value("progress", "cleared", c)
	cf.save(SAVE)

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
	var bg := TextureRect.new()
	bg.texture = load("res://assets/art/cover_vol1.jpg")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	root.add_child(bg)
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.03, 0.02, 0.06, 0.62)
	root.add_child(shade)
	pages["title"] = _title_page()
	pages["select"] = _select_page()
	pages["settings"] = _settings_page()
	pages["campaign"] = _campaign_page()
	_show("title")
	Music.set_theme("common")
	Music.set_state("menu")
	_load_settings()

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
	_campaign_grid = GridContainer.new()
	_campaign_grid.columns = 4
	_campaign_grid.add_theme_constant_override("h_separation", 16)
	_campaign_grid.add_theme_constant_override("v_separation", 16)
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
	for m in GameData.missions:
		var id: String = m.id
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
		_campaign_grid.add_child(b)
	_show("campaign")

# ---------------------------------------------------------------- hero select
func _select_page() -> Control:
	var page := Control.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(page)
	var head := _label("Pick your fighter", 46, Color("#fff0f6"))
	head.position = Vector2(110, 60)
	page.add_child(head)
	page.set_meta("head", head)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.position = Vector2(110, 150)
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	page.add_child(grid)
	for id in ROSTER:
		var c: Dictionary = GameData.characters.get(id, {})
		var card := Button.new()
		card.custom_minimum_size = Vector2(250, 300)
		card.toggle_mode = true
		var n := StyleBoxFlat.new()
		n.bg_color = Color(0.06, 0.05, 0.1, 0.8)
		n.border_color = Color(1, 1, 1, 0.15)
		n.set_border_width_all(2)
		n.set_corner_radius_all(8)
		var sel: StyleBoxFlat = n.duplicate()
		sel.border_color = GameData.color(c.get("color", "#ff8ac4"), Color("#ff8ac4"))
		sel.set_border_width_all(4)
		card.add_theme_stylebox_override("normal", n)
		card.add_theme_stylebox_override("hover", sel)
		card.add_theme_stylebox_override("focus", sel)
		card.add_theme_stylebox_override("pressed", sel)
		var v := VBoxContainer.new()
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.offset_left = 10
		v.offset_right = -10
		v.offset_top = 10
		v.offset_bottom = -10
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(v)
		var art := _portrait(c, Vector2(230, 220))
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(art)
		var nm := _label(c.get("name", id), 22)
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(nm)
		var tt := _label(c.get("title", ""), 15, Color(1, 0.85, 0.9, 0.85))
		tt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(tt)
		card.pressed.connect(_pick.bind(id))
		card.focus_entered.connect(_pick.bind(id))
		grid.add_child(card)
		_cards[id] = card
	# detail panel
	var d := VBoxContainer.new()
	d.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	d.position = Vector2(-700, 150)
	d.custom_minimum_size = Vector2(600, 0)
	d.add_theme_constant_override("separation", 10)
	page.add_child(d)
	_detail_art = TextureRect.new()
	_detail_art.custom_minimum_size = Vector2(600, 330)
	_detail_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	d.add_child(_detail_art)
	_detail_name = _label("", 40)
	d.add_child(_detail_name)
	_detail_title = _label("", 22, Color("#ffc8dc"))
	d.add_child(_detail_title)
	_detail_bio = _label("", 21, Color(0.92, 0.92, 0.96))
	_detail_bio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_bio.custom_minimum_size = Vector2(600, 0)
	d.add_child(_detail_bio)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	d.add_child(row)
	_start_btn = _button("Into battle", func(): _go())
	_start_btn.custom_minimum_size = Vector2(290, 58)
	row.add_child(_start_btn)
	var back := _button("Back", func(): _open_campaign())
	back.custom_minimum_size = Vector2(160, 58)
	row.add_child(back)
	return page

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
	var m: Dictionary = GameData.mission(mission_id)
	var req: Array = m.get("party", {}).get("required", [])
	if mode == "story" and req.size() > 0 and req[0] in ROSTER:
		head.text = "%s leads this one" % GameData.characters.get(req[0], {}).get("name", "")
		for id in _cards:
			_cards[id].disabled = id != req[0]
		_pick(req[0])
	else:
		head.text = "Pick your fighter"
		for id in _cards:
			_cards[id].disabled = false
		_pick(picked)
	_show("select")
	_cards[picked].grab_focus.call_deferred()

func _pick(id: String) -> void:
	if _cards.has(id) and _cards[id].disabled:
		return
	picked = id
	for k in _cards:
		_cards[k].button_pressed = k == id
	var c: Dictionary = GameData.characters.get(id, {})
	_detail_name.text = c.get("name", id)
	_detail_title.text = c.get("title", "")
	var art := ""
	var musou: String = Specials.MUSOU.get(c.get("musou", ""), {}).get("name", "")
	var art_name: String = Specials.ARTS.get(c.get("art", ""), {}).get("name", "")
	_detail_bio.text = c.get("bio", "") + ("\n\nMusou: " + musou if musou != "" else "") + ("\nVeil Art: " + art_name if art_name != "" else "")
	var p: String = str(c.get("portrait", "")) if c.get("portrait") != null else ""
	_detail_art.texture = load("res://" + p) if p != "" and ResourceLoader.exists("res://" + p) else null

func _go() -> void:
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
	mv.value_changed.connect(func(x): GameData.settings.music_volume = x; Music.set_theme(Music.theme); _save_settings())
	v.add_child(_row("Music volume", mv))
	v.set_meta("music", mv)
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
	v.add_child(_row("Spoken lines (uses your system voices)", voice))
	v.set_meta("voice", voice)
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
	(s.get_meta("shake") as HSlider).value = GameData.settings.shake
	(s.get_meta("dmg") as CheckButton).button_pressed = GameData.settings.dmg_numbers
	Voice.enabled = GameData.settings.get("voice", true)
	(s.get_meta("voice") as CheckButton).button_pressed = Voice.enabled
	(s.get_meta("unlock") as CheckButton).button_pressed = GameData.settings.get("unlock_all", false)
