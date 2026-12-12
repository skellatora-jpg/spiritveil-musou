class_name UIKit
extends RefCounted
## The look of the menus in one place: fonts, colours, frames, plaques and ornaments.
## The art is drawn by tools/make_ui.py into assets/ui. Fonts are Cinzel, Cinzel Decorative and
## Alegreya Sans (all SIL Open Font Licence, see assets/fonts).

const GOLD := Color("#dcb86b")
const GOLD_HI := Color("#ffeab2")
const ROSE := Color("#ff8ac4")
const CREAM := Color("#fff4ea")
const MIST := Color("#e9e0ee")
const DIM := Color(1, 1, 1, 0.4)
const INK := Color(0.04, 0.025, 0.07)

static var _theme: Theme
static var _fonts := {}

static func tex(n: String) -> Texture2D:
	return load("res://assets/ui/%s.png" % n)

## Cinzel: carved capitals for headings, buttons and names.
static func display(weight := 700) -> Font:
	var key := "d%d" % weight
	if not _fonts.has(key):
		var fv := FontVariation.new()
		fv.base_font = load("res://assets/fonts/Cinzel.ttf")
		fv.variation_opentype = {"wght": weight}
		fv.spacing_glyph = 1
		_fonts[key] = fv
	return _fonts[key]

static func logo() -> Font:
	if not _fonts.has("logo"):
		_fonts["logo"] = load("res://assets/fonts/CinzelDecorative-Bold.ttf")
	return _fonts["logo"]

## Alegreya Sans: everything you actually have to read.
static func body(style := "") -> Font:
	var f := "AlegreyaSans-Bold" if style == "bold" else ("AlegreyaSans-Italic" if style == "italic" else "AlegreyaSans-Medium")
	if not _fonts.has(f):
		_fonts[f] = load("res://assets/fonts/%s.ttf" % f)
	return _fonts[f]

## A nine-slice box from one of the drawn frames.
static func box(n: String, margin := 22, pad := 18) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = tex(n)
	sb.set_texture_margin_all(margin)
	sb.set_content_margin_all(pad)
	return sb

static func plaque(n: String) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = tex(n)
	sb.texture_margin_left = 40
	sb.texture_margin_right = 40
	sb.texture_margin_top = 14
	sb.texture_margin_bottom = 14
	sb.content_margin_left = 44
	sb.content_margin_right = 44
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb

static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = body()
	t.default_font_size = 22
	# buttons are pointed plaques
	t.set_stylebox("normal", "Button", plaque("btn"))
	t.set_stylebox("hover", "Button", plaque("btn_hover"))
	t.set_stylebox("focus", "Button", plaque("btn_hover"))
	t.set_stylebox("pressed", "Button", plaque("btn_press"))
	t.set_stylebox("disabled", "Button", plaque("btn_dis"))
	t.set_font("font", "Button", display(700))
	t.set_font_size("font_size", "Button", 24)
	t.set_color("font_color", "Button", MIST)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_focus_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", GOLD_HI)
	t.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.35))
	for cls in ["OptionButton", "MenuButton"]:
		for st in ["normal", "hover", "focus", "pressed", "disabled"]:
			t.set_stylebox(st, cls, t.get_stylebox(st, "Button"))
		t.set_font("font", cls, body("bold"))
		t.set_font_size("font_size", cls, 22)
		t.set_color("font_color", cls, MIST)
	t.set_stylebox("panel", "PopupMenu", box("frame", 22, 10))
	t.set_stylebox("hover", "PopupMenu", _flat(Color(0.6, 0.24, 0.42, 0.85)))
	t.set_font("font", "PopupMenu", body("bold"))
	t.set_font_size("font_size", "PopupMenu", 22)
	t.set_stylebox("panel", "PanelContainer", box("frame"))
	t.set_stylebox("panel", "Panel", box("frame"))
	# sliders: a thin rail, a rose fill and a diamond to drag
	var rail := StyleBoxTexture.new()
	rail.texture = tex("track")
	rail.set_texture_margin_all(6)
	rail.content_margin_top = 8
	rail.content_margin_bottom = 8
	var fill := StyleBoxTexture.new()
	fill.texture = tex("track_fill")
	fill.set_texture_margin_all(6)
	t.set_stylebox("slider", "HSlider", rail)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	t.set_icon("grabber", "HSlider", tex("grab"))
	t.set_icon("grabber_highlight", "HSlider", tex("grab"))
	# toggles
	for st in ["checked", "checked_disabled"]:
		t.set_icon(st, "CheckButton", tex("tog_on"))
	for st in ["unchecked", "unchecked_disabled"]:
		t.set_icon(st, "CheckButton", tex("tog_off"))
	for st in ["normal", "hover", "focus", "pressed", "disabled", "hover_pressed"]:
		t.set_stylebox(st, "CheckButton", StyleBoxEmpty.new())
	# slim gold scrollbars
	var grab := _flat(Color(GOLD.r, GOLD.g, GOLD.b, 0.7), 3)
	grab.content_margin_left = 3
	grab.content_margin_right = 3
	t.set_stylebox("scroll", "VScrollBar", _flat(Color(1, 1, 1, 0.06), 3))
	t.set_stylebox("grabber", "VScrollBar", grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", _flat(GOLD_HI, 3))
	t.set_stylebox("grabber_pressed", "VScrollBar", _flat(ROSE, 3))
	_theme = t
	return t

static func _flat(c: Color, radius := 4) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	return s

## A heading in carved capitals with a soft drop shadow.
static func title(text: String, size: int, col := CREAM, weight := 700) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", display(weight))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", maxi(2, size / 16))
	l.add_theme_constant_override("shadow_outline_size", maxi(4, size / 5))
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.03, 0.09, 0.9))
	l.add_theme_constant_override("outline_size", maxi(3, size / 12))
	return l

## Reading text.
static func text(s: String, size: int, col := MIST, style := "") -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_override("font", body(style))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.07, 0.85))
	l.add_theme_constant_override("outline_size", maxi(3, size / 6))
	return l

static func image(n: String, size: Vector2, col := Color.WHITE) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex(n)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = size
	t.size = size
	t.modulate = col
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

## Page heading: title, then a rule that starts on a diamond and fades out to the right.
static func header(text: String, width := 900.0) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	var l := title(text, 50)
	v.add_child(l)
	v.set_meta("label", l)
	var r := TextureRect.new()
	r.texture = tex("rule")
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.custom_minimum_size = Vector2(width, 20)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(r)
	return v

## Section heading with the three-diamond ornament under it.
static func section(text: String, col := GOLD_HI, size := 30) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.add_child(title(text, size, col, 600))
	var r := TextureRect.new()
	r.texture = tex("rule")
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.custom_minimum_size = Vector2(620, 16)
	r.modulate.a = 0.8
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(r)
	return v

static func divider(width := 640.0) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex("divider")
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(width, 28)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

static func button(text: String, cb: Callable, size := Vector2(420, 60)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.pressed.connect(cb)
	b.mouse_entered.connect(func():
		if not b.disabled and b.focus_mode != Control.FOCUS_NONE:
			b.grab_focus())
	return b

## Turn a Button into a framed card: plain frame, lit frame under the cursor, dim frame when locked.
static func card(b: Button, normal := "frame", lit := "frame_sel", off := "frame_dim") -> void:
	b.add_theme_stylebox_override("normal", box(normal))
	b.add_theme_stylebox_override("hover", box(lit))
	b.add_theme_stylebox_override("focus", box(lit))
	b.add_theme_stylebox_override("pressed", box(lit))
	b.add_theme_stylebox_override("disabled", box(off))

## Gold flourishes in the four corners of a control.
static func corners(parent: Control, size := 90.0, alpha := 0.9) -> void:
	for i in 4:
		var c := image("corner", Vector2(size, size), Color(1, 1, 1, alpha))
		c.flip_h = i % 2 == 1
		c.flip_v = i >= 2
		c.set_anchors_preset([Control.PRESET_TOP_LEFT, Control.PRESET_TOP_RIGHT, Control.PRESET_BOTTOM_LEFT, Control.PRESET_BOTTOM_RIGHT][i])
		c.position = Vector2(-size if i % 2 == 1 else 0.0, -size if i >= 2 else 0.0)
		if i % 2 == 1:
			c.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		if i >= 2:
			c.grow_vertical = Control.GROW_DIRECTION_BEGIN
		parent.add_child(c)

## A framed panel that sizes itself round whatever is put inside it.
static func panel(kind := "frame_soft", pad := 30) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(kind, 22, pad))
	return p
