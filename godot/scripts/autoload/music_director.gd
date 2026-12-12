extends Node
## The soundtrack. Each mission (or the menus) has a "theme", and a theme has cues:
##   menu, story, explore, battle, boss, victory, defeat, plus the one-shot victory_sting.
## Tracks live in res://assets/music/<theme>_<cue>.mp3. A theme that has no recording for a cue borrows
## the "common" one, and ALIAS lets two cues share a recording. data/soundtrack.json holds each
## track's name and where it plays, for the "now playing" line and the Music Room.

signal track_changed(title: String)

const FADE := 1.8
## Cues that share a recording with another theme.
const ALIAS := {"still_battle": "haven_battle", "archive_explore": "still_explore", "rot_explore": "mire_explore",
	"forge_explore": "highland_explore", "m12_boss": "archive_boss"}
## Quiet cues pick up where they left off instead of starting again every time a fight ends.
const RESUME := ["explore", "story", "menu"]

var theme := "common"
var state := ""
var intensity := 0.0          # 0..1, set by the battle every frame
var _target_intensity := 0.0
var _players: Array[AudioStreamPlayer] = []
var _names := ["", ""]
var _active := 0
var _stinger: AudioStreamPlayer
var _missing_logged := {}
var _pos := {}
var _duck := 0.0              # dB taken off while people are talking
var _duck_to := 0.0
var tracks := {}
var _tw := [null, null]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		p.volume_db = -80
		add_child(p)
		_players.append(p)
	_stinger = AudioStreamPlayer.new()
	add_child(_stinger)
	if FileAccess.file_exists("res://data/soundtrack.json"):
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/soundtrack.json"))
		if j is Dictionary:
			tracks = j.get("TRACKS", {})

func _resolve(name: String) -> String:
	if not ResourceLoader.exists("res://assets/music/%s.mp3" % name) and ALIAS.has(name):
		name = ALIAS[name]
	return name if ResourceLoader.exists("res://assets/music/%s.mp3" % name) else ""

## The file a cue of the current theme would play ("" if there is nothing recorded for it).
func track_for(cue: String) -> String:
	var n := _resolve("%s_%s" % [theme, cue])
	if n == "":
		n = _resolve("common_%s" % cue)
	return n

func title_of(file: String) -> String:
	return str(tracks.get(file, {}).get("title", ""))

func set_theme(t: String) -> void:
	theme = t
	var s := state
	state = ""
	if s != "":
		set_state(s)

## Switch cue with a crossfade.
func set_state(s: String) -> void:
	if s == state:
		return
	state = s
	var file := track_for(s)
	if file == "":
		if not _missing_logged.has(theme + s):
			_missing_logged[theme + s] = true
			print("[music] nothing recorded for %s_%s" % [theme, s])
		_fade_out(_active)
		_names[_active] = ""
		return
	play_file(file, s in RESUME)

## Play one recording by file name. Used by set_state and by the Music Room.
func play_file(file: String, resume := false) -> void:
	if _names[_active] == file and _players[_active].playing:
		return      # already on, so let it carry on (two missions in a row with the same theme)
	var stream = load("res://assets/music/%s.mp3" % file)
	if stream == null:
		return
	if stream is AudioStreamMP3:
		stream.loop = true
	var nxt := 1 - _active
	_fade_out(_active)
	if _tw[nxt] != null and _tw[nxt].is_valid():
		_tw[nxt].kill()
	_players[nxt].stream = stream
	_players[nxt].volume_db = -40
	var from := 0.0
	if resume and _pos.has(file) and float(_pos[file]) < stream.get_length() - 8.0:
		from = float(_pos[file])
	_players[nxt].play(from)
	_names[nxt] = file
	_tw[nxt] = create_tween()
	_tw[nxt].tween_property(_players[nxt], "volume_db", _vol_db(), FADE)
	_active = nxt
	var t := title_of(file)
	if t != "":
		track_changed.emit(t)

func stop() -> void:
	_fade_out(_active)
	_names[_active] = ""
	state = ""

func stinger(name: String) -> void:
	var file := track_for(name)
	if file == "":
		return
	var s = load("res://assets/music/%s.mp3" % file)
	if s is AudioStreamMP3:
		s.loop = false
	_stinger.stream = s
	_stinger.volume_db = _vol_db() - 2.0
	_stinger.play()

func set_intensity(v: float) -> void:
	_target_intensity = clampf(v, 0.0, 1.0)

## Pull the music back while someone is speaking (0 = full, 1 = well under the voices).
func duck(amount: float) -> void:
	_duck_to = clampf(amount, 0.0, 1.0) * 9.0

func _vol_db() -> float:
	return linear_to_db(maxf(0.0001, GameData.settings.get("music_volume", 0.8))) - 4.0 - _duck

## Call after the volume setting changes.
func refresh_volume() -> void:
	if _players[_active].playing:
		_players[_active].volume_db = _vol_db()

func _fade_out(i: int) -> void:
	var p := _players[i]
	if p.playing:
		if _names[i] != "":
			_pos[_names[i]] = p.get_playback_position()
		if _tw[i] != null and _tw[i].is_valid():
			_tw[i].kill()
		_tw[i] = create_tween()
		_tw[i].tween_property(p, "volume_db", -60.0, FADE)
		_tw[i].tween_callback(p.stop)

func _process(dt: float) -> void:
	intensity = lerpf(intensity, _target_intensity, minf(1.0, dt * 0.8))
	if absf(_duck - _duck_to) > 0.05:
		_duck = move_toward(_duck, _duck_to, dt * 14.0)
		var p := _players[_active]
		if p.playing and p.volume_db > -30.0:
			p.volume_db = _vol_db()
