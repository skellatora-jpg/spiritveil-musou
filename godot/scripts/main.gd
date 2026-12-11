extends Node
## Boots straight into a battle for now (title / camp / roster screens come next).
## Command line (after `--`):
##   --mission=m1 --hero=kaede     pick the mission and hero
##   --autoplay                    a test pilot plays the mission
##   --shots=res://shots --shot-every=8   save screenshots during the run
##   --quit-after=120              quit after N seconds and print a report
##   --quality=low|high|ultra

var battle: Battle
var args := {}
var _shot_t := 0.0
var _shot_n := 0
var _t := 0.0

var title: TitleScreen
var _last := ["m1", "kaede"]

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("quality"):
		GameData.settings.quality = args.quality
	# test hooks skip the menus
	if args.has("mission") or args.has("hero") or args.has("autoplay") or args.has("photo") or args.has("boss-test"):
		_start_battle(args.get("mission", "m1"), args.get("hero", ""))
	else:
		_show_title()

func _show_title() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if battle:
		battle.queue_free()
		battle = null
	title = TitleScreen.new()
	add_child(title)
	title.start.connect(func(mid, hero):
		title.queue_free()
		title = null
		_start_battle(mid, hero))

func _start_battle(mid: String, hero: String) -> void:
	var m := GameData.mission(mid)
	if hero == "":
		hero = m.get("party", {}).get("required", ["kaede"])[0]
	_last = [mid, hero]
	battle = Battle.new()
	battle.setup(m, hero)
	battle.autoplay = args.has("autoplay")
	battle.photo = args.get("photo", "")
	add_child(battle)
	battle.finished.connect(_on_finished)
	battle.leave.connect(func(again: bool):
		if again:
			battle.queue_free()
			battle = null
			_start_battle.call_deferred(_last[0], _last[1])
		else:
			_show_title())
	if args.has("boss-test"):
		var bt := battle.spawn_boss(args["boss-test"], battle.player.pos + Vector2(0, 10))
		bt.data["test_patterns"] = true
	if battle.photo == "boss":
		var f := Vector2(sin(battle.player.face), cos(battle.player.face))
		var b := battle.spawn_boss(args.get("boss", "revenantAlpha"), battle.player.pos + f * 9.0)
		b.face = battle.player.face + PI
	if battle.photo == "crowd":
		for i in 60:
			var a := float(i) / 60.0 * TAU * 3.0
			battle.spawn_troop("revenant", battle.player.pos + Vector2(sin(a), cos(a)) * (3.5 + i * 0.25), "veil", {})

var _frames := 0

func _on_finished(victory: bool) -> void:
	if victory and not battle.autoplay:
		TitleScreen.mark_cleared(_last[0])
	print("[test] battle finished victory=%s stats=%s" % [victory, battle.stats])
	if args.has("quit-after"):
		_report()
		get_tree().quit()

func _report() -> void:
	var alive := {}
	for u in battle.units:
		if not u.dead:
			alive[u.faction] = alive.get(u.faction, 0) + 1
	if battle.active_boss and is_instance_valid(battle.active_boss):
		var b: Unit = battle.active_boss
		print("[test] boss %s at %s hp=%d state=%s act=%s stun=%.1f" % [b.unit_name, b.pos, b.hp, b.state, b.data.get("boss_act"), b.stun])
	if args.has("profile"):
		var out := []
		for k in battle.prof:
			out.append("%s avg-total=%dms worst=%dms" % [k, battle.prof[k][0] / 1000, battle.prof[k][1] / 1000])
		print("[prof] ", " | ".join(out))
		battle.prof.clear()
	var objs := []
	for o in battle.objectives:
		objs.append("%s:%s" % [o.id, "done" if o.get("done", false) else "open"])
	print("[test] t=%.1f fps=%d units=%s kos=%d objectives=%s signals=%d player=%s hp=%d state=%s projs=%d zones=%d nodes=%d" % [_t, Engine.get_frames_per_second(), alive, battle.stats.kos, objs, battle.mission_script.signals.size(), battle.player.pos, battle.player.hp, battle.player.state, battle.projs.size(), battle.zones.size(), battle.get_child_count()])

func _process(dt: float) -> void:
	_t += dt
	if args.has("menu-shot") and title:
		_frames += 1
		if _frames == 2 and args.get("menu-page", "") == "select":
			title.mode = "free"
			title._open_select()
			title._pick(args.get("pick", "rovan"))
		if _frames == 2 and args.get("menu-page", "") == "campaign":
			title.mode = "story"
			title._open_campaign()
		if _frames == 6:
			get_viewport().get_texture().get_image().save_jpg(args["menu-shot"], 0.9)
			get_tree().quit()
	if battle == null:
		return
	if battle.photo != "":
		_frames += 1
		if _frames == int(args.get("photo-frames", "6")):
			var img := get_viewport().get_texture().get_image()
			img.save_jpg(args.get("out", "/tmp/photo.jpg"), 0.9)
			get_tree().quit()
		return
	if args.has("shots"):
		_shot_t -= dt
		if _shot_t <= 0.0 and _t > 2.0:
			_shot_t = float(args.get("shot-every", "8"))
			var img := get_viewport().get_texture().get_image()
			var dir: String = args.shots
			DirAccess.make_dir_recursive_absolute(dir)
			img.save_jpg("%s/shot_%03d.jpg" % [dir, _shot_n], 0.85)
			_shot_n += 1
	if args.has("quit-after"):
		if int(_t) != int(_t - dt) and int(_t) % 10 == 0:
			_report()
		if _t >= float(args["quit-after"]):
			_report()
			get_tree().quit()
