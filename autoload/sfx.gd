extends Node

## Автозагрузка «Sfx»: процедурные звуки без внешних файлов.
## Мягкие огибающие (плавная атака + затухание), скольжение частоты, тише.
## У каждого из 10 оружий свой тембр выстрела (w{i}_shot) и перезарядки (w{i}_reload),
## плюс пул плееров, чтобы очереди минигана не обрезали друг друга.

var _players: Array = []
var _pi := 0
var _sounds := {}
var volume_mult := 1.0


func _ready() -> void:
	for k in 5:
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_players.append(p)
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
		"w0_shot": _make_wav(1300.0, 250.0, 0.07, "crack", 0.30),
		"w0_reload": _make_wav(900.0, 0.0, 0.14, "clicks", 0.20, 2),
		"w1_shot": _make_wav(420.0, 70.0, 0.24, "boom", 0.34),
		"w1_reload": _make_wav(600.0, 0.0, 0.22, "pump", 0.24, 2),
		"w2_shot": _make_wav(1000.0, 220.0, 0.06, "crack", 0.28),
		"w2_reload": _make_wav(700.0, 0.0, 0.18, "clicks", 0.20, 3),
		"w3_shot": _make_wav(600.0, 90.0, 0.2, "boom", 0.34),
		"w3_reload": _make_wav(1100.0, 0.0, 0.2, "bolt", 0.22, 2),
		"w4_shot": _make_wav(850.0, 180.0, 0.07, "crack", 0.28),
		"w4_reload": _make_wav(500.0, 0.0, 0.24, "clicks", 0.20, 3),
		"w5_shot": _make_wav(150.0, 35.0, 0.3, "thump", 0.34),
		"w5_reload": _make_wav(300.0, 0.0, 0.2, "clicks", 0.22, 2),
		"w6_shot": _make_wav(2000.0, 150.0, 0.12, "zap", 0.26),
		"w6_reload": _make_wav(180.0, 950.0, 0.35, "charge", 0.20),
		"w7_shot": _make_wav(950.0, 200.0, 0.05, "crack", 0.28),
		"w7_reload": _make_wav(800.0, 0.0, 0.16, "clicks", 0.20, 2),
		"w8_shot": _make_wav(2600.0, 60.0, 0.22, "zap", 0.30),
		"w8_reload": _make_wav(140.0, 1300.0, 0.5, "charge", 0.20),
		"w9_shot": _make_wav(220.0, 1100.0, 0.45, "whoosh", 0.30),
		"w9_reload": _make_wav(260.0, 0.0, 0.28, "clicks", 0.22, 3),
	}


func _next_player() -> AudioStreamPlayer:
	_pi = (_pi + 1) % _players.size()
	return _players[_pi]


func play(sfx_name: String) -> void:
	if _sounds.has(sfx_name):
		var p: AudioStreamPlayer = _next_player()
		p.volume_db = -8.0 + linear_to_db(clampf(volume_mult, 0.05, 3.0))
		p.stream = _sounds[sfx_name]
		p.play()


func play_shot(weapon_index: int) -> void:
	play("w%d_shot" % clampi(weapon_index, 0, 9))


func play_reload(weapon_index: int) -> void:
	play("w%d_reload" % clampi(weapon_index, 0, 9))


func _make_wav(f0: float, f1: float, dur: float, kind: String, vol: float, count := 0) -> AudioStreamWAV:
	var rate := 22050
	var n := int(dur * rate)
	var bytes := PackedByteArray()
	bytes.resize(n)
	var phase := 0.0
	var nclicks := maxi(1, count)
	for i in n:
		var t := float(i) / float(n)
		var v := 0.0
		if kind == "clicks" or kind == "pump" or kind == "bolt":
			var seg := fposmod(t * float(nclicks), 1.0)
			var cl := 0.0
			if seg < 0.22:
				var cs := seg / 0.22
				var cf := f0 * (0.8 + 0.4 * cs)
				cl = (1.0 - cs) * (1.0 if fposmod(cf * 0.01 * float(i), 2.0) < 1.0 else -1.0)
			if kind == "clicks":
				v = cl
			elif kind == "pump":
				v = cl * 0.7 + randf_range(-1.0, 1.0) * cl * 0.5
			else:
				v = cl * 0.9 + randf_range(-1.0, 1.0) * cl * 0.3
		else:
			var f := lerpf(f0, f1, t)
			phase += TAU * f / float(rate)
			match kind:
				"noise":
					v = randf_range(-1.0, 1.0) * (1.0 - t * 0.6)
				"sine":
					v = sin(phase)
				"saw":
					v = fposmod(phase / TAU, 1.0) * 2.0 - 1.0
				"arp":
					v = sin(phase) * (0.65 + 0.35 * sin(TAU * 7.0 * t))
				"crack":
					v = randf_range(-1.0, 1.0) * pow(1.0 - t, 1.6) + sin(phase) * 0.25 * (1.0 - t)
				"boom":
					v = sin(phase) * 0.7 + randf_range(-1.0, 1.0) * 0.45 * pow(1.0 - t, 1.2)
				"thump":
					v = sin(phase) * 0.9 + randf_range(-1.0, 1.0) * 0.3 * pow(1.0 - t, 2.0)
				"zap":
					v = (fposmod(phase / TAU, 1.0) * 2.0 - 1.0) * (0.55 + 0.45 * sin(TAU * 33.0 * t))
				"charge":
					v = sin(phase) * (0.6 + 0.4 * sin(TAU * 11.0 * t))
				"whoosh":
					var swell := sin(PI * minf(t * 1.25, 1.0))
					v = randf_range(-1.0, 1.0) * swell + sin(phase) * 0.3 * swell
		var atk := minf(t / 0.015, 1.0)
		var env := atk * (1.0 - t)
		env *= env
		if kind == "whoosh":
			env = atk * (1.0 - t * 0.7)
		bytes[i] = int(clampf(v * env * vol, -1.0, 1.0) * 127.0) + 128
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = bytes
	return wav
