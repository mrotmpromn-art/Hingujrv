extends Node2D

## «Пустошь помнит» — top-down шутер о цикле смертей и возрождений.
## Порт сюжетной аркады: пустошь, ружьё, зомби, случайные смерти,
## ослабление врагов после каждой гибели, главный зомбарь и финальный твист.

enum State { MENU, STORY, PLAY, DEATH, INTERLUDE, ENDING }

const W := 960.0
const H := 640.0
const BOSS_LIFE := 5

const COL_GROUND := Color("b09468")
const COL_ROCK := Color("8f7c58")
const COL_ROCK_HI := Color("a5906a")
const COL_BUSH := Color("7a6a45")
const COL_CRACK := Color(0.35, 0.29, 0.19, 0.5)
const COL_ZOMBIE := Color("5a7a2a")
const COL_ZOMBIE_BOSS := Color("4a5a22")
const COL_ZOMBIE_HIT := Color("cfe0b0")
const COL_ZOMBIE_EDGE := Color("2c3a12")
const COL_ZOMBIE_EYE := Color("d8d0b0")
const COL_SKIN := Color("caa27a")
const COL_PLAYER_EDGE := Color("3d2a14")
const COL_BULLET := Color("ffd75a")
const COL_PANEL := Color(0.08, 0.055, 0.024, 0.75)
const COL_TEXT := Color("f2e4c0")
const COL_TEXT_DIM := Color("c7b48a")
const COL_TEXT_GOLD := Color("c8a03a")
const COL_TEXT_BRIGHT := Color("e8d5a8")
const COL_TEXT_RED := Color("ff5a4a")
const COL_TEXT_GREEN := Color("9adf8a")

var state: int = State.MENU
var life := 1
var deaths := 0
var total_kills := 0
var weaken := 1.0
var last_death_cause := "неизвестная причина"
var frame := 0

var story_lines: Array = []
var story_chars := 0.0
var story_done := false
var end_line := 0
var end_chars := 0
var end_timer := 0

var player := {}
var zombies: Array = []
var bullets: Array = []
var pickups: Array = []
var particles: Array = []
var msg_log: Array = []
var decorations: Array = []
var ex_human = null
var boss = null
var wave := {"quota": 0, "spawned": 0, "active": false}
var poison := 0.0
var shake := 0.0

var rng := RandomNumberGenerator.new()
var sfx_player: AudioStreamPlayer
var sounds := {}

@onready var font: Font = ThemeDB.fallback_font


func _ready() -> void:
	rng.randomize()
	sfx_player = AudioStreamPlayer.new()
	sfx_player.volume_db = -6.0
	add_child(sfx_player)
	_make_sounds()
	start_life(1)
	state = State.MENU


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		handle_key(event.physical_keycode)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		handle_key(KEY_ENTER)


func _physics_process(_delta: float) -> void:
	frame += 1
	if shake > 0:
		shake -= 1
	match state:
		State.PLAY:
			update_play()
		State.STORY:
			advance_story()
		State.ENDING:
			advance_ending()
	queue_redraw()


# ---------------------------------------------------------------- сюжет

func base_story() -> Array:
	return [
		"Ты просыпаешься в пустоши.",
		"Голова пуста. Кто ты? Откуда ты?",
		"Память — как песок, высыпающийся сквозь пальцы.",
		"Вокруг, ковыляя на гниющих ногах, бредут ОНИ.",
		"Рядом с тобой лежит ружьё. Судьба не оставляет выбора.",
	]

func next_story(n: int) -> Array:
	return [
		"Жизнь №%d. Очередной человек приходит в пустошь." % n,
		"Он ничего не знает о тех, кто погиб здесь до него.",
		"В метре от него стоит ОН — бывший человек, застывший зомби.",
		"Аккуратно, не дыша, новичок забирает его ружьё.",
		"Впереди — гнилые силуэты. Снова.",
	]

func boss_story() -> Array:
	return [
		"Из пепла поднимается ОН. Главный зомбарь.",
		"Гора гниющего мяса, в которой ещё теплится злоба.",
		"Все, кто умирал в этих пустошах, смотрят твоими глазами.",
		"Сегодня всё закончится. Одним из двух.",
		"СТРЕЛЯЙ.",
	]

func ending_lines() -> Array:
	return [
		"Главный зомбарь падает. Пустошь замолкает впервые за всё время.",
		"И тогда — вспышка. Память возвращается. Вся. До самого конца.",
		"Ты не человек. Ты никогда им не был.",
		"Ты — вирус. Мутировавший штамм, обретший сознание.",
		"Каждая смерть была лишь сменой носителя.",
		"Каждое ружьё, каждая «твоя» рука — лишь твой инструмент.",
		"Эти люди не были твоими врагами. Эти зомби — не были монстрами.",
		"Всё это время ты убивал не чужих.",
		"Ты убивал себе подобных.",
		"",
		"КОНЕЦ",
		"Убийств: %d · Смертей: %d · Жизней прожито: %d" % [total_kills, deaths, life],
	]


func start_new_game() -> void:
	deaths = 0
	total_kills = 0
	weaken = 1.0
	story_lines = base_story()
	story_chars = 0.0
	story_done = false
	start_life(1)
	state = State.STORY


func go_next_life() -> void:
	var next := life + 1
	story_lines = boss_story() if next == BOSS_LIFE else next_story(next)
	story_chars = 0.0
	story_done = false
	start_life(next)
	state = State.STORY


func start_life(n: int) -> void:
	life = n
	poison = 0.0
	shake = 0.0
	boss = null
	ex_human = null
	zombies = []
	bullets = []
	pickups = []
	particles = []
	msg_log = []
	decorations = []
	player = make_player()
	var quota := 8
	if n == 2:
		quota = 11
	elif n == 3:
		quota = 14
	elif n == 4:
		quota = 17
	wave = {"quota": quota, "spawned": 0, "active": false}
	for i in 60:
		decorations.append({
			"x": rng.randf_range(0, W),
			"y": rng.randf_range(0, H),
			"t": rng.randi_range(0, 2),
			"s": rng.randf_range(0.6, 1.6),
		})
	if n == 1:
		pickups.append({"x": W / 2.0 + 40, "y": H / 2.0 + 10, "kind": "rifle_ground"})
	else:
		ex_human = {"x": W / 2.0 + 130, "y": H / 2.0, "r": 14.0, "hit_t": 0, "dormant": true, "wob": rng.randf_range(0, TAU), "atk_cd": 0}
	msg("Пустошь встречает тебя молчанием.")


func make_player() -> Dictionary:
	return {
		"x": W / 2.0, "y": H / 2.0, "r": 13.0,
		"hp": 100.0, "max_hp": 100.0, "speed": 2.6,
		"has_rifle": false, "mag": 0, "mag_size": 8, "reserve": 0,
		"reloading": 0, "fire_cd": 0, "aim": 0.0,
		"invuln": 60, "walk_t": 0.0,
		"inv": {"canned": 0, "fish": 0},
	}


# ---------------------------------------------------------------- ввод

func handle_key(key: int) -> void:
	match state:
		State.MENU:
			if key == KEY_ENTER or key == KEY_SPACE:
				start_new_game()
		State.STORY:
			if key == KEY_ENTER or key == KEY_SPACE:
				if not story_done:
					story_chars = 99999.0
					story_done = true
				else:
					state = State.PLAY
		State.DEATH, State.INTERLUDE:
			if key == KEY_ENTER or key == KEY_SPACE:
				go_next_life()
		State.ENDING:
			if key == KEY_ENTER or key == KEY_SPACE:
				advance_ending_key()
		State.PLAY:
			match key:
				KEY_R:
					start_reload()
				KEY_1:
					eat("canned")
				KEY_2:
					eat("fish")
				KEY_E:
					interact()


func advance_story() -> void:
	var total := 0.0
	for line in story_lines:
		total += line.length()
	story_chars += 0.8
	if story_chars >= total:
		story_chars = total
		story_done = true


func advance_ending_key() -> void:
	var lines := ending_lines()
	if end_line >= lines.size():
		state = State.MENU
		return
	if end_chars < lines[end_line].length():
		end_chars = lines[end_line].length()
	else:
		end_line += 1
		end_chars = 0


func advance_ending() -> void:
	end_timer += 1
	var lines := ending_lines()
	if end_line < lines.size() and end_chars < lines[end_line].length() and end_timer % 2 == 0:
		end_chars += 1


# ---------------------------------------------------------------- еда и случайные смерти

func eat(kind: String) -> void:
	if player.inv[kind] <= 0:
		return
	player.inv[kind] -= 1
	if kind == "canned":
		if rng.randf() < 0.15:
			msg("Этот консерв протух…", COL_TEXT_GREEN)
			start_poison("отравление протухшими консервами")
			return
		player.hp = clampf(player.hp + 25.0, 0.0, player.max_hp)
		msg("+25 HP. Консервы были съедобны.", Color("c0ffd0"))
		play_sfx("pick")
	else:
		if rng.randf() < 0.35:
			msg("Рыба была протухшей…", COL_TEXT_GREEN)
			start_poison("отравление съеденной рыбой")
			return
		player.hp = clampf(player.hp + 40.0, 0.0, player.max_hp)
		msg("+40 HP. Рыба, на удивление, свежая.", Color("c0ffd0"))
		play_sfx("pick")


func start_poison(cause: String) -> void:
	poison = 3.2
	last_death_cause = cause
	msg("Ты чувствуешь, как яд растекается по телу…", COL_TEXT_GREEN)
	play_sfx("hurt")


func start_reload() -> void:
	if not player.has_rifle or player.reloading > 0 or player.mag >= player.mag_size or player.reserve <= 0:
		return
	player.reloading = 72
	play_sfx("reload")


func interact() -> void:
	for i in range(pickups.size() - 1, -1, -1):
		var p: Dictionary = pickups[i]
		if p.kind == "rifle_ground" and dist2d(p, player) < 34.0:
			pickups.remove_at(i)
			give_rifle()
			msg("Ружьё в руках. Пора.", Color("ffe9a0"))
			return
	if ex_human != null and dist2d(ex_human, player) < 34.0 and ex_human.dormant:
		give_rifle()
		msg("Ты забрал ружьё у бывшего человека.", Color("ffe9a0"))
		msg("Он открыл глаза. Он больше не спит.", Color("ff8080"))
		zombies.append({
			"x": ex_human.x, "y": ex_human.y, "r": ex_human.r,
			"hp": 40.0 * weaken, "max_hp": 40.0 * weaken,
			"speed": 0.75 * (0.6 + 0.4 * weaken),
			"dmg": maxf(1.0, 8.0 * weaken),
			"hit_t": 0, "atk_cd": 40, "wob": ex_human.wob, "is_boss": false,
		})
		ex_human = null


func give_rifle() -> void:
	player.has_rifle = true
	player.mag = player.mag_size
	player.reserve = 40
	wave.active = true
	play_sfx("pick")


# ---------------------------------------------------------------- спавн и зомби

func edge_spawn_point() -> Vector2:
	var p := Vector2(-20, -20)
	for tries in 20:
		var side := rng.randi_range(0, 3)
		if side == 0:
			p = Vector2(rng.randf_range(0, W), -20)
		elif side == 1:
			p = Vector2(rng.randf_range(0, W), H + 20)
		elif side == 2:
			p = Vector2(-20, rng.randf_range(0, H))
		else:
			p = Vector2(W + 20, rng.randf_range(0, H))
		if p.distance_to(Vector2(player.x, player.y)) > 240.0:
			break
	return p


func spawn_zombie() -> void:
	var p := edge_spawn_point()
	zombies.append({
		"x": p.x, "y": p.y, "r": 13.0,
		"hp": (55.0 + (life - 1) * 10.0) * weaken,
		"max_hp": (55.0 + (life - 1) * 10.0) * weaken,
		"speed": (rng.randf_range(0.65, 1.15) + (life - 1) * 0.06) * (0.6 + 0.4 * weaken),
		"dmg": maxf(1.0, (10.0 + life * 2.0) * weaken),
		"hit_t": 0, "atk_cd": 0, "wob": rng.randf_range(0, TAU), "is_boss": false,
	})
	wave.spawned += 1


func spawn_boss() -> void:
	var p := edge_spawn_point()
	boss = {
		"x": p.x, "y": p.y, "r": 32.0,
		"hp": 650.0 * weaken, "max_hp": 650.0 * weaken,
		"speed": 1.05, "dmg": maxf(2.0, 26.0 * weaken),
		"hit_t": 0, "atk_cd": 0, "wob": 0.0,
		"charge_t": 300, "charging": 0, "is_boss": true,
	}
	zombies.append(boss)
	msg("ГЛАВНЫЙ ЗОМБАРЬ ИДЁТ ЗА ТОБОЙ", Color("ff8080"))
	play_sfx("boss")


func kill_zombie(z: Dictionary, i: int) -> void:
	total_kills += 1
	play_sfx("die")
	for k in 14:
		particles.append(blood_particle(z.x, z.y, "5a7a2a"))
	if z == boss:
		zombies.remove_at(i)
		boss = null
		var timer := get_tree().create_timer(0.9)
		timer.timeout.connect(_on_boss_killed)
		return
	zombies.remove_at(i)
	var roll := rng.randf()
	if roll < 0.30:
		pickups.append({"x": z.x, "y": z.y, "kind": "ammo"})
	elif roll < 0.44:
		pickups.append({"x": z.x, "y": z.y, "kind": "medkit"})
	elif roll < 0.56:
		pickups.append({"x": z.x, "y": z.y, "kind": "canned"})
	elif roll < 0.64:
		pickups.append({"x": z.x, "y": z.y, "kind": "fish"})


func _on_boss_killed() -> void:
	if state != State.PLAY:
		return
	state = State.ENDING
	end_line = 0
	end_chars = 0
	end_timer = 0


func blood_particle(x: float, y: float, hex: String) -> Dictionary:
	return {
		"x": x + rng.randf_range(-4, 4), "y": y + rng.randf_range(-4, 4),
		"vx": rng.randf_range(-3, 3), "vy": rng.randf_range(-3, 3),
		"t": rng.randf_range(15, 35), "c": Color(hex),
	}


func hurt_player(dmg: float, cause: String) -> void:
	if player.invuln > 0 or poison > 0:
		return
	player.hp -= dmg
	player.invuln = 30
	play_sfx("hurt")
	shake = 10
	last_death_cause = cause
	if player.hp <= 0:
		player_die()


func player_die() -> void:
	player.hp = 0
	deaths += 1
	weaken *= 0.85
	play_sfx("die")
	state = State.DEATH


func weaken_pct() -> int:
	return int(round((1.0 - weaken) * 100.0))


# ---------------------------------------------------------------- игровой апдейт

func update_play() -> void:
	var dx := 0.0
	var dy := 0.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		dy -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		dy += 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		dx -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		dx += 1.0
	if dx != 0.0 or dy != 0.0:
		var l := sqrt(dx * dx + dy * dy)
		player.x = clampf(player.x + dx / l * player.speed, 10.0, W - 10.0)
		player.y = clampf(player.y + dy / l * player.speed, 10.0, H - 10.0)
		player.walk_t += 0.3
	player.aim = (get_global_mouse_position() - Vector2(player.x, player.y)).angle()
	if player.invuln > 0:
		player.invuln -= 1
	if player.fire_cd > 0:
		player.fire_cd -= 1
	if player.reloading > 0:
		player.reloading -= 1
		if player.reloading == 0:
			var take: int = mini(player.mag_size - player.mag, player.reserve)
			player.mag += take
			player.reserve -= take
			play_sfx("reload")
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and player.has_rifle and player.fire_cd <= 0 and player.reloading <= 0:
		if player.mag > 0:
			player.mag -= 1
			player.fire_cd = 20
			var a: float = player.aim + rng.randf_range(-0.03, 0.03)
			bullets.append({
				"x": player.x + cos(a) * 18.0, "y": player.y + sin(a) * 18.0,
				"vx": cos(a) * 14.0, "vy": sin(a) * 14.0, "t": 60,
			})
			shake = 4
			play_sfx("shot")
		else:
			start_reload()

	if poison > 0:
		poison -= 1.0 / 60.0
		player.hp -= 0.55
		if frame % 12 == 0:
			particles.append({
				"x": player.x + rng.randf_range(-8, 8), "y": player.y - 14,
				"vx": rng.randf_range(-0.5, 0.5), "vy": -1.2, "t": 30, "c": Color("7dff6a"),
			})
		if player.hp <= 0:
			player_die()
			return

	if wave.active and wave.spawned < wave.quota and frame % maxi(40, 110 - life * 10) == 0:
		spawn_zombie()
	if life == BOSS_LIFE and wave.active and boss == null and wave.spawned >= wave.quota and zombies.is_empty():
		spawn_boss()

	if ex_human != null:
		ex_human.wob += 0.05
		if not ex_human.dormant:
			if ex_human.hit_t > 0:
				ex_human.hit_t -= 1
			var a2: float = (Vector2(player.x, player.y) - Vector2(ex_human.x, ex_human.y)).angle()
			ex_human.x += cos(a2) * 0.7
			ex_human.y += sin(a2) * 0.7
			ex_human.atk_cd -= 1
			if dist2d(ex_human, player) < ex_human.r + player.r + 2.0 and ex_human.atk_cd <= 0:
				ex_human.atk_cd = 50
				hurt_player(8.0 * weaken, "нападение бывшего человека")

	for i in range(zombies.size() - 1, -1, -1):
		var z: Dictionary = zombies[i]
		if z.hit_t > 0:
			z.hit_t -= 1
		z.wob += 0.15
		var sp: float = z.speed
		if z.is_boss:
			z.charge_t -= 1
			if z.charge_t <= 0 and z.charging == 0:
				z.charging = 70
				z.charge_t = 320
				msg("Зомбарь яростно мчится к тебе!", Color("ff8080"))
			if z.charging > 0:
				z.charging -= 1
				sp *= 2.6
		var za: float = (Vector2(player.x, player.y) - Vector2(z.x, z.y)).angle()
		z.x += cos(za) * sp
		z.y += sin(za) * sp
		z.x = clampf(z.x, -40.0, W + 40.0)
		z.y = clampf(z.y, -40.0, H + 40.0)
		z.atk_cd -= 1
		if dist2d(z, player) < z.r + player.r and z.atk_cd <= 0:
			z.atk_cd = 55
			var cause := "удар главного зомбаря" if z.is_boss else "зомби разорвали тебя"
			hurt_player(z.dmg, cause)

	for i in range(bullets.size() - 1, -1, -1):
		var b: Dictionary = bullets[i]
		b.x += b.vx
		b.y += b.vy
		b.t -= 1
		if b.t <= 0 or b.x < 0 or b.x > W or b.y < 0 or b.y > H:
			bullets.remove_at(i)
			continue
		var consumed := false
		for j in range(zombies.size() - 1, -1, -1):
			var z2: Dictionary = zombies[j]
			if Vector2(z2.x - b.x, z2.y - b.y).length() < z2.r + 3.0:
				z2.hp -= 34
				z2.hit_t = 6
				for k in 5:
					particles.append(blood_particle(b.x, b.y, "6a8a34"))
				play_sfx("hit")
				if z2.hp <= 0:
					kill_zombie(z2, j)
				consumed = true
				break
		if consumed:
			bullets.remove_at(i)

	for i in range(pickups.size() - 1, -1, -1):
		var p2: Dictionary = pickups[i]
		if p2.kind == "rifle_ground":
			continue
		if dist2d(p2, player) < 24.0:
			match p2.kind:
				"ammo":
					player.reserve += 10
					msg("+10 патронов", Color("ffe9a0"))
				"medkit":
					player.hp = clampf(player.hp + 30.0, 0.0, player.max_hp)
					msg("+30 HP", Color("c0ffd0"))
				"canned":
					player.inv.canned += 1
					msg("Подобраны консервы (1 — съесть)", COL_TEXT)
				"fish":
					player.inv.fish += 1
					msg("Подобрана рыба. Есть риск… (2 — съесть)", COL_TEXT)
			play_sfx("pick")
			pickups.remove_at(i)

	for i in range(particles.size() - 1, -1, -1):
		var p3: Dictionary = particles[i]
		p3.x += p3.vx
		p3.y += p3.vy
		p3.t -= 1
		if p3.t <= 0:
			particles.remove_at(i)

	for i in range(msg_log.size() - 1, -1, -1):
		msg_log[i].t -= 1
		if msg_log[i].t <= 0:
			msg_log.remove_at(i)

	if wave.active and wave.spawned >= wave.quota and zombies.is_empty() and life < BOSS_LIFE:
		state = State.INTERLUDE


func msg(text: String, color: Color = COL_TEXT) -> void:
	msg_log.push_back({"text": text, "color": color, "t": 260})
	if msg_log.size() > 5:
		msg_log.pop_front()


func dist2d(a: Dictionary, b: Dictionary) -> float:
	return Vector2(a.x - b.x, a.y - b.y).length()


# ---------------------------------------------------------------- звук

func _make_sounds() -> void:
	sounds = {
		"shot": _make_wav(0.0, 0.12, "noise"),
		"hit": _make_wav(220.0, 0.06, "sine"),
		"die": _make_wav(70.0, 0.3, "saw"),
		"pick": _make_wav(660.0, 0.08, "sine"),
		"hurt": _make_wav(110.0, 0.15, "saw"),
		"reload": _make_wav(420.0, 0.1, "sine"),
		"boss": _make_wav(60.0, 1.0, "saw"),
	}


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
				v = rng.randf_range(-1.0, 1.0)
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


func play_sfx(sfx_name: String) -> void:
	if not sounds.has(sfx_name):
		return
	sfx_player.stream = sounds[sfx_name]
	sfx_player.play()


# ---------------------------------------------------------------- отрисовка

func _draw() -> void:
	match state:
		State.MENU:
			draw_menu()
		State.STORY:
			draw_story()
		State.PLAY, State.DEATH, State.INTERLUDE:
			draw_world()
			if state == State.DEATH:
				draw_death_overlay()
			elif state == State.INTERLUDE:
				draw_interlude_overlay()
		State.ENDING:
			draw_ending()


func draw_ground() -> void:
	draw_rect(Rect2(0, 0, W, H), COL_GROUND)
	for d in decorations:
		var pos := Vector2(d.x, d.y)
		if d.t == 0:
			draw_circle(pos, 9.0 * d.s, COL_ROCK)
			draw_circle(pos + Vector2(-2, -2), 5.0 * d.s, COL_ROCK_HI)
		elif d.t == 1:
			for k in 5:
				var a := float(k) / 5.0 * TAU
				draw_line(pos, pos + Vector2(cos(a), sin(a)) * 8.0 * d.s, COL_BUSH, 1.5)
		else:
			draw_line(pos, pos + Vector2(14.0 * d.s, 4.0 * d.s), COL_CRACK, 1.0)
			draw_line(pos + Vector2(14.0 * d.s, 4.0 * d.s), pos + Vector2(26.0 * d.s, -3.0 * d.s), COL_CRACK, 1.0)
	draw_rect(Rect2(0, 0, W, H), Color(0.12, 0.07, 0.02, 0.25))


func draw_zombie_body(x: float, y: float, r: float, wob: float, hit_t: int, is_boss: bool) -> void:
	var sw := sin(wob) * (2.0 if is_boss else 1.5)
	var body := COL_ZOMBIE_HIT if hit_t > 0 else (COL_ZOMBIE_BOSS if is_boss else COL_ZOMBIE)
	var eye := Color("ff6060") if hit_t > 0 else COL_ZOMBIE_EYE
	var pos := Vector2(x, y)
	draw_circle(pos, r, body)
	draw_arc(pos, r, 0, TAU, 40, COL_ZOMBIE_EDGE, 2.0 if is_boss else 1.5)
	var eye_r := 4.5 if is_boss else 3.0
	draw_circle(pos + Vector2(-r * 0.3 + sw * 0.3, -r * 0.25), eye_r, eye)
	draw_circle(pos + Vector2(r * 0.3 + sw * 0.3, -r * 0.25), eye_r, eye)
	draw_line(pos + Vector2(-r * 0.35, r * 0.35), pos + Vector2(r * 0.35, r * 0.35), COL_ZOMBIE_EDGE, 1.5)
	if is_boss:
		draw_circle(pos + Vector2(0, -r - 8), 5.0 + sin(wob * 0.7) * 2.0, Color("7a1a1a"))


func draw_item_box(x: float, y: float, c: Color, glyph: String) -> void:
	draw_rect(Rect2(x - 8, y - 8, 16, 16), c)
	draw_rect(Rect2(x - 8, y - 8, 16, 16), Color(0, 0, 0, 0.33), false, 1.0)
	draw_string(font, Vector2(x - 8, y + 4), glyph, HORIZONTAL_ALIGNMENT_CENTER, 16, 11, Color("20180c"))


func draw_label(x: float, y: float, text: String) -> void:
	var size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
	draw_rect(Rect2(x - size.x / 2.0 - 6, y - 13, size.x + 12, 18), Color(0.08, 0.055, 0.024, 0.8))
	draw_string(font, Vector2(x - size.x / 2.0, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("ffe9a0"))


func draw_center(text: String, y: float, size: int, color: Color) -> void:
	draw_string(font, Vector2(0, y), text, HORIZONTAL_ALIGNMENT_CENTER, W, size, color)


func draw_world() -> void:
	var offset := Vector2.ZERO
	if shake > 0:
		offset = Vector2(rng.randf_range(-shake, shake) / 2.0, rng.randf_range(-shake, shake) / 2.0)
	draw_set_transform(offset, 0.0, Vector2.ONE)
	draw_ground()

	for p in pickups:
		if p.kind == "rifle_ground":
			draw_line(Vector2(p.x - 14, p.y + 4), Vector2(p.x + 14, p.y - 4), Color("4a3620"), 5.0)
			draw_line(Vector2(p.x + 2, p.y - 2), Vector2(p.x + 16, p.y - 6), Color("2c2c2c"), 3.0)
			if dist2d(p, player) < 60.0:
				draw_label(p.x, p.y - 26, "E — взять ружьё")
		elif p.kind == "ammo":
			draw_item_box(p.x, p.y, Color("c8a03a"), "II")
		elif p.kind == "medkit":
			draw_item_box(p.x, p.y, Color("e0e0e0"), "+")
		elif p.kind == "canned":
			draw_item_box(p.x, p.y, Color("9aa4ae"), "K")
		elif p.kind == "fish":
			draw_item_box(p.x, p.y, Color("7aa7c0"), "F")

	if ex_human != null:
		draw_zombie_body(ex_human.x, ex_human.y, ex_human.r, ex_human.wob, ex_human.hit_t, false)
		if ex_human.dormant:
			draw_string(font, Vector2(ex_human.x - 20, ex_human.y - 24), "z z z", HORIZONTAL_ALIGNMENT_CENTER, 40, 12, Color(1, 1, 1, 0.55))
			if dist2d(ex_human, player) < 60.0:
				draw_label(ex_human.x, ex_human.y - 36, "E — забрать ружьё")

	for z in zombies:
		draw_zombie_body(z.x, z.y, z.r, z.wob, z.hit_t, z.is_boss)

	var ppos := Vector2(player.x, player.y + sin(player.walk_t))
	var skin := Color("ffd0d0") if (player.invuln > 0 and frame % 8 < 4) else COL_SKIN
	draw_circle(ppos, player.r, skin)
	draw_arc(ppos, player.r, 0, TAU, 32, COL_PLAYER_EDGE, 2.0)
	draw_circle(ppos + Vector2(0, -4), 5.0, COL_PLAYER_EDGE)
	if player.has_rifle:
		draw_line(ppos + Vector2(cos(player.aim), sin(player.aim)) * 8.0, ppos + Vector2(cos(player.aim), sin(player.aim)) * 22.0, Color("2c2010"), 4.0)

	for b in bullets:
		draw_circle(Vector2(b.x, b.y), 3.0, COL_BULLET)

	for p4 in particles:
		var c: Color = p4.c
		c.a = clampf(p4.t / 20.0, 0.0, 1.0)
		draw_rect(Rect2(p4.x - 2, p4.y - 2, 4, 4), c)

	var m := get_global_mouse_position()
	draw_arc(m, 9.0, 0, TAU, 24, Color(0.12, 0.08, 0.03, 0.8), 1.5)
	for seg in [Vector2(-13, 0), Vector2(-5, 0), Vector2(5, 0), Vector2(13, 0), Vector2(0, -13), Vector2(0, -5), Vector2(0, 5), Vector2(0, 13)]:
		draw_line(m + seg * 0.6, m + seg, Color(0.12, 0.08, 0.03, 0.8), 1.5)

	draw_hud()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if poison > 0:
		var pulse := 0.18 + sin(frame * 0.3) * 0.08
		draw_rect(Rect2(0, 0, W, H), Color(0.23, 0.63, 0.16, pulse))
		draw_center("ОТРАВЛЕНИЕ!", 90, 22, Color("c8ffc0"))


func draw_hud() -> void:
	draw_rect(Rect2(12, 12, 220, 66), COL_PANEL)
	draw_rect(Rect2(20, 20, 200, 14), Color("3a2c16"))
	var hp_col := Color("6adf4a") if poison > 0 else (Color("ff3030") if player.hp <= 30 else Color("c04a3a"))
	draw_rect(Rect2(20, 20, 200.0 * clampf(player.hp / player.max_hp, 0.0, 1.0), 14), hp_col)
	draw_string(font, Vector2(20, 48), "HP %d/%d" % [maxi(0, ceili(player.hp)), player.max_hp], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COL_TEXT)
	draw_string(font, Vector2(20, 68), "Жизнь №%d  ·  Смертей: %d  ·  Убито: %d" % [life, deaths, total_kills], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COL_TEXT)

	draw_rect(Rect2(W - 232, 12, 220, 66), COL_PANEL)
	if player.has_rifle:
		var ammo_text := "ПЕРЕЗАРЯДКА…" if player.reloading > 0 else "%d / %d" % [player.mag, player.reserve]
		draw_string(font, Vector2(W - 232, 34), ammo_text, HORIZONTAL_ALIGNMENT_CENTER, 220, 16, COL_TEXT)
		draw_string(font, Vector2(W - 232, 56), "консервы x%d   рыба x%d" % [player.inv.canned, player.inv.fish], HORIZONTAL_ALIGNMENT_CENTER, 220, 12, COL_TEXT)
	else:
		draw_string(font, Vector2(W - 232, 40), "Найди ружьё (жёлтая метка E)", HORIZONTAL_ALIGNMENT_CENTER, 220, 13, COL_TEXT)

	var zw := 260.0
	draw_rect(Rect2(W / 2.0 - zw / 2.0, 12, zw, 24), COL_PANEL)
	var ztext := "зомби ослаблены на " + str(weaken_pct()) + "%" if weaken < 1.0 else "зомби в полной силе"
	draw_string(font, Vector2(W / 2.0 - zw / 2.0, 29), ztext, HORIZONTAL_ALIGNMENT_CENTER, zw, 12, COL_TEXT_GREEN if weaken < 1.0 else Color("d0c090"))

	if boss != null:
		draw_rect(Rect2(W / 2.0 - 210, 46, 420, 30), COL_PANEL)
		draw_rect(Rect2(W / 2.0 - 200, 52, 400, 12), Color("3a1616"))
		draw_rect(Rect2(W / 2.0 - 200, 52, 400.0 * clampf(boss.hp / boss.max_hp, 0.0, 1.0), 12), Color("c02020"))
		draw_center("ГЛАВНЫЙ ЗОМБАРЬ", 88, 13, Color("ffd0d0"))

	for i in msg_log.size():
		var m2: Dictionary = msg_log[i]
		var c2: Color = m2.color
		c2.a = clampf(m2.t / 60.0, 0.0, 1.0)
		draw_string(font, Vector2(14, H - 20 - (msg_log.size() - 1 - i) * 18), m2.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, c2)


func draw_menu() -> void:
	draw_ground()
	draw_rect(Rect2(0, 0, W, H), Color(0.04, 0.03, 0.015, 0.72))
	draw_center("ПУСТОШЬ ПОМНИТ", 200, 52, COL_TEXT_GOLD)
	draw_center("история одной жизни. и ещё одной. и ещё…", 245, 16, Color("8a6f3c"))
	var lines := [
		"Ты просыпаешься в пустоши без памяти. Рядом — ружьё.",
		"Вокруг — зомби. Умирай, возрождайся в новых телах.",
		"С каждой смертью зомби слабеют. В конце ждёт главный зомбарь.",
		"И помни: в пустоши можно найти рыбу. Есть её — плохая идея.",
		"",
		"WASD — движение · мышь — прицел · ЛКМ — огонь",
		"R — перезарядка · E — подобрать · 1 — консервы · 2 — рыба",
	]
	for i in lines.size():
		draw_center(lines[i], 310 + i * 30, 15, COL_TEXT_DIM)
	if frame % 60 < 40:
		draw_center("[ ENTER — начать ]", H - 60, 20, COL_TEXT_BRIGHT)


func draw_story() -> void:
	draw_rect(Rect2(0, 0, W, H), Color("0d0b08"))
	draw_center("ПУСТОШЬ ПОМНИТ", 110, 26, Color("8a6f3c"))
	draw_center("— жизнь №%d —" % life, 145, 14, Color("6b5a3e"))
	var shown := int(story_chars)
	for i in story_lines.size():
		if shown <= 0:
			break
		var line: String = story_lines[i]
		var part := line.substr(0, mini(shown, line.length()))
		var col := COL_TEXT_BRIGHT if i == story_lines.size() - 1 else COL_TEXT_DIM
		draw_center(part, 220 + i * 42, 17, col)
		shown -= line.length()
	if story_done:
		if frame % 60 < 36:
			draw_center("[ ENTER — в пустошь ]", H - 70, 15, Color("8a6f3c"))
	else:
		draw_center("[ ENTER — пропустить ]", H - 70, 12, Color("5a4c34"))


func draw_death_overlay() -> void:
	draw_rect(Rect2(0, 0, W, H), Color(0.16, 0.016, 0.016, 0.72))
	draw_center("ТЫ ПОГИБ", 240, 44, COL_TEXT_RED)
	draw_center("Причина: " + last_death_cause, 295, 16, Color("e8b0a0"))
	draw_center("Но пустошь не отпускает. Придёт другой. И другой.", 345, 15, COL_TEXT_DIM)
	draw_center("Зомби стали слабее на 15%  (всего −" + str(weaken_pct()) + "%)", 385, 15, COL_TEXT_GREEN)
	if frame % 60 < 40:
		draw_center("[ ENTER — новая жизнь ]", 460, 18, COL_TEXT_BRIGHT)


func draw_interlude_overlay() -> void:
	draw_rect(Rect2(0, 0, W, H), Color(0.04, 0.08, 0.024, 0.7))
	draw_center("ВОЛНА ЗАЧИЩЕНА", 250, 36, COL_TEXT_GREEN)
	draw_center("Ты выжил. Но тело изнашивается, а пустошь — бесконечна.", 310, 16, COL_TEXT_DIM)
	draw_center("Ты чувствуешь: впереди нечто худшее, чем все они вместе.", 345, 16, COL_TEXT_DIM)
	if frame % 60 < 40:
		draw_center("[ ENTER — дальше ]", 430, 18, COL_TEXT_BRIGHT)


func draw_ending() -> void:
	draw_rect(Rect2(0, 0, W, H), Color("0d0b08"))
	var lines := ending_lines()
	var y := 150.0
	var last := lines.size() - 1
	for i in mini(end_line + 1, lines.size()):
		var text := lines[i]
		if i == end_line:
			text = lines[i].substr(0, end_chars)
		if text == "":
			y += 44
			continue
		if i == last - 1:
			draw_center(text, y, 40, Color("c04a3a"))
			y += 80
		else:
			draw_center(text, y, 18, Color("d8c9a0") if i >= 2 else COL_TEXT_DIM)
			y += 44
	if end_line >= last and frame % 60 < 40:
		draw_center("[ ENTER — вернуться в начало ]", H - 60, 15, Color("8a6f3c"))
