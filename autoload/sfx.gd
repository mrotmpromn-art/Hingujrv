extends Node

## Автозагрузка «Sfx»: процедурные звуки без внешних файлов.

var _player: AudioStreamPlayer
var _sounds := {}


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.volume_db = -6.0
	add_child(_player)
	_sounds = {
		"shot": _make_wav(0.0, 0.12, "noise"),
		"hit": _make_wav(220.0, 0.06, "sine"),
		"die": _make_wav(70.0, 0.3, "saw"),
		"pick": _make_wav(660.0, 0.08, "sine"),
		"hurt": _make_wav(110.0, 0.15, "saw"),
		"reload": _make_wav(420.0, 0.1, "sine"),
		"boss": _make_wav(60.0, 1.0, "saw"),
		"spit": _make_wav(160.0, 0.18, "saw"),
		"levelup": _make_wav(880.0, 0.15, "sine"),
	}


func play(sfx_name: String) -> void:
	if _sounds.has(sfx_name):
		_player.stream = _sounds[sfx_name]
		_player.play()


func _make_wav(freq: float, dur: float, kind: String) -> AudioStreamWAV:
	var rate := 22050
	var n := int(dur * rate)
	var bytes := PackedByteArray()
	bytes.resize(n)
	for i in n:
		var t := float(i) / float(rate)
		var env := 1.0 - float(i) / float(n)
		var v := 0.0
		match kind:
			"noise":
				v = randf_range(-1.0, 1.0)
			"saw":
				v = fposmod(freq * t, 1.0) * 2.0 - 1.0
			_:
				v = sin(TAU * freq * t)
		bytes[i] = int(clampf(v * env * 0.45, -1.0, 1.0) * 127.0) + 128
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = bytes
	return wav
