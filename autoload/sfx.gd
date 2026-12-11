extends Node

## Автозагрузка «Sfx»: полностью процедурный звук без внешних файлов.
## Шины SFX и Music с низкочастотным фильтром и лимитером. Каждый звук
## заканчивается коротким релизом, поэтому хвосты не лезут друг на друга.
## Выстрелы сделаны из двух слоёв: короткий низкий удар и узкий треск шума,
## без длинных низких свипов (они давали «пердящий» призвук).

const RATE := 22050
const SFX_BUS := "SFX"
const MUSIC_BUS := "Music"
const MAX_VOICES := 14
const MAX_SAME := 3
const SETTINGS_PATH := "user://audio_settings.cfg"
const MIN_GAP := 0.025

var _players: Array = []
var _pi := 0
var _sounds := {}
var _loops := {}
var _last_played := {}
var _ambient_player: AudioStreamPlayer = null
var _ambient_tween: Tween = null
var _current_ambient := ""

var volume_mult := 1.0
var sfx_volume := 0.8
var music_volume := 0.7
var ambient_volume := 0.32

## Серия монет: высота звона приятно растёт, если собирать их подряд.
var _coin_streak := 0
var _coin_streak_t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_buses()
	_load_settings()
	for k in MAX_VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = SFX_BUS
		p.volume_db = 0.0
		add_child(p)
		_players.append(p)
	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.bus = SFX_BUS
	_ambient_player.volume_db = -48.0
	add_child(_ambient_player)
	_build_sounds()
	_build_loops()
	_apply_volumes()


## Две шины: SFX и Music. Low-Pass убирает резкий верх, реверберация даёт
## объём и воздух, лимитер не даёт перегруза.
func _setup_buses() -> void:
	for bus_name in [SFX_BUS, MUSIC_BUS]:
		var idx := AudioServer.get_bus_index(bus_name)
		if idx == -1:
			idx = AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")
		if AudioServer.get_bus_effect_count(idx) > 0:
			continue
		var is_music: bool = bus_name == MUSIC_BUS
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 2800.0 if is_music else 3600.0
		lp.resonance = 0.15
		AudioServer.add_bus_effect(idx, lp)
		# Реверб: у музыки заметный и длинный, у эффектов еле слышный.
		var rv := AudioEffectReverb.new()
		rv.room_size = 0.72 if is_music else 0.42
		rv.damping = 0.38 if is_music else 0.62
		rv.spread = 1.0 if is_music else 0.7
		rv.predelay_msec = 26.0 if is_music else 12.0
		rv.hipass = 0.14
		rv.wet = 0.24 if is_music else 0.10
		rv.dry = 1.0
		AudioServer.add_bus_effect(idx, rv)
		if is_music:
			var se := AudioEffectStereoEnhance.new()
			se.pan_pullout = 1.35
			se.surround = 0.15
			AudioServer.add_bus_effect(idx, se)
		var lim := AudioEffectLimiter.new()
		lim.ceiling_db = -1.0
		lim.threshold_db = -7.0
		AudioServer.add_bus_effect(idx, lim)


func _load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) == OK:
		sfx_volume = clampf(float(cf.get_value("audio", "sfx", sfx_volume)), 0.0, 1.0)
		music_volume = clampf(float(cf.get_value("audio", "music", music_volume)), 0.0, 1.0)
	# Если в файле обе громкости по нулям, значит он битый — включаем звук обратно,
	# иначе игра остаётся глухой навсегда.
	if sfx_volume <= 0.001 and music_volume <= 0.001:
		sfx_volume = 0.8
		music_volume = 0.7


func _save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("audio", "sfx", sfx_volume)
	cf.set_value("audio", "music", music_volume)
	cf.save(SETTINGS_PATH)


func set_sfx_volume(v: float) -> void:
	sfx_volume = clampf(v, 0.0, 1.0)
	_save_settings()
	_apply_volumes()


func set_music_volume(v: float) -> void:
	music_volume = clampf(v, 0.0, 1.0)
	_save_settings()
	_apply_volumes()


func _apply_volumes() -> void:
	var si := AudioServer.get_bus_index(SFX_BUS)
	if si != -1:
		AudioServer.set_bus_volume_db(si, linear_to_db(maxf(0.0001, sfx_volume * clampf(volume_mult, 0.05, 3.0) * 1.4)))
	var mi := AudioServer.get_bus_index(MUSIC_BUS)
	if mi != -1:
		AudioServer.set_bus_volume_db(mi, linear_to_db(maxf(0.0001, music_volume * 1.3)))


func _process(delta: float) -> void:
	if _coin_streak_t > 0.0:
		_coin_streak_t -= delta
		if _coin_streak_t <= 0.0:
			_coin_streak = 0
	var st: int = Game.state
	if st == Game.State.MENU or st == Game.State.LOBBY:
		_set_ambient("")
	elif st == Game.State.PLAY or st == Game.State.STORY or st == Game.State.DEATH or st == Game.State.INTERLUDE:
		if Game.anomaly_type == "rain":
			_set_ambient("rain")
		elif bool(Game.loc().dark):
			_set_ambient("cave")
		else:
			_set_ambient("wind")
	else:
		_set_ambient("")


## Глушит все звуки мира. Вызывается при смене уровня, чтобы звуки прошлой
## локации не накладывались на новую.
func stop_all() -> void:
	for p: AudioStreamPlayer in _players:
		p.stop()
		p.stream = null
		if p.has_meta("sfx"):
			p.remove_meta("sfx")
	_last_played.clear()
	if _ambient_tween != null and _ambient_tween.is_valid():
		_ambient_tween.kill()
	_ambient_player.stop()
	_ambient_player.stream = null
	_ambient_player.volume_db = -48.0
	_current_ambient = ""
	_coin_streak = 0
	_coin_streak_t = 0.0


## Свободный плеер; одинаковых звуков не больше MAX_SAME одновременно.
func _next_player(sfx_name: String) -> AudioStreamPlayer:
	var same := 0
	for p: AudioStreamPlayer in _players:
		if p.playing and str(p.get_meta("sfx", "")) == sfx_name:
			same += 1
	if same >= MAX_SAME:
		return null
	for p: AudioStreamPlayer in _players:
		if not p.playing:
			return p
	_pi = (_pi + 1) % _players.size()
	return _players[_pi]


func _can_play(sfx_name: String, min_interval: float) -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	var gap := maxf(min_interval, MIN_GAP)
	if _last_played.has(sfx_name):
		if now - float(_last_played[sfx_name]) < gap:
			return false
	_last_played[sfx_name] = now
	return true


func play(sfx_name: String, min_interval := 0.0) -> void:
	if not _sounds.has(sfx_name):
		return
	if not _can_play(sfx_name, min_interval):
		return
	var p := _next_player(sfx_name)
	if p == null:
		return
	p.set_meta("sfx", sfx_name)
	p.pitch_scale = randf_range(0.96, 1.04)
	p.stream = _sounds[sfx_name]
	p.play()


func get_stream(sfx_name: String) -> AudioStream:
	return _sounds.get(sfx_name, null)


func play_shot(weapon_index: int) -> void:
	var key := "w%d_shot" % clampi(weapon_index, 0, 9)
	if not _sounds.has(key):
		key = "shot"
	if not _can_play(key, 0.04):
		return
	var p := _next_player(key)
	if p == null:
		return
	p.set_meta("sfx", key)
	p.pitch_scale = randf_range(0.95, 1.05)
	p.stream = _sounds[key]
	p.play()


func play_reload(weapon_index: int) -> void:
	var key := "w%d_reload" % clampi(weapon_index, 0, 9)
	if not _sounds.has(key):
		key = "reload"
	var p := _next_player(key)
	if p == null:
		return
	p.set_meta("sfx", key)
	p.pitch_scale = randf_range(0.97, 1.03)
	p.stream = _sounds[key]
	p.play()


## Монетка: серия подряд повышает тон (мягко, без писка — шина режет верх).
func play_coin() -> void:
	_coin_streak = mini(12, _coin_streak + 1)
	_coin_streak_t = 1.6
	var p := _next_player("coin")
	if p == null:
		return
	p.set_meta("sfx", "coin")
	var semis := mini(9, _coin_streak - 1) * 0.6
	p.pitch_scale = pow(2.0, semis / 12.0) * randf_range(0.98, 1.02)
	p.stream = _sounds["coin"]
	p.play()


func _ambient_target_db() -> float:
	return linear_to_db(clampf(ambient_volume, 0.001, 1.0))


func _set_ambient(loop_name: String) -> void:
	if loop_name == _current_ambient:
		return
	_current_ambient = loop_name
	if _ambient_tween != null and _ambient_tween.is_valid():
		_ambient_tween.kill()
	if loop_name == "" or not _loops.has(loop_name):
		_ambient_tween = create_tween()
		_ambient_tween.tween_property(_ambient_player, "volume_db", -48.0, 0.25)
		_ambient_tween.tween_callback(func() -> void:
			_ambient_player.stop()
			_ambient_player.stream = null)
		return
	_ambient_player.stream = _loops[loop_name]
	_ambient_player.volume_db = -48.0
	_ambient_player.play()
	_ambient_tween = create_tween()
	_ambient_tween.tween_property(_ambient_player, "volume_db", _ambient_target_db(), 0.8)


# --- Синтез ---

## Базовый генератор: атака, спад и обязательный релиз в конце,
## поэтому каждый звук заканчивается тишиной. Шум идёт через банд-пасс
## с центром noise_hz: низкий центр даёт гул, высокий — треск.
func _gen(f0: float, f1: float, dur: float, vol: float, opts := {}) -> AudioStreamWAV:
	var dur_s := maxf(0.02, float(dur))
	var n := int(dur_s * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var wave := str(opts.get("wave", "sine"))
	var noise_amt := float(opts.get("noise", 0.0))
	var noise_hz := clampf(float(opts.get("noise_hz", 1500.0)), 150.0, 3000.0)
	var attack := clampf(float(opts.get("attack", 0.004)), 0.001, dur_s * 0.5)
	var curve := maxf(0.3, float(opts.get("curve", 2.0)))
	var cutoff := clampf(float(opts.get("cutoff", 3200.0)), 200.0, 3400.0)
	var vib := float(opts.get("vibrato", 0.0))
	var click_amt := float(opts.get("click", 0.0))
	var echo := float(opts.get("echo", 0.0))
	var release := clampf(float(opts.get("release", 0.03)), 0.004, dur_s)
	var hp_a := 1.0 - exp(-TAU * noise_hz * 0.5 / float(RATE))
	var lp_a := 1.0 - exp(-TAU * noise_hz * 1.6 / float(RATE))
	var hp_x := 0.0
	var hp_y := 0.0
	var lp_y := 0.0
	var alpha := 1.0 - exp(-TAU * cutoff / float(RATE))
	var phase := 0.0
	for i in n:
		var t := float(i) / float(n)
		var sec := float(i) / float(RATE)
		var left := dur_s - sec
		var f := f0
		if f1 > 0.0 and f0 > 0.0:
			f = f0 * pow(f1 / f0, t)
		if vib > 0.0:
			f *= 1.0 + vib * sin(TAU * 5.0 * sec)
		phase += TAU * f / float(RATE)
		var v := 0.0
		match wave:
			"saw":
				v = (fposmod(phase / TAU, 1.0) * 2.0 - 1.0) * 0.5
			"pulse":
				v = (1.0 if sin(phase) > 0.0 else -1.0) * 0.32
			"chord":
				v = (sin(phase) + 0.7 * sin(phase * 1.25) + 0.6 * sin(phase * 1.5)) * 0.45
			"bell":
				v = (sin(phase) + 0.45 * sin(phase * 2.01)) * 0.75
			_:
				v = sin(phase) + 0.25 * sin(phase * 2.0)
		if noise_amt > 0.0:
			var x := randf_range(-1.0, 1.0)
			hp_y = hp_a * (hp_y + x - hp_x)
			hp_x = x
			lp_y += lp_a * (hp_y - lp_y)
			v += lp_y * noise_amt * 2.0
		if click_amt > 0.0 and sec < 0.012:
			v += randf_range(-1.0, 1.0) * click_amt * (1.0 - sec / 0.012)
		var env := minf(sec / attack, 1.0) * pow(maxf(0.0, 1.0 - t), curve)
		if left < release:
			env *= maxf(0.0, left / release)
		buf[i] = v * env
	if echo > 0.0:
		var delay := int(0.075 * RATE)
		for i in range(delay, n):
			buf[i] += buf[i - delay] * echo
	var lp := 0.0
	for i in n:
		lp += alpha * (buf[i] - lp)
		buf[i] = lp
	return _to_wav(buf, vol)


## Выстрел: короткий низкий удар (body) плюс очень короткий треск (crack).
## Никаких длинных низких свипов — они звучат как «пердёж».
func _gunshot(body_hz: float, crack_hz: float, vol: float, body_dur := 0.09, crack_dur := 0.022) -> AudioStreamWAV:
	var n := int(maxf(body_dur, crack_dur + 0.01) * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var bn := mini(n, int(body_dur * RATE))
	var ph := 0.0
	for i in bn:
		var t := float(i) / float(bn)
		var sec := float(i) / float(RATE)
		var f := body_hz * lerpf(1.0, 0.78, t)
		ph += TAU * f / float(RATE)
		var env := minf(sec / 0.0015, 1.0) * pow(1.0 - t, 2.6)
		buf[i] += sin(ph) * env
	var cn := mini(n, int(crack_dur * RATE))
	var hp_a := 1.0 - exp(-TAU * clampf(crack_hz * 0.55, 200.0, 3000.0) / float(RATE))
	var lp_a := 1.0 - exp(-TAU * clampf(crack_hz * 1.8, 400.0, 3400.0) / float(RATE))
	var hp_x := 0.0
	var hp_y := 0.0
	var lp_y := 0.0
	for i in cn:
		var t := float(i) / float(cn)
		var x := randf_range(-1.0, 1.0)
		hp_y = hp_a * (hp_y + x - hp_x)
		hp_x = x
		lp_y += lp_a * (hp_y - lp_y)
		buf[i] += lp_y * pow(1.0 - t, 1.6) * 1.6
	var fade := mini(n, int(0.012 * RATE))
	for i in fade:
		buf[n - fade + i] *= 1.0 - float(i) / float(fade)
	return _to_wav(buf, vol)


## Механические щелчки: count коротких сухих импульсов (перезарядка).
func _gen_clicks(count: int, dur: float, vol: float, pitch := 1.0) -> AudioStreamWAV:
	var n := int(maxf(0.05, dur) * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var alpha := 1.0 - exp(-TAU * 2600.0 / float(RATE))
	var lp := 0.0
	var per := n / maxi(1, count)
	for i in n:
		var seg := float(i % per) / float(per)
		var v := 0.0
		if seg < 0.16:
			var k := 1.0 - seg / 0.16
			var hi := sin(TAU * 900.0 * pitch * (seg * float(per) / float(RATE)) * 20.0)
			v = (randf_range(-1.0, 1.0) * 0.35 + hi * 0.3) * k * k
		lp += alpha * (v - lp)
		buf[i] = lp
	var fade := mini(n, int(0.01 * RATE))
	for i in fade:
		buf[n - fade + i] *= 1.0 - float(i) / float(fade)
	return _to_wav(buf, vol)


func _to_wav(buf: PackedFloat32Array, vol: float) -> AudioStreamWAV:
	var peak := 0.0001
	for v in buf:
		peak = maxf(peak, absf(v))
	var k := vol / peak
	var n := buf.size()
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		bytes.encode_s16(i * 2, int(clampf(buf[i] * k, -1.0, 1.0) * 30000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	return wav


func _build_sounds() -> void:
	_sounds = {
		# --- 10 оружий: удар + треск, свой тембр у каждого ---
		"w0_shot": _gunshot(170.0, 2100.0, 0.52, 0.08, 0.020),
		"w1_shot": _gunshot(115.0, 1300.0, 0.70, 0.14, 0.034),
		"w2_shot": _gunshot(190.0, 2400.0, 0.40, 0.055, 0.016),
		"w3_shot": _gunshot(135.0, 1700.0, 0.60, 0.11, 0.026),
		"w4_shot": _gunshot(205.0, 2600.0, 0.36, 0.05, 0.014),
		"w5_shot": _gunshot(100.0, 1100.0, 0.64, 0.16, 0.040),
		"w6_shot": _gen(620.0, 380.0, 0.14, 0.40, {"wave": "saw", "noise": 0.10, "noise_hz": 2200.0, "attack": 0.003, "curve": 2.6, "cutoff": 2800.0}),
		"w7_shot": _gunshot(215.0, 2500.0, 0.34, 0.05, 0.014),
		"w8_shot": _gen(330.0, 240.0, 0.18, 0.46, {"noise": 0.35, "noise_hz": 1200.0, "curve": 2.4, "cutoff": 2600.0}),
		"w9_shot": _gunshot(122.0, 1500.0, 0.55, 0.12, 0.030),
		# --- перезарядки ---
		"w0_reload": _gen_clicks(2, 0.30, 0.30, 1.0),
		"w1_reload": _gen_clicks(3, 0.50, 0.34, 0.8),
		"w2_reload": _gen_clicks(2, 0.24, 0.28, 1.1),
		"w3_reload": _gen_clicks(3, 0.42, 0.30, 0.9),
		"w4_reload": _gen_clicks(3, 0.38, 0.28, 1.0),
		"w5_reload": _gen_clicks(3, 0.44, 0.32, 0.7),
		"w6_reload": _gen(240.0, 520.0, 0.28, 0.26, {"wave": "saw", "curve": 2.0, "cutoff": 2800.0}),
		"w7_reload": _gen_clicks(3, 0.40, 0.28, 1.0),
		"w8_reload": _gen(300.0, 620.0, 0.34, 0.26, {"wave": "saw", "curve": 1.8, "cutoff": 2800.0}),
		"w9_reload": _gen_clicks(3, 0.50, 0.30, 0.8),
		# --- общие ---
		"shot": _gunshot(170.0, 2000.0, 0.48, 0.08, 0.020),
		"reload": _gen_clicks(2, 0.28, 0.28),
		"dry": _gen_clicks(1, 0.06, 0.22, 1.4),
		"hit": _gen(420.0, 320.0, 0.07, 0.30, {"noise": 0.30, "noise_hz": 1900.0, "curve": 2.8, "cutoff": 2800.0}),
		"hitmarker": _gen(980.0, 760.0, 0.05, 0.18, {"wave": "bell", "curve": 2.6, "cutoff": 2800.0}),
		"die": _gen(260.0, 130.0, 0.26, 0.40, {"noise": 0.32, "noise_hz": 900.0, "curve": 2.0, "cutoff": 2400.0}),
		"boom": _gen(95.0, 58.0, 0.42, 0.72, {"noise": 0.45, "noise_hz": 380.0, "attack": 0.006, "curve": 1.8, "cutoff": 1400.0, "release": 0.12}),
		"shock": _gen(80.0, 50.0, 0.50, 0.66, {"noise": 0.40, "noise_hz": 320.0, "attack": 0.008, "curve": 1.6, "cutoff": 1300.0, "release": 0.14}),
		"pick": _gen(680.0, 900.0, 0.12, 0.28, {"wave": "bell", "curve": 2.4, "cutoff": 3000.0}),
		"coin": _gen(820.0, 1180.0, 0.13, 0.28, {"wave": "bell", "curve": 2.5, "cutoff": 3000.0}),
		"heal": _gen(430.0, 660.0, 0.30, 0.32, {"wave": "chord", "attack": 0.03, "curve": 1.6, "cutoff": 3000.0}),
		"hurt": _gen(360.0, 230.0, 0.13, 0.42, {"noise": 0.28, "noise_hz": 1100.0, "attack": 0.002, "curve": 2.4, "cutoff": 2600.0}),
		"boss": _gen(62.0, 48.0, 1.20, 0.55, {"wave": "saw", "vibrato": 0.02, "attack": 0.20, "curve": 1.1, "cutoff": 1600.0, "release": 0.25}),
		"boss_attack": _gen(78.0, 52.0, 0.50, 0.50, {"wave": "saw", "noise": 0.12, "noise_hz": 800.0, "attack": 0.04, "curve": 1.6, "cutoff": 1700.0, "release": 0.10}),
		"boss_death": _gen(68.0, 30.0, 1.50, 0.70, {"noise": 0.30, "noise_hz": 500.0, "attack": 0.04, "curve": 1.4, "cutoff": 1400.0, "release": 0.30}),
		"spit": _gen(380.0, 240.0, 0.16, 0.30, {"noise": 0.30, "noise_hz": 1400.0, "curve": 2.2, "cutoff": 2400.0}),
		"levelup": _gen(440.0, 700.0, 0.36, 0.32, {"wave": "chord", "attack": 0.02, "curve": 1.8, "cutoff": 3000.0}),
		"growl": _gen(130.0, 105.0, 0.50, 0.30, {"wave": "saw", "noise": 0.16, "noise_hz": 850.0, "vibrato": 0.05, "attack": 0.03, "curve": 1.6, "cutoff": 1700.0, "release": 0.12}),
		"shuffle": _gen(230.0, 160.0, 0.14, 0.22, {"noise": 0.35, "noise_hz": 1200.0, "curve": 2.4, "cutoff": 2200.0}),
		"zatk": _gen(220.0, 140.0, 0.16, 0.34, {"noise": 0.35, "noise_hz": 1300.0, "curve": 2.4, "cutoff": 2400.0}),
		"squish": _gen(250.0, 120.0, 0.20, 0.34, {"noise": 0.40, "noise_hz": 1000.0, "curve": 2.2, "cutoff": 2200.0}),
		"dash": _gen(420.0, 760.0, 0.20, 0.28, {"noise": 0.55, "noise_hz": 1800.0, "attack": 0.02, "curve": 1.6, "cutoff": 2800.0}),
		"step": _gen(200.0, 130.0, 0.07, 0.12, {"noise": 0.50, "noise_hz": 900.0, "attack": 0.003, "curve": 2.8, "cutoff": 1800.0}),
		"freeze": _gen(920.0, 1400.0, 0.26, 0.24, {"wave": "bell", "noise": 0.10, "noise_hz": 2400.0, "curve": 2.2, "cutoff": 3000.0}),
		"burn": _gen(260.0, 180.0, 0.34, 0.26, {"noise": 0.55, "noise_hz": 1600.0, "attack": 0.05, "curve": 1.8, "cutoff": 2600.0}),
		"thunder": _gen(130.0, 60.0, 0.50, 0.55, {"noise": 0.40, "noise_hz": 450.0, "attack": 0.01, "curve": 1.5, "cutoff": 1600.0, "release": 0.15}),
		"warn": _gen(640.0, 520.0, 0.20, 0.24, {"wave": "pulse", "curve": 2.0, "cutoff": 2400.0}),
		"heart": _gen(64.0, 46.0, 0.20, 0.50, {"attack": 0.004, "curve": 2.4, "cutoff": 900.0}),
		"death": _gen(240.0, 90.0, 0.80, 0.48, {"wave": "saw", "attack": 0.02, "curve": 1.6, "cutoff": 1800.0, "release": 0.20}),
		"respawn": _gen(240.0, 620.0, 0.60, 0.36, {"wave": "chord", "attack": 0.10, "curve": 1.5, "cutoff": 3000.0, "release": 0.20}),
		"revive": _gen(340.0, 660.0, 0.60, 0.38, {"wave": "chord", "attack": 0.12, "curve": 1.4, "cutoff": 3000.0, "release": 0.20}),
		"fanfare": _gen(392.0, 784.0, 1.00, 0.38, {"wave": "chord", "attack": 0.04, "curve": 1.4, "cutoff": 3000.0, "release": 0.25}),
		"buff": _gen(620.0, 900.0, 0.30, 0.30, {"wave": "chord", "attack": 0.02, "curve": 2.0, "cutoff": 3000.0}),
		"ui": _gen(560.0, 460.0, 0.05, 0.22, {"curve": 2.6, "cutoff": 2600.0}),
		"ui_hover": _gen(660.0, 600.0, 0.035, 0.12, {"curve": 3.0, "cutoff": 2400.0}),
		"cash": _gen(720.0, 1080.0, 0.26, 0.32, {"wave": "bell", "attack": 0.004, "curve": 2.0, "cutoff": 3000.0}),
		"grenade_flight": _gen(760.0, 980.0, 1.40, 0.16, {"noise": 0.05, "noise_hz": 1800.0, "attack": 0.10, "curve": 0.6, "cutoff": 2600.0, "release": 0.20}),
		# --- уникальные звуки способностей 10 боссов (шум только в треске) ---
		"boss1_charge": _gunshot(85.0, 700.0, 0.62, 0.30, 0.06),
		"boss1_roar": _gen(90.0, 64.0, 0.80, 0.50, {"wave": "saw", "noise": 0.18, "noise_hz": 700.0, "vibrato": 0.05, "attack": 0.08, "curve": 1.3, "cutoff": 1600.0, "release": 0.15}),
		"boss2_spores": _gen(420.0, 190.0, 0.45, 0.32, {"noise": 0.55, "noise_hz": 1500.0, "attack": 0.02, "curve": 1.6, "cutoff": 2400.0, "release": 0.08}),
		"boss2_drain": _gen(210.0, 260.0, 0.70, 0.28, {"vibrato": 0.05, "attack": 0.10, "curve": 0.9, "cutoff": 2000.0, "release": 0.12}),
		"boss3_prison": _gen(560.0, 420.0, 0.55, 0.30, {"wave": "bell", "noise": 0.05, "noise_hz": 2200.0, "curve": 1.8, "cutoff": 2800.0, "release": 0.10}),
		"boss3_blizzard": _gen(650.0, 380.0, 0.45, 0.26, {"noise": 0.50, "noise_hz": 2000.0, "curve": 1.7, "cutoff": 2800.0, "release": 0.08}),
		"boss4_phase": _gen(340.0, 120.0, 0.40, 0.38, {"wave": "saw", "vibrato": 0.08, "curve": 2.0, "cutoff": 2200.0, "release": 0.08}),
		"boss4_plasma": _gen(190.0, 320.0, 0.30, 0.32, {"wave": "saw", "curve": 2.0, "cutoff": 2400.0}),
		"boss5_hole": _gen(58.0, 34.0, 1.10, 0.50, {"attack": 0.30, "curve": 0.9, "cutoff": 1000.0, "release": 0.30}),
		"boss5_burst": _gen(300.0, 140.0, 0.26, 0.30, {"noise": 0.40, "noise_hz": 1100.0, "curve": 2.2, "cutoff": 2400.0}),
		"boss6_shield": _gen(320.0, 250.0, 0.34, 0.34, {"wave": "bell", "noise": 0.12, "noise_hz": 1800.0, "echo": 0.25, "curve": 2.2, "cutoff": 2800.0}),
		"boss6_chain": _gen(420.0, 190.0, 0.30, 0.30, {"noise": 0.40, "noise_hz": 1900.0, "curve": 2.4, "cutoff": 2800.0}),
		"boss7_jet": _gen(300.0, 520.0, 0.75, 0.34, {"noise": 0.45, "noise_hz": 1700.0, "attack": 0.10, "curve": 1.0, "cutoff": 2600.0, "release": 0.15}),
		"boss7_mutagen": _gen(240.0, 130.0, 0.42, 0.36, {"noise": 0.35, "noise_hz": 1200.0, "curve": 1.6, "cutoff": 2200.0}),
		"boss8_missiles": _gen(260.0, 120.0, 0.40, 0.40, {"noise": 0.35, "noise_hz": 1400.0, "curve": 1.8, "cutoff": 2400.0}),
		"boss8_laser": _gen(260.0, 200.0, 0.80, 0.30, {"wave": "saw", "vibrato": 0.06, "attack": 0.10, "curve": 0.8, "cutoff": 2200.0, "release": 0.12}),
		"boss9_nest": _gen(230.0, 140.0, 0.50, 0.32, {"noise": 0.40, "noise_hz": 1000.0, "curve": 1.7, "cutoff": 2200.0, "release": 0.08}),
		"boss9_web": _gen(360.0, 170.0, 0.30, 0.26, {"noise": 0.40, "noise_hz": 1700.0, "curve": 2.0, "cutoff": 2600.0}),
		"boss10_weather": _gen(52.0, 40.0, 1.30, 0.50, {"wave": "saw", "attack": 0.24, "curve": 0.9, "cutoff": 1200.0, "release": 0.30}),
		"boss10_brains": _gen(300.0, 380.0, 0.50, 0.24, {"vibrato": 0.05, "attack": 0.10, "curve": 1.4, "cutoff": 2400.0, "release": 0.10}),
	}


func _build_loops() -> void:
	_loops = {
		"wind": _make_loop(9.0, "wind", 0.30),
		"rain": _make_loop(7.0, "rain", 0.26),
		"cave": _make_loop(11.0, "cave", 0.24),
	}


## Бесшовные фоновые лупы, стерео: общий низкий гул, декоррелированный шум
## по каналам и медленные порывы — поэтому сцена «дышит».
func _make_loop(dur: float, kind: String, vol: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var l := PackedFloat32Array()
	var r := PackedFloat32Array()
	l.resize(n)
	r.resize(n)
	var base := 1.0 / dur
	var a_lp := 1.0 - exp(-TAU * 1100.0 / float(RATE))
	var lp_l := 0.0
	var lp_r := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var gust := 0.5 + 0.5 * sin(TAU * base * 2.0 * t) * sin(TAU * base * 5.0 * t + 1.1)
		var vl := 0.0
		var vr := 0.0
		if kind == "wind":
			lp_l += a_lp * (randf_range(-1.0, 1.0) - lp_l)
			lp_r += a_lp * (randf_range(-1.0, 1.0) - lp_r)
			var g := 0.45 + 0.75 * gust
			vl += lp_l * g
			vr += lp_r * g
			var rumble := sin(TAU * 41.0 * t) * 0.5 + sin(TAU * 62.0 * t) * 0.25
			vl += rumble * 0.10
			vr += rumble * 0.10
			var whistle := maxf(0.0, gust - 0.78) * 2.2
			vl += sin(TAU * 742.0 * t) * 0.04 * whistle
			vr += sin(TAU * 791.0 * t) * 0.04 * whistle
		elif kind == "rain":
			lp_l += a_lp * (randf_range(-1.0, 1.0) - lp_l)
			lp_r += a_lp * (randf_range(-1.0, 1.0) - lp_r)
			vl += lp_l * 0.55 + randf_range(-1.0, 1.0) * 0.10
			vr += lp_r * 0.55 + randf_range(-1.0, 1.0) * 0.10
			vl += sin(TAU * 68.0 * t) * 0.05
			vr += sin(TAU * 68.0 * t) * 0.05
		else:
			var air := randf_range(-1.0, 1.0) * 0.035
			lp_l += a_lp * (air - lp_l)
			lp_r += a_lp * (air - lp_r)
			var drone := sin(TAU * 49.0 * t) * 0.16 + sin(TAU * 73.5 * t) * 0.10 + sin(TAU * 98.0 * t) * 0.05
			vl += drone + lp_l
			vr += drone + lp_r
		l[i] = vl
		r[i] = vr
	# Капли и редкие шорохи: короткие всплески, перенесённые через шов.
	var drops := 0 if kind == "wind" else (10 if kind == "rain" else 7)
	for d in drops:
		var start := randi_range(0, n - 1)
		var f := randf_range(1050.0, 2100.0) if kind == "rain" else randf_range(680.0, 1450.0)
		var amp := randf_range(0.25, 0.55) if kind == "rain" else randf_range(0.35, 0.7)
		_write_drop(l, r, start, f, amp, randf_range(-0.8, 0.8))
	_seam_blend_st(l, r, int(0.4 * RATE))
	var wav := _to_wav_stereo(l, r, vol)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	return wav


## Один всплеск (капля): короткий спад, чуть падающая высота, панорама.
func _write_drop(l: PackedFloat32Array, r: PackedFloat32Array, start: int, f: float, amp: float, pan: float) -> void:
	var n := l.size()
	var ln := int(0.22 * RATE)
	var gl := sqrt(0.5 * (1.0 - pan))
	var gr := sqrt(0.5 * (1.0 + pan))
	var phase := 0.0
	for i in ln:
		var idx := (start + i) % n
		var t := float(i) / float(ln)
		var sec := float(i) / float(RATE)
		var fr := f * lerpf(1.0, 0.72, t)
		phase += TAU * fr / float(RATE)
		var env := pow(1.0 - t, 3.4) * minf(sec / 0.004, 1.0)
		var v := sin(phase) * env * amp
		l[idx] += v * gl
		r[idx] += v * gr


func _seam_blend_st(l: PackedFloat32Array, r: PackedFloat32Array, fade: int) -> void:
	var n := l.size()
	if fade <= 0 or fade >= n:
		return
	for i in fade:
		var w := float(i) / float(fade)
		l[i] = l[i] * w + l[n - fade + i] * (1.0 - w)
		r[i] = r[i] * w + r[n - fade + i] * (1.0 - w)


func _to_wav_stereo(l: PackedFloat32Array, r: PackedFloat32Array, vol: float) -> AudioStreamWAV:
	var n := l.size()
	var peak := 0.0001
	for i in n:
		peak = maxf(peak, maxf(absf(l[i]), absf(r[i])))
	var k := vol / peak
	var bytes := PackedByteArray()
	bytes.resize(n * 4)
	for i in n:
		bytes.encode_s16(i * 4, int(clampf(l[i] * k, -1.0, 1.0) * 30000.0))
		bytes.encode_s16(i * 4 + 2, int(clampf(r[i] * k, -1.0, 1.0) * 30000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = true
	wav.data = bytes
	return wav
