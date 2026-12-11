class_name SFX
extends Node
## Placeholder combat sounds synthesised at startup (noise + tone envelopes), so hits and
## swings have feedback before real recorded/library SFX are dropped into res://assets/sfx/.
## Any file named res://assets/sfx/<name>.(ogg|wav) replaces the synthesised version.

const RATE := 22050
var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _i := 0
var _last := {}

func _ready() -> void:
	for i in 16:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_streams["swing"] = _noise(0.16, 2400.0, 0.5, true)
	_streams["heavy"] = _noise(0.28, 900.0, 0.8, true)
	_streams["hit"] = _mix(_noise(0.09, 3200.0, 0.7, false), _tone(0.08, 180.0, 0.6))
	_streams["crit"] = _mix(_noise(0.14, 4200.0, 0.8, false), _tone(0.12, 120.0, 0.8))
	_streams["clang"] = _mix(_tone(0.35, 1320.0, 0.35), _tone(0.35, 1975.0, 0.25))
	_streams["boom"] = _mix(_noise(0.7, 260.0, 1.0, false), _tone(0.6, 48.0, 0.9))
	_streams["dodge"] = _noise(0.2, 1500.0, 0.35, true)
	_streams["hurt"] = _mix(_noise(0.12, 1800.0, 0.6, false), _tone(0.12, 140.0, 0.6))
	_streams["capture"] = _arp([523.0, 659.0, 784.0, 1046.0], 0.09, 0.4)
	_streams["alert"] = _arp([392.0, 311.0, 392.0, 311.0], 0.12, 0.35)
	_streams["ui"] = _tone(0.08, 880.0, 0.25)
	_streams["loot"] = _arp([880.0, 1318.0], 0.07, 0.3)
	_streams["musou"] = _mix(_noise(0.9, 700.0, 0.7, true), _arp([196.0, 294.0, 392.0, 587.0], 0.15, 0.5))
	_streams["fire"] = _noise(0.4, 1100.0, 0.5, false)
	_streams["ice"] = _mix(_noise(0.25, 6000.0, 0.4, false), _tone(0.3, 2637.0, 0.2))
	_streams["arrow"] = _noise(0.12, 5000.0, 0.35, true)
	_streams["howl"] = _sweep(0.9, 300.0, 520.0, 0.45)
	_streams["still"] = _sweep(0.7, 900.0, 400.0, 0.3)
	for n in _streams.keys():
		for ext in ["ogg", "wav"]:
			var path := "res://assets/sfx/%s.%s" % [n, ext]
			if ResourceLoader.exists(path):
				_streams[n] = load(path)

func play(n: String, v := 1.0) -> void:
	if not _streams.has(n):
		n = "hit" if n in ["thud"] else "swing"
	# don't stack the same sound more than ~25 times a second
	var now := Time.get_ticks_msec()
	if now - int(_last.get(n, 0)) < 40:
		return
	_last[n] = now
	var p := _players[_i]
	_i = (_i + 1) % _players.size()
	p.stream = _streams[n]
	p.volume_db = linear_to_db(clampf(v, 0.0, 1.0) * 0.7)
	p.pitch_scale = randf_range(0.92, 1.08)
	p.play()

func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w

func _env(t: float, dur: float) -> float:
	var a := clampf(t / 0.008, 0.0, 1.0)
	return a * pow(1.0 - t / dur, 2.2)

func _noise(dur: float, cutoff: float, amp: float, sweep: bool) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var c := cutoff * (1.0 + (1.0 - t / dur) * 1.5 if sweep else 1.0)
		var k := clampf(TAU * c / RATE, 0.0, 1.0)
		lp += (randf_range(-1, 1) - lp) * k
		s[i] = lp * amp * 2.0 * _env(t, dur)
	return _wav(s)

func _tone(dur: float, f: float, amp: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / RATE
		s[i] = sin(TAU * f * t) * amp * _env(t, dur)
	return _wav(s)

func _sweep(dur: float, f0: float, f1: float, amp: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		ph += TAU * lerpf(f0, f1, t / dur) / RATE
		s[i] = (sin(ph) + 0.3 * sin(ph * 2.01)) * amp * sin(PI * t / dur)
	return _wav(s)

func _arp(notes: Array, step: float, amp: float) -> AudioStreamWAV:
	var dur := step * notes.size() + 0.25
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / RATE
		var k := mini(int(t / step), notes.size() - 1)
		var lt := t - k * step
		s[i] = (sin(TAU * notes[k] * t) + 0.25 * sin(TAU * notes[k] * 2.0 * t)) * amp * exp(-lt * 9.0)
	return _wav(s)

func _mix(a: AudioStreamWAV, b: AudioStreamWAV) -> AudioStreamWAV:
	var n := maxi(a.data.size(), b.data.size()) / 2
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var x := 0.0
		if i * 2 < a.data.size():
			x += a.data.decode_s16(i * 2) / 32000.0
		if i * 2 < b.data.size():
			x += b.data.decode_s16(i * 2) / 32000.0
		s[i] = x * 0.8
	return _wav(s)
