class_name Voice
extends RefCounted
## Spoken lines. Tier 1 uses the OS text-to-speech voices (Godot's DisplayServer TTS) with the
## pitch/rate profile from data/voices.json. Tier 2: if a recorded/generated clip exists at
## res://assets/voice/<speaker>/<line_hash>.ogg it plays instead (see tools/make_voice.py notes).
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

static func speak(speaker: String, text: String, mood := "battle") -> void:
	if not enabled or text == "" or DisplayServer.get_name() == "headless":
		return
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
