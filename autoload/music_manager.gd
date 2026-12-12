extends Node

## Автозагрузка «MusicManager»: процедурная музыка без файлов.
## Три стерео-трека (меню, бой, босс): мягкий пэд-аккорд, бас, арпеджио
## с эхом и низкий удар. Ноты заворачиваются через границу петли, поэтому
## шва не слышно. Шина Music добавляет реверберацию и ширину стерео,
## так что звук объёмный и не «шепчет» в ухо.

const RATE := 22050
const LOOP_DUR := {"menu": 16.0, "combat": 16.0, "boss": 16.0}
const BPM := {"menu": 72.0, "combat": 104.0, "boss": 120.0}
const FADE := 1.2

## Аккорды в полутонах от ля. Меню — мягкие септаккорды, бой — триады,
## босс — с тритоном для тревоги.
const CHORDS := {
	"menu": [
		{"root": 0.0, "notes": [0, 3, 7, 10]},
		{"root": -4.0, "notes": [0, 4, 7, 11]},
		{"root": 3.0, "notes": [0, 4, 7, 10]},
		{"root": -2.0, "notes": [0, 4, 7, 9]},
	],
	"combat": [
		{"root": 0.0, "notes": [0, 3, 7]},
		{"root": -2.0, "notes": [0, 4, 7]},
		{"root": -4.0, "notes": [0, 4, 7]},
		{"root": 3.0, "notes": [0, 3, 7]},
	],
	"boss": [
		{"root": 0.0, "notes": [0, 3, 7]},
		{"root": 0.0, "notes": [0, 3, 7]},
		{"root": -2.0, "notes": [0, 4, 7]},
		{"root": -5.0, "notes": [0, 6, 7]},
	],
}

## Мелодия меню: редкие ноты через паузы (-99). Держит атмосферу, не мешает.
const MELODY_MENU := [
	[12.0, -99.0, 15.0, -99.0],
	[19.0, -99.0, 15.0, -99.0],
	[12.0, -99.0, 7.0, -99.0],
	[10.0, -99.0, 9.0, -99.0],
]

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
	var l := PackedFloat32Array()
	var r := PackedFloat32Array()
	l.resize(n)
	r.resize(n)
	var bpm: float = BPM[mode]
	var beat := 60.0 / bpm
	var bars := maxi(4, int(round(dur / (beat * 4.0))))
	var prog: Array = CHORDS[mode]
	for bar in bars:
		var t0 := float(bar) * beat * 4.0
		var ch: Dictionary = prog[bar % prog.size()]
		var root_s: float = float(ch["root"])
		var notes: Array = ch["notes"]
		# Пэд: аккорд на такт, широко по стерео, мягкая атака.
		var cnt := float(notes.size())
		for j in notes.size():
			var semis := root_s + float(notes[j]) + 12.0
			var pan := lerpf(-0.75, 0.75, float(j) / maxf(1.0, cnt - 1.0))
			_add_note(l, r, t0, beat * 3.9, _freq(semis), 0.050, "pad", pan, 0.014)
		if mode == "menu":
			_add_note(l, r, t0, beat * 3.4, _freq(root_s - 12.0), 0.22, "bass", 0.0)
			_add_note(l, r, t0 + beat * 2.0, beat * 1.4, _freq(root_s - 12.0), 0.11, "bass", 0.0)
		elif mode == "combat":
			_add_note(l, r, t0, beat * 1.5, _freq(root_s - 12.0), 0.24, "bass", 0.0)
			_add_note(l, r, t0 + beat * 2.0, beat * 1.4, _freq(root_s - 12.0), 0.20, "bass", 0.0)
		else:
			for k in 4:
				_add_note(l, r, t0 + beat * float(k), beat * 0.8, _freq(root_s - 12.0), 0.22, "bass", 0.0)
		if mode == "menu":
			var mel: Array = MELODY_MENU[bar % MELODY_MENU.size()]
			for k in 4:
				var m: float = float(mel[k])
				if m < -50.0:
					continue
				var pan := 0.35 if k % 2 == 0 else -0.35
				_add_pluck(l, r, t0 + beat * float(k), beat * 1.5, _freq(root_s + m), 0.085, pan)
		else:
			# Арпеджио по нотам аккорда: 8 восьмых, лёгкое эхо и качание панорамы.
			for k in 8:
				var idx := k % notes.size()
				var oct := 12.0 + (12.0 if k >= 4 else 0.0)
				var amp := 0.040 if mode == "combat" else 0.034
				var pan := 0.4 if k % 2 == 0 else -0.4
				_add_pluck(l, r, t0 + beat * float(k) * 0.5, beat * 0.45, _freq(root_s + float(notes[idx]) + oct), amp, pan)
		if mode == "combat":
			_add_kick(l, r, t0, 0.15)
			_add_kick(l, r, t0 + beat * 2.0, 0.11)
			_add_tick(l, r, t0 + beat * 1.5, 0.018, 5200.0)
			_add_tick(l, r, t0 + beat * 3.5, 0.014, 5600.0)
		elif mode == "boss":
			for k in 4:
				_add_kick(l, r, t0 + beat * float(k), 0.18)
			for k in 8:
				_add_tick(l, r, t0 + beat * float(k) * 0.5, 0.016, 6000.0)
	# Мягкий Low-Pass по всему треку, затем срез постоянки.
	var a_lp := 1.0 - exp(-TAU * 3600.0 / float(RATE))
	var a_hp := 1.0 - exp(-TAU * 28.0 / float(RATE))
	var lp_l := 0.0
	var lp_r := 0.0
	var hp_l := 0.0
	var hp_r := 0.0
	for i in n:
		lp_l += a_lp * (l[i] - lp_l)
		lp_r += a_lp * (r[i] - lp_r)
		hp_l += a_hp * (lp_l - hp_l)
		hp_r += a_hp * (lp_r - hp_r)
		l[i] = lp_l - hp_l
		r[i] = lp_r - hp_r
	var peak := 0.0001
	for i in n:
		peak = maxf(peak, maxf(absf(l[i]), absf(r[i])))
	# Короткий шов: последние 30 мс плавно переходят в начало, щелчка нет.
	var fade := mini(n / 2, int(0.03 * RATE))
	for i in fade:
		var w := float(i) / float(fade)
		l[i] = l[i] * w + l[n - fade + i] * (1.0 - w)
		r[i] = r[i] * w + r[n - fade + i] * (1.0 - w)
	var k := 0.80 / peak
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
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	return wav


func _freq(semitones: float) -> float:
	return 220.0 * pow(2.0, semitones / 12.0)


## Нота пишется с переносом через конец петли. У каждого вида свой тембр
## и своя атака. Пан задаёт положение, haas — микро-задержку правого канала
## для ширины стерео.
func _add_note(l: PackedFloat32Array, r: PackedFloat32Array, start: float, dur: float, f: float, amp: float, kind: String, pan: float, haas := 0.0) -> void:
	var n := l.size()
	var s := int(start * RATE)
	var ln := int(dur * RATE)
	if ln <= 0:
		return
	var attack := 0.06
	var curve := 2.0
	if kind == "pad":
		attack = 0.45
		curve = 0.85
	elif kind == "bass":
		attack = 0.018
		curve = 1.7
	else:
		attack = 0.005
		curve = 2.9
	var pc := clampf(pan, -1.0, 1.0)
	var gl := sqrt(0.5 * (1.0 - pc))
	var gr := sqrt(0.5 * (1.0 + pc))
	var det := 1.0037
	var h := int(haas * RATE)
	for i in ln:
		var idx := (s + i) % n
		var t := float(i) / float(ln)
		var sec := float(i) / float(RATE)
		var env := minf(sec / attack, 1.0) * pow(maxf(0.0, 1.0 - t), curve)
		var vl := 0.0
		var vr := 0.0
		var ph := f * sec
		if kind == "pad":
			var trem := 1.0 + 0.10 * sin(TAU * 0.32 * sec)
			vl = (sin(TAU * ph) + 0.32 * sin(TAU * ph * 2.0) + 0.12 * sin(TAU * ph * 3.004)) * trem
			vr = (sin(TAU * ph * det) + 0.32 * sin(TAU * ph * det * 2.0)) * trem
		elif kind == "bass":
			vl = sin(TAU * ph) + 0.22 * sin(TAU * ph * 2.0) + 0.07 * sin(TAU * ph * 3.0)
			vr = vl
		else:
			var d2 := exp(-sec * 7.0)
			vl = sin(TAU * ph) + 0.24 * sin(TAU * ph * 2.0) * d2
			vr = vl
		var e := env * amp
		l[idx] += vl * e * gl
		var ri := (s + i + h) % n
		r[ri] += vr * e * gr


## Плак с эхом: два затухающих повтора в противоположных каналах.
func _add_pluck(l: PackedFloat32Array, r: PackedFloat32Array, start: float, dur: float, f: float, amp: float, pan: float) -> void:
	_add_note(l, r, start, dur, f, amp, "pluck", pan)
	_add_note(l, r, start + 0.29, dur * 0.8, f, amp * 0.32, "pluck", -pan * 0.9)
	_add_note(l, r, start + 0.55, dur * 0.6, f, amp * 0.14, "pluck", pan * 0.6)


func _add_kick(l: PackedFloat32Array, r: PackedFloat32Array, start: float, amp: float) -> void:
	var n := l.size()
	var s := int(start * RATE)
	var ln := int(0.24 * RATE)
	var phase := 0.0
	for i in ln:
		var idx := (s + i) % n
		var t := float(i) / float(ln)
		var f := lerpf(105.0, 42.0, t)
		phase += TAU * f / float(RATE)
		var env := pow(maxf(0.0, 1.0 - t), 2.4) * minf(float(i) / 40.0, 1.0)
		var v := sin(phase) * env * amp
		l[idx] += v * 0.707
		r[idx] += v * 0.707


## Тихий шумовой тик (хай-хэт): высокий срез, короткий спад, случайная панорама.
func _add_tick(l: PackedFloat32Array, r: PackedFloat32Array, start: float, amp: float, hz: float) -> void:
	var n := l.size()
	var s := int(start * RATE)
	var ln := int(0.06 * RATE)
	var a_hi := 1.0 - exp(-TAU * clampf(hz, 400.0, 9000.0) / float(RATE))
	var lp := 0.0
	var pan := randf_range(-0.55, 0.55)
	var gl := sqrt(0.5 * (1.0 - pan))
	var gr := sqrt(0.5 * (1.0 + pan))
	for i in ln:
		var idx := (s + i) % n
		var x := randf_range(-1.0, 1.0)
		lp += a_hi * (x - lp)
		var t := float(i) / float(ln)
		var e := pow(1.0 - t, 3.2) * amp
		l[idx] += x * e * gl
		r[idx] += x * e * gr
