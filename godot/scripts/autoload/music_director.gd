extends Node
## Adaptive music. Each mission (or menu/story scene) has a "theme" with cues:
##   explore, battle, boss, victory, defeat, story
## Tracks live in res://assets/music/<theme>_<cue>.(ogg|mp3). A cue can also have a "_hi" layer
## (same length, recorded as a stem) that fades in with combat intensity, so the music swells
## when the fight gets heavy instead of hard-switching tracks.
## Generate the files with tools/make_music.py (ElevenLabs Music API) from data/music_cues.json.

const FADE := 1.6

var theme := "menu"
var state := ""
var intensity := 0.0          # 0..1, set by the battle every frame
var _target_intensity := 0.0
var _players: Array[AudioStreamPlayer] = []
var _hi: Array[AudioStreamPlayer] = []
var _active := 0
var _stinger: AudioStreamPlayer
var _missing_logged := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		p.volume_db = -80
		add_child(p)
		_players.append(p)
		var h := AudioStreamPlayer.new()
		h.volume_db = -80
		add_child(h)
		_hi.append(h)
	_stinger = AudioStreamPlayer.new()
	add_child(_stinger)

func _find(name: String) -> AudioStream:
	for ext in ["ogg", "mp3", "wav"]:
		var path := "res://assets/music/%s.%s" % [name, ext]
		if ResourceLoader.exists(path):
			var s = load(path)
			if s is AudioStreamOggVorbis or s is AudioStreamMP3:
				s.loop = true
			return s
	return null

func set_theme(t: String) -> void:
	theme = t
	var s := state
	state = ""
	if s != "":
		set_state(s)

## Switch cue with a crossfade. Falls back to the shared "common" theme if the mission has none.
func set_state(s: String) -> void:
	if s == state:
		return
	state = s
	var stream := _find("%s_%s" % [theme, s])
	var hi := _find("%s_%s_hi" % [theme, s])
	if stream == null:
		stream = _find("common_%s" % s)
		hi = _find("common_%s_hi" % s)
	if stream == null:
		if not _missing_logged.has(theme + s):
			_missing_logged[theme + s] = true
			print("[music] no track yet for %s_%s (run tools/make_music.py)" % [theme, s])
		_fade_out(_active)
		return
	var nxt := 1 - _active
	_players[nxt].stream = stream
	_players[nxt].volume_db = -40
	_players[nxt].play()
	_hi[nxt].stream = hi
	if hi:
		_hi[nxt].volume_db = -80
		_hi[nxt].play()
	_fade(_players[nxt], _vol_db(), FADE)
	_fade_out(_active)
	_active = nxt

func stinger(name: String) -> void:
	var s := _find("%s_%s" % [theme, name])
	if s == null:
		s = _find("common_%s" % name)
	if s:
		if s is AudioStreamOggVorbis or s is AudioStreamMP3:
			s.loop = false
		_stinger.stream = s
		_stinger.volume_db = _vol_db()
		_stinger.play()

func set_intensity(v: float) -> void:
	_target_intensity = clampf(v, 0.0, 1.0)

func _vol_db() -> float:
	return linear_to_db(maxf(0.0001, GameData.settings.get("music_volume", 0.8)))

func _fade(p: AudioStreamPlayer, to_db: float, t: float) -> void:
	var tw := create_tween()
	tw.tween_property(p, "volume_db", to_db, t)

func _fade_out(i: int) -> void:
	for p in [_players[i], _hi[i]]:
		if p.playing:
			var tw := create_tween()
			tw.tween_property(p, "volume_db", -60.0, FADE)
			tw.tween_callback(p.stop)

func _process(dt: float) -> void:
	intensity = lerpf(intensity, _target_intensity, minf(1.0, dt * 0.8))
	var h := _hi[_active]
	if h.playing and h.stream:
		var base := _vol_db()
		h.volume_db = lerpf(-60.0, base, clampf((intensity - 0.35) / 0.5, 0.0, 1.0))
		# keep the stem locked to the main track
		var main := _players[_active]
		if main.playing and absf(h.get_playback_position() - main.get_playback_position()) > 0.08:
			h.seek(main.get_playback_position())
