extends Node

## Автозагрузка «Sfx»: процедурные звуки без внешних файлов.
## Мягкие огибающие (плавная атака + затухание), скольжение частоты, тише.

var _player: AudioStreamPlayer
var _sounds := {}
var _last_played := {}


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.volume_db = -8.0
	add_child(_player)
	_sounds = {
		"shot": _make_wav(900.0, 200.0, 0.08, "noise", 0.30),
		"boom": _make_wav(130.0, 30.0, 0.3, "noise", 0.32),
		"hit": _make_wav(340.0, 190.0, 0.07, "sine", 0.22),
		"die": _make_wav(150.0, 45.0, 0.32, "sine", 0.30),
		"pick": _make_wav(520.0, 760.0, 0.09, "sine", 0.20),
		"hurt": _make_wav(220.0, 90.0, 0.16, "sine", 0.26),
		"reload": _make_wav(300.0, 430.0, 0.08, "sine", 0.18),
		"heal": _make_wav(620.0, 920.0, 0.12, "sine", 0.18),
		"boss": _make_wav(85.0, 50.0, 0.9, "saw", 0.22),
		"spit": _make_wav(520.0, 140.0, 0.14, "sine", 0.18),
		"levelup": _make_wav(440.0, 880.0, 0.24, "arp", 0.20),
	}


func play(sfx_name: String, forwarded := false) -> void:
	if Net.active:
		if Net.is_host and not forwarded:
			Net.send_sfx(sfx_name)
		elif forwarded and not Net.is_host:
			var now := Time.get_ticks_msec()
			if _last_played.has(sfx_name) and now - int(_last_played[sfx_name]) < 90:
				return
	_last_played[sfx_name] = Time.get_ticks_msec()
	if _sounds.has(sfx_name):
		_player.stream = _sounds[sfx_name]
		_player.play()


func _make_wav(f0: float, f1: float, dur: float, kind: String, vol: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(dur * rate)
	var bytes := PackedByteArray()
	bytes.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / float(n)
		var f := lerpf(f0, f1, t)
		phase += TAU * f / float(rate)
		var v := 0.0
		match kind:
			"noise":
				v = randf_range(-1.0, 1.0) * (1.0 - t * 0.6)
			"sine":
				v = sin(phase)
			"saw":
				v = fposmod(phase / TAU, 1.0) * 2.0 - 1.0
			"arp":
				v = sin(phase) * (0.65 + 0.35 * sin(TAU * 7.0 * t))
		var atk := minf(t / 0.015, 1.0)
		var env := atk * (1.0 - t)
		env *= env
		bytes[i] = int(clampf(v * env * vol, -1.0, 1.0) * 127.0) + 128
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = bytes
	return wav
