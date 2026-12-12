class_name Voice
extends RefCounted
## Spoken lines. A clip made by tools/make_voice.py plays if there is one for the line
## (res://assets/voice/<key>.mp3). Otherwise the computer's own text-to-speech reads it, with the
## pitch and rate profile from data/voices.json.
## TTS has to be switched on in Project Settings > Audio > General > Text to Speech.

static var enabled := true
static var _voices: Array = []

static func _pick(profile: Dictionary) -> String:
	if _voices.is_empty():
		_voices = DisplayServer.tts_get_voices()
	if _voices.is_empty():
		return ""
	var want: String = profile.get("gender", "")
	for v in _voices:
		var nm: String = str(v.get("name", "")).to_lower()
		if want == "female" and ("female" in nm or "zira" in nm or "hazel" in nm or "susan" in nm):
			return v.id
		if want == "male" and ("male" in nm and not "female" in nm or "david" in nm or "george" in nm or "mark" in nm):
			return v.id
	return _voices[0].id

static var _player: AudioStreamPlayer

## The recorded clip for a line, if tools/make_voice.py has made one.
static func clip_path(speaker: String, text: String) -> String:
	var who: String = str(GameData.characters.get(speaker, {}).get("voice", speaker)).to_lower()
	return "res://assets/voice/%s.mp3" % (who + "|" + text).md5_text().substr(0, 16)

## Length of the clip that is speaking now (0 if nothing recorded is playing).
static func clip_length() -> float:
	if _player != null and is_instance_valid(_player) and _player.playing and _player.stream != null:
		return _player.stream.get_length()
	return 0.0

static func stop() -> void:
	if _player != null and is_instance_valid(_player):
		_player.stop()
	if DisplayServer.get_name() != "headless" and DisplayServer.tts_is_speaking():
		DisplayServer.tts_stop()

static func speak(speaker: String, text: String, mood := "battle") -> void:
	if not enabled or text == "" or DisplayServer.get_name() == "headless":
		return
	# recorded voice first
	var path := clip_path(speaker, text)
	if ResourceLoader.exists(path):
		if _player == null or not is_instance_valid(_player):
			_player = AudioStreamPlayer.new()
			_player.process_mode = Node.PROCESS_MODE_ALWAYS
			(Engine.get_main_loop() as SceneTree).root.add_child(_player)
		var st = load(path)
		if st is AudioStreamMP3:
			st.loop = false
		_player.stream = st
		_player.volume_db = linear_to_db(maxf(0.0001, GameData.settings.get("voice_volume", 1.0))) + 3.0
		_player.play()
		return
	# anything not recorded falls back to the computer's own voice
	if not ProjectSettings.get_setting("audio/general/text_to_speech", false):
		return
	var prof: Dictionary = GameData.voices.get(speaker, {})
	var m: Dictionary = GameData.moods.get(mood, {})
	var id := _pick(prof)
	if id == "":
		return
	var pitch := clampf(float(prof.get("pitch", 1.0)) * float(m.get("pitch", 1.0)), 0.0, 2.0)
	var rate := clampf(float(prof.get("rate", 1.0)) * float(m.get("rate", 1.0)), 0.1, 10.0)
	DisplayServer.tts_stop()
	DisplayServer.tts_speak(text, id, 80, pitch, rate)
