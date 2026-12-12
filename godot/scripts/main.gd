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

var in_run := false

func _show_title(page := "") -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if battle:
		battle.queue_free()
		battle = null
	title = TitleScreen.new()
	add_child(title)
	if page == "run":
		title.open_run.call_deferred()
	title.start.connect(func(mid, hero):
		var run := title.mode == "run"
		_mode = title.mode
		title.queue_free()
		title = null
		_start_battle(mid, hero, run))

var _mode := "story"

func _start_battle(mid: String, hero: String, run := false) -> void:
	var m := GameData.mission(mid)
	if hero == "":
		hero = m.get("party", {}).get("required", ["kaede"])[0]
	_last = [mid, hero]
	in_run = run
	battle = Battle.new()
	var boons: Array = Progress.run().get("boons", []) if run else []
	battle.setup(m, hero, boons)
	if run:
		battle.enemy_hp_mul = 1.0 + 0.2 * float(Progress.run().get("stage", 0))
	battle.autoplay = args.has("autoplay")
	battle.photo = args.get("photo", "")
	battle.photo_who = args.get("who", "Orphion")
	battle.story_mode = _mode == "story" and not run
	battle.skip_intro = args.has("no-intro")
	add_child(battle)
	battle.finished.connect(_on_finished)
	if run:
		battle.hud.end_hint = "Enter or Esc to carry on"
	battle.leave.connect(func(again: bool):
		if in_run:
			_show_title("run")
		elif again:
			var go: Array = _last
			var nxt: String = battle.next_mission()
			if battle.won and _mode == "story" and nxt != "":
				# straight on to the next chapter, as whoever that chapter belongs to
				var req: Array = GameData.mission(nxt).get("party", {}).get("required", [])
				go = [nxt, req[0] if req.size() > 0 else _last[1]]
			elif battle.won and _mode == "story":
				_show_title()
				return
			battle.queue_free()
			battle = null
			_start_battle.call_deferred(go[0], go[1])
		else:
			_show_title())
	if args.has("scene-test"):
		var sp: Vector2 = battle.player.pos
		var test_scene := [
			{"camOn": "player", "dist": 3.2, "h": 1.7, "yaw": 0, "orbit": 25, "dur": 14, "lookH": 1.2},
			{"anim": ["player", "talk"]}, {"wait": 2.0},
			{"anim": ["player", "arms_folded"]}, {"wait": 2.0},
			{"anim": ["player", "no"]}, {"wait": 2.0},
			{"anim": ["player", "kneel"]}, {"wait": 2.0},
			{"anim": ["player", "cast"]}, {"wait": 1.5},
			{"anim": ["player", "sword_combo"]}, {"wait": 2.5},
			{"walk": ["player", sp.x + 6, sp.y + 6, "walk_formal"]}, {"wait": 2.0},
		]
		(func(): battle.play_scene(test_scene)).call_deferred()
	if args.has("fx-test"):
		for i in 16:
			var a2 := float(i) / 16.0 * TAU
			battle.spawn_troop("revenant", battle.player.pos + Vector2(sin(a2), cos(a2)) * (2.5 + (i % 3)), "veil", {})
	if args.has("boss-test"):
		var bt = battle.spawn_boss(args["boss-test"], battle.player.pos + Vector2(0, 10))
		bt.data["test_patterns"] = true
	if battle.photo == "boss" or (battle.photo == "who" and args.has("boss")):
		var f := Vector2(sin(battle.player.face), cos(battle.player.face))
		var b = battle.spawn_boss(args.get("boss", "revenantAlpha"), battle.player.pos + f * 9.0)
		b.face = battle.player.face + PI
	if battle.photo == "haven":
		var pf := Vector2(sin(battle.player.face), cos(battle.player.face))
		var pr := Vector2(pf.y, -pf.x)
		for i in 10:
			battle.spawn_troop("havenArcher" if i % 4 == 3 else "havenFootman", battle.player.pos + pf * (3.0 + (i / 5) * 2.2) + pr * ((i % 5) - 2.0) * 1.5, "haven", {"force": true})
		for i in 3:
			battle.spawn_troop("compactMilitia", battle.player.pos + pf * 1.2 + pr * (i - 1.0) * 1.6, "compact", {"force": true})
		battle.photo = "crowd"
	if battle.photo == "crowd":
		for i in 60:
			var a := float(i) / 60.0 * TAU * 3.0
			battle.spawn_troop(args.get("troop", "revenant"), battle.player.pos + Vector2(sin(a), cos(a)) * (3.5 + i * 0.25), args.get("faction", "veil"), {})

var _frames := 0

func _on_finished(victory: bool) -> void:
	if not battle.autoplay:
		_bank(victory)
	print("[test] battle finished victory=%s stats=%s" % [victory, battle.stats])
	if args.has("quit-after"):
		_report()
		get_tree().quit()

## Shards and relics go into the save; runs move on a stage or end.
func _bank(victory: bool) -> void:
	var st: Dictionary = battle.stats
	Progress.add_shards(int(st.shards))
	for rid in st.relics:
		Progress.give_relic(rid)
	if not in_run:
		if victory:
			Progress.mark_cleared(_last[0])
		return
	var r := Progress.run()
	if r.is_empty():
		return
	if not victory:
		Progress.set_v("last_run", {"result": "fell", "stage": int(r.stage) + 1})
		Progress.set_run({})
		return
	r.stage = int(r.stage) + 1
	if r.stage >= Progress.RUN_STAGES:
		# a full clear pays out: bonus shards and a relic you don't have yet
		Progress.add_shards(60)
		var rid := Progress.roll_relic(2)
		if rid != "":
			Progress.give_relic(rid)
			battle.hud.toast("Run cleared. Relic: " + str(Progress.relic(rid).get("name", "")), "good")
		Progress.set_v("last_run", {"result": "cleared it", "stage": Progress.RUN_STAGES})
		Progress.set_run({})
		return
	Progress.offer_boons(r)

func _report() -> void:
	var alive := {}
	for u in battle.units:
		if not u.dead:
			alive[u.faction] = alive.get(u.faction, 0) + 1
	var civs := []
	for cu in battle.units:
		if not cu.dead and cu.kind == "civ":
			civs.append("(%d,%d)" % [int(cu.pos.x), int(cu.pos.y)])
	if civs.size() > 0:
		print("[test] civs ", " ".join(civs))
		for cu in battle.units:
			if not cu.dead and cu.kind == "civ":
				var nh = battle.nearest_hostile(cu, 8.0)
				if nh != null:
					print("[test] civ at %s cowers from %s kind=%s troop=%s hp=%d at %s y=%.1f state=%s" % [cu.pos, nh.unit_name, nh.kind, nh.troop_id, nh.hp, nh.pos, nh.y, nh.state])
				break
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
			title._spin_to(TitleScreen.ROSTER.find(args.get("pick", "rovan")))
		if _frames == 2 and args.get("menu-page", "") == "settings":
			title._show("settings")
		if _frames == 2 and args.get("menu-page", "") == "music":
			title._show("music")
		if _frames == 2 and args.get("menu-page", "") == "camp":
			title._open_camp()
		if _frames == 2 and args.get("menu-page", "") == "run":
			title.open_run()
		if _frames == 2 and args.get("menu-page", "") == "campaign":
			title.mode = "story"
			title._open_campaign()
		if _frames == 14:
			get_viewport().get_texture().get_image().save_jpg(args["menu-shot"], 0.9)
			get_tree().quit()
	if battle == null:
		return
	if battle.photo != "":
		_frames += 1
		if args.has("rag-test"):
			# cut down everyone standing near the hero, then photograph the bodies in the air and on the ground
			if _frames == 10:
				for u in battle.units.duplicate():
					if u != battle.player and not u.dead and u.kind == "soldier" and u.pos.distance_to(battle.player.pos) < 14.0:
						battle.kill(u, battle.player)
				print("[rag] active bodies ", Ragdoll.active)
			for k in [12, 14, 18, 30]:
				if _frames == k:
					get_viewport().get_texture().get_image().save_jpg("/tmp/ragshot_%d.jpg" % k, 0.9)
			if _frames == 31:
				get_tree().quit()
			return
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
