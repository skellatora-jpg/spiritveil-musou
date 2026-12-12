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
	root.theme = UIKit.theme()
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
	# the painting stays bright on the title; inner pages lower the lights so the panels read
	_shade = ColorRect.new()
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.color = Color(0.035, 0.02, 0.06, 0.0)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_shade)
	var gr := Gradient.new()
	gr.set_color(0, Color(0.035, 0.02, 0.06, 0.9))
	gr.set_color(1, Color(0.035, 0.02, 0.06, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = gr
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0.62, 0)
	var left := TextureRect.new()
	left.texture = gt
	left.set_anchors_preset(Control.PRESET_FULL_RECT)
	left.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	left.stretch_mode = TextureRect.STRETCH_SCALE
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(left)
	var gb := Gradient.new()
	gb.set_color(0, Color(0.035, 0.02, 0.06, 0.0))
	gb.set_color(1, Color(0.035, 0.02, 0.06, 0.8))
	var gbt := GradientTexture2D.new()
	gbt.gradient = gb
	gbt.fill_from = Vector2(0, 0.72)
	gbt.fill_to = Vector2(0, 1)
	var low := TextureRect.new()
	low.texture = gbt
	low.set_anchors_preset(Control.PRESET_FULL_RECT)
	low.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	low.stretch_mode = TextureRect.STRETCH_SCALE
	low.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(low)
	_petals()
	pages["title"] = _title_page()
	pages["select"] = _select_page()
	pages["settings"] = _settings_page()
	pages["campaign"] = _campaign_page()
	pages["camp"] = _camp_page()
	pages["run"] = _run_page()
	pages["music"] = _music_page()
	_now = UIKit.text("", 18, Color(1, 0.9, 0.95, 0.85), "italic")
	_now.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_now.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_now.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_now.custom_minimum_size = Vector2(300, 0)
	_now.position = Vector2(-340, -46)
	root.add_child(_now)
	_show("title")
	Music.track_changed.connect(func(t): _now.text = "Now playing: " + t)
	Music.duck(0.0)
	Music.set_theme("common")
	Music.set_state("menu")
	if Music.title_of(Music.track_for("menu")) != "":
		_now.text = "Now playing: " + Music.title_of(Music.track_for("menu"))
	_load_settings()

var _shade: ColorRect

## Blossom petals drifting across every menu page.
func _petals() -> void:
	var ps := CPUParticles2D.new()
	ps.texture = UIKit.tex("petal")
	ps.amount = 26
	ps.lifetime = 13.0
	ps.preprocess = 13.0
	ps.position = Vector2(1250, -40)
	ps.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	ps.emission_rect_extents = Vector2(1000, 10)
	ps.direction = Vector2(-0.45, 1)
	ps.spread = 18.0
	ps.gravity = Vector2(-10, 12)
	ps.initial_velocity_min = 70.0
	ps.initial_velocity_max = 130.0
	ps.angular_velocity_min = -90.0
	ps.angular_velocity_max = 90.0
	ps.angle_min = 0.0
	ps.angle_max = 360.0
	ps.scale_amount_min = 0.3
	ps.scale_amount_max = 0.75
	ps.color = Color(1, 1, 1, 0.75)
	root.add_child(ps)

const SLIDES := ["p_storm", "cover_vol1", "p_bell", "p_road", "p_compact", "cover_vol2", "p_fanghold", "p_summit", "p_archive", "cover_vol3", "p_ascent", "p_dawn"]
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

# ---------------------------------------------------------------- shared page furniture
## An inner page: heading top left with its rule, Back plaque bottom left.
func _page(head_text: String, back: Callable) -> Control:
	var page := Control.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(page)
	var head := UIKit.header(head_text)
	head.position = Vector2(110, 40)
	page.add_child(head)
	page.set_meta("head", head.get_meta("label"))
	var bk := UIKit.button("Back", back, Vector2(220, 56))
	bk.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bk.position = Vector2(110, -96)
	page.add_child(bk)
	page.set_meta("back", bk)
	return page

func _label(text: String, size: int, col := Color.WHITE) -> Label:
	return UIKit.text(text, size, col)

func _button(text: String, cb: Callable) -> Button:
	return UIKit.button(text, cb)

var _page_tw: Tween

func _show(page: String) -> void:
	for k in pages:
		if pages[k] is CanvasItem:
			pages[k].visible = k == page
	# lower the lights behind inner pages, and let the page settle in
	if _page_tw:
		_page_tw.kill()
	_page_tw = create_tween()
	_page_tw.set_parallel(true)
	_page_tw.tween_property(_shade, "color:a", 0.0 if page == "title" else 0.6, 0.35)
	var pg: CanvasItem = pages[page]
	pg.modulate.a = 0.0
	_page_tw.tween_property(pg, "modulate:a", 1.0, 0.28)
	var first = pages[page].find_children("*", "Button", true, false)
	if page == "title" and _entries.size() > 0:
		(_entries[_entry_at] as Button).grab_focus.call_deferred()
	else:
		for b in first:
			if not (b as Button).disabled and (b as Button).focus_mode != Control.FOCUS_NONE and b != pages[page].get_meta("back", null):
				(b as Button).grab_focus.call_deferred()
				break

# ---------------------------------------------------------------- music room
func _music_page() -> Control:
	var page := _page("Music Room", func():
		Music.state = ""
		Music.set_state("menu")
		_show("title"))
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(110, 150)
	scroll.size = Vector2(1180, 770)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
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
		var file: String = f
		var b := UIKit.button("", func(): Music.play_file(file), Vector2(1140, 50))
		var row := HBoxContainer.new()
		row.set_anchors_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 50
		row.offset_right = -50
		row.add_theme_constant_override("separation", 22)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(row)
		var num := UIKit.title("%02d" % n, 20, UIKit.GOLD, 600)
		num.custom_minimum_size = Vector2(44, 0)
		row.add_child(num)
		var tl := UIKit.title(str(info.get("title", f)), 20, UIKit.CREAM, 600)
		tl.custom_minimum_size = Vector2(430, 0)
		row.add_child(tl)
		row.add_child(UIKit.text(str(info.get("where", "")), 19, Color(1, 0.88, 0.94, 0.8), "italic"))
		for ch in row.get_children():
			(ch as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
			(ch as Label).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			(ch as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
		box.add_child(b)
	if n == 0:
		box.add_child(_label("No music has been added to this build yet.", 22, Color(1, 1, 1, 0.7)))
	return page

# ---------------------------------------------------------------- title
const MENU := [
	["Campaign", "campaign", "Follow Kaede and her pack through all three books, battle by battle."],
	["Free Battle", "free", "Go back to any battlefield you have cleared, with any hero you like."],
	["Veilstorm Run", "run", "Four battles back to back. Pick a boon after each win. Lose once and it ends."],
	["Camp", "camp", "Spend veil shards to train your people, and choose which relics to wear."],
	["Music Room", "music", "Listen to the soundtrack."],
	["Settings", "settings", "Graphics, sound, voices and screen shake."],
	["Quit", "quit", "Close the game."],
]
var _entries: Array = []
var _entry_at := 0
var _menu_desc: Label

## Where the right edge of the slanted band sits at a given height.
func _band_x(y: float) -> float:
	return 560.0 - y * 0.26

func _title_page() -> Control:
	var page := Control.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(page)
	# the veil: a dark slanted band with gold edges that the menu hangs from
	var band := Polygon2D.new()
	var w := 250.0
	band.polygon = PackedVector2Array([Vector2(_band_x(-20) - w, -20), Vector2(_band_x(-20), -20), Vector2(_band_x(1100), 1100), Vector2(_band_x(1100) - w, 1100)])
	band.color = Color(0.07, 0.04, 0.11, 0.84)
	page.add_child(band)
	for e in [[0.0, 2.5, UIKit.GOLD, 1.0], [-9.0, 1.0, UIKit.GOLD, 0.45], [-w, 2.5, UIKit.GOLD, 1.0], [-w + 9.0, 1.0, UIKit.GOLD, 0.45], [6.0, 1.5, UIKit.ROSE, 0.55]]:
		var ln := Line2D.new()
		ln.points = PackedVector2Array([Vector2(_band_x(-20) + e[0], -20), Vector2(_band_x(1100) + e[0], 1100)])
		ln.width = e[1]
		ln.default_color = Color(e[2].r, e[2].g, e[2].b, e[3])
		ln.antialiased = true
		page.add_child(ln)
	# small diamonds stitched down the middle of the band
	for k in 14:
		var y := 30.0 + k * 80.0
		var dm := UIKit.image("grab", Vector2(14, 14), Color(1, 1, 1, 0.35))
		dm.position = Vector2(_band_x(y) - w * 0.5 - 7, y)
		page.add_child(dm)
	# crest and name
	var crest := UIKit.image("crest", Vector2(190, 190))
	crest.position = Vector2(_band_x(140) - w * 0.5 - 95, 45)
	page.add_child(crest)
	var name_l := UIKit.title("Spiritveil", 104, UIKit.CREAM)
	name_l.add_theme_font_override("font", UIKit.logo())
	name_l.add_theme_color_override("font_outline_color", Color(0.45, 0.12, 0.3, 0.9))
	name_l.position = Vector2(590, 52)
	page.add_child(name_l)
	var sub := UIKit.title("Musou of the Open Sky", 28, UIKit.GOLD_HI, 500)
	sub.position = Vector2(596, 176)
	page.add_child(sub)
	var orn := UIKit.divider(640)
	orn.position = Vector2(560, 214)
	page.add_child(orn)
	# the menu itself, stepping down the edge of the band
	_entries.clear()
	for i in MENU.size():
		var y := 330.0 + i * 84.0
		var b := Button.new()
		b.flat = true
		for st in ["normal", "hover", "focus", "pressed", "disabled"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.size = Vector2(640, 78)
		b.position = Vector2(_band_x(y) - 39.0, y - 39.0)
		var bar := TextureRect.new()
		bar.texture = UIKit.tex("selbar")
		bar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bar.stretch_mode = TextureRect.STRETCH_SCALE
		bar.position = Vector2(40, 7)
		bar.size = Vector2(600, 64)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.visible = false
		b.add_child(bar)
		var node := UIKit.image("node", Vector2(78, 78))
		b.add_child(node)
		var ic := UIKit.image("ic_" + MENU[i][1], Vector2(34, 34), UIKit.GOLD_HI)
		ic.position = Vector2(22, 22)
		b.add_child(ic)
		var l := UIKit.title(MENU[i][0], 36, UIKit.MIST, 600)
		l.position = Vector2(100, 14)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(l)
		b.set_meta("bar", bar)
		b.set_meta("node", node)
		b.set_meta("icon", ic)
		b.set_meta("label", l)
		var idx := i
		b.focus_entered.connect(func(): _hilite(idx))
		b.mouse_entered.connect(func(): b.grab_focus())
		b.pressed.connect(func(): _menu_go(MENU[idx][1]))
		page.add_child(b)
		_entries.append(b)
	for i in _entries.size():
		var b: Button = _entries[i]
		b.focus_neighbor_top = b.get_path_to(_entries[posmod(i - 1, _entries.size())])
		b.focus_neighbor_bottom = b.get_path_to(_entries[posmod(i + 1, _entries.size())])
	# what the lit entry does, along the bottom
	var rule := UIKit.image("rule", Vector2(900, 20))
	rule.stretch_mode = TextureRect.STRETCH_SCALE
	rule.position = Vector2(330, 962)
	page.add_child(rule)
	_menu_desc = UIKit.text("", 24, UIKit.CREAM, "italic")
	_menu_desc.position = Vector2(366, 984)
	page.add_child(_menu_desc)
	var foot := UIKit.text("Based on the Spiritveil novels by Stephen M Marsh", 17, Color(1, 1, 1, 0.6))
	foot.position = Vector2(366, 1026)
	page.add_child(foot)
	_hilite(0)
	return page

func _hilite(i: int) -> void:
	_entry_at = i
	for k in _entries.size():
		var b: Button = _entries[k]
		var on := k == i
		(b.get_meta("bar") as CanvasItem).visible = on
		(b.get_meta("node") as TextureRect).texture = UIKit.tex("node_on" if on else "node")
		(b.get_meta("icon") as CanvasItem).modulate = Color.WHITE if on else UIKit.GOLD_HI
		var l: Label = b.get_meta("label")
		l.add_theme_color_override("font_color", Color.WHITE if on else UIKit.MIST)
		var tw := l.create_tween()
		tw.tween_property(l, "position:x", 116.0 if on else 100.0, 0.14).set_trans(Tween.TRANS_SINE)
	if _menu_desc:
		_menu_desc.text = MENU[i][2]

func _menu_go(what: String) -> void:
	match what:
		"campaign":
			mode = "story"
			_open_campaign()
		"free":
			mode = "free"
			_open_campaign()
		"run":
			open_run()
		"camp":
			_open_camp()
		"music":
			_show("music")
		"settings":
			_show("settings")
		"quit":
			get_tree().quit()

# ---------------------------------------------------------------- campaign
func _campaign_page() -> Control:
	var page := _page("Campaign", func(): _show("title"))
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(110, 150)
	scroll.size = Vector2(1720, 780)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	_campaign_grid = VBoxContainer.new()
	_campaign_grid.add_theme_constant_override("separation", 14)
	scroll.add_child(_campaign_grid)
	return page

func _open_campaign() -> void:
	var head: Label = pages.campaign.get_meta("head")
	head.text = "Campaign" if mode == "story" else "Free Battle"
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
			_campaign_grid.add_child(UIKit.section(vt))
			grid = GridContainer.new()
			grid.columns = 4
			grid.add_theme_constant_override("h_separation", 14)
			grid.add_theme_constant_override("v_separation", 14)
			_campaign_grid.add_child(grid)
		var open := unlocked(id) if mode == "story" else (unlocked(id) or id in done)
		var b := Button.new()
		b.custom_minimum_size = Vector2(412, 204)
		b.disabled = not open
		b.clip_text = true
		UIKit.card(b)
		b.mouse_entered.connect(func():
			if not b.disabled:
				b.grab_focus())
		var v := VBoxContainer.new()
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.offset_left = 22
		v.offset_top = 16
		v.offset_right = -22
		v.offset_bottom = -14
		v.add_theme_constant_override("separation", 2)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 10)
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(top)
		var num := UIKit.title("%d" % int(m.num), 30, UIKit.GOLD if open else Color(1, 1, 1, 0.3), 500)
		num.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.add_child(num)
		var tt := UIKit.title(str(m.title), 18, UIKit.CREAM if open else Color(1, 1, 1, 0.5), 700)
		tt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tt.custom_minimum_size = Vector2(290, 0)
		tt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.add_child(tt)
		var ch := UIKit.text(str(m.get("chapter", "")), 15, Color(1, 0.82, 0.9, 0.85 if open else 0.3), "italic")
		ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(ch)
		var d := UIKit.text(str(m.get("desc", "")) if open else "Locked. Clear the mission before this one.", 16, Color(0.92, 0.9, 0.95, 0.92 if open else 0.4))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(360, 0)
		d.size_flags_vertical = Control.SIZE_EXPAND_FILL
		d.clip_text = true
		d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(d)
		if not open or id in done:
			var mark := UIKit.image("ic_lock" if not open else "ic_check", Vector2(28, 28), Color(1, 1, 1, 0.4) if not open else UIKit.GOLD_HI)
			mark.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			mark.position = Vector2(-46, 16)
			b.add_child(mark)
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
	var page := _page("Pick your fighter", func(): _back_from_select())
	(page.get_meta("back") as Control).visible = false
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
		UIKit.card(card, "frame", "frame_sel", "frame")
		var v := VBoxContainer.new()
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.offset_left = 16
		v.offset_right = -16
		v.offset_top = 16
		v.offset_bottom = -12
		v.add_theme_constant_override("separation", 3)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(v)
		var art := _portrait(c, Vector2(268, 292))
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(art)
		# a line of the hero's own colour under the painting
		var strip := ColorRect.new()
		strip.color = GameData.color(c.get("color", "#ff8ac4"), Color("#ff8ac4"))
		strip.custom_minimum_size = Vector2(0, 3)
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(strip)
		var nm := UIKit.title(c.get("name", id), 21, UIKit.CREAM, 700)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(nm)
		var lv := UIKit.text("", 16, UIKit.GOLD_HI, "italic")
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
		arrow.custom_minimum_size = Vector2(96, 64)
		arrow.focus_mode = Control.FOCUS_NONE
		arrow.add_theme_font_size_override("font_size", 30)
		arrow.set_anchors_preset(Control.PRESET_CENTER)
		arrow.position = Vector2(-720 if d < 0 else 624, -190)
		page.add_child(arrow)
	# detail panel under the wheel
	var dframe := UIKit.panel("frame_soft", 30)
	dframe.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dframe.position = Vector2(-600, -420)
	dframe.custom_minimum_size = Vector2(1200, 0)
	page.add_child(dframe)
	var dpanel := VBoxContainer.new()
	dpanel.add_theme_constant_override("separation", 8)
	dframe.add_child(dpanel)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 20)
	dpanel.add_child(top)
	_detail_name = UIKit.title("", 40)
	top.add_child(_detail_name)
	_detail_title = UIKit.text("", 24, UIKit.GOLD_HI, "italic")
	_detail_title.size_flags_vertical = Control.SIZE_SHRINK_END
	top.add_child(_detail_title)
	_detail_bio = _label("", 20, Color(0.92, 0.92, 0.96))
	_detail_bio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_bio.custom_minimum_size = Vector2(1120, 0)
	dpanel.add_child(_detail_bio)
	_detail_stats = UIKit.text("", 19, UIKit.GOLD_HI, "bold")
	dpanel.add_child(_detail_stats)
	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(0, 6)
	dpanel.add_child(gap2)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	dpanel.add_child(row)
	_start_btn = _button("Into battle", func(): _go())
	_start_btn.custom_minimum_size = Vector2(320, 60)
	row.add_child(_start_btn)
	var back := _button("Back", func(): _back_from_select())
	back.custom_minimum_size = Vector2(200, 60)
	row.add_child(back)
	var tip := UIKit.text("Left and right to turn the wheel", 17, Color(1, 1, 1, 0.6), "italic")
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
		head.text = "Who's going in?"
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
	var page := _page("Camp", func(): _show("title"))
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(110, 150)
	scroll.size = Vector2(1720, 780)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	_camp_box = VBoxContainer.new()
	_camp_box.add_theme_constant_override("separation", 12)
	scroll.add_child(_camp_box)
	return page

func _open_camp() -> void:
	for c in _camp_box.get_children():
		c.queue_free()
	var purse := HBoxContainer.new()
	purse.add_theme_constant_override("separation", 12)
	var gem := UIKit.image("grab", Vector2(26, 26), Color("#a8e0ff"))
	gem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	purse.add_child(gem)
	purse.add_child(UIKit.title("%d veil shards" % Progress.shards(), 30, Color("#c4ecff"), 600))
	_camp_box.add_child(purse)
	_camp_box.add_child(UIKit.section("Training"))
	_camp_box.add_child(UIKit.text("Train your people. Each level adds health, attack and defence.", 19, Color(1, 1, 1, 0.75), "italic"))
	var tframe := UIKit.panel("frame_soft", 26)
	_camp_box.add_child(tframe)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 44)
	grid.add_theme_constant_override("v_separation", 12)
	tframe.add_child(grid)
	for id in ROSTER:
		var c: Dictionary = GameData.characters.get(id, {})
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		var face := TextureRect.new()
		face.texture = load("res://" + str(c.get("face"))) if c.get("face") != null and ResourceLoader.exists("res://" + str(c.get("face"))) else null
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		face.custom_minimum_size = Vector2(56, 56)
		h.add_child(face)
		var nv := VBoxContainer.new()
		nv.add_theme_constant_override("separation", -2)
		nv.custom_minimum_size = Vector2(240, 0)
		nv.add_child(UIKit.title(c.get("name", id), 19, UIKit.CREAM, 700))
		nv.add_child(UIKit.text("Level %d" % Progress.level(id), 18, UIKit.GOLD_HI, "italic"))
		h.add_child(nv)
		var maxed := Progress.level(id) >= Progress.MAX_LEVEL
		var b := _button("Maxed" if maxed else "Train (%d)" % Progress.level_cost(id), func():
			if Progress.level_up(id):
				_open_camp())
		b.custom_minimum_size = Vector2(200, 48)
		b.add_theme_font_size_override("font_size", 18)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.disabled = maxed or Progress.shards() < Progress.level_cost(id)
		h.add_child(b)
		grid.add_child(h)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 16)
	_camp_box.add_child(gap)
	_camp_box.add_child(UIKit.section("Relics"))
	_camp_box.add_child(UIKit.text("%d of %d found. Wear up to %d at a time." % [Progress.owned().size(), Progress.relics().size(), Progress.MAX_EQUIP], 19, Color(1, 1, 1, 0.75), "italic"))
	var rg := GridContainer.new()
	rg.columns = 4
	rg.add_theme_constant_override("h_separation", 14)
	rg.add_theme_constant_override("v_separation", 14)
	_camp_box.add_child(rg)
	for r in Progress.relics():
		var have: bool = r.id in Progress.owned()
		var worn: bool = r.id in Progress.equipped()
		var b := Button.new()
		b.custom_minimum_size = Vector2(412, 132)
		b.disabled = not have
		UIKit.card(b, "frame_worn" if worn else "frame", "frame_sel", "frame_dim")
		var v := VBoxContainer.new()
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.offset_left = 22
		v.offset_top = 16
		v.offset_right = -22
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)
		var nm := UIKit.title((r.name + ("  (worn)" if worn else "")) if have else "? ? ?", 18, UIKit.GOLD_HI if have else Color(1, 1, 1, 0.3), 700)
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
	var page := _page("Veilstorm Run", func(): _show("title"))
	var fr := UIKit.panel("frame_soft", 34)
	fr.position = Vector2(110, 170)
	fr.custom_minimum_size = Vector2(1000, 0)
	page.add_child(fr)
	_run_box = VBoxContainer.new()
	_run_box.add_theme_constant_override("separation", 14)
	fr.add_child(_run_box)
	return page

func open_run() -> void:
	mode = "run"
	for c in _run_box.get_children():
		c.queue_free()
	var r := Progress.run()
	var info := _label("", 23, Color(0.94, 0.92, 0.97))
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
			_run_box.add_child(UIKit.section("Pick a boon"))
			for bid in offer:
				var b := Progress.relic(bid)
				var btn := _button("%s: %s" % [b.get("name", bid), b.get("desc", "")], func():
					r.boons.append(bid)
					r.offer = []
					Progress.set_run(r)
					_next_stage(r))
				btn.custom_minimum_size = Vector2(930, 58)
				btn.add_theme_font_override("font", UIKit.body("bold"))
				btn.add_theme_font_size_override("font_size", 21)
				btn.clip_text = true
				_run_box.add_child(btn)
		else:
			_run_box.add_child(_button("Next battle", func(): _next_stage(r)))
		_run_box.add_child(_button("Give up the run", func():
			Progress.set_v("last_run", {"result": "gave up", "stage": int(r.stage)})
			Progress.set_run({})
			open_run()))
	_show("run")

func _next_stage(r: Dictionary) -> void:
	mission_id = r.stages[int(r.stage)]
	picked = r.hero
	start.emit(mission_id, picked)

# ---------------------------------------------------------------- settings
func _settings_page() -> Control:
	var page := _page("Settings", func(): _show("title"))
	var fr := UIKit.panel("frame_soft", 34)
	fr.position = Vector2(110, 170)
	page.add_child(fr)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	fr.add_child(v)
	var q := OptionButton.new()
	for item in ["Low", "High", "Ultra"]:
		q.add_item(item)
	q.custom_minimum_size = Vector2(420, 52)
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
	for k in ["quality", "music", "voice_vol", "shake", "dmg", "voice", "autotext", "unlock"]:
		page.set_meta(k, v.get_meta(k))
	return page

func _row(text: String, ctl: Control) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 24)
	var l := UIKit.text(text, 25, UIKit.CREAM)
	l.custom_minimum_size = Vector2(480, 0)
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
