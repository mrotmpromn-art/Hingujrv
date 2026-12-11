extends Node

## Автозагрузка «Sfx»: полностью процедурный звук без внешних файлов.
## Все эффекты проходят через шину SFX с Low-Pass фильтром (3 кГц) и лимитером,
## поэтому нет писка и режущих высоких частот. У каждого оружия свой тембр,
## общий пул плееров и защита от наложения (не больше 4 одинаковых звуков сразу).

const RATE := 22050
const SFX_BUS := "SFX"
const MUSIC_BUS := "Music"
const MAX_VOICES := 14
const MAX_SAME := 4
const SETTINGS_PATH := "user://audio_settings.cfg"

var _players: Array = []
var _pi := 0
var _sounds := {}
var _loops := {}
var _last_played := {}
var _ambient_player: AudioStreamPlayer = null
var _current_ambient := ""

var volume_mult := 1.0
var sfx_volume := 0.8
var music_volume := 0.6
var ambient_volume := 0.3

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
	_ambient_player.volume_db = linear_to_db(clampf(ambient_volume, 0.001, 1.0))
	add_child(_ambient_player)
	_build_sounds()
	_build_loops()
	_apply_volumes()


## Две шины: SFX и Music. Low-Pass 3 кГц убирает писк, лимитер не даёт перегруза.
func _setup_buses() -> void:
	for bus_name in [SFX_BUS, MUSIC_BUS]:
		if AudioServer.get_bus_index(bus_name) != -1:
			continue
		var idx := AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, "Master")
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 3200.0 if bus_name == SFX_BUS else 2600.0
		lp.resonance = 0.4
		AudioServer.add_bus_effect(idx, lp)
		var lim := AudioEffectLimiter.new()
		lim.ceiling_db = -1.5
		lim.threshold_db = -8.0
		AudioServer.add_bus_effect(idx, lim)


func _load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) == OK:
		sfx_volume = clampf(float(cf.get_value("audio", "sfx", sfx_volume)), 0.0, 1.0)
		music_volume = clampf(float(cf.get_value("audio", "music", music_volume)), 0.0, 1.0)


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
		AudioServer.set_bus_volume_db(si, linear_to_db(maxf(0.0001, sfx_volume * clampf(volume_mult, 0.05, 3.0))))
	var mi := AudioServer.get_bus_index(MUSIC_BUS)
	if mi != -1:
		AudioServer.set_bus_volume_db(mi, linear_to_db(maxf(0.0001, music_volume)))


func _process(delta: float) -> void:
	if _coin_streak_t > 0.0:
		_coin_streak_t -= delta
		if _coin_streak_t <= 0.0:
			_coin_streak = 0
	var st: int = Game.state
	if st == Game.State.MENU:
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


func play(sfx_name: String, min_interval := 0.0) -> void:
	if not _sounds.has(sfx_name):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if min_interval > 0.0 and _last_played.has(sfx_name):
		if now - float(_last_played[sfx_name]) < min_interval:
			return
	_last_played[sfx_name] = now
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
	var now := Time.get_ticks_msec() / 1000.0
	if _last_played.has(key) and now - float(_last_played[key]) < 0.03:
		return
	_last_played[key] = now
	var p := _next_player(key)
	if p == null:
		return
	p.set_meta("sfx", key)
	p.pitch_scale = randf_range(0.94, 1.06)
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


# --- Синтез ---

## Базовый генератор: мягкая ADSR-огибающая, скольжение частоты,
## обязательный Low-Pass на выходе. Всё в 16 бит, 22050 Гц, моно.
func _gen(f0: float, f1: float, dur: float, vol: float, opts := {}) -> AudioStreamWAV:
	var n := int(maxf(0.02, dur) * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var wave := str(opts.get("wave", "sine"))
	var noise_amt := float(opts.get("noise", 0.0))
	var attack := maxf(0.001, float(opts.get("attack", 0.006)))
	var curve := float(opts.get("curve", 1.7))
	var cutoff := float(opts.get("cutoff", 3000.0))
	var vibrato := float(opts.get("vibrato", 0.0))
	var click_amt := float(opts.get("click", 0.0))
	var echo := float(opts.get("echo", 0.0))
	var alpha := 1.0 - exp(-TAU * clampf(cutoff, 200.0, 3400.0) / float(RATE))
	var phase := 0.0
	var noise_lp := 0.0
	for i in n:
		var t := float(i) / float(n)
		var sec := float(i) / float(RATE)
		var f := f0
		if f1 > 0.0 and f0 > 0.0:
			f = f0 * pow(f1 / f0, t)
		if vibrato > 0.0:
			f *= 1.0 + vibrato * sin(TAU * 5.5 * sec)
		phase += TAU * f / float(RATE)
		var v := 0.0
		match wave:
			"sine":
				v = sin(phase) + 0.30 * sin(phase * 2.0) + 0.12 * sin(phase * 3.0)
			"saw":
				v = (fposmod(phase / TAU, 1.0) * 2.0 - 1.0) * 0.40
			"pulse":
				v = (1.0 if sin(phase) > 0.0 else -1.0) * 0.28
			"chord":
				v = (sin(phase) + 0.9 * sin(phase * 1.25) + 0.8 * sin(phase * 1.5)) * 0.45
			"bell":
				v = sin(phase) + 0.5 * sin(phase * 2.0) * 0.6 + 0.2 * sin(phase * 3.0) * 0.4
			_:
				v = 0.0
		if noise_amt > 0.0:
			var nz := randf_range(-1.0, 1.0)
			noise_lp += alpha * (nz - noise_lp)
			v += noise_lp * noise_amt * 1.6
		if click_amt > 0.0 and sec < 0.02:
			v += randf_range(-1.0, 1.0) * click_amt * (1.0 - sec / 0.02)
		var env := minf(sec / attack, 1.0) * pow(maxf(0.0, 1.0 - t), curve)
		buf[i] = v * env
	if echo > 0.0:
		var delay := int(0.09 * RATE)
		for i in range(delay, n):
			buf[i] += buf[i - delay] * echo
	# Финальный Low-Pass по всему сигналу — гарантия отсутствия резких верхов.
	var lp := 0.0
	for i in n:
		lp += alpha * (buf[i] - lp)
		buf[i] = lp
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
		if seg < 0.18:
			var k := 1.0 - seg / 0.18
			var hi := sin(TAU * 900.0 * pitch * seg * float(per) / float(RATE) * 20.0)
			v = (randf_range(-1.0, 1.0) * 0.35 + hi * 0.3) * k * k
		lp += alpha * (v - lp)
		buf[i] = lp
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
		# --- 10 оружий: свой тембр выстрела ---
		"w0_shot": _gen(200.0, 60.0, 0.12, 0.55, {"noise": 0.22, "click": 0.30, "curve": 2.4}),
		"w1_shot": _gen(120.0, 35.0, 0.30, 0.70, {"noise": 0.35, "curve": 1.7}),
		"w2_shot": _gen(175.0, 90.0, 0.07, 0.40, {"noise": 0.18, "click": 0.18, "curve": 2.2}),
		"w3_shot": _gen(110.0, 40.0, 0.28, 0.60, {"noise": 0.22, "echo": 0.32, "curve": 1.8}),
		"w4_shot": _gen(160.0, 80.0, 0.06, 0.36, {"noise": 0.16, "curve": 2.4}),
		"w5_shot": _gen(90.0, 45.0, 0.22, 0.60, {"noise": 0.20, "curve": 1.5}),
		"w6_shot": _gen(95.0, 210.0, 0.34, 0.45, {"wave": "saw", "vibrato": 0.04, "curve": 2.2}),
		"w7_shot": _gen(140.0, 70.0, 0.06, 0.36, {"noise": 0.16, "curve": 2.3}),
		"w8_shot": _gen(70.0, 180.0, 0.32, 0.55, {"noise": 0.18, "echo": 0.28, "curve": 2.0}),
		"w9_shot": _gen(85.0, 40.0, 0.26, 0.60, {"noise": 0.28, "vibrato": 0.03, "curve": 1.6}),
		# --- перезарядки ---
		"w0_reload": _gen_clicks(2, 0.30, 0.30, 1.0),
		"w1_reload": _gen_clicks(3, 0.50, 0.34, 0.8),
		"w2_reload": _gen_clicks(2, 0.24, 0.28, 1.1),
		"w3_reload": _gen_clicks(3, 0.42, 0.30, 0.9),
		"w4_reload": _gen_clicks(3, 0.38, 0.28, 1.0),
		"w5_reload": _gen_clicks(3, 0.44, 0.32, 0.7),
		"w6_reload": _gen(180.0, 520.0, 0.34, 0.26, {"wave": "saw", "curve": 1.2}),
		"w7_reload": _gen_clicks(3, 0.40, 0.28, 1.0),
		"w8_reload": _gen(140.0, 640.0, 0.45, 0.26, {"wave": "saw", "curve": 1.1}),
		"w9_reload": _gen_clicks(3, 0.50, 0.30, 0.8),
		# --- общие ---
		"shot": _gen(190.0, 70.0, 0.12, 0.45, {"noise": 0.2, "click": 0.2}),
		"reload": _gen_clicks(2, 0.28, 0.28),
		"dry": _gen(700.0, 0.0, 0.06, 0.20, {"noise": 0.05, "click": 0.5, "curve": 3.0, "cutoff": 2400.0}),
		"hit": _gen(190.0, 95.0, 0.09, 0.34, {"noise": 0.10, "curve": 2.4, "wave": "sine"}),
		"hitmarker": _gen(320.0, 150.0, 0.05, 0.20, {"curve": 2.6, "cutoff": 2000.0}),
		"die": _gen(120.0, 48.0, 0.34, 0.40, {"noise": 0.12, "curve": 1.8}),
		"boom": _gen(110.0, 25.0, 0.55, 0.75, {"noise": 0.30, "curve": 1.5}),
		"shock": _gen(70.0, 22.0, 0.65, 0.70, {"noise": 0.25, "curve": 1.4}),
		"pick": _gen(680.0, 900.0, 0.12, 0.30, {"wave": "bell", "curve": 2.2}),
		"coin": _gen(780.0, 1150.0, 0.14, 0.30, {"wave": "bell", "curve": 2.4}),
		"heal": _gen(430.0, 660.0, 0.30, 0.34, {"wave": "chord", "curve": 1.5}),
		"hurt": _gen(150.0, 70.0, 0.18, 0.45, {"noise": 0.14, "curve": 2.0}),
		"boss": _gen(55.0, 42.0, 1.30, 0.60, {"wave": "saw", "vibrato": 0.02, "attack": 0.25, "curve": 1.1, "cutoff": 1800.0}),
		"boss_attack": _gen(65.0, 40.0, 0.55, 0.55, {"wave": "saw", "noise": 0.1, "attack": 0.05, "curve": 1.4, "cutoff": 1600.0}),
		"boss_death": _gen(60.0, 24.0, 1.60, 0.75, {"noise": 0.26, "attack": 0.05, "curve": 1.2, "cutoff": 1400.0}),
		"spit": _gen(260.0, 120.0, 0.22, 0.30, {"noise": 0.22, "curve": 1.8, "cutoff": 2000.0}),
		"levelup": _gen(440.0, 700.0, 0.36, 0.34, {"wave": "chord", "curve": 1.6}),
		"growl": _gen(90.0, 58.0, 0.65, 0.36, {"wave": "saw", "vibrato": 0.06, "attack": 0.03, "curve": 1.3, "cutoff": 1600.0}),
		"shuffle": _gen(150.0, 70.0, 0.18, 0.22, {"noise": 0.28, "curve": 2.2, "cutoff": 1800.0}),
		"zatk": _gen(180.0, 80.0, 0.28, 0.34, {"noise": 0.22, "curve": 1.8}),
		"squish": _gen(220.0, 70.0, 0.26, 0.34, {"noise": 0.24, "curve": 1.9}),
		"dash": _gen(260.0, 520.0, 0.22, 0.30, {"noise": 0.65, "attack": 0.02, "curve": 1.3, "cutoff": 2000.0}),
		"step": _gen(90.0, 55.0, 0.10, 0.14, {"noise": 0.45, "curve": 2.4, "cutoff": 1400.0}),
		"freeze": _gen(900.0, 1300.0, 0.28, 0.24, {"wave": "bell", "noise": 0.12, "curve": 2.0, "cutoff": 2600.0}),
		"burn": _gen(190.0, 120.0, 0.40, 0.26, {"noise": 0.55, "attack": 0.04, "curve": 1.5, "cutoff": 1800.0}),
		"thunder": _gen(120.0, 55.0, 0.55, 0.55, {"wave": "saw", "noise": 0.25, "curve": 1.4, "cutoff": 2000.0}),
		"warn": _gen(330.0, 260.0, 0.22, 0.26, {"wave": "pulse", "curve": 1.6, "cutoff": 1800.0}),
		"heart": _gen(64.0, 42.0, 0.26, 0.5, {"curve": 2.0}),
		"death": _gen(200.0, 45.0, 1.0, 0.5, {"wave": "saw", "curve": 1.2, "cutoff": 1500.0}),
		"respawn": _gen(220.0, 620.0, 0.7, 0.4, {"wave": "chord", "attack": 0.12, "curve": 1.2}),
		"revive": _gen(330.0, 660.0, 0.7, 0.42, {"wave": "chord", "attack": 0.15, "curve": 1.1}),
		"fanfare": _gen(392.0, 784.0, 1.1, 0.42, {"wave": "chord", "attack": 0.05, "curve": 1.1}),
		"buff": _gen(600.0, 900.0, 0.32, 0.32, {"wave": "chord", "curve": 1.8}),
		"ui": _gen(520.0, 420.0, 0.06, 0.24, {"curve": 2.2, "cutoff": 2000.0}),
		"ui_hover": _gen(640.0, 580.0, 0.04, 0.14, {"curve": 2.6, "cutoff": 1800.0}),
		"cash": _gen(720.0, 1100.0, 0.28, 0.34, {"wave": "bell", "attack": 0.004, "curve": 1.8}),
		"grenade_flight": _gen(380.0, 820.0, 1.5, 0.20, {"wave": "sine", "noise": 0.04, "attack": 0.05, "curve": 0.5, "cutoff": 2200.0}),
		# --- уникальные звуки способностей 10 боссов (все низкие и мягкие) ---
		"boss1_charge": _gen(75.0, 38.0, 0.65, 0.65, {"noise": 0.35, "attack": 0.03, "curve": 1.5, "cutoff": 1600.0}),
		"boss1_roar": _gen(70.0, 50.0, 0.90, 0.55, {"wave": "saw", "vibrato": 0.05, "attack": 0.08, "curve": 1.2, "cutoff": 1500.0}),
		"boss2_spores": _gen(320.0, 120.0, 0.55, 0.34, {"noise": 0.60, "attack": 0.02, "curve": 1.3, "cutoff": 2000.0}),
		"boss2_drain": _gen(160.0, 210.0, 0.80, 0.30, {"vibrato": 0.05, "attack": 0.10, "curve": 0.8, "cutoff": 1800.0}),
		"boss3_prison": _gen(520.0, 390.0, 0.60, 0.32, {"wave": "bell", "noise": 0.05, "curve": 1.6, "cutoff": 2400.0}),
		"boss3_blizzard": _gen(600.0, 300.0, 0.50, 0.28, {"noise": 0.55, "curve": 1.5, "cutoff": 2000.0}),
		"boss4_phase": _gen(300.0, 80.0, 0.45, 0.40, {"wave": "saw", "vibrato": 0.08, "curve": 1.8, "cutoff": 1800.0}),
		"boss4_plasma": _gen(140.0, 240.0, 0.35, 0.34, {"wave": "saw", "curve": 1.6, "cutoff": 1700.0}),
		"boss5_hole": _gen(50.0, 26.0, 1.30, 0.55, {"attack": 0.35, "curve": 0.8, "cutoff": 1200.0}),
		"boss5_burst": _gen(220.0, 90.0, 0.30, 0.30, {"noise": 0.25, "curve": 2.0, "cutoff": 1800.0}),
		"boss6_shield": _gen(260.0, 190.0, 0.40, 0.36, {"noise": 0.18, "echo": 0.25, "curve": 2.0, "cutoff": 2200.0}),
		"boss6_chain": _gen(340.0, 130.0, 0.35, 0.32, {"noise": 0.30, "curve": 2.2, "cutoff": 2000.0}),
		"boss7_jet": _gen(150.0, 320.0, 0.85, 0.36, {"noise": 0.60, "attack": 0.08, "curve": 0.9, "cutoff": 1800.0}),
		"boss7_mutagen": _gen(120.0, 60.0, 0.50, 0.38, {"noise": 0.40, "curve": 1.4, "cutoff": 1500.0}),
		"boss8_missiles": _gen(100.0, 45.0, 0.45, 0.42, {"noise": 0.35, "curve": 1.6, "cutoff": 1600.0}),
		"boss8_laser": _gen(180.0, 120.0, 0.90, 0.32, {"wave": "saw", "vibrato": 0.06, "attack": 0.12, "curve": 0.7, "cutoff": 1800.0}),
		"boss9_nest": _gen(150.0, 85.0, 0.60, 0.34, {"noise": 0.40, "curve": 1.5, "cutoff": 1600.0}),
		"boss9_web": _gen(280.0, 110.0, 0.35, 0.28, {"noise": 0.40, "curve": 1.8, "cutoff": 1900.0}),
		"boss10_weather": _gen(45.0, 34.0, 1.50, 0.55, {"wave": "saw", "attack": 0.25, "curve": 0.9, "cutoff": 1300.0}),
		"boss10_brains": _gen(240.0, 320.0, 0.55, 0.26, {"vibrato": 0.05, "attack": 0.10, "curve": 1.2, "cutoff": 2000.0}),
	}


func _build_loops() -> void:
	_loops = {
		"wind": _make_loop(8.0, "wind", 0.30),
		"rain": _make_loop(6.0, "rain", 0.28),
		"cave": _make_loop(10.0, "cave", 0.26),
	}


## Бесшовные фоновые лупы: низкочастотный гул и отфильтрованный шум.
func _make_loop(dur: float, kind: String, vol: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var base := 1.0 / dur
	var alpha := 1.0 - exp(-TAU * 2200.0 / float(RATE))
	var lp := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var v := 0.0
		var swell := 0.55 + 0.45 * sin(TAU * base * 3.0 * t) * sin(TAU * base * 7.0 * t + 0.9)
		if kind == "wind":
			v += randf_range(-1.0, 1.0) * 0.5 * swell
			v += sin(TAU * (60.0 + 18.0 * sin(TAU * base * 2.0 * t)) * t) * 0.10 * swell
		elif kind == "rain":
			v += randf_range(-1.0, 1.0) * 0.32
			if fposmod(t * base * 90.0, 1.0) < 0.03:
				v += randf_range(-1.0, 1.0) * 0.3
			v += sin(TAU * 70.0 * t) * 0.06
		else:
			v += sin(TAU * 48.0 * t) * 0.22 + sin(TAU * 72.0 * t) * 0.16
			v += randf_range(-1.0, 1.0) * 0.05
		lp += alpha * (v - lp)
		buf[i] = lp
	_seam_blend(buf, int(0.4 * RATE))
	var wav := _to_wav(buf, vol)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	return wav


func _seam_blend(buf: PackedFloat32Array, fade: int) -> void:
	var n := buf.size()
	if fade <= 0 or fade >= n:
		return
	for i in fade:
		var w := float(i) / float(fade)
		buf[i] = buf[i] * w + buf[n - fade + i] * (1.0 - w)
