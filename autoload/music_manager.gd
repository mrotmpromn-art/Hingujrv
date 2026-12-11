extends Node

## Автозагрузка «MusicManager»: процедурная фоновая музыка без файлов.
## Три спокойных трека (меню, бой, босс). Ноты пишутся с переносом через
## границу петли, поэтому шва слышно нет. Пэды больше не наслаиваются
## десятками — меню звучит тихо и чисто, без «шепения».

const RATE := 22050
const LOOP_DUR := {"menu": 16.0, "combat": 16.0, "boss": 16.0}
const BPM := {"menu": 76.0, "combat": 108.0, "boss": 124.0}
const PROG := [0, 5, 3, 7]
const FADE := 1.0

var _streams := {}
var _players: Array = []
var _cur := 0
var _mode := ""
var _tween: Tween = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var bus := "Music" if AudioServer.get_bus_index("Music") != -1 else "Master"
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = bus
		p.volume_db = -60.0
		add_child(p)
		_players.append(p)
	_streams["menu"] = _render("menu")
	_streams["combat"] = _render("combat")
	_streams["boss"] = _render("boss")
	_switch("menu", true)


func _process(_delta: float) -> void:
	var want := _pick_mode()
	if want != _mode:
		_switch(want, false)


func _pick_mode() -> String:
	var st: int = Game.state
	if st == Game.State.MENU or st == Game.State.LOBBY or st == Game.State.GAMEOVER or st == Game.State.ENDING:
		return "menu"
	if st == Game.State.PLAY and (Game.shop_open or Game.paused):
		return "menu"
	if st == Game.State.PLAY and is_instance_valid(Game.boss):
		return "boss"
	if st == Game.State.PLAY or st == Game.State.STORY or st == Game.State.DEATH or st == Game.State.INTERLUDE:
		return "combat"
	return "menu"


## Мгновенная смена трека: нужна при переходе на новый уровень,
## чтобы трек прошлой локации не тянулся дальше.
func snap_to(mode: String) -> void:
	if mode == _mode and _players[_cur].playing:
		return
	_switch(mode, true)


func _switch(mode: String, instant: bool) -> void:
	if mode == _mode:
		return
	_mode = mode
	if not _streams.has(mode):
		return
	var old: AudioStreamPlayer = _players[_cur]
	var nxt: AudioStreamPlayer = _players[1 - _cur]
	if _tween != null and _tween.is_valid():
		_tween.kill()
	nxt.stream = _streams[mode]
	nxt.volume_db = 0.0 if instant else -50.0
	nxt.play()
	_cur = 1 - _cur
	if instant:
		old.stop()
		old.stream = null
		return
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(nxt, "volume_db", 0.0, FADE)
	_tween.tween_property(old, "volume_db", -50.0, FADE)
	_tween.chain().tween_callback(func() -> void:
		old.stop()
		old.stream = null)


## --- Синтез трека ---

func _render(mode: String) -> AudioStreamWAV:
	var dur: float = LOOP_DUR[mode]
	var n := int(dur * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var bpm: float = BPM[mode]
	var beat := 60.0 / bpm
	var bars := int(dur / (beat * 4.0))
	for bar in bars:
		var t0 := float(bar) * beat * 4.0
		var step: int = PROG[bar % PROG.size()]
		var root := _freq(-12 + step)
		if mode == "menu":
			# Разреженная мелодия: бас раз в такт и тихие колокольчики с паузами.
			_add_note(buf, t0, beat * 3.6, root, 0.16, "bass")
			var melody := [7, 12, 10, 15]
			for k in 4:
				_add_note(buf, t0 + beat * float(k), beat * 1.1, _freq(step + int(melody[k])), 0.085, "pluck")
		elif mode == "combat":
			_add_note(buf, t0, beat * 1.6, root, 0.26, "bass")
			_add_note(buf, t0 + beat * 2.0, beat * 1.5, root * 1.5, 0.18, "bass")
			for k in 8:
				var oct := 2.0 if k % 2 == 0 else 1.5
				_add_note(buf, t0 + beat * float(k) * 0.5, beat * 0.35, _freq(step + 12) * oct, 0.045, "pluck")
			_add_kick(buf, t0, 0.16)
			_add_kick(buf, t0 + beat * 2.0, 0.12)
		else:
			_add_note(buf, t0, beat * 0.9, root, 0.30, "bass")
			_add_note(buf, t0 + beat * 1.5, beat * 0.8, root * 1.5, 0.22, "bass")
			_add_note(buf, t0 + beat * 2.5, beat * 0.9, root * 2.0, 0.16, "bass")
			for k in 4:
				_add_kick(buf, t0 + beat * float(k), 0.20)
			for k in 8:
				_add_note(buf, t0 + beat * float(k) * 0.5, beat * 0.26, _freq(step + 19), 0.035, "pluck")
	# Мягкий Low-Pass по всему треку и запас по громкости.
	var alpha := 1.0 - exp(-TAU * 2400.0 / float(RATE))
	var lp := 0.0
	for i in n:
		lp += alpha * (buf[i] - lp)
		buf[i] = lp
	var peak := 0.0001
	for v in buf:
		peak = maxf(peak, absf(v))
	var k := 0.55 / peak
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		bytes.encode_s16(i * 2, int(clampf(buf[i] * k, -1.0, 1.0) * 30000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	return wav


func _freq(semitones: float) -> float:
	return 220.0 * pow(2.0, semitones / 12.0)


## Нота пишется с переносом через конец петли, у неё есть атака и спад.
func _add_note(buf: PackedFloat32Array, start: float, dur: float, f: float, amp: float, kind: String) -> void:
	var n := buf.size()
	var s := int(start * RATE)
	var ln := int(dur * RATE)
	var attack := 0.06
	var curve := 2.0
	if kind == "pad":
		attack = 0.30
		curve = 0.9
	elif kind == "bass":
		attack = 0.015
		curve = 1.8
	elif kind == "pluck":
		attack = 0.006
		curve = 2.6
	for i in ln:
		var idx := (s + i) % n
		var t := float(i) / float(maxi(1, ln))
		var sec := float(i) / float(RATE)
		var env := minf(sec / attack, 1.0) * pow(maxf(0.0, 1.0 - t), curve)
		var v := sin(TAU * f * sec)
		if kind == "pluck":
			v = v * 0.8 + 0.2 * sin(TAU * f * 2.0 * sec)
		elif kind == "bass":
			v = v + 0.18 * sin(TAU * f * 2.0 * sec)
		buf[idx] += v * env * amp


func _add_kick(buf: PackedFloat32Array, start: float, amp: float) -> void:
	var n := buf.size()
	var s := int(start * RATE)
	var ln := int(0.20 * RATE)
	var phase := 0.0
	for i in ln:
		var idx := (s + i) % n
		var t := float(i) / float(ln)
		var f := lerpf(110.0, 44.0, t)
		phase += TAU * f / float(RATE)
		var env := pow(maxf(0.0, 1.0 - t), 2.4) * minf(float(i) / 40.0, 1.0)
		buf[idx] += sin(phase) * env * amp
