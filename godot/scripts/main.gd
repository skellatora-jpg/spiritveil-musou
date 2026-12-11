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

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("quality"):
		GameData.settings.quality = args.quality
	var m := GameData.mission(args.get("mission", "m1"))
	var hero: String = args.get("hero", m.get("party", {}).get("required", ["kaede"])[0])
	battle = Battle.new()
	battle.setup(m, hero)
	battle.autoplay = args.has("autoplay")
	battle.photo = args.get("photo", "")
	add_child(battle)
	battle.finished.connect(_on_finished)
	if battle.photo == "crowd":
		for i in 14:
			var a := float(i) / 14.0 * TAU
			battle.spawn_troop("revenant", battle.player.pos + Vector2(sin(a), cos(a)) * (3.5 + (i % 3)), "veil", {})

var _frames := 0

func _on_finished(victory: bool) -> void:
	print("[test] battle finished victory=%s stats=%s" % [victory, battle.stats])
	if args.has("quit-after"):
		_report()
		get_tree().quit()

func _report() -> void:
	var alive := {}
	for u in battle.units:
		if not u.dead:
			alive[u.faction] = alive.get(u.faction, 0) + 1
	if battle.active_boss:
		var b: Unit = battle.active_boss
		print("[test] boss %s at %s hp=%d state=%s act=%s stun=%.1f" % [b.unit_name, b.pos, b.hp, b.state, b.data.get("boss_act"), b.stun])
	var objs := []
	for o in battle.objectives:
		objs.append("%s:%s" % [o.id, "done" if o.get("done", false) else "open"])
	print("[test] t=%.1f fps=%d units=%s kos=%d objectives=%s signals=%d player=%s hp=%d state=%s" % [_t, Engine.get_frames_per_second(), alive, battle.stats.kos, objs, battle.mission_script.signals.size(), battle.player.pos, battle.player.hp, battle.player.state])

func _process(dt: float) -> void:
	_t += dt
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
