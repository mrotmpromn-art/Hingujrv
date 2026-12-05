extends Node2D

## Главный узел: мир (песок, декорации, частицы), спавн волн, связка состояний.

const PlayerScene := preload("res://scenes/characters/player.tscn")
const ZombieScene := preload("res://scenes/characters/zombie.tscn")
const BossScene := preload("res://scenes/characters/boss.tscn")
const PickupScene := preload("res://scenes/objects/pickup.tscn")

const W := 960.0
const H := 640.0

var decorations: Array = []
var particles: Array = []
var spawn_timer := 0.0
var shake := 0.0
var wave_active := false
var wave_spawned := 0
var wave_quota := 0
var boss_spawned := false

var rng := RandomNumberGenerator.new()

@onready var hud: Node2D = $Hud


func _ready() -> void:
	rng.randomize()
	Game.state_changed.connect(_on_state_changed)
	Game.blood_requested.connect(_spawn_blood)
	_make_decorations()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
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
	if new_state == Game.State.STORY:
		_start_life()


func _start_life() -> void:
	for child in get_children():
		if child != hud:
			child.queue_free()
	particles.clear()
	shake = 0.0
	spawn_timer = 0.0
	wave_active = false
	wave_spawned = 0
	boss_spawned = false
	wave_quota = 8
	match Game.life:
		2:
			wave_quota = 11
		3:
			wave_quota = 14
		4:
			wave_quota = 17
	Game.clear_messages()
	Game.push_msg("Пустошь встречает тебя молчанием.")
	Game.boss = null
	_make_decorations()

	var player := PlayerScene.instantiate()
	player.position = Vector2(W / 2.0, H / 2.0)
	add_child(player)
	Game.player = player
	player.died.connect(_on_player_died)
	player.shot_fired.connect(_on_player_shot)
	player.hurt.connect(_on_player_hurt)
	player.rifle_taken.connect(_on_rifle_taken)

	if Game.life == 1:
		_spawn_pickup(Vector2(W / 2.0 + 40.0, H / 2.0 + 10.0), "rifle")
	else:
		var ex := ZombieScene.instantiate()
		ex.position = Vector2(W / 2.0 + 130.0, H / 2.0)
		ex.dormant = true
		ex.hp = 40.0 * Game.weaken
		ex.max_hp = ex.hp
		ex.speed = 45.0 * (0.6 + 0.4 * Game.weaken)
		ex.dmg = maxf(1.0, 8.0 * Game.weaken)
		add_child(ex)
		ex.zombie_died.connect(_on_zombie_died)


func _tick_play(delta: float) -> void:
	for i in range(particles.size() - 1, -1, -1):
		particles[i].pos += particles[i].vel * delta
		particles[i].t -= delta
		if particles[i].t <= 0.0:
			particles.remove_at(i)
	if not wave_active:
		return
	if wave_spawned < wave_quota:
		spawn_timer -= delta
		if spawn_timer <= 0.0:
			spawn_timer = maxi(40, 110 - Game.life * 10) / 60.0
			_spawn_zombie()
	if Game.life == Game.BOSS_LIFE and wave_spawned >= wave_quota and not boss_spawned and get_tree().get_nodes_in_group("zombies").is_empty():
		_spawn_boss()
	if wave_spawned >= wave_quota and Game.life < Game.BOSS_LIFE and get_tree().get_nodes_in_group("zombies").is_empty():
		Game.set_state(Game.State.INTERLUDE)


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


func _spawn_zombie() -> void:
	var z := ZombieScene.instantiate()
	z.position = _edge_spawn_point()
	var base_hp := (55.0 + (Game.life - 1) * 10.0) * Game.weaken
	z.hp = base_hp
	z.max_hp = base_hp
	z.speed = (rng.randf_range(0.65, 1.15) + (Game.life - 1) * 0.06) * 60.0 * (0.6 + 0.4 * Game.weaken)
	z.dmg = maxf(1.0, (10.0 + Game.life * 2.0) * Game.weaken)
	add_child(z)
	z.zombie_died.connect(_on_zombie_died)
	wave_spawned += 1


func _spawn_boss() -> void:
	var b := BossScene.instantiate()
	b.position = _edge_spawn_point()
	b.hp = 650.0 * Game.weaken
	b.max_hp = b.hp
	b.speed = 63.0
	b.dmg = maxf(2.0, 26.0 * Game.weaken)
	add_child(b)
	b.zombie_died.connect(_on_zombie_died)
	Game.boss = b
	boss_spawned = true
	Game.push_msg("ГЛАВНЫЙ ЗОМБАРЬ ИДЁТ ЗА ТОБОЙ", Color("ff8080"))
	Sfx.play("boss")


func _spawn_pickup(pos: Vector2, kind: String) -> void:
	var p := PickupScene.instantiate()
	p.position = pos
	p.kind = kind
	add_child(p)


func _on_player_died(cause: String) -> void:
	Game.player_died(cause)


func _on_player_shot() -> void:
	shake = 4.0


func _on_player_hurt() -> void:
	shake = 10.0


func _on_rifle_taken() -> void:
	wave_active = true


func _on_zombie_died(z: Node2D) -> void:
	_spawn_blood(z.position, Color("5a7a2a"), 14)
	if z == Game.boss:
		Game.boss = null
		Game.boss_defeated()
		return
	var roll := rng.randf()
	if roll < 0.30:
		_spawn_pickup(z.position, "ammo")
	elif roll < 0.44:
		_spawn_pickup(z.position, "medkit")
	elif roll < 0.56:
		_spawn_pickup(z.position, "canned")
	elif roll < 0.64:
		_spawn_pickup(z.position, "fish")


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
	for seg in [Vector2(-13.0, 0.0), Vector2(-5.0, 0.0), Vector2(5.0, 0.0), Vector2(13.0, 0.0), Vector2(0.0, -13.0), Vector2(0.0, -5.0), Vector2(0.0, 5.0), Vector2(0.0, 13.0)]:
		draw_line(m + seg * 0.6, m + seg, Color(0.12, 0.08, 0.03, 0.8), 1.5)
	draw_rect(Rect2(0.0, 0.0, W, H), Color(0.12, 0.07, 0.02, 0.25))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
