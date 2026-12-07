extends Node

## Автозагрузка «Sfx»: процедурные звуки без внешних файлов.
## Мягкие огибающие (плавная атака + затухание), скольжение частоты, тише.
## У каждого из 10 оружий свой тембр выстрела (w{i}_shot) и перезарядки (w{i}_reload),
## плюс пул плееров, чтобы очереди минигана не обрезали друг друга.
## Отдельные плееры для музыки заставки (луп) и игровых эмбиентов (ветер/дождь/землетрясение/пещера),
## а также ~20 одноразовых эффектов (рычание, рывок, шоквейв, заморозка, огонь, молния, телеграф и т.д.).

var _players: Array = []
var _pi := 0
var _sounds := {}
var volume_mult := 1.0
var music_volume := 0.35
var ambient_volume := 0.3

var _music_player: AudioStreamPlayer = null
var _ambient_player: AudioStreamPlayer = null
var _loops := {}
var _current_ambient := ""
var _last_played := {}


func _ready() -> void:
	for k in 5:
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_players.append(p)
	_music_player = AudioStreamPlayer.new()
	_music_player.volume_db = linear_to_db(music_volume)
	add_child(_music_player)
	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.volume_db = linear_to_db(ambient_volume)
	add_child(_ambient_player)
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
		"growl": _make_wav(95.0, 55.0, 0.7, "growl", 0.26),
		"shuffle": _make_wav(180.0, 0.0, 0.16, "steps", 0.16, 3),
		"zatk": _make_wav(300.0, 110.0, 0.3, "snarl", 0.26),
		"squish": _make_wav(340.0, 70.0, 0.28, "squish", 0.28),
		"dash": _make_wav(260.0, 1200.0, 0.22, "whoosh", 0.24),
		"shock": _make_wav(60.0, 18.0, 0.6, "boom", 0.36),
		"freeze": _make_wav(1500.0, 2400.0, 0.3, "crystal", 0.20),
		"burn": _make_wav(240.0, 160.0, 0.4, "flame", 0.20),
		"thunder": _make_wav(1400.0, 120.0, 0.35, "zap", 0.30),
		"dry": _make_wav(1100.0, 0.0, 0.07, "clicks", 0.16, 1),
		"warn": _make_wav(880.0, 660.0, 0.22, "beep", 0.20),
		"heart": _make_wav(64.0, 40.0, 0.24, "thump", 0.30),
		"death": _make_wav(280.0, 40.0, 1.0, "fall", 0.30),
		"respawn": _make_wav(220.0, 880.0, 0.7, "rise", 0.26),
		"fanfare": _make_wav(523.0, 1046.0, 1.1, "fanfare", 0.26),
		"buff": _make_wav(700.0, 1400.0, 0.35, "arp", 0.22),
		"ui": _make_wav(680.0, 540.0, 0.06, "sine", 0.14),
	}
	_loops = {
		"music": _make_loop(16.0, "music", 0.5),
		"wind": _make_loop(8.0, "wind", 0.4),
		"rain": _make_loop(6.0, "rain", 0.45),
		"quake": _make_loop(5.0, "quake", 0.5),
		"cave": _make_loop(10.0, "cave", 0.45),
	}


func _process(_delta: float) -> void:
	var st: int = Game.state
	if st == Game.State.MENU:
		_set_music(true)
		_set_ambient("")
	elif st == Game.State.PLAY or st == Game.State.STORY or st == Game.State.DEATH or st == Game.State.INTERLUDE:
		_set_music(false)
		if Game.anomaly_type == "rain":
			_set_ambient("rain")
		elif Game.anomaly_type == "quake":
			_set_ambient("quake")
		elif bool(Game.loc().dark):
			_set_ambient("cave")
		else:
			_set_ambient("wind")
	else:
		_set_music(false)
		_set_ambient("")


func _next_player() -> AudioStreamPlayer:
	_pi = (_pi + 1) % _players.size()
	return _players[_pi]


func play(sfx_name: String, min_interval := 0.0) -> void:
	if not _sounds.has(sfx_name):
		return
	if min_interval > 0.0:
		var now := Time.get_ticks_msec() / 1000.0
		if _last_played.has(sfx_name) and now - float(_last_played[sfx_name]) < min_interval:
			return
		_last_played[sfx_name] = now
	var p: AudioStreamPlayer = _next_player()
	p.volume_db = -8.0 + linear_to_db(clampf(volume_mult, 0.05, 3.0))
	p.stream = _sounds[sfx_name]
	p.play()


func play_shot(weapon_index: int) -> void:
	play("w%d_shot" % clampi(weapon_index, 0, 9))


func play_reload(weapon_index: int) -> void:
	play("w%d_reload" % clampi(weapon_index, 0, 9))


func _set_music(on: bool) -> void:
	if on and _music_player.stream == null:
		_music_player.stream = _loops["music"]
		_music_player.play()
	elif not on and _music_player.playing:
		_music_player.stop()
		_music_player.stream = null


func _set_ambient(loop_name: String) -> void:
	if loop_name == _current_ambient:
		return
	_current_ambient = loop_name
	if loop_name == "" or not _loops.has(loop_name):
		_ambient_player.stop()
		_ambient_player.stream = null
		return
	_ambient_player.stream = _loops[loop_name]
	_ambient_player.play()


## Бесшовный луп: все осцилляторы кратны 1/dur, шум сшит круговым кроссфейдом на стыке.
func _make_loop(dur: float, kind: String, vol: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(dur * rate)
	var bytes := PackedByteArray()
	bytes.resize(n)
	var base := 1.0 / dur
	for i in n:
		var t := float(i) / float(rate)
		var v := 0.0
		match kind:
			"music":
				var lfo := sin(TAU * base * 2.0 * t)
				var lfo2 := sin(TAU * base * 5.0 * t + 1.7)
				v += sin(TAU * 55.0 * t) * 0.30
				v += sin(TAU * 55.6 * t) * 0.22
				v += sin(TAU * (82.5 + 1.5 * lfo) * t) * (0.12 + 0.05 * lfo2)
				v += sin(TAU * (110.0 + 2.0 * lfo2) * t) * (0.10 + 0.04 * lfo)
				v += sin(TAU * 164.8 * t) * 0.05 * (0.5 + 0.5 * lfo2)
				v += randf_range(-1.0, 1.0) * 0.05
			"wind":
				var swell := 0.55 + 0.45 * sin(TAU * base * 3.0 * t) * sin(TAU * base * 7.0 * t + 0.9)
				v += randf_range(-1.0, 1.0) * 0.6 * swell
				v += sin(TAU * (60.0 + 20.0 * sin(TAU * base * 2.0 * t)) * t) * 0.12 * swell
			"rain":
				var drip := 0.0
				if fposmod(t * base * 120.0, 1.0) < 0.02:
					drip = randf_range(0.3, 1.0)
				v += randf_range(-1.0, 1.0) * 0.35
				v += sin(TAU * 900.0 * t) * drip * 0.25
			"quake":
				var rum := sin(TAU * 32.0 * t) * 0.5 + sin(TAU * 47.0 * t) * 0.35
				v += rum * (0.7 + 0.3 * sin(TAU * base * 4.0 * t))
				v += randf_range(-1.0, 1.0) * 0.25
			"cave":
				var drone := sin(TAU * 48.0 * t) * 0.25 + sin(TAU * 72.2 * t) * 0.18
				var dripp := 0.0
				if fposmod(t * base * 16.0, 1.0) < 0.015:
					dripp = sin(TAU * 1200.0 * t) * randf_range(0.2, 0.5)
				v += drone * (0.7 + 0.3 * sin(TAU * base * 3.0 * t + 2.1))
				v += dripp
				v += randf_range(-1.0, 1.0) * 0.04
		bytes[i] = int(clampf(v * vol, -1.0, 1.0) * 127.0) + 128
	_seam_blend(bytes, n, int(0.4 * rate))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = bytes
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	return wav


## Круговой кроссфейд стыка: последние fade сэмплов подмешиваются к первым.
func _seam_blend(bytes: PackedByteArray, n: int, fade: int) -> void:
	if fade <= 0 or fade >= n:
		return
	var tmp := PackedByteArray()
	tmp.resize(fade)
	for i in fade:
		tmp[i] = bytes[n - fade + i]
	for i in fade:
		var a := float(bytes[i]) - 128.0
		var b := float(tmp[i]) - 128.0
		var w := float(i) / float(fade)
		bytes[i] = int(clampf(a * w + b * (1.0 - w), -127.0, 127.0)) + 128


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
		if kind == "clicks" or kind == "pump" or kind == "bolt" or kind == "steps":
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
			elif kind == "steps":
				v = cl * 0.5 + randf_range(-1.0, 1.0) * cl * 0.7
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
				"growl":
					v = sin(phase) * (0.6 + 0.4 * sin(TAU * 9.0 * t)) + randf_range(-1.0, 1.0) * 0.18 * (1.0 - t)
				"snarl":
					v = (fposmod(phase / TAU, 1.0) * 2.0 - 1.0) * 0.5 * (1.0 - t * 0.5) + randf_range(-1.0, 1.0) * 0.3 * (1.0 - t)
				"squish":
					v = sin(phase) * (1.0 - t) * (0.5 + 0.5 * sin(TAU * 26.0 * t)) + randf_range(-1.0, 1.0) * 0.25 * (1.0 - t)
				"crystal":
					v = sin(phase) * (0.5 + 0.5 * sin(TAU * 17.0 * t)) * (1.0 - t * 0.4) + sin(phase * 2.7) * 0.2
				"flame":
					v = randf_range(-1.0, 1.0) * 0.6 * sin(PI * minf(t * 1.1, 1.0)) + sin(phase) * 0.25
				"beep":
					v = sin(phase) * (1.0 - t) * (0.6 + 0.4 * sin(TAU * 15.0 * t))
				"fall":
					v = sin(phase) * (1.0 - t) + randf_range(-1.0, 1.0) * 0.25 * (1.0 - t) * (1.0 - t)
				"rise":
					v = sin(phase) * (0.6 + 0.4 * sin(TAU * 5.0 * t)) * (1.0 - t * 0.5)
				"fanfare":
					var st := fposmod(t * 3.0, 1.0)
					var note := sin(phase) * (1.0 - st * 0.35)
					v = note * 0.8 + sin(phase * 1.5) * 0.25
		var atk := minf(t / 0.015, 1.0)
		var env := atk * (1.0 - t)
		env *= env
		if kind == "whoosh" or kind == "flame":
			env = atk * (1.0 - t * 0.7)
		if kind == "growl" or kind == "fall" or kind == "rise" or kind == "fanfare":
			env = atk * (1.0 - t * 0.85)
		bytes[i] = int(clampf(v * env * vol, -1.0, 1.0) * 127.0) + 128
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = bytes
	return wav
