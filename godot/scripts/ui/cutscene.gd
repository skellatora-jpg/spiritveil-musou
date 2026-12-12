class_name Cutscene
extends CanvasLayer
## Plays a scripted scene: painted story frames, narration, dialogue with portraits, and (inside a
## battle) camera moves over the real battlefield with the real units acting. Runs while the
## battle is held still. Enter / click / A moves on; hold Esc or Start to skip the scene.
##
## Commands (one dict each, run in order):
##   {"bg": "assets/art/x.jpg", "zoom": [1.0, 1.12], "pan": [0, -0.04], "dur": 6}   painted frame
##   {"bgOff": true}                         back to the 3D view
##   {"title": "PART ONE", "sub": "..."}     big title card
##   {"narrate": "text"}                     centred narration, waits for input
##   {"say": ["kaede", "text", "mood"]}      dialogue line, waits for input
##   {"cam": {"pos": [x, y, z], "look": [x, y, z], "dur": 3, "to": [x, y, z], "lookTo": [x, y, z]}}
##   {"camOn": "player" | "boss" | tag, "dist": 6, "h": 2.5, "yaw": 30, "orbit": 40, "dur": 3}
##   {"walk": [tag, x, z]}   {"face": [tag, x, z]}   {"anim": [tag, clip]}
##   {"wait": 1.5}  {"shake": 0.6}  {"flash": "#ffffff"}  {"music": "battle"}  {"sfx": "boom"}
##   {"fade": "out" | "in"}

signal done

var B = null           # the Battle, when there is one
var auto := false      # test runs: don't wait for input
var auto_text := 0.0   # seconds a line stays up before moving on by itself (0 = wait for the player)
var _skip := false
var _skip_hold := 0.0
var _advance := false
var _typing := false
var _acting: Array = []

var root: Control
var bars: Array = []
var bg: TextureRect
var bg_back: ColorRect
var _bg_tw: Tween
var fader: ColorRect
var box: PanelContainer
var portrait: TextureRect
var who: Label
var text: Label
var narr: Label
var title_l: Label
var sub_l: Label
var skip_l: Label

func _init() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	# solid black behind the painting, so the battlefield can never show round its edges
	bg_back = ColorRect.new()
	bg_back.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_back.color = Color(0, 0, 0, 1)
	bg_back.modulate.a = 0.0
	bg_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg_back)
	bg = TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.modulate.a = 0.0
	root.add_child(bg)
	for top in [true, false]:
		var r := ColorRect.new()
		r.color = Color.BLACK
		r.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		r.custom_minimum_size = Vector2(0, 0)
		r.size = Vector2(4000, 0)
		root.add_child(r)
		bars.append(r)
	narr = _label(30, Color("#f4ecf6"))
	narr.set_anchors_preset(Control.PRESET_CENTER)
	narr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	narr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	narr.custom_minimum_size = Vector2(1200, 0)
	narr.position = Vector2(-600, -60)
	root.add_child(narr)
	title_l = _label(84, Color("#fff0f6"))
	title_l.add_theme_font_override("font", UIKit.logo())
	title_l.set_anchors_preset(Control.PRESET_CENTER)
	title_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_l.custom_minimum_size = Vector2(1600, 0)
	title_l.position = Vector2(-800, -110)
	root.add_child(title_l)
	sub_l = _label(30, Color("#ffe0b0"))
	sub_l.add_theme_font_override("font", UIKit.display(500))
	sub_l.set_anchors_preset(Control.PRESET_CENTER)
	sub_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_l.custom_minimum_size = Vector2(1600, 0)
	sub_l.position = Vector2(-800, 10)
	root.add_child(sub_l)
	box = PanelContainer.new()
	var sb := UIKit.box("frame", 22, 16)
	sb.content_margin_left = 22
	sb.content_margin_right = 26
	box.add_theme_stylebox_override("panel", sb)
	box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	box.custom_minimum_size = Vector2(1300, 170)
	box.position = Vector2(-650, -250)
	root.add_child(box)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	box.add_child(h)
	portrait = TextureRect.new()
	portrait.custom_minimum_size = Vector2(140, 140)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	h.add_child(portrait)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	who = _label(25, Color("#ffd6e8"))
	who.add_theme_font_override("font", UIKit.display(700))
	v.add_child(who)
	text = _label(26, Color.WHITE)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(1080, 0)
	v.add_child(text)
	box.visible = false
	fader = ColorRect.new()
	fader.set_anchors_preset(Control.PRESET_FULL_RECT)
	fader.color = Color(0, 0, 0, 0)
	fader.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fader)
	skip_l = _label(16, Color(1, 1, 1, 0.5))
	skip_l.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	skip_l.position = Vector2(-330, -40)
	skip_l.text = "Enter to continue, hold Esc to skip"
	root.add_child(skip_l)

func _label(size: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("outline_size", maxi(4, size / 6))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _process(dt: float) -> void:
	if Input.is_action_pressed("pause"):
		_skip_hold += dt
		skip_l.text = "Skipping..." if _skip_hold > 0.15 else skip_l.text
		if _skip_hold > 0.7:
			_skip = true
	else:
		_skip_hold = 0.0

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("advance") or e.is_action_pressed("attack") or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		_advance = true
		get_viewport().set_input_as_handled()

func _letterbox(on: bool) -> void:
	var tw := create_tween().set_parallel()
	for i in bars.size():
		var r: ColorRect = bars[i]
		var hgt := 110.0 if on else 0.0
		tw.tween_property(r, "size:y", hgt, 0.5)
		if i == 1:
			tw.tween_property(r, "position:y", root.get_viewport_rect().size.y - hgt, 0.5)

func _wait(s: float) -> void:
	if _skip or s <= 0.0:
		return
	var t := 0.0
	while t < (s * 0.05 if auto else s) and not _skip:
		await get_tree().process_frame
		t += get_process_delta_time()

## Waits for the player to move on. Text appears a few characters at a time first.
func _type_and_wait(l: Label, s: String) -> void:
	l.text = s
	l.visible_ratio = 0.0
	_advance = false
	if auto or _skip:
		l.visible_ratio = 1.0
		await get_tree().process_frame
		return
	var t := 0.0
	var total := maxf(0.25, s.length() / 55.0)
	while t < total and not _advance and not _skip:
		await get_tree().process_frame
		t += get_process_delta_time()
		l.visible_ratio = t / total
	l.visible_ratio = 1.0
	_advance = false
	var held := 0.0
	var limit := auto_text + s.length() / 40.0 if auto_text > 0.0 else INF
	if auto_text > 0.0:
		# never cut a voiced line short
		limit = maxf(limit, Voice.clip_length() + 0.6 - total)
	while not _advance and not _skip and held < limit:
		await get_tree().process_frame
		held += get_process_delta_time()
	_advance = false
	Voice.stop()

func play(cmds: Array) -> void:
	_letterbox(true)
	# scenes sit under the voices, and go back to whatever the battle was playing afterwards
	var music_before: String = Music.state
	Music.duck(0.55)
	if B:
		B.cine = true
	for c in cmds:
		if _skip:
			break
		await _run(c)
	box.visible = false
	narr.text = ""
	title_l.text = ""
	sub_l.text = ""
	if bg.modulate.a > 0.0 or bg_back.modulate.a > 0.0:
		if _bg_tw:
			_bg_tw.kill()
		var tw := create_tween().set_parallel()
		tw.tween_property(bg, "modulate:a", 0.0, 0.4)
		tw.tween_property(bg_back, "modulate:a", 0.0, 0.4)
	_letterbox(false)
	fader.color.a = 0.0
	for u in _acting:
		if is_instance_valid(u):
			u.data.erase("cine_anim")
	if B:
		B.cine = false
		B.cine_cam = {}
	Music.duck(0.0)
	if B and not B.over and music_before != "" and Music.state in ["story", "menu"]:
		Music.set_state(music_before if music_before != "story" else "explore")
	await get_tree().create_timer(0.45 if not auto else 0.01).timeout
	done.emit()
	queue_free()

func _run(c: Dictionary) -> void:
	if c.has("bg"):
		var path := "res://" + str(c.bg)
		if ResourceLoader.exists(path):
			bg.texture = load(path)
		var z: Array = c.get("zoom", [1.0, 1.1])
		var pan: Array = c.get("pan", [0.0, 0.0])
		var vp := root.get_viewport_rect().size
		# a pan slides the picture sideways, so it has to be zoomed in far enough to still cover the screen
		var need := 1.0 + 2.0 * maxf(absf(float(pan[0])), absf(float(pan[1]))) + 0.02
		z = [maxf(float(z[0]), need), maxf(float(z[1]), need)]
		if _bg_tw:
			_bg_tw.kill()
		bg.pivot_offset = vp * 0.5
		bg.scale = Vector2.ONE * float(z[0])
		bg.position = Vector2.ZERO
		var dur := float(c.get("dur", 8.0))
		var tw := create_tween().set_parallel()
		_bg_tw = tw
		tw.tween_property(bg_back, "modulate:a", 1.0, 0.3)
		tw.tween_property(bg, "modulate:a", 1.0, 0.6)
		tw.tween_property(bg, "scale", Vector2.ONE * float(z[1]), dur).set_trans(Tween.TRANS_SINE)
		tw.tween_property(bg, "position", Vector2(float(pan[0]), float(pan[1])) * vp, dur).set_trans(Tween.TRANS_SINE)
	if c.has("bgOff"):
		var tw2 := create_tween().set_parallel()
		tw2.tween_property(bg, "modulate:a", 0.0, 0.6)
		tw2.tween_property(bg_back, "modulate:a", 0.0, 0.6)
		await _wait(0.6)
	if c.has("fade"):
		var tw3 := create_tween()
		tw3.tween_property(fader, "color:a", 1.0 if c.fade == "out" else 0.0, 0.6)
		await _wait(0.65)
	if c.has("title"):
		box.visible = false
		narr.text = ""
		title_l.text = str(c.title)
		sub_l.text = str(c.get("sub", ""))
		title_l.modulate.a = 0.0
		sub_l.modulate.a = 0.0
		var tw4 := create_tween().set_parallel()
		tw4.tween_property(title_l, "modulate:a", 1.0, 0.8)
		tw4.tween_property(sub_l, "modulate:a", 1.0, 1.2)
		await _wait(float(c.get("dur", 3.0)))
		var tw5 := create_tween().set_parallel()
		tw5.tween_property(title_l, "modulate:a", 0.0, 0.6)
		tw5.tween_property(sub_l, "modulate:a", 0.0, 0.6)
		await _wait(0.6)
		title_l.text = ""
		sub_l.text = ""
	if c.has("narrate"):
		box.visible = false
		Voice.speak("narrator", str(c.narrate), "calm")
		await _type_and_wait(narr, str(c.narrate))
		narr.text = ""
	if c.has("say"):
		var s: Array = c.say
		var speaker := str(s[0])
		var ch: Dictionary = GameData.characters.get(speaker, {})
		who.text = ch.get("name", speaker)
		var pth := ""
		if ch.get("face") != null:
			pth = str(ch.get("face", ""))
		if pth == "" and ResourceLoader.exists("res://assets/art/%s.jpg" % speaker.to_lower().replace(" ", "_")):
			pth = "assets/art/%s.jpg" % speaker.to_lower().replace(" ", "_")
		portrait.texture = load("res://" + pth) if pth != "" and ResourceLoader.exists("res://" + pth) else null
		portrait.visible = portrait.texture != null
		box.visible = true
		Voice.speak(ch.get("voice", speaker), str(s[1]), str(s[2]) if s.size() > 2 else "calm")
		await _type_and_wait(text, str(s[1]))
	if B:
		await _battle_cmd(c)
	if c.has("wait"):
		await _wait(float(c.wait))

## A slow roll of centred lines over whatever is on screen. A line starting with # is a heading.
func _credits(lines: Array, dur: float) -> void:
	box.visible = false
	narr.text = ""
	var holder := VBoxContainer.new()
	holder.alignment = BoxContainer.ALIGNMENT_BEGIN
	holder.add_theme_constant_override("separation", 10)
	holder.set_anchors_preset(Control.PRESET_TOP_WIDE)
	root.add_child(holder)
	for ln in lines:
		var t := str(ln)
		var head := t.begins_with("#")
		var l := _label(40 if head else 26, Color("#ffc8dc") if head else Color(0.95, 0.95, 0.98))
		l.text = t.trim_prefix("#").strip_edges()
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size = Vector2(0, 70 if head else 0)
		l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		holder.add_child(l)
	await get_tree().process_frame
	await get_tree().process_frame
	var h: float = get_viewport().get_visible_rect().size.y
	var total: float = holder.size.y + h
	holder.position.y = h
	var t0 := 0.0
	if auto:
		dur = 0.05
	while t0 < dur and not _skip:
		var dt := get_process_delta_time()
		t0 += dt * (4.0 if Input.is_action_pressed("ui_accept") else 1.0)
		holder.position.y = h - total * (t0 / dur)
		await get_tree().process_frame
	holder.queue_free()

func _unit_for(tag: String):
	if B == null:
		return null
	if tag == "player":
		return B.player
	if tag == "boss":
		return B.active_boss
	for u in B.tagged(tag):
		if not u.dead:
			return u
	return null

func _battle_cmd(c: Dictionary) -> void:
	if c.has("cam"):
		var k: Dictionary = c.cam
		B.cine_cam = {"pos": _v3(k.pos), "look": _v3(k.look), "to": _v3(k.get("to", k.pos)), "lookTo": _v3(k.get("lookTo", k.look)), "dur": float(k.get("dur", 3.0)), "t": 0.0}
		if k.get("wait", true):
			await _wait(float(k.get("dur", 3.0)))
	if c.has("camOn"):
		var u = _unit_for(str(c.camOn))
		if u:
			var yaw = deg_to_rad(float(c.get("yaw", 0.0))) + u.face
			var orbit := deg_to_rad(float(c.get("orbit", 0.0)))
			var d := float(c.get("dist", 6.0))
			var h := float(c.get("h", 2.4))
			var at: Vector3 = u.pos3() + Vector3(0, float(c.get("lookH", 1.4)), 0)
			var p0 := at + Vector3(sin(yaw) * d, h - 1.4, cos(yaw) * d)
			var p1 := at + Vector3(sin(yaw + orbit) * d, h - 1.4, cos(yaw + orbit) * d)
			B.cine_cam = {"pos": p0, "look": at, "to": p1, "lookTo": at, "dur": float(c.get("dur", 3.0)), "t": 0.0}
			if c.get("hold", false):
				await _wait(float(c.get("dur", 3.0)))
	if c.has("walk"):
		var w: Array = c.walk
		var u2 = _unit_for(str(w[0]))
		if u2:
			u2.data.erase("cine_anim")
			B.cine_walk(u2, Vector2(float(w[1]), float(w[2])), str(w[3]) if w.size() > 3 else "walk")
	if c.has("face"):
		var f: Array = c.face
		var u3 = _unit_for(str(f[0]))
		if u3:
			u3.face = atan2(float(f[1]) - u3.pos.x, float(f[2]) - u3.pos.y)
	if c.has("anim"):
		var a: Array = c.anim
		var u4 = _unit_for(str(a[0]))
		if u4 and u4.model:
			var clip := str(a[1])
			if u4.model.has_method("has_clip") and u4.model.has_clip("ual/" + clip):
				clip = "ual/" + clip
			u4.model.play(clip)
			u4.data["cine_anim"] = clip
			_acting.append(u4)
	if c.has("shake"):
		B.shake(float(c.shake))
	if c.has("flash"):
		fader.color = Color(str(c.flash))
		fader.color.a = 0.8
		var tw := create_tween()
		tw.tween_property(fader, "color:a", 0.0, 0.5)
	if c.has("music"):
		Music.set_state(str(c.music))
	if c.has("duck"):
		Music.duck(float(c.duck))
	if c.has("credits"):
		await _credits(c.credits, float(c.get("dur", 40.0)))
	if c.has("sfx"):
		B.sfx(str(c.sfx), 1.0, null)

func _v3(a) -> Vector3:
	if a is Array and a.size() >= 3:
		var p := Vector3(float(a[0]), float(a[1]), float(a[2]))
		# y is height above the ground there, so scripts don't need to know the terrain
		p.y += B.world.height_at(p.x, p.z)
		return p
	return Vector3.ZERO
