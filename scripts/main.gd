extends Node2D

## Главный узел: мир (песок, декорации, частицы), спавн волн мобов
## по типам из отдельных сцен, связка состояний и прокачки.

const PlayerScene := preload("res://scenes/player/player.tscn")
const PickupScene := preload("res://scenes/objects/pickup.tscn")
const BossScene := preload("res://scenes/mobs/boss.tscn")
const PotatoScene := preload("res://scenes/mobs/potato.tscn")
const SpikesScene := preload("res://scenes/objects/spikes.tscn")
const DarkSlavScene := preload("res://scenes/mobs/dark_slav.tscn")
const RobeBossScene := preload("res://scenes/mobs/robe_boss.tscn")
const MobScenes := {
	"zombie": preload("res://scenes/mobs/zombie.tscn"),
	"runner": preload("res://scenes/mobs/runner.tscn"),
	"tank": preload("res://scenes/mobs/tank.tscn"),
	"spitter": preload("res://scenes/mobs/spitter.tscn"),
}

const W := 960.0
const H := 640.0

var decorations: Array = []
var particles: Array = []
var spawn_timer := 0.0
var shake := 0.0
var wave_active := false
var wave_spawned := 0
var wave_quota := 0
var wave_break := 0.0
var boss_spawned := false
var spike_timer := 5.0
var vanguard_spawned := false
var arena_timer := 0.0

var rng := RandomNumberGenerator.new()

@onready var hud = $Hud


func _ready() -> void:
	rng.randomize()
	Game.state_changed.connect(_on_state_changed)
	Game.blood_requested.connect(_spawn_blood)
	Game.leveled_up.connect(_on_level_up)
	_make_decorations()


func _ip_char(key: int) -> String:
	match key:
		KEY_0, KEY_KP_0:
			return "0"
		KEY_1, KEY_KP_1:
			return "1"
		KEY_2, KEY_KP_2:
			return "2"
		KEY_3, KEY_KP_3:
			return "3"
		KEY_4, KEY_KP_4:
			return "4"
		KEY_5, KEY_KP_5:
			return "5"
		KEY_6, KEY_KP_6:
			return "6"
		KEY_7, KEY_KP_7:
			return "7"
		KEY_8, KEY_KP_8:
			return "8"
		KEY_9, KEY_KP_9:
			return "9"
		KEY_PERIOD, KEY_KP_PERIOD:
			return "."
		_:
			return ""


func _unhandled_input(event: InputEvent) -> void:
	if Net.active and not Net.is_host:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if Game.state == Game.State.MENU and Game.game_mode == 3 and Game.menu_row == 5:
			if event.physical_keycode == KEY_BACKSPACE:
				Game.net_ip = Game.net_ip.substr(0, maxi(0, Game.net_ip.length() - 1))
				return
			var ch := _ip_char(event.physical_keycode)
			if ch != "" and Game.net_ip.length() < 15:
				Game.net_ip += ch
				return
		if Game.state == Game.State.MENU:
			match event.physical_keycode:
				KEY_W, KEY_UP:
					Game.menu_move(-1)
					return
				KEY_S, KEY_DOWN:
					Game.menu_move(1)
					return
				KEY_A, KEY_LEFT:
					Game.menu_adjust(-1)
					return
				KEY_D, KEY_RIGHT:
					Game.menu_adjust(1)
					return
				_:
					pass
		if event.physical_keycode == KEY_ENTER or event.physical_keycode == KEY_SPACE:
			Game.confirm()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		Game.confirm()


func _physics_process(delta: float) -> void:
	match Game.state:
		Game.State.PLAY:
			_tick_play(delta)
		Game.State.STORY:
			Game.tick_story()
		Game.State.ENDING:
			Game.tick_ending()
	Game.tick_messages()
	shake = maxf(0.0, shake - 30.0 * delta)
	queue_redraw()


func _on_state_changed(new_state: int) -> void:
	if Net.active and not Net.is_host:
		return
	if new_state == Game.State.STORY:
		_start_life()
	elif new_state == Game.State.PLAY and Game.game_mode == 3 and Net.active:
		_start_life()
	elif new_state == Game.State.PLAY and not is_instance_valid(Game.player):
		_start_arena()


func _on_level_up(_lvl: int) -> void:
	var first := true
	for pl in get_tree().get_nodes_in_group("player"):
		pl.apply_level_up(first == false and Net.active == false)
		first = false


func _start_life() -> void:
	for child in get_children():
		if child != hud:
			child.queue_free()
	if Net.active and Net.is_host:
		Net.send_reset_world()
	particles.clear()
	shake = 0.0
	spawn_timer = 0.4
	spike_timer = rng.randf_range(4.0, 7.0)
	wave_active = true
	vanguard_spawned = false
	wave_spawned = 0
	wave_break = 0.0
	boss_spawned = false
	if Game.life == Game.BOSS_LIFE:
		wave_quota = 16
	else:
		wave_quota = 8 + Game.life * 2 + Game.wave_index * 2
	Game.clear_messages()
	Game.push_msg("Волна 1/%d" % Game.WAVES_PER_LIFE, Color("ffe9a0"))
	Game.boss = null
	_make_decorations()

	var player = PlayerScene.instantiate()
	player.position = Vector2(W / 2.0, H / 2.0)
	player.player_index = 0
	add_child(player)
	Game.player = player
	player.died.connect(_on_player_died.bind(0))
	player.shot_fired.connect(_on_player_shot)
	player.hurt.connect(_on_player_hurt)
	if Game.game_mode == 1:
		var p2 = PlayerScene.instantiate()
		p2.position = Vector2(W / 2.0 - 60.0, H / 2.0 + 30.0)
		p2.player_index = 1
		add_child(p2)
		p2.died.connect(_on_player_died.bind(1))
		p2.shot_fired.connect(_on_player_shot)
		p2.hurt.connect(_on_player_hurt)
		if Net.active and Net.is_host:
			Net.send_player_spawn(1, p2.position)

	if Net.active and Net.is_host:
		Net.send_player_spawn(0, player.position)
	if Game.life == 1:
		_spawn_pickup(Vector2(W / 2.0 + 40.0, H / 2.0 + 10.0), "rifle")
	else:
		var ex = MobScenes["zombie"].instantiate()
		ex.position = Vector2(W / 2.0 + 130.0, H / 2.0)
		ex.dormant = true
		ex.hp = 40.0 * Game.weaken
		ex.max_hp = ex.hp
		ex.speed = 45.0 * (0.6 + 0.4 * Game.weaken)
		ex.dmg = maxf(1.0, 8.0 * Game.weaken)
		ex.modulate = Color(0.75, 0.8, 0.75)
		add_child(ex)
		ex.mob_died.connect(_on_mob_died)
		if Net.active and Net.is_host:
			Net.register_mob(ex, "zombie")
	if Game.is_coop():
		_spawn_pickup(Vector2(W / 2.0 - 20.0, H / 2.0 + 60.0), "rifle")


func _tick_play(delta: float) -> void:
	for i in range(particles.size() - 1, -1, -1):
		particles[i].pos += particles[i].vel * delta
		particles[i].t -= delta
		if particles[i].t <= 0.0:
			particles.remove_at(i)
	if Net.active and not Net.is_host:
		return
	if Game.life > 5:
		spike_timer -= delta
		if spike_timer <= 0.0:
			spike_timer = rng.randf_range(3.5, 6.0)
			var sp = SpikesScene.instantiate()
			var base := Vector2.ZERO
			if is_instance_valid(Game.player):
				base = Game.player.position
			var ang := rng.randf_range(0.0, TAU)
			sp.position = (base + Vector2(cos(ang), sin(ang)) * rng.randf_range(90.0, 320.0)).clamp(Vector2(60.0, 60.0), Vector2(W - 60.0, H - 60.0))
			add_child(sp)
			if Net.active and Net.is_host:
				Net.send_spike(sp.position)
	if Game.game_mode == 2:
		arena_timer -= delta
		if arena_timer <= 0.0:
			arena_timer = 8.0
			_spawn_pickup(Vector2(rng.randf_range(200.0, W - 200.0), rng.randf_range(160.0, H - 160.0)), "ammo")
		return
	if not wave_active:
		return
	if wave_break > 0.0:
		wave_break -= delta
		if wave_break <= 0.0:
			Game.wave_index += 1
			wave_spawned = 0
			spawn_timer = 0.4
			wave_quota = 8 + Game.life * 2 + Game.wave_index * 2
			Game.push_msg("Волна %d/%d" % [Game.wave_index, Game.WAVES_PER_LIFE], Color("ffe9a0"))
		return
	if wave_spawned < wave_quota:
		spawn_timer -= delta
		if spawn_timer <= 0.0:
			spawn_timer = maxi(22, 80 - Game.life * 6) / 60.0
			if Game.hardcore:
				spawn_timer *= 0.7
			_spawn_mob(_pick_mob_type())
	elif get_tree().get_nodes_in_group("zombies").is_empty():
		if Game.life == 5 and Game.wave_index == Game.WAVES_PER_LIFE and not vanguard_spawned:
			_spawn_vanguard()
		elif Game.life == Game.BOSS_LIFE:
			if not boss_spawned:
				_spawn_boss()
		elif Game.wave_index < Game.WAVES_PER_LIFE:
			wave_break = 3.0
			Game.push_msg("Волна %d зачищена! Следующая через 3 секунды…" % Game.wave_index, Color("9adf8a"))
		else:
			Game.set_state(Game.State.INTERLUDE)


func _pick_mob_type() -> String:
	var roll := rng.randf()
	if Game.life >= 4 and roll < 0.18:
		return "tank"
	if Game.life >= 4 and roll < 0.36:
		return "spitter"
	if Game.life >= 2 and roll < 0.58:
		return "runner"
	return "zombie"


func _edge_spawn_point() -> Vector2:
	var p := Vector2(-20.0, -20.0)
	for tries in 20:
		var side := rng.randi_range(0, 3)
		if side == 0:
			p = Vector2(rng.randf_range(0.0, W), -20.0)
		elif side == 1:
			p = Vector2(rng.randf_range(0.0, W), H + 20.0)
		elif side == 2:
			p = Vector2(-20.0, rng.randf_range(0.0, H))
		else:
			p = Vector2(W + 20.0, rng.randf_range(0.0, H))
		if is_instance_valid(Game.player) and p.distance_to(Game.player.position) > 240.0:
			break
	return p


func _spawn_mob(type: String) -> void:
	var scene = PotatoScene if Game.life == Game.BOSS_LIFE else MobScenes[type]
	var z = scene.instantiate()
	z.position = _edge_spawn_point()
	var hard := 1.6 if Game.hardcore else 1.0
	z.max_hp = z.max_hp * (1.0 + (Game.life - 1) * 0.35) * Game.weaken * hard
	z.hp = z.max_hp
	z.dmg = maxf(1.0, z.dmg * (1.0 + (Game.life - 1) * 0.25) * Game.weaken * hard)
	z.speed = (z.speed + (Game.life - 1) * 6.0) * (0.6 + 0.4 * Game.weaken)
	if Game.hardcore:
		z.speed *= 1.15
	add_child(z)
	z.mob_died.connect(_on_mob_died)
	if Net.active and Net.is_host:
		Net.register_mob(z, "potato" if Game.life == Game.BOSS_LIFE else type)
	wave_spawned += 1


func _start_arena() -> void:
	for child in get_children():
		if child != hud:
			child.queue_free()
	particles.clear()
	shake = 0.0
	wave_active = false
	wave_spawned = 0
	wave_break = 0.0
	boss_spawned = false
	vanguard_spawned = false
	Game.clear_messages()
	Game.boss = null
	_make_decorations()
	var p1 = PlayerScene.instantiate()
	p1.position = Vector2(120.0, H / 2.0)
	p1.player_index = 0
	add_child(p1)
	p1.give_rifle()
	p1.died.connect(_on_player_died.bind(0))
	p1.shot_fired.connect(_on_player_shot)
	p1.hurt.connect(_on_player_hurt)
	var p2 = PlayerScene.instantiate()
	p2.position = Vector2(W - 120.0, H / 2.0)
	p2.player_index = 1
	add_child(p2)
	p2.give_rifle()
	p2.died.connect(_on_player_died.bind(1))
	p2.shot_fired.connect(_on_player_shot)
	p2.hurt.connect(_on_player_hurt)
	Game.player = p1
	arena_timer = 6.0
	Game.push_msg("АРЕНА: ПОБЕДИ СОПЕРНИКА!", Color("ff8080"))


func _spawn_vanguard() -> void:
	vanguard_spawned = true
	var boss = RobeBossScene.instantiate()
	boss.position = _edge_spawn_point()
	boss.max_hp = 400.0 * (1.0 + (Game.life - 1) * 0.18) * Game.weaken
	boss.hp = boss.max_hp
	boss.dmg = maxf(1.0, boss.dmg * (1.0 + (Game.life - 1) * 0.2) * Game.weaken)
	add_child(boss)
	boss.mob_died.connect(_on_mob_died)
	if Net.active and Net.is_host:
		Net.register_mob(boss, "robe_boss")
	for k in 6:
		var s = DarkSlavScene.instantiate()
		s.position = boss.position + Vector2(cos(TAU * float(k) / 6.0), sin(TAU * float(k) / 6.0)) * 70.0
		s.max_hp = 60.0 * (1.0 + (Game.life - 1) * 0.3) * Game.weaken
		s.hp = s.max_hp
		s.dmg = maxf(1.0, s.dmg * (1.0 + (Game.life - 1) * 0.2) * Game.weaken)
		add_child(s)
		s.mob_died.connect(_on_mob_died)
		if Net.active and Net.is_host:
			Net.register_mob(s, "dark_slav")
	Game.push_msg("АРМИЯ ЧЁРНЫХ СЛАВЯН КИДАЕТ ЗИГИ!", Color("ff8080"))
	Game.push_msg("ВЛАДЫКА В БЕЛО-КРАСНОЙ РЯСЕ ВЕДЁТ ИХ", Color("ffd0d0"))
	Sfx.play("boss")


func _spawn_boss() -> void:
	var b = BossScene.instantiate()
	b.position = _edge_spawn_point()
	var hard := 1.6 if Game.hardcore else 1.0
	b.hp = 900.0 * Game.weaken * hard
	b.max_hp = b.hp
	b.speed = 63.0 * (1.15 if Game.hardcore else 1.0)
	b.dmg = maxf(2.0, 26.0 * Game.weaken * hard)
	add_child(b)
	b.mob_died.connect(_on_mob_died)
	if Net.active and Net.is_host:
		Net.register_mob(b, "boss")
	Game.boss = b
	boss_spawned = true
	Game.push_msg("ЗОМБАРЬ ЛУКАШЕНКО ИДЁТ ЗА ТОБОЙ", Color("ff8080"))
	Sfx.play("boss")


func _spawn_pickup(pos: Vector2, kind: String) -> void:
	var p = PickupScene.instantiate()
	p.position = pos
	p.kind = kind
	add_child(p)
	if Net.active and Net.is_host:
		Net.register_pickup(p)


func _on_player_died(cause: String, idx: int = 0) -> void:
	if Game.game_mode == 2:
		Game.last_death_cause = cause
		Game.arena_winner = 2 if idx == 1 else 1
		Game.set_state(Game.State.GAMEOVER)
		return
	Game.player_died(cause)


func _on_player_shot() -> void:
	var pl = Game.player
	shake = 8.0 if is_instance_valid(pl) and pl.has_rifle and float(pl.weapon().splash) > 0.0 else 4.0


func _on_player_hurt() -> void:
	shake = 10.0


func _on_mob_died(mob: Node2D) -> void:
	_spawn_blood(mob.position, Color("5a7a2a"), 14)
	if Net.active and Net.is_host:
		Net.send_mob_die(mob.net_id)
	if mob == Game.boss:
		Game.boss = null
		Game.boss_defeated()
		return
	var roll := rng.randf()
	var r := 0.5 if Game.hardcore else 1.0
	if roll < 0.38 * r:
		_spawn_pickup(mob.position, "ammo")
	elif roll < 0.52 * r:
		_spawn_pickup(mob.position, "canned")
	elif roll < 0.58 * r:
		_spawn_pickup(mob.position, "boots")
	elif roll < 0.64 * r:
		_spawn_pickup(mob.position, "fish")
	elif roll < 0.68 * r:
		_spawn_pickup(mob.position, "medkit")


func _spawn_blood(pos: Vector2, color: Color, count: int) -> void:
	for k in count:
		particles.append({
			"pos": pos + Vector2(rng.randf_range(-4.0, 4.0), rng.randf_range(-4.0, 4.0)),
			"vel": Vector2(rng.randf_range(-180.0, 180.0), rng.randf_range(-180.0, 180.0)),
			"t": rng.randf_range(0.25, 0.6),
			"max_t": 0.6,
			"color": color,
		})


func _make_decorations() -> void:
	decorations.clear()
	for i in 60:
		decorations.append({
			"pos": Vector2(rng.randf_range(0.0, W), rng.randf_range(0.0, H)),
			"t": rng.randi_range(0, 2),
			"s": rng.randf_range(0.6, 1.6),
		})


func _draw() -> void:
	var offset := Vector2.ZERO
	if shake > 0.0:
		offset = Vector2(rng.randf_range(-shake, shake) * 0.5, rng.randf_range(-shake, shake) * 0.5)
	draw_set_transform(offset, 0.0, Vector2.ONE)
	draw_rect(Rect2(0.0, 0.0, W, H), Color("b09468"))
	for d in decorations:
		if d.t == 0:
			draw_circle(d.pos, 9.0 * d.s, Color("8f7c58"))
			draw_circle(d.pos + Vector2(-2.0, -2.0), 5.0 * d.s, Color("a5906a"))
		elif d.t == 1:
			for k in 5:
				var a := float(k) / 5.0 * TAU
				draw_line(d.pos, d.pos + Vector2(cos(a), sin(a)) * 8.0 * d.s, Color("7a6a45"), 1.5)
		else:
			draw_line(d.pos, d.pos + Vector2(14.0 * d.s, 4.0 * d.s), Color(0.35, 0.29, 0.19, 0.5), 1.0)
			draw_line(d.pos + Vector2(14.0 * d.s, 4.0 * d.s), d.pos + Vector2(26.0 * d.s, -3.0 * d.s), Color(0.35, 0.29, 0.19, 0.5), 1.0)
	for p in particles:
		var c: Color = p.color
		c.a = clampf(p.t / p.max_t, 0.0, 1.0)
		draw_rect(Rect2(p.pos.x - 2.0, p.pos.y - 2.0, 4.0, 4.0), c)
	var m := get_global_mouse_position()
	draw_arc(m, 9.0, 0.0, TAU, 24, Color(0.12, 0.08, 0.03, 0.8), 1.5)
	var pl = Game.player
	if is_instance_valid(pl) and pl.reloading > 0.0 and pl.reload_total > 0.0:
		var prog := 1.0 - clampf(pl.reloading / pl.reload_total, 0.0, 1.0)
		draw_arc(m, 15.0, -PI / 2.0, -PI / 2.0 + TAU * prog, 24, Color("ffe9a0"), 3.0)
	for seg in [Vector2(-13.0, 0.0), Vector2(-5.0, 0.0), Vector2(5.0, 0.0), Vector2(13.0, 0.0), Vector2(0.0, -13.0), Vector2(0.0, -5.0), Vector2(0.0, 5.0), Vector2(0.0, 13.0)]:
		draw_line(m + seg * 0.6, m + seg, Color(0.12, 0.08, 0.03, 0.8), 1.5)
	draw_rect(Rect2(0.0, 0.0, W, H), Color(0.12, 0.07, 0.02, 0.25))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
