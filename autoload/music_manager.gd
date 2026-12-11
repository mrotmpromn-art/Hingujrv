extends Node

## Автозагрузка «MusicManager»: процедурная фоновая музыка без файлов.
## Три мягких низкочастотных трека (меню/магазин, бой, босс) генерируются
## синтезом при запуске и плавно сменяют друг друга кроссфейдом за 1.5 сек.

const RATE := 22050
const LOOP_DUR := {"menu": 16.0, "combat": 16.0, "boss": 16.0}
const BPM := {"menu": 80.0, "combat": 112.0, "boss": 128.0}
const PROG := [0, 5, 3, 7]
const FADE := 1.5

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
		p.volume_db = 0.0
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
	nxt.volume_db = -60.0 if not instant else 0.0
	nxt.play()
	_cur = 1 - _cur
	if instant:
		old.stop()
		return
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(nxt, "volume_db", 0.0, FADE)
	_tween.tween_property(old, "volume_db", -45.0, FADE)
	_tween.chain().tween_callback(func() -> void: old.stop())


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
			_add_note(buf, t0, beat * 4.2, root, 0.28, "pad")
			_add_note(buf, t0, beat * 4.2, _freq(3 + step), 0.14, "pad")
			_add_note(buf, t0, beat * 4.2, _freq(7 + step), 0.10, "pad")
			for k in 4:
				_add_note(buf, t0 + beat * float(k), beat * 0.9, _freq(7 + step) * 2.0, 0.05, "pluck")
		elif mode == "combat":
			_add_note(buf, t0, beat * 1.8, root, 0.34, "bass")
			_add_note(buf, t0 + beat * 2.0, beat * 1.8, root * 1.5, 0.24, "bass")
			for k in 8:
				var oct := 2.0 if k % 2 == 0 else 1.5
				_add_note(buf, t0 + beat * float(k) * 0.5, beat * 0.4, _freq(step + 12) * oct, 0.06, "pluck")
			_add_kick(buf, t0, 0.18)
			_add_kick(buf, t0 + beat * 2.0, 0.14)
		else:
			_add_note(buf, t0, beat * 1.0, root, 0.40, "bass")
			_add_note(buf, t0 + beat * 1.5, beat * 0.9, root * 1.5, 0.28, "bass")
			_add_note(buf, t0, beat * 4.0, _freq(step + 12), 0.07, "pad")
			for k in 4:
				_add_kick(buf, t0 + beat * float(k), 0.24)
			for k in 8:
				_add_note(buf, t0 + beat * float(k) * 0.5, beat * 0.3, _freq(step + 19), 0.045, "pluck")
	# Мягкий Low-Pass по всему треку: никаких резких верхов.
	var alpha := 1.0 - exp(-TAU * 2400.0 / float(RATE))
	var lp := 0.0
	for i in n:
		lp += alpha * (buf[i] - lp)
		buf[i] = lp
	_seam_blend(buf, int(0.35 * RATE))
	var peak := 0.0001
	for v in buf:
		peak = maxf(peak, absf(v))
	var k := 0.8 / peak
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


func _add_note(buf: PackedFloat32Array, start: float, dur: float, f: float, amp: float, kind: String) -> void:
	var n := buf.size()
	var s := int(start * RATE)
	var ln := int(dur * RATE)
	var attack := 0.02
	var curve := 1.8
	if kind == "pad":
		attack = 0.45
		curve = 0.45
	elif kind == "bass":
		attack = 0.012
		curve = 1.6
	for i in ln:
		var idx := s + i
		if idx >= n:
			break
		var t := float(i) / float(maxi(1, ln))
		var sec := float(i) / float(RATE)
		var env := minf(sec / attack, 1.0) * pow(maxf(0.0, 1.0 - t), curve)
		var v := sin(TAU * f * sec) + 0.25 * sin(TAU * f * 2.0 * sec) * 0.4
		if kind == "pluck":
			v = sin(TAU * f * sec) * 0.7 + 0.3 * sin(TAU * f * 1.5 * sec)
		buf[idx] += v * env * amp


func _add_kick(buf: PackedFloat32Array, start: float, amp: float) -> void:
	var n := buf.size()
	var s := int(start * RATE)
	var ln := int(0.22 * RATE)
	var phase := 0.0
	for i in ln:
		var idx := s + i
		if idx >= n:
			break
		var t := float(i) / float(ln)
		var f := lerpf(110.0, 42.0, t)
		phase += TAU * f / float(RATE)
		var env := pow(maxf(0.0, 1.0 - t), 2.0) * minf(float(i) / 40.0, 1.0)
		buf[idx] += sin(phase) * env * amp


func _seam_blend(buf: PackedFloat32Array, fade: int) -> void:
	var n := buf.size()
	if fade <= 0 or fade >= n:
		return
	for i in fade:
		var w := float(i) / float(fade)
		buf[i] = buf[i] * w + buf[n - fade + i] * (1.0 - w)
