extends Node2D

## Главный узел: мир (песок, декорации, частицы), спавн волн мобов
## по типам из отдельных сцен, связка состояний и прокачки.

const PlayerScene := preload("res://scenes/player/player.tscn")
const PickupScene := preload("res://scenes/objects/pickup.tscn")
const FamiliarScene := preload("res://scenes/mobs/familiar.tscn")
const DebugPanelScript := preload("res://scripts/debug/debug_panel.gd")
const NetBulletScene := preload("res://scenes/objects/bullet.tscn")
const CoinScene := preload("res://scenes/objects/coin.tscn")
const DynamiteScene := preload("res://scenes/objects/dynamite.tscn")
const BossScenes := {
	1: preload("res://scenes/mobs/butcher.tscn"),
	2: preload("res://scenes/mobs/plague_doctor.tscn"),
	3: preload("res://scenes/mobs/cryomancer.tscn"),
	4: preload("res://scenes/mobs/techno_necromancer.tscn"),
	5: preload("res://scenes/mobs/astral_devourer.tscn"),
	6: preload("res://scenes/mobs/gladiator.tscn"),
	7: preload("res://scenes/mobs/mad_alchemist.tscn"),
	8: preload("res://scenes/mobs/cyber_destroyer.tscn"),
	9: preload("res://scenes/mobs/swarm_queen.tscn"),
	10: preload("res://scenes/mobs/architect.tscn"),
}
const MobScenes := {
	"zombie": preload("res://scenes/mobs/zombie.tscn"),
	"runner": preload("res://scenes/mobs/runner.tscn"),
	"tank": preload("res://scenes/mobs/tank.tscn"),
	"spitter": preload("res://scenes/mobs/spitter.tscn"),
	"healer": preload("res://scenes/mobs/healer.tscn"),
	"mage": preload("res://scenes/mobs/mage.tscn"),
	"bomber": preload("res://scenes/mobs/bomber.tscn"),
	"armored": preload("res://scenes/mobs/armored.tscn"),
}

## Имена файлов своих картинок (папка custom): тип моба -> имя файла.
const MobSlugs := {"zombie": "зомби", "runner": "бегун", "tank": "здоровяк", "spitter": "плевун", "healer": "лекарь", "mage": "маг", "bomber": "бомбер", "armored": "броневик"}
## Боссы по номеру уровня -> имя файла.
const BossSlugs := {1: "мясник", 2: "чумной_доктор", 3: "криомант", 4: "техно_некромант", 5: "астральный_пожиратель", 6: "мутант_гладиатор", 7: "безумный_алхимик", 8: "кибер_разрушитель", 9: "королева_роя", 10: "архитектор_апокалипсиса"}

const W := 1920.0
const H := 1080.0
## Экранный масштаб HUD: HUD рисуется в логическом пространстве 640 по высоте.
const HUD_S := 1080.0 / 640.0

@export_group("Карта (мир)")
@export var world_size := Vector2(1920.0, 1080.0) : set = _set_world_size
@export var decor_count := 60
@export var camera_zoom := 2.0
@export_group("Баланс")
@export var wave_size_mult := 1.0
@export var mob_hp_mult := 1.0
@export var mob_speed_mult := 1.0
@export var spawn_rate_mult := 1.0
@export var loot_chance_mult := 1.0
@export_group("Правила")
@export var lives_count := 3
@export var boss_level := 10
@export var waves_per_level := 3
@export var weaken_step_pct := 5.0
@export var hardcore_mult := 1.6
@export var hardcore_loot_mult := 0.5
@export var xp_base := 6
@export var xp_per_level := 4
@export var weapon_dmg_mult := 1.0
@export var ammo_per_pickup := 40
@export var start_reserve := 120
@export_group("Боссы уровней (HP: x3.5, финальный x5.5)")
@export var butcher_hp := 2450.0
@export var plague_doctor_hp := 2800.0
@export var cryomancer_hp := 3150.0
@export var techno_necromancer_hp := 3500.0
@export var astral_devourer_hp := 3850.0
@export var gladiator_hp := 4200.0
@export var mad_alchemist_hp := 4550.0
@export var cyber_destroyer_hp := 4900.0
@export var swarm_queen_hp := 5250.0
@export var architect_hp := 9900.0
@export_group("Звук")
@export var sfx_volume := 1.0
@export_group("Аномалии")
@export var anomaly_enabled := true
@export var anomaly_interval_min := 25.0
@export var anomaly_interval_max := 45.0
@export var anomaly_duration := 12.0
@export var anomaly_rage_speed := 1.6
@export var rain_tick_interval := 2.0
@export var rain_heal_pct := 0.01
@export var anomaly_gold_mult := 2.0
@export var anomaly_adrenaline_speed := 1.4
@export var anomaly_mend_hp := 3.0
@export_group("Тьма")
@export var fog_vision_radius := 120.0
@export var cave_vision_radius := 260.0
@export_group("Помощник босса")
@export var familiar_count := 1
@export var familiar_hp := 120.0
@export var familiar_cast_interval := 3.2
@export var familiar_fire_damage := 7.0
@export var familiar_frost_damage := 5.0

var decorations: Array = []
var particles: Array = []
const MAX_PARTICLES := 1000
var _lights: Array = []
var spawn_timer := 0.0
var shake := 0.0
var wave_active := false
var wave_spawned := 0
var wave_quota := 0
var wave_break := 0.0
var anomaly_timer := 20.0
var arena_timer := 0.0
var healer_count := 0
var rain_tick_t := 2.0
var crowd_t := 4.0
## Затемнение при входе на уровень: 1 — чёрный экран, 0 — норма.
var _fade_t := 0.0

var rng := RandomNumberGenerator.new()
var ww := 1920.0
var wh := 1080.0
var cam: Camera2D = null
var hud_layer: CanvasLayer = null
var dbg_panel: Node = null

@onready var hud = $Hud


func _set_world_size(v: Vector2) -> void:
	world_size = Vector2(maxf(480.0, v.x), maxf(320.0, v.y))


## Создание MultiplayerSpawner (вызывается у хоста и клиента перед стартом матча).
func setup_net() -> void:
	if Game.net_spawner != null and is_instance_valid(Game.net_spawner):
		return
	var sp := MultiplayerSpawner.new()
	sp.name = "NetSpawner"
	sp.spawn_function = Game.net_spawn_func
	sp.spawn_limit = 0
	add_child(sp)
	sp.spawn_path = Game.net_container.get_path()
	Game.net_spawner = sp


## Полная очистка мира между жизнями: всё, кроме HUD, камеры, панели отладки и сетевой обвязки.
func _clear_entities() -> void:
	# Глушим звуки прошлой локации, чтобы они не лезли в новую.
	Sfx.stop_all()
	MusicManager.snap_to("combat")
	# Светильники выстрелов — дети мира, сейчас они удаляются вместе с ним.
	_lights.clear()
	for child in get_children():
		if child != hud and child != hud_layer and child != dbg_panel and child != cam \
				and child != Game.net_container and child != Game.net_spawner:
			child.queue_free()
	Game.player = null
	if Game.net_container != null and is_instance_valid(Game.net_container):
		if not Game.net_active or multiplayer.is_server():
			for c in Game.net_container.get_children():
				c.queue_free()


func _ready() -> void:
	add_to_group("main")
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	rng.randomize()
	ww = world_size.x
	wh = world_size.y
	Game.world_w = ww
	Game.world_h = wh
	Game.MAX_LIVES = maxi(1, lives_count)
	Game.BOSS_LIFE = clampi(boss_level, 2, 99)
	Game.WAVES_PER_LIFE = maxi(1, waves_per_level)
	Game.weaken_step = clampf(weaken_step_pct / 100.0, 0.0, 0.9)
	Game.xp_base = maxi(1, xp_base)
	Game.xp_step = maxi(0, xp_per_level)
	Game.weapon_dmg_mult = maxf(0.1, weapon_dmg_mult)
	Game.ammo_per_pickup = maxi(1, ammo_per_pickup)
	Game.start_reserve = maxi(0, start_reserve)
	Sfx.volume_mult = clampf(sfx_volume, 0.0, 3.0)
	Sfx._apply_volumes()
	Game.anomaly_type = ""
	Game.anomaly_name = ""
	Game.anomaly_t = 0.0
	Game.anomaly_speed_mult = 1.0
	Game.anomaly_heal = 0.0
	Game.anomaly_pspeed_mult = 1.0
	Game.anomaly_reload_mult = 1.0
	Game.anomaly_heal_p = 0.0
	Game.anomaly_bad = false
	Game.vision_fog = maxf(120.0, fog_vision_radius)
	Game.vision_cave = maxf(120.0, cave_vision_radius)
	hud_layer = CanvasLayer.new()
	hud_layer.layer = 100
	add_child(hud_layer)
	hud.get_parent().remove_child(hud)
	hud_layer.add_child(hud)
	hud.scale = Vector2(HUD_S, HUD_S)
	cam = Camera2D.new()
	cam.zoom = Vector2.ONE * maxf(0.25, camera_zoom)
	add_child(cam)
	cam.position = Vector2(ww / 2.0, wh / 2.0)
	cam.make_current()
	Game.net_container = Node2D.new()
	Game.net_container.name = "Entities"
	add_child(Game.net_container)
	Game.state_changed.connect(_on_state_changed)
	Game.blood_requested.connect(_spawn_blood)
	Game.damage_number_requested.connect(_spawn_damage_number)
	Game.ring_requested.connect(_spawn_ring)
	Game.leveled_up.connect(_on_level_up)
	_make_decorations()
	dbg_panel = DebugPanelScript.new()
	add_child(dbg_panel)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if Game.state == Game.State.LOBBY:
			_lobby_input(event)
			get_viewport().set_input_as_handled()
			return
		if event.physical_keycode == KEY_ESCAPE and Game.state == Game.State.PLAY:
			if Game.net_active:
				request_pause_toggle()
			else:
				Game.paused = not Game.paused
			return
		if event.physical_keycode == KEY_O and Game.net_active and Game.state == Game.State.PLAY:
			request_leave_session()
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
		if Game.state != Game.State.LOBBY:
			Game.confirm()


## Ввод лобби кооператива: выбор роли, создание сервера, ввод IP, подключение.
func _lobby_input(event: InputEvent) -> void:
	match event.physical_keycode:
		KEY_W, KEY_UP:
			if Net.lobby_role == 0 and not Net.active:
				Net.lobby_role = 1
		KEY_S, KEY_DOWN:
			if Net.lobby_role == 0 and not Net.active:
				Net.lobby_role = 2
		KEY_BACKSPACE:
			if Net.lobby_role == 2 and not Net.active and Net.lobby_ip.length() > 0:
				Net.lobby_ip = Net.lobby_ip.substr(0, Net.lobby_ip.length() - 1)
		KEY_ESCAPE:
			if Net.active:
				Net.leave()
			Game.set_state(Game.State.MENU)
		KEY_ENTER, KEY_SPACE, KEY_KP_ENTER:
			_lobby_confirm()
		_:
			if Net.lobby_role == 2 and not Net.active and event.unicode >= 32 and event.unicode < 127:
				if Net.lobby_ip.length() < 45:
					Net.lobby_ip += char(event.unicode)


func _lobby_confirm() -> void:
	if Net.active:
		if Net.is_host() and Game.state == Game.State.LOBBY and Net.client_id() > 0:
			Sfx.play("ui")
			Net.start_match()
		return
	if Net.lobby_role == 1:
		var err: Error = Net.create_host(Net.lobby_port)
		if err == OK:
			Sfx.play("ui")
	elif Net.lobby_role == 2:
		var ip := Net.lobby_ip.strip_edges()
		if ip == "":
			Net.lobby_error = "Введите IP-адрес хоста"
			return
		Net.lobby_ip = ip
		var err2: Error = Net.join_game(ip, Net.lobby_port)
		if err2 == OK:
			Sfx.play("ui")


func _physics_process(delta: float) -> void:
	match Game.state:
		Game.State.PLAY:
			if not Game.paused:
				_tick_play(delta)
		Game.State.STORY:
			Game.tick_story()
		Game.State.ENDING:
			Game.tick_ending()
	Game.tick_messages()
	_fade_t = maxf(0.0, _fade_t - delta * 1.1)
	shake = maxf(0.0, shake - 30.0 * delta)
	Game.damage_vignette = maxf(0.0, Game.damage_vignette - delta)
	if cam != null:
		var target := Vector2(ww / 2.0, wh / 2.0)
		var players = []
		if Game.state == Game.State.PLAY or Game.state == Game.State.DEATH:
			players = Game.physics_group("player")
		if players.size() > 0:
			var own = Game.player
			if is_instance_valid(own):
				target = own.position
			else:
				var acc := Vector2.ZERO
				for pl in players:
					acc += pl.position
				target = acc / float(players.size())
		var half_view: Vector2 = get_viewport().get_visible_rect().size / (2.0 * cam.zoom.x)
		target.x = clampf(target.x, half_view.x, maxf(half_view.x, ww - half_view.x))
		target.y = clampf(target.y, half_view.y, maxf(half_view.y, wh - half_view.y))
		cam.position = target
	queue_redraw()


func _on_state_changed(new_state: int) -> void:
	if Game.net_active and multiplayer.is_server():
		rpc("rpc_world_state", new_state, Game.life, Game.location_index, Game.lives_left, Game.weaken, Game.cleared, Game.player_level, Game.player_xp, Game.total_kills, Game.last_weapon_unlocked)
	if new_state == Game.State.STORY:
		_start_life()
	elif new_state == Game.State.PLAY and not is_instance_valid(Game.player) and not Game.net_active:
		_start_arena()


## Синхронизация состояния мира (жизнь, волны, XP) с хоста на клиент.
@rpc("authority", "call_remote", "reliable")
func rpc_world_state(new_state: int, life_n: int, loc_i: int, lives: int, wk: float, clr: int, lvl: int, xp: int, kills: int, last_w: int) -> void:
	if multiplayer.is_server():
		return
	Game.life = life_n
	Game.location_index = loc_i
	Game.lives_left = lives
	Game.weaken = wk
	Game.cleared = clr
	Game.player_level = lvl
	Game.player_xp = xp
	Game.total_kills = kills
	Game.last_weapon_unlocked = last_w
	Game.set_story_for(life_n)
	Game.set_state(new_state)


func _on_level_up(_lvl: int) -> void:
	var pl = Game.player
	if is_instance_valid(pl):
		pl.apply_level_up()


func _start_life() -> void:
	_clear_entities()
	particles.clear()
	shake = 0.0
	spawn_timer = 0.4
	Sfx.play("respawn")
	anomaly_timer = rng.randf_range(anomaly_interval_min, anomaly_interval_max)
	Game.anomaly_type = ""
	Game.anomaly_name = ""
	Game.anomaly_t = 0.0
	Game.anomaly_speed_mult = 1.0
	Game.anomaly_heal = 0.0
	Game.anomaly_pspeed_mult = 1.0
	Game.anomaly_reload_mult = 1.0
	Game.anomaly_heal_p = 0.0
	Game.anomaly_bad = false
	Game.blur_amount = 0.0
	_fade_t = 1.0
	wave_active = true
	Game.paused = false
	healer_count = 0
	rain_tick_t = rain_tick_interval
	wave_spawned = 0
	wave_break = 0.0
	Game.clear_messages()
	Game.boss = null
	_make_decorations()
	if Game.net_active and not multiplayer.is_server():
		Game.push_msg("Ожидание данных мира от хоста…", Color("ffe9a0"))
		return
	_spawn_wave_mages()
	var wmult := Game.COOP_WAVE if Game.net_active else 1.0
	if Game.life == 3 or Game.life == 5 or Game.life == Game.BOSS_LIFE:
		wave_quota = int(round(14.0 * (1.0 + (Game.life - 1) * 0.17) * wave_size_mult * wmult))
	else:
		wave_quota = int(round((7.0 + Game.wave_index * 2.0) * (1.0 + (Game.life - 1) * 0.17) * wave_size_mult * wmult))
	Game.push_msg("Локация: %s — %s" % [str(Game.loc().name), str(Game.loc().desc)], Color("ffe9a0"))
	Game.push_msg("Волна 1/%d" % Game.WAVES_PER_LIFE, Color("ffe9a0"))
	if Game.net_active:
		Game.push_msg("КООП: зомби +60% HP, боссы +80% HP, волн +40%", Color("ffb060"))
	var ids := [1]
	if Game.net_active and Net.client_id() > 0:
		ids.append(Net.client_id())
	for k in ids.size():
		var pid: int = ids[k]
		var player = PlayerScene.instantiate()
		player.position = Vector2(ww / 2.0 + (float(k) * 90.0 - 45.0), wh / 2.0)
		player.player_index = 0 if pid == 1 else 1
		Game.net_spawn_node(player, str(pid))
	if Game.life == 1:
		_spawn_pickup(Vector2(ww / 2.0 + 40.0, wh / 2.0 + 10.0), "pistol")
	else:
		var ex = MobScenes["zombie"].instantiate()
		ex.position = Vector2(ww / 2.0 + 130.0, wh / 2.0)
		ex.dormant = true
		ex.hp = 40.0 * Game.weaken
		ex.max_hp = ex.hp
		ex.speed = 45.0 * 0.9 * (0.6 + 0.4 * Game.weaken)
		ex.dmg = maxf(1.0, 8.0 * Game.weaken)
		ex.modulate = Color(0.75, 0.8, 0.75)
		ex.apply_custom_image(MobSlugs["zombie"])
		var ex_spawned = Game.net_spawn_node(ex)
		if is_instance_valid(ex_spawned):
			ex_spawned.mob_died.connect(_on_mob_died)


func _tick_anomaly(delta: float) -> void:
	if not anomaly_enabled:
		return
	if Game.anomaly_type != "":
		Game.anomaly_t -= delta
		if Game.anomaly_t <= 0.0:
			Game.push_msg("Аномалия закончилась.", Color("c7b48a"))
			Game.anomaly_type = ""
			Game.anomaly_name = ""
			Game.anomaly_speed_mult = 1.0
			Game.anomaly_heal = 0.0
			Game.anomaly_pspeed_mult = 1.0
			Game.anomaly_reload_mult = 1.0
			Game.anomaly_heal_p = 0.0
			Game.anomaly_bad = false
			anomaly_timer = rng.randf_range(anomaly_interval_min, anomaly_interval_max)
			_net_broadcast_anomaly()
		return
	anomaly_timer -= delta
	if anomaly_timer > 0.0:
		return
	var types := ["rain", "gold", "fog", "adrenaline", "mend"]
	if Game.life >= 2:
		types.insert(rng.randi_range(0, types.size()), "rage")
	var names := {"rage": "БЕШЕНСТВО", "rain": "КРОВАВЫЙ ДОЖДЬ", "gold": "ЗОЛОТАЯ ЛИХОРАДКА", "fog": "ТЬМА", "adrenaline": "АДРЕНАЛИН", "mend": "РЕГЕНЕРАЦИЯ"}
	var meanings := {"rage": "зомби ускорились", "rain": "зомби лечатся каждые 2 с", "gold": "аптечки падают вдвое чаще", "fog": "видимость падает", "adrenaline": "скорость и перезарядка х2", "mend": "ты лечишься"}
	var bad := {"rage": true, "rain": true, "fog": true, "gold": false, "adrenaline": false, "mend": false}
	var pick: String = types[rng.randi_range(0, types.size() - 1)]
	Game.anomaly_type = pick
	Game.anomaly_name = names[pick]
	Game.anomaly_t = anomaly_duration
	Game.anomaly_bad = bool(bad[pick])
	if pick == "rage":
		Game.anomaly_speed_mult = anomaly_rage_speed
	elif pick == "adrenaline":
		Game.anomaly_pspeed_mult = anomaly_adrenaline_speed
		Game.anomaly_reload_mult = 0.5
	elif pick == "mend":
		Game.anomaly_heal_p = anomaly_mend_hp
	Game.push_msg("!! АНОМАЛИЯ: %s — %s!" % [names[pick], meanings[pick]], Color("7adf6a") if not bad[pick] else Color("ff7060"))
	Sfx.play("boss")
	_net_broadcast_anomaly()


func _tick_play(delta: float) -> void:
	var server_side := not Game.net_active or multiplayer.is_server()
	if Game.net_active and not multiplayer.is_server():
		Game.anomaly_t = maxf(0.0, Game.anomaly_t - delta)
	if server_side:
		_tick_anomaly(delta)
	if Game.blur_amount > 0.0:
		Game.blur_amount = maxf(0.0, Game.blur_amount - 1.5 * delta)
	if Game.curse_vignette > 0.0:
		Game.curse_vignette = maxf(0.0, Game.curse_vignette - delta)
	if server_side and Game.anomaly_type == "rain":
		rain_tick_t -= delta
		if rain_tick_t <= 0.0:
			rain_tick_t = rain_tick_interval
			for z in Game.physics_group("zombies"):
				if is_instance_valid(z) and z.hp > 0.0 and not z.is_boss:
					z.hp = minf(z.max_hp, z.hp + z.max_hp * rain_heal_pct)
					Game.request_blood(z.position + Vector2(0.0, -16.0), Color("ff5060"), 2)
	for i in range(particles.size() - 1, -1, -1):
		particles[i].pos += particles[i].vel * delta
		if particles[i].get("grav", 0.0) > 0.0:
			particles[i].vel = Vector2(particles[i].vel.x, particles[i].vel.y + 520.0 * float(particles[i].grav) * delta)
			if particles[i].pos.y > wh - 4.0:
				particles[i].pos.y = wh - 4.0
				particles[i].vel = Vector2(particles[i].vel.x * 0.4, -particles[i].vel.y * 0.3)
		if particles[i].has("ang"):
			particles[i].ang += float(particles[i].get("spin", 6.0)) * delta
		particles[i].t -= delta
		if particles[i].t <= 0.0:
			particles.remove_at(i)
	if server_side:
		crowd_t -= delta
		if crowd_t <= 0.0:
			crowd_t = rng.randf_range(3.0, 7.0)
			var pl = Game.player
			if is_instance_valid(pl):
				for z in Game.physics_group("zombies"):
					if is_instance_valid(z) and z.hp > 0.0 and not z.is_boss and z.position.distance_squared_to(pl.position) < 176400.0:
						Sfx.play("growl" if rng.randf() < 0.6 else "shuffle", 1.0)
						break
	if Game.net_active and server_side:
		var pls := Game.physics_group("player")
		var all_down := pls.size() > 0
		for pl in pls:
			if is_instance_valid(pl) and not pl.dead and not pl.downed:
				all_down = false
				break
		if all_down:
			Game.last_death_cause = "напарники пали вместе"
			Game.set_state(Game.State.GAMEOVER)
			return
	if Game.game_mode == 1:
		arena_timer -= delta
		if arena_timer <= 0.0:
			arena_timer = 8.0
			_spawn_pickup(Vector2(rng.randf_range(200.0, ww - 200.0), rng.randf_range(160.0, wh - 160.0)), "ammo")
		return
	if not server_side or not wave_active:
		return
	if wave_break > 0.0:
		wave_break -= delta
		if wave_break <= 0.0:
			Game.wave_index += 1
			wave_spawned = 0
			healer_count = 0
			spawn_timer = 0.4
			_spawn_wave_mages()
			var wmult := Game.COOP_WAVE if Game.net_active else 1.0
			if Game.life == 3 or Game.life == 5 or Game.life == Game.BOSS_LIFE:
				wave_quota = int(round(14.0 * (1.0 + (Game.life - 1) * 0.17) * wave_size_mult * wmult))
			else:
				wave_quota = int(round((7.0 + Game.wave_index * 2.0) * (1.0 + (Game.life - 1) * 0.17) * wave_size_mult * wmult))
			Game.push_msg("Волна %d/%d" % [Game.wave_index, Game.WAVES_PER_LIFE], Color("ffe9a0"))
		return
	var zcount: int = Game.physics_group("zombies").size()
	if wave_spawned < wave_quota and zcount < Game.dbg_max_zombies:
		spawn_timer -= delta
		if spawn_timer <= 0.0:
			spawn_timer = maxi(22, 80 - Game.life * 6) / 60.0 / maxf(0.1, spawn_rate_mult) * (Game.dbg_spawn_interval / 1.2)
			if Game.hardcore:
				spawn_timer *= 0.7
			_spawn_mob(_pick_mob_type())
	elif zcount == 0:
		if Game.wave_index < Game.WAVES_PER_LIFE:
			wave_break = 3.0
			Game.push_msg("Волна %d зачищена! Следующая через 3 секунды…" % Game.wave_index, Color("9adf8a"))
		else:
			wave_active = false
			_grant_level_weapon()


func _pick_mob_type() -> String:
	var roll := rng.randf()
	if Game.life >= 3 and healer_count < 3 and roll < 0.10:
		healer_count += 1
		return "healer"
	if Game.life >= 7:
		if roll < 0.35:
			return "zombie"
		if roll < 0.60:
			return "runner"
		if roll < 0.72:
			return "spitter"
		if roll < 0.82:
			return "bomber"
		if roll < 0.92:
			return "tank"
		return "armored"
	if Game.life >= 4:
		if roll < 0.35:
			return "zombie"
		if roll < 0.60:
			return "runner"
		if roll < 0.72:
			return "spitter"
		if roll < 0.82:
			return "bomber"
		return "tank"
	if Game.life >= 2:
		return "runner" if roll < 25.0 / 60.0 else "zombie"
	return "zombie"


func _edge_spawn_point() -> Vector2:
	var m := 24.0
	var origin := cam.position if cam != null else Vector2(ww / 2.0, wh / 2.0)
	var half_view: Vector2 = get_viewport().get_visible_rect().size / (2.0 * cam.zoom.x) if cam != null else Vector2(ww, wh) * 0.5
	var p := Vector2(-20.0, -20.0)
	for tries in 20:
		var side := rng.randi_range(0, 3)
		if side == 0:
			p = Vector2(rng.randf_range(origin.x - half_view.x, origin.x + half_view.x), origin.y - half_view.y - m)
		elif side == 1:
			p = Vector2(rng.randf_range(origin.x - half_view.x, origin.x + half_view.x), origin.y + half_view.y + m)
		elif side == 2:
			p = Vector2(origin.x - half_view.x - m, rng.randf_range(origin.y - half_view.y, origin.y + half_view.y))
		else:
			p = Vector2(origin.x + half_view.x + m, rng.randf_range(origin.y - half_view.y, origin.y + half_view.y))
		p = p.clamp(Vector2.ZERO, Vector2(ww, wh))
		if not is_instance_valid(Game.player) or p.distance_to(Game.player.position) > 240.0:
			break
	return p


func _spawn_mob(type: String) -> void:
	var z = MobScenes[type].instantiate()
	z.position = _edge_spawn_point()
	var hard := hardcore_mult if Game.hardcore else 1.0
	z.max_hp = z.max_hp * (1.0 + (Game.life - 1) * 0.12) * Game.weaken * hard * mob_hp_mult
	z.hp = z.max_hp
	z.dmg = maxf(1.0, z.dmg * (1.0 + (Game.life - 1) * 0.12) * Game.weaken * hard)
	z.speed = z.speed * (0.6 + 0.4 * Game.weaken) * 0.9 * mob_speed_mult
	if Game.hardcore:
		z.speed *= 1.15
	var loc: Dictionary = Game.loc()
	z.speed *= float(loc.zspeed)
	z.max_hp *= float(loc.zhp)
	z.hp = z.max_hp
	z.dmg = maxf(1.0, z.dmg * float(loc.zdmg))
	z.speed *= Game.dbg_zspeed
	z.max_hp = maxf(1.0, z.max_hp * Game.dbg_zhp)
	z.hp = z.max_hp
	if Game.net_active:
		z.max_hp *= Game.COOP_ZOMBIE_HP
		z.hp = z.max_hp
	if type == "runner":
		z.technique = "intercept" if rng.randf() < 0.55 else "flank"
		z.flank_side = -1.0 if rng.randf() < 0.5 else 1.0
	elif type == "zombie" and rng.randf() < 0.15:
		z.technique = "flank"
		z.flank_side = -1.0 if rng.randf() < 0.5 else 1.0
	z.apply_custom_image(MobSlugs.get(type, ""))
	var z_spawn = Game.net_spawn_node(z)
	if is_instance_valid(z_spawn):
		z_spawn.mob_died.connect(_on_mob_died)
	wave_spawned += 1


func _start_arena() -> void:
	for child in get_children():
		if child != hud and child != hud_layer and child != dbg_panel and child != cam \
				and child != Game.net_container and child != Game.net_spawner:
			child.queue_free()
	if Game.net_container != null and is_instance_valid(Game.net_container):
		if not Game.net_active or multiplayer.is_server():
			for c in Game.net_container.get_children():
				c.queue_free()
	particles.clear()
	shake = 0.0
	Game.paused = false
	wave_active = false
	wave_spawned = 0
	wave_break = 0.0
	Game.clear_messages()
	Game.boss = null
	_make_decorations()
	var p1 = PlayerScene.instantiate()
	p1.position = Vector2(120.0, wh / 2.0)
	p1.player_index = 0
	Game.net_spawn_node(p1)
	p1.give_rifle()
	var p2 = PlayerScene.instantiate()
	p2.position = Vector2(ww - 120.0, wh / 2.0)
	p2.player_index = 1
	Game.net_spawn_node(p2)
	p2.give_rifle()
	Game.player = p1
	arena_timer = 6.0
	Game.push_msg("АРЕНА: ПОБЕДИ СОПЕРНИКА!", Color("ff8080"))


func _grant_level_weapon() -> void:
	Game.paused = false
	Game.last_weapon_unlocked = Game.life
	if Game.net_active:
		if not multiplayer.is_server():
			return
		var widx := Game.life
		for pl in Game.process_group("player"):
			if is_instance_valid(pl):
				if pl.get_multiplayer_authority() == 1:
					pl.unlock_weapon(widx)
				else:
					pl.rpc_id(pl.get_multiplayer_authority(), "net_unlock_weapon", widx)
		Game.weapon_select_open = true
		Game.weapon_choices = {1: -1, Net.client_id(): -1}
		rpc("rpc_open_weapon_select", widx)
		Game.push_msg("Уровень пройден! Выберите баф для нового оружия (клавиши 1-5).", Color("ffe9a0"))
		return
	var pl = Game.player
	if is_instance_valid(pl):
		pl.unlock_weapon(Game.life)
	_on_weapon_taken()


## Индивидуальный выбор бафа: матч завершается, только когда выбрали оба игрока.
func submit_weapon_choice(peer: int, choice: int) -> void:
	if not Game.weapon_select_open or not multiplayer.is_server():
		return
	if choice < 0 or choice > Game.WBUFF_KINDS.size():
		return
	Game.weapon_choices[peer] = choice
	for k in Game.weapon_choices:
		if int(Game.weapon_choices[k]) < 0:
			return
	var widx := Game.life
	var buffs := {}
	for k in Game.weapon_choices:
		var c := int(Game.weapon_choices[k])
		if c > 0:
			var bk: String = Game.WBUFF_KINDS[c - 1]
			buffs[int(k)] = bk
			Game.coop_weapon_buffs["%d_%d" % [widx, int(k)]] = bk
	Game.weapon_select_open = false
	Game.weapon_choices = {}
	rpc("rpc_close_weapon_select", buffs)
	_on_weapon_taken()


@rpc("any_peer", "call_remote", "reliable")
func rpc_weapon_choice(choice: int) -> void:
	if multiplayer.is_server():
		submit_weapon_choice(multiplayer.get_remote_sender_id(), choice)


@rpc("authority", "call_remote", "reliable")
func rpc_open_weapon_select(_widx: int) -> void:
	if multiplayer.is_server():
		return
	Game.weapon_select_open = true
	Game.weapon_choices = {multiplayer.get_unique_id(): -1}


@rpc("authority", "call_remote", "reliable")
func rpc_close_weapon_select(buffs: Dictionary) -> void:
	if multiplayer.is_server():
		return
	for k in buffs:
		Game.coop_weapon_buffs["%d_%d" % [Game.life, int(k)]] = str(buffs[k])
	Game.weapon_select_open = false
	Game.weapon_choices = {}


func _spawn_wave_mages() -> void:
	if Game.life < 6:
		return
	var hard := hardcore_mult if Game.hardcore else 1.0
	var loc: Dictionary = Game.loc()
	var pts := _mage_spawn_points()
	for pt in pts:
		var z = MobScenes["mage"].instantiate()
		z.position = pt
		z.max_hp = z.max_hp * (1.0 + (Game.life - 1) * 0.12) * Game.weaken * hard * mob_hp_mult * float(loc.zhp)
		z.hp = z.max_hp
		z.dmg = maxf(1.0, z.dmg * (1.0 + (Game.life - 1) * 0.12) * Game.weaken * hard * float(loc.zdmg))
		z.speed = z.speed * (0.6 + 0.4 * Game.weaken) * 0.9 * mob_speed_mult * float(loc.zspeed)
		if Game.hardcore:
			z.speed *= 1.15
		z.speed *= Game.dbg_zspeed
		z.max_hp = maxf(1.0, z.max_hp * Game.dbg_zhp)
		z.hp = z.max_hp
		if Game.net_active:
			z.max_hp *= Game.COOP_ZOMBIE_HP
			z.hp = z.max_hp
		z.apply_custom_image(MobSlugs["mage"])
		var z_spawned = Game.net_spawn_node(z)
		if is_instance_valid(z_spawned):
			z_spawned.mob_died.connect(_on_mob_died)
	if wave_active:
		Game.push_msg("4 мага появились на карте!", Color("c090ff"))


## Точки спавна магов: только внутри видимой части карты, с отступом от краёв,
## чтобы маг не встал за пределами арены и волна не застряла.
func _mage_spawn_points() -> Array:
	var inset := 150.0
	var origin: Vector2 = cam.position if cam != null else Vector2(ww, wh) * 0.5
	var half: Vector2 = Vector2(ww, wh) * 0.5
	if cam != null:
		half = get_viewport().get_visible_rect().size / (2.0 * cam.zoom.x)
	half = Vector2(clampf(half.x - inset, 60.0, ww * 0.5), clampf(half.y - inset, 60.0, wh * 0.5))
	var spots := [
		origin + Vector2(-half.x, -half.y),
		origin + Vector2(half.x, -half.y),
		origin + Vector2(-half.x, half.y),
		origin + Vector2(half.x, half.y),
	]
	var out := []
	for s in spots:
		out.append(s.clamp(Vector2(80.0, 80.0), Vector2(ww - 80.0, wh - 80.0)))
	return out


func _on_weapon_taken() -> void:
	_spawn_level_boss()


func _spawn_level_boss() -> void:
	var scene = BossScenes.get(Game.life)
	if scene == null:
		Game.set_state(Game.State.INTERLUDE)
		return
	var b = scene.instantiate()
	var hard := hardcore_mult if Game.hardcore else 1.0
	var hp_map := {1: butcher_hp, 2: plague_doctor_hp, 3: cryomancer_hp, 4: techno_necromancer_hp, 5: astral_devourer_hp, 6: gladiator_hp, 7: mad_alchemist_hp, 8: cyber_destroyer_hp, 9: swarm_queen_hp, 10: architect_hp}
	var hp_mult := Game.dbg_boss_hp_final if Game.life == Game.BOSS_LIFE else Game.dbg_boss_hp
	b.hp = float(hp_map.get(Game.life, 1000.0)) * Game.weaken * hard * maxf(0.01, hp_mult)
	b.max_hp = b.hp
	b.dmg = maxf(2.0, b.dmg * Game.weaken * hard)
	b.speed *= maxf(0.05, Game.dbg_boss_speed)
	b.apply_custom_image(BossSlugs.get(Game.life, ""))
	if Game.net_active:
		b.max_hp *= Game.COOP_BOSS_HP
		b.hp = b.max_hp
	if Game.life == Game.BOSS_LIFE:
		b.position = Vector2(ww / 2.0, -30.0)
	else:
		b.position = _edge_spawn_point()
	var b_spawned = Game.net_spawn_node(b)
	if is_instance_valid(b_spawned):
		b = b_spawned
	b.mob_died.connect(_on_mob_died)
	Game.boss = b
	_spawn_familiars(b.position)
	_fx_pulse(b.position, Color("ff3040"), 24.0, 300.0, 0.6)
	_fx_shard(b.position, Color("c03030"), 8, 180.0)
	_add_shake(9.0)
	Game.push_msg("%s ПРОБУДИЛСЯ! УБЕЙ ЕГО!" % str(b.display_name), Color("ff8080"))
	Game.push_msg("HP босса: %d" % int(b.max_hp), Color("ffd0d0"))
	Sfx.play("boss")


func _spawn_familiars(center: Vector2) -> void:
	if familiar_count <= 0:
		return
	var hard := hardcore_mult if Game.hardcore else 1.0
	for k in familiar_count:
		var fc = FamiliarScene.instantiate()
		var a := TAU * float(k) / float(maxi(1, familiar_count))
		fc.position = center + Vector2(cos(a), sin(a)) * 90.0
		fc.max_hp = familiar_hp * (1.0 + (Game.life - 1) * 0.15) * Game.weaken * hard
		fc.hp = fc.max_hp
		fc.speed = 130.0 * (0.6 + 0.4 * Game.weaken)
		fc.cast_interval = familiar_cast_interval
		fc.fire_damage = familiar_fire_damage
		fc.frost_damage = familiar_frost_damage
		var fc_spawned = Game.net_spawn_node(fc)
		if is_instance_valid(fc_spawned):
			fc_spawned.mob_died.connect(_on_mob_died)
	Game.push_msg("У босса есть помощник — фамильяр! Огонь жжёт, лёд замедляет.", Color("ffb060"))
	Sfx.play("boss")


func _spawn_pickup(pos: Vector2, kind: String, windex := 0) -> void:
	var p = PickupScene.instantiate()
	p.position = pos
	p.kind = kind
	p.windex = windex
	Game.net_spawn_node(p)


## Принудительный запуск аномалии из панели отладки (kind: fog/rain/gold/"" — очистить).
func force_anomaly(kind: String) -> void:
	if Game.net_active and not multiplayer.is_server():
		return
	Game.anomaly_type = kind
	Game.anomaly_t = anomaly_duration if kind != "" else 0.0
	Game.anomaly_speed_mult = anomaly_rage_speed if kind == "rage" else 1.0
	Game.anomaly_pspeed_mult = anomaly_adrenaline_speed if kind == "adrenaline" else 1.0
	Game.anomaly_reload_mult = 0.5 if kind == "adrenaline" else 1.0
	Game.anomaly_heal_p = anomaly_mend_hp if kind == "mend" else 0.0
	Game.anomaly_bad = kind in ["rage", "rain", "fog"]
	var names := {"rage": "БЕШЕНСТВО", "rain": "КРОВАВЫЙ ДОЖДЬ", "gold": "ЗОЛОТАЯ ЛИХОРАДКА", "fog": "ТЬМА", "adrenaline": "АДРЕНАЛИН", "mend": "РЕГЕНЕРАЦИЯ"}
	Game.anomaly_name = str(names.get(kind, ""))
	anomaly_timer = rng.randf_range(anomaly_interval_min, anomaly_interval_max)
	if kind == "":
		Game.push_msg("Погода очищена.", Color("c7b48a"))
	else:
		Game.push_msg("!! АНОМАЛИЯ: %s!" % Game.anomaly_name, Color("7adf6a") if not Game.anomaly_bad else Color("ff7060"))
	_net_broadcast_anomaly()


## Погодные явления управляются только хостом и рассылаются @rpc.
func _net_broadcast_anomaly() -> void:
	if Game.net_active and multiplayer.is_server():
		rpc("rpc_anomaly", Game.anomaly_type, Game.anomaly_name, Game.anomaly_t, Game.anomaly_bad, Game.anomaly_speed_mult, Game.anomaly_pspeed_mult, Game.anomaly_reload_mult, Game.anomaly_heal_p)


@rpc("authority", "call_remote", "reliable")
func rpc_anomaly(type: String, aname: String, at: float, bad: bool, sm: float, psm: float, rm: float, heal_p: float) -> void:
	if multiplayer.is_server():
		return
	Game.anomaly_type = type
	Game.anomaly_name = aname
	Game.anomaly_t = at
	Game.anomaly_bad = bad
	Game.anomaly_speed_mult = sm
	Game.anomaly_pspeed_mult = psm
	Game.anomaly_reload_mult = rm
	Game.anomaly_heal_p = heal_p


## Мгновенный переход на уровень n (1-10) из панели отладки.
func debug_goto_level(n: int) -> void:
	if Game.state != Game.State.PLAY or (Game.net_active and not multiplayer.is_server()):
		return
	Game.life = clampi(n, 1, Game.BOSS_LIFE)
	Game.wave_index = 1
	# После прыжка по уровням даём полный запас жизней, а не остаток прошлой игры.
	Game.lives_left = Game.MAX_LIVES
	_start_life()


## Спавн босса уровня n без смены уровня.
func debug_spawn_boss(n: int) -> void:
	if Game.state != Game.State.PLAY or (Game.net_active and not multiplayer.is_server()):
		return
	var prev := Game.life
	Game.life = clampi(n, 1, Game.BOSS_LIFE)
	_spawn_level_boss()
	Game.life = prev


## Спавн любого из 8 типов зомби вне волны.
func debug_spawn_mob(type: String) -> void:
	if Game.state != Game.State.PLAY or not MobScenes.has(type) or (Game.net_active and not multiplayer.is_server()):
		return
	var saved := wave_spawned
	_spawn_mob(type)
	wave_spawned = saved


## Убить всех обычных зомби на экране (не боссов).
func debug_kill_all() -> void:
	if Game.net_active and not multiplayer.is_server():
		return
	for z in Game.physics_group("zombies"):
		if is_instance_valid(z) and z.hp > 0.0 and not z.is_boss:
			z._die()


func _on_player_died(cause: String, idx: int = 0) -> void:
	if Game.game_mode == 1:
		Game.last_death_cause = cause
		Game.arena_winner = 1 if idx == 1 else 2
		Game.set_state(Game.State.GAMEOVER)
		return
	if Game.net_active:
		Sfx.play("death")
		Game.push_msg("Игрок пал. Он возродится на следующем уровне.", Color("ff8080"))
		return
	Sfx.play("death")
	Game.player_died(cause)


func _on_player_shot() -> void:
	var pl = Game.player
	shake = 8.0 if is_instance_valid(pl) and pl.has_rifle and float(pl.weapon().splash) > 0.0 else 4.0


func _on_player_hurt() -> void:
	shake = 10.0


func _player_by_peer(pid: int) -> Node2D:
	for pl in Game.physics_group("player"):
		if is_instance_valid(pl) and pl.get_multiplayer_authority() == pid:
			return pl
	return null


## Пауза в коопе синхронизируется: только хост меняет состояние и рассылает его.
func request_pause_toggle() -> void:
	if Game.net_active and not multiplayer.is_server():
		rpc_id(1, "rpc_request_pause")
	else:
		_set_net_paused(not Game.paused)


func _set_net_paused(v: bool) -> void:
	Game.paused = v
	if Game.net_active and multiplayer.is_server():
		rpc("rpc_set_paused", v)


@rpc("authority", "call_remote", "reliable")
func rpc_set_paused(v: bool) -> void:
	Game.paused = v


@rpc("any_peer", "call_remote", "reliable")
func rpc_request_pause() -> void:
	if multiplayer.is_server():
		_set_net_paused(not Game.paused)


## Корректное отключение: хост уведомляет клиента, peer закрывается, сессия сбрасывается.
func request_leave_session() -> void:
	if Game.net_active and multiplayer.is_server():
		rpc("rpc_session_ended")
	Net.leave()
	Game.clear_messages()
	Game.set_state(Game.State.MENU)


@rpc("authority", "call_remote", "reliable")
func rpc_session_ended() -> void:
	if multiplayer.is_server():
		return
	# Закрывать пир внутри обработчика RPC нельзя — движок падает. Делаем это в конце кадра.
	_end_session.call_deferred()


func _end_session() -> void:
	Net.leave()
	Game.clear_messages()
	Game.set_state(Game.State.MENU)


## Выстрел клиента: спавн пули выполняет хост (сервер-авторитетный спавн).
@rpc("any_peer", "call_remote", "reliable")
func rpc_request_shot(pos: Vector2, vel: Vector2, dmg: float, splash: float, splash_radius: float, pierce: int, buff_kind: String) -> void:
	if not multiplayer.is_server():
		return
	var b = NetBulletScene.instantiate()
	b.position = pos
	b.velocity = vel
	b.damage = dmg
	b.splash = splash
	b.splash_radius = splash_radius
	b.pierce = pierce
	b.buff_kind = buff_kind
	Game.net_spawn_node(b)
	_on_player_shot()


@rpc("any_peer", "call_remote", "reliable")
func rpc_request_super(pos: Vector2, radius: float, dmg: float) -> void:
	if not multiplayer.is_server():
		return
	var rr := minf(radius, 400.0)
	var dd := minf(dmg, 999.0)
	for z in Game.physics_group("zombies"):
		if is_instance_valid(z) and z.hp > 0.0 and not z.is_boss and z.position.distance_squared_to(pos) < (rr + float(z.radius)) * (rr + float(z.radius)):
			z.take_damage(dd)
			if z.hp > 0.0 and not z.no_knockback:
				var push: Vector2 = (z.position - pos).normalized()
				z.position += push * 60.0
	_spawn_ring(pos, Color("ffd0a0"), rr)
	shake = 12.0


@rpc("any_peer", "call_remote", "reliable")
func rpc_request_interact() -> void:
	if not multiplayer.is_server():
		return
	var pl := _player_by_peer(multiplayer.get_remote_sender_id())
	if pl != null:
		pl.do_interact()


func _coin_count_for(mob: Node2D) -> int:
	var lo := 1
	var hi := 2
	var path := ""
	var mscr = mob.get_script()
	if mscr != null:
		path = str(mscr.resource_path)
	if mob.get("is_boss"):
		lo = 25
		hi = 40
	elif path.ends_with("spitter.gd") or path.ends_with("healer.gd"):
		lo = 2
		hi = 4
	elif path.ends_with("bomber.gd") or path.ends_with("mage.gd"):
		lo = 3
		hi = 5
	elif path.ends_with("tank.gd") or path.ends_with("armored.gd"):
		lo = 5
		hi = 8
	var n := rng.randi_range(lo, hi)
	if Game.anomaly_type == "gold":
		n *= 2
	return n


func _spawn_coins(pos: Vector2, n: int) -> void:
	if n <= 0:
		return
	if Game.net_active and not multiplayer.is_server():
		return
	for k in n:
		var c = CoinScene.instantiate()
		c.position = pos + Vector2(rng.randf_range(-10.0, 10.0), rng.randf_range(-10.0, 4.0))
		c.vel = Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.85, -0.25)).normalized() * rng.randf_range(80.0, 210.0)
		Game.net_spawn_node(c)


func _schedule_shop() -> void:
	await get_tree().create_timer(2.5).timeout
	if Game.state == Game.State.PLAY and not Game.shop_open:
		_open_shop()


func _open_shop() -> void:
	if Game.net_active and not multiplayer.is_server():
		return
	Game.roll_shop_items()
	Game.shop_bought = {}
	Game.shop_refresh_used = false
	Game.shop_continue_done = {}
	Game.shop_open = true
	Game.paused = true
	if Game.net_active and multiplayer.is_server():
		rpc("rpc_open_shop", Game.shop_items)
	Sfx.play("ui")


@rpc("authority", "call_remote", "reliable")
func rpc_open_shop(items: Array) -> void:
	if multiplayer.is_server():
		return
	Game.shop_items = items
	Game.shop_bought = {}
	Game.shop_refresh_used = false
	Game.shop_continue_done = {}
	Game.shop_open = true
	Game.paused = true


## Покупка в магазине. peer = 0 — покупает эта машина; иначе покупка от клиента.
func buy_shop_item(idx: int, peer := 0) -> void:
	if not Game.shop_open or idx < 0 or idx >= Game.shop_items.size():
		return
	if Game.net_active and not multiplayer.is_server():
		rpc_id(1, "rpc_request_buy", idx)
		return
	var buyer := peer if peer > 0 else multiplayer.get_unique_id()
	var id: String = str(Game.shop_items[idx])
	if Game.shop_bought.has(id):
		return
	var pl = _player_by_peer(buyer)
	if pl == null or not is_instance_valid(pl):
		return
	var price: int = Game.shop_price(id)
	if Game.coins_of(buyer) < price:
		Sfx.play("dry", 0.5)
		return
	_deduct_coins(pl, buyer, price)
	Game.shop_bought[id] = true
	if Game.net_active and multiplayer.is_server() and buyer == 1:
		rpc("rpc_shop_sold", id)
	_apply_shop_item(id, pl, buyer)
	Sfx.play("pick")


## Покупка от клиента: проверяет и списывает монеты хост.
@rpc("any_peer", "call_remote", "reliable")
func rpc_request_buy(idx: int) -> void:
	if multiplayer.is_server():
		buy_shop_item(idx, multiplayer.get_remote_sender_id())


@rpc("authority", "call_remote", "reliable")
func rpc_shop_sold(id: String) -> void:
	if not multiplayer.is_server():
		Game.shop_bought[id] = true


@rpc("authority", "call_remote", "reliable")
func rpc_shop_discount(v: float) -> void:
	if not multiplayer.is_server():
		Game.shop_discount = v


## Списание монет: на хосте пишем в общее хранилище и сообщаем клиенту.
func _deduct_coins(pl: Node, peer: int, amount: int) -> void:
	if not Game.net_active:
		pl.net_add_coins(-amount)
		return
	Game.add_coins(peer, -amount)
	if peer != 1 and is_instance_valid(pl):
		pl.rpc_id(peer, "net_add_coins", -amount)


func _shop_item_name(id: String) -> String:
	for it in Game.SHOP_POOL:
		if str(it.id) == id:
			return str(it.name)
	return id


## Эффект товара. Применяется на той машине, которая владеет игроком pl.
func _apply_shop_item(id: String, pl, peer := 0) -> void:
	Game.add_shop_bonus(id)
	Sfx.play("cash")
	if id == "discount":
		Game.shop_discount = maxf(0.4, Game.shop_discount * 0.8)
		if Game.net_active and multiplayer.is_server():
			rpc("rpc_shop_discount", Game.shop_discount)
	if Game.net_active and peer > 0 and peer != multiplayer.get_unique_id():
		if is_instance_valid(pl):
			pl.rpc_id(peer, "net_shop_item", id)
	else:
		apply_shop_item_local(id, pl)
	Game.push_msg("Куплено: %s" % _shop_item_name(id), Color("ffd257"))


## Только личные эффекты товара: вызывается у владельца игрока (и на хосте, и на клиенте).
func apply_shop_item_local(id: String, pl) -> void:
	if pl == null or not is_instance_valid(pl):
		return
	match id:
		"medkit":
			pl.hp = pl.max_hp
		"armor":
			# +20 к запасу HP: растёт максимум, а не только текущее HP.
			pl.max_hp += Game.ARMOR_HP_ADD
			pl.hp = minf(pl.hp + Game.ARMOR_HP_ADD, pl.max_hp)
		"ammo":
			pl.shop_dmg_mult *= 1.15
		"insoles":
			pl.shop_speed_mult *= 1.12
			pl.dash_cd_reduce = minf(0.9, pl.dash_cd_reduce + 0.3)
		"magnet":
			pl.coin_magnet_mult *= 2.5
		"dynamite":
			pl.has_dynamite = true
			pl.dynamite_t = 0.0
		"wbuff":
			if Game.weapon_buff_for(pl.weapon_index, pl) == "":
				Game.apply_weapon_buff(pl.weapon_index)
			else:
				pl.shop_dmg_mult *= 1.1


func refresh_shop(peer := 0) -> void:
	if not Game.shop_open or Game.shop_refresh_used:
		return
	if Game.net_active and not multiplayer.is_server():
		rpc_id(1, "rpc_request_shop_refresh")
		return
	var buyer := peer if peer > 0 else multiplayer.get_unique_id()
	var pl = _player_by_peer(buyer)
	if pl == null or not is_instance_valid(pl) or Game.coins_of(buyer) < 15:
		Sfx.play("dry", 0.5)
		return
	_deduct_coins(pl, buyer, 15)
	Game.shop_refresh_used = true
	Game.roll_shop_items()
	Game.shop_bought = {}
	if Game.net_active:
		rpc("rpc_shop_items", Game.shop_items)
	Sfx.play("ui")


@rpc("any_peer", "call_remote", "reliable")
func rpc_request_shop_refresh() -> void:
	if multiplayer.is_server():
		refresh_shop(multiplayer.get_remote_sender_id())


@rpc("authority", "call_remote", "reliable")
func rpc_shop_items(items: Array) -> void:
	if multiplayer.is_server():
		return
	Game.shop_items = items
	Game.shop_bought = {}


func shop_continue() -> void:
	if not Game.shop_open:
		return
	var my_id := multiplayer.get_unique_id()
	Game.shop_continue_done[my_id] = true
	if not Game.net_active or multiplayer.is_server():
		_check_shop_done()
	else:
		rpc_id(1, "rpc_shop_continue", my_id)
	Sfx.play("ui")


@rpc("any_peer", "call_remote", "reliable")
func rpc_shop_continue(peer: int) -> void:
	if multiplayer.is_server():
		Game.shop_continue_done[peer] = true
		_check_shop_done()


func _check_shop_done() -> void:
	if not Game.shop_open:
		return
	if not Game.net_active:
		_close_shop()
		return
	if Game.net_active:
		var ids := [1]
		var cid: int = Net.client_id()
		if cid > 0:
			ids.append(cid)
		for pid in ids:
			if not Game.shop_continue_done.has(pid):
				return
		if not multiplayer.is_server():
			return
		rpc("rpc_close_shop")
	_close_shop()


@rpc("authority", "call_remote", "reliable")
func rpc_close_shop() -> void:
	if not multiplayer.is_server():
		_close_shop()


func _close_shop() -> void:
	Game.shop_open = false
	Game.paused = false
	if Game.net_active and not multiplayer.is_server():
		return
	var nxt: String = Game.pending_after_shop
	Game.pending_after_shop = ""
	if nxt == "ending":
		Game.boss_defeated()
	elif nxt == "interlude":
		Game.set_state(Game.State.INTERLUDE)


@rpc("any_peer", "call_remote", "reliable")
func rpc_request_dynamite(from: Vector2, pos: Vector2) -> void:
	if multiplayer.is_server():
		throw_dynamite(from, pos)


## Бросок динамита: шашка видимо летит от игрока к цели и взрывается при падении.
func throw_dynamite(from: Vector2, pos: Vector2) -> void:
	var d = DynamiteScene.instantiate()
	d.from = from
	d.to = pos
	d.position = from
	Game.net_spawn_node(d)


func explode_dynamite(pos: Vector2) -> void:
	# Динамит бьёт только обычных зомби. Босс урона не получает.
	for z in Game.physics_group("zombies"):
		if is_instance_valid(z) and z.hp > 0.0 and not z.is_boss:
			if pos.distance_to(z.position) < 130.0:
				var dmg := 120.0
				z.take_damage(dmg)
				Game.request_damage_number(z.position + Vector2(0.0, -20.0), dmg, Color("ffb060"))
	Game.request_blood(pos, Color("ffb060"), 24)
	Game.request_ring(pos, Color("ffb060"), 130.0)
	shake = 10.0
	Sfx.play("boom")


func _on_mob_died(mob: Node2D) -> void:
	_spawn_blood(mob.position, Color("5a7a2a"), 14)
	_spawn_coins(mob.position, _coin_count_for(mob))
	if mob == Game.boss:
		Sfx.play("fanfare")
		Game.boss = null
		_boss_death_fx(mob.position)
		_boss_death_sequence(mob.position)
		Game.pending_after_shop = "ending" if mob.get("is_final") else "interlude"
		_schedule_shop()
		return
	var dw = mob.get("drops_weapon")
	if dw != null and int(dw) >= 0:
		_spawn_pickup(mob.position, "weapon", int(dw))
		Game.push_msg("Оружие выпало! Подбери его.", Color("ffe9a0"))
		return
	var mscr = mob.get_script()
	if mscr != null and str(mscr.resource_path).ends_with("familiar.gd"):
		_spawn_pickup(mob.position, "wbuff")
		Game.push_msg("Фамильяр мёртв! Выпал БАФ ОРУЖИЯ — подбери его.", Color("ffd060"))
		return
	var r := hardcore_loot_mult if Game.hardcore else 1.0
	var lr := maxf(0.0, loot_chance_mult)
	var medw := 4.0 * r * lr
	if Game.anomaly_type == "gold":
		medw *= maxf(0.0, anomaly_gold_mult)
	var weights := [38.0 * r * lr, 14.0 * r * lr * float(Game.loc().food), 6.0 * r * lr, 6.0 * r * lr * float(Game.loc().food), medw]
	var total := 0.0
	for wgt in weights:
		total += wgt
	if total > 0.0 and rng.randf() < minf(0.9, 0.68 * r * lr):
		var roll := rng.randf() * total
		var kinds := ["ammo", "canned", "boots", "fish", "medkit"]
		for k in kinds.size():
			roll -= weights[k]
			if roll <= 0.0:
				_spawn_pickup(mob.position, kinds[k])
				break


func _spawn_damage_number(pos: Vector2, amount: float, color: Color) -> void:
	if Game.net_active and multiplayer.is_server():
		rpc("rpc_fx_dmg", pos, amount, color)
	_add_particle({
		"pos": pos + Vector2(rng.randf_range(-4.0, 4.0), -12.0),
		"vel": Vector2(rng.randf_range(-8.0, 8.0), -52.0),
		"t": 0.7,
		"max_t": 0.7,
		"color": color,
		"text": str(maxi(1, roundi(amount))),
	})


func _spawn_ring(pos: Vector2, color: Color, radius: float) -> void:
	if Game.net_active and multiplayer.is_server():
		rpc("rpc_fx_ring", pos, color, radius)
	_add_particle({
		"pos": pos,
		"vel": Vector2.ZERO,
		"t": 0.35,
		"max_t": 0.35,
		"color": color,
		"ring": radius,
	})


func _spawn_blood(pos: Vector2, color: Color, count: int) -> void:
	if Game.net_active and multiplayer.is_server():
		rpc("rpc_fx_blood", pos, color, count)
	for k in count:
		_add_particle({
			"pos": pos + Vector2(rng.randf_range(-4.0, 4.0), rng.randf_range(-4.0, 4.0)),
			"vel": Vector2(rng.randf_range(-180.0, 180.0), rng.randf_range(-180.0, 180.0)),
			"t": rng.randf_range(0.25, 0.6),
			"max_t": 0.6,
			"color": color,
		})


@rpc("authority", "call_remote", "reliable")
func rpc_fx_dmg(pos: Vector2, amount: float, color: Color) -> void:
	if not multiplayer.is_server():
		_spawn_damage_number(pos, amount, color)


@rpc("authority", "call_remote", "reliable")
func rpc_fx_ring(pos: Vector2, color: Color, radius: float) -> void:
	if not multiplayer.is_server():
		_spawn_ring(pos, color, radius)


@rpc("authority", "call_remote", "reliable")
func rpc_fx_blood(pos: Vector2, color: Color, count: int) -> void:
	if not multiplayer.is_server():
		_spawn_blood(pos, color, count)


## Центры света: свой персонаж и напарник (для Тьмы в коопе).
func _light_centers() -> Array:
	var out: Array = []
	for pl in Game.physics_group("player"):
		if is_instance_valid(pl):
			out.append(pl.position)
	if out.is_empty() and is_instance_valid(Game.player):
		out.append(Game.player.position)
	return out


func _draw_darkness(centers: Array, radius: float) -> void:
	if centers.is_empty():
		return
	var flicker := 1.0 + 0.012 * sin(Time.get_ticks_msec() / 1000.0 * 11.0) + 0.008 * sin(Time.get_ticks_msec() / 1000.0 * 23.7)
	radius *= flicker
	var outer := 2600.0
	var seg := 40
	var step := TAU / float(seg)
	var base: Vector2 = centers[0]
	for k in seg:
		var a0 := float(k) * step
		var a1 := float(k + 1) * step
		var am := (a0 + a1) * 0.5
		var pm: Vector2 = base + Vector2(cos(am), sin(am)) * radius
		var lit := false
		for i in range(1, centers.size()):
			if pm.distance_squared_to(centers[i]) < radius * radius:
				lit = true
				break
		if lit:
			continue
		for band in 2:
			var r_in: float = radius * (1.0 + 0.16 * float(band))
			var r_out: float = radius * (1.0 + 0.16 * float(band + 1))
			var band_poly := PackedVector2Array([
				base + Vector2(cos(a0), sin(a0)) * r_in,
				base + Vector2(cos(a1), sin(a1)) * r_in,
				base + Vector2(cos(a1), sin(a1)) * r_out,
				base + Vector2(cos(a0), sin(a0)) * r_out,
			])
			draw_colored_polygon(band_poly, Color(0.02, 0.02, 0.03, 0.32 - 0.16 * float(band)))
		var poly := PackedVector2Array([
			base + Vector2(cos(a0), sin(a0)) * radius,
			base + Vector2(cos(a1), sin(a1)) * radius,
			base + Vector2(cos(a1), sin(a1)) * outer,
			base + Vector2(cos(a0), sin(a0)) * outer,
		])
		draw_colored_polygon(poly, Color(0.02, 0.02, 0.03, 0.93))


func _rotpt(base: Vector2, off: Vector2, ca: float, sa: float) -> Vector2:
	return base + Vector2(off.x * ca - off.y * sa, off.x * sa + off.y * ca)


func _add_particle(p: Dictionary) -> void:
	if particles.size() >= MAX_PARTICLES:
		particles.pop_front()
	particles.append(p)


func _add_shake(v: float) -> void:
	shake = maxf(shake, v)


func _fx_dust(pos: Vector2, n: int = 3) -> void:
	for k in n:
		_add_particle({"pos": pos + Vector2(rng.randf_range(-6.0, 6.0), rng.randf_range(-3.0, 2.0)), "vel": Vector2(rng.randf_range(-14.0, 14.0), rng.randf_range(-26.0, -8.0)), "t": rng.randf_range(0.3, 0.55), "max_t": 0.55, "color": Color(0.62, 0.55, 0.42, 0.55)})


func _fx_sparks(pos: Vector2, col: Color, n: int = 6, spd: float = 140.0) -> void:
	for k in n:
		var a := rng.randf_range(0.0, TAU)
		_add_particle({"pos": pos, "vel": Vector2(cos(a), sin(a)) * rng.randf_range(spd * 0.4, spd), "t": rng.randf_range(0.15, 0.35), "max_t": 0.35, "color": col, "spark": rng.randf_range(1.2, 2.6)})


func _fx_flame(pos: Vector2, n: int = 4) -> void:
	for k in n:
		_add_particle({"pos": pos + Vector2(rng.randf_range(-7.0, 7.0), rng.randf_range(-4.0, 4.0)), "vel": Vector2(rng.randf_range(-18.0, 18.0), rng.randf_range(-90.0, -40.0)), "t": rng.randf_range(0.3, 0.6), "max_t": 0.6, "color": Color(1.0, rng.randf_range(0.4, 0.65), 0.15, 0.8), "spark": rng.randf_range(2.5, 5.0)})


func _fx_smoke(pos: Vector2, n: int = 4, col: Color = Color(0.35, 0.35, 0.35, 0.4)) -> void:
	for k in n:
		_add_particle({"pos": pos + Vector2(rng.randf_range(-8.0, 8.0), rng.randf_range(-6.0, 2.0)), "vel": Vector2(rng.randf_range(-10.0, 10.0), rng.randf_range(-46.0, -20.0)), "t": rng.randf_range(0.5, 0.9), "max_t": 0.9, "color": col, "spark": rng.randf_range(3.5, 6.5)})


func _fx_shard(pos: Vector2, col: Color, n: int = 6, spd: float = 120.0) -> void:
	for k in n:
		var a := rng.randf_range(0.0, TAU)
		_add_particle({"pos": pos, "vel": Vector2(cos(a), sin(a)) * rng.randf_range(spd * 0.4, spd), "t": rng.randf_range(0.3, 0.55), "max_t": 0.55, "color": col, "shard": Vector2(rng.randf_range(1.5, 3.5), rng.randf_range(1.0, 2.0)), "ang": rng.randf_range(0.0, TAU), "spin": rng.randf_range(-14.0, 14.0), "grav": 1.0})


func _fx_shell(pos: Vector2, side: Vector2) -> void:
	_add_particle({"pos": pos, "vel": side * rng.randf_range(50.0, 90.0) + Vector2(rng.randf_range(-10.0, 10.0), -60.0), "t": 0.5, "max_t": 0.5, "color": Color(0.85, 0.7, 0.3), "shard": Vector2(2.2, 1.1), "ang": rng.randf_range(0.0, TAU), "spin": rng.randf_range(10.0, 22.0), "grav": 1.0})


func _fx_ghost(pos: Vector2, r: float, col: Color) -> void:
	_add_particle({"pos": pos, "vel": Vector2.ZERO, "t": 0.35, "max_t": 0.35, "color": col, "ghost": r})


func _fx_pulse(pos: Vector2, col: Color, r0: float, r1: float, t: float = 0.45) -> void:
	_add_particle({"pos": pos, "vel": Vector2.ZERO, "t": t, "max_t": t, "color": col, "pulse": Vector2(r0, r1)})


func _fx_arc(a: Vector2, b: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 7:
		var t := float(k) / 6.0
		var p: Vector2 = a.lerp(b, t)
		if k > 0 and k < 6:
			p += Vector2(rng.randf_range(-11.0, 11.0), rng.randf_range(-11.0, 11.0))
		p.x = clampf(p.x, 0.0, ww)
		p.y = clampf(p.y, 0.0, wh)
		pts.append(p)
	_add_particle({"pos": Vector2.ZERO, "vel": Vector2.ZERO, "t": 0.2, "max_t": 0.2, "color": col, "arc": pts})


func _fx_text(pos: Vector2, txt: String, col: Color, size: int = 13) -> void:
	_add_particle({"pos": pos + Vector2(rng.randf_range(-6.0, 6.0), -14.0), "vel": Vector2(0.0, -34.0), "t": 0.9, "max_t": 0.9, "color": col, "text": txt, "tsize": size})


func _fx_suck(pos: Vector2, r: float, col: Color) -> void:
	var a := rng.randf_range(0.0, TAU)
	var sp: Vector2 = pos + Vector2(cos(a), sin(a)) * r
	_add_particle({"pos": sp, "vel": (pos - sp).normalized() * 70.0 + Vector2(cos(a + PI / 2.0), sin(a + PI / 2.0)) * 50.0, "t": 0.55, "max_t": 0.55, "color": col, "spark": 1.8})


func _fx_light(pos: Vector2, col: Color) -> void:
	# Светильники — дочерние узлы мира: при смене уровня они удаляются.
	# Выкидываем из списка мёртвые ссылки, иначе первый выстрел на новом
	# уровне пишет position в удалённый узел и игра падает.
	var li = null
	for i in range(_lights.size() - 1, -1, -1):
		var l = _lights[i]
		if not is_instance_valid(l):
			_lights.remove_at(i)
			continue
		# Свободен тот, чья вспышка уже погасла (energy = 0).
		if float(l.energy) <= 0.01 and li == null:
			li = l
	if li == null:
		if _lights.size() >= 4:
			li = _lights[0]
		else:
			li = PointLight2D.new()
			var gt := GradientTexture2D.new()
			gt.width = 128
			gt.height = 128
			gt.fill = GradientTexture2D.FILL_RADIAL
			gt.fill_from = Vector2(0.5, 0.5)
			gt.fill_to = Vector2(0.5, 0.0)
			var g := Gradient.new()
			g.offsets = PackedFloat32Array([0.0, 1.0])
			g.colors = PackedColorArray([Color(1.0, 1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0, 0.0)])
			gt.gradient = g
			li.texture = gt
			li.blend_mode = Light2D.BLEND_MODE_ADD
			li.texture_scale = 1.3
			add_child(li)
			_lights.append(li)
	li.position = pos
	li.color = col
	li.visible = true
	li.energy = 1.3
	# Твин привязан к самому светильнику: при смене уровня он умрёт вместе
	# с ним и не тронет удалённый узел.
	var old = li.get_meta("fade") if li.has_meta("fade") else null
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()
	var tw: Tween = li.create_tween()
	tw.tween_property(li, "energy", 0.0, 0.09)
	li.set_meta("fade", tw)


## Смерть босса: замедление времени, 5 каскадных взрывов и фонтан монет.
func _boss_death_sequence(pos: Vector2) -> void:
	Engine.time_scale = 0.4
	Sfx.play("boss_death")
	for k in 5:
		await get_tree().create_timer(0.12 * float(k) + 0.02, true, false, true).timeout
		var off := Vector2(rng.randf_range(-90.0, 90.0), rng.randf_range(-55.0, 55.0))
		_spawn_ring(pos + off, Color("ffb060"), 36.0 + 26.0 * float(k))
		_spawn_blood(pos + off, Color("ff8040"), 10)
		_fx_flame(pos + off, 3)
		_add_shake(6.0)
		Sfx.play("boom", 0.1)
	_spawn_coins(pos, 30)
	await get_tree().create_timer(0.6, true, false, true).timeout
	Engine.time_scale = 1.0


func _boss_death_fx(pos: Vector2) -> void:
	Engine.time_scale = 0.4
	var restore := get_tree().create_timer(0.6, true, false, true)
	restore.timeout.connect(func() -> void: Engine.time_scale = 1.0)
	for k in 6:
		var kt := get_tree().create_timer(0.09 * float(k), true, false, true)
		var off := Vector2(rng.randf_range(-44.0, 44.0), rng.randf_range(-44.0, 30.0))
		kt.timeout.connect(func() -> void:
			Game.fx_flame(pos + off, 8)
			Game.fx_smoke(pos + off, 5)
			Game.fx_pulse(pos + off, Color("ffb060"), 10.0, 64.0, 0.4)
			Sfx.play("boom", 0.6))
	_add_shake(14.0)


func _make_decorations() -> void:
	decorations.clear()
	# У каждой локации свои приметы (камни, кости, грибы, трава), а не один
	# и тот же набор пятен. Список kinds задан в Game.LOCATIONS.
	var kinds: Array = Game.loc().get("kinds", [0, 1, 2])
	var count := 90 + kinds.size() * 24
	for i in count:
		var t: int = int(kinds[rng.randi_range(0, kinds.size() - 1)])
		decorations.append({
			"pos": Vector2(rng.randf_range(0.0, ww), rng.randf_range(0.0, wh)),
			"t": t,
			"s": rng.randf_range(0.55, 1.8),
		})


## Крупные приметы локации: у каждой карты свой вид.
func _draw_location_features(mp: Dictionary) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	match Game.location_index:
		0:
			# Пустошь: сухие пятна и следы шин.
			for i in 8:
				var p := Vector2(fposmod(float(i) * 397.3 + 61.0, ww), fposmod(float(i) * 233.7 + 47.0, wh))
				draw_circle(p, 46.0 + float(i % 4) * 18.0, Color(0.34, 0.27, 0.16, 0.16))
			for i in 3:
				var y := 130.0 + float(i) * 320.0
				draw_line(Vector2(0.0, y), Vector2(ww, y + 96.0), Color(0.30, 0.23, 0.13, 0.20), 12.0)
				draw_line(Vector2(0.0, y + 26.0), Vector2(ww, y + 122.0), Color(0.30, 0.23, 0.13, 0.20), 12.0)
		1:
			# Гниющий лес: стволы по краям и светящиеся споры.
			for i in 10:
				var x := fposmod(float(i) * 219.0 + 30.0, ww)
				var h := 80.0 + float(i % 4) * 34.0
				draw_rect(Rect2(x - 11.0, -8.0, 22.0, h), Color(0.13, 0.17, 0.09, 0.85))
				draw_rect(Rect2(x + 5.0, -8.0, 6.0, h * 0.7), Color(0.19, 0.24, 0.12, 0.7))
			for i in 14:
				var sp := Vector2(fposmod(float(i) * 311.7, ww), fposmod(float(i) * 173.3, wh))
				draw_circle(sp, 3.0 + 1.5 * sin(now * 2.0 + float(i)), Color(0.35, 0.55, 0.25, 0.30))
		2:
			# Пшеничное поле: волнистые ряды колосьев.
			for i in 18:
				var y := float(i) / 18.0 * wh + sin(now * 0.8 + float(i)) * 3.0
				draw_line(Vector2(-20.0, y), Vector2(ww + 20.0, y + 16.0), Color(0.58, 0.49, 0.18, 0.22), 15.0)
		3:
			# Скалистые горы: валуны и осыпь.
			for i in 6:
				var p := Vector2(fposmod(float(i) * 421.0 + 80.0, ww), fposmod(float(i) * 297.0 + 60.0, wh))
				var r := 40.0 + float(i % 3) * 22.0
				var rock := PackedVector2Array([p + Vector2(-r, r * 0.5), p + Vector2(-r * 0.4, -r * 0.7), p + Vector2(r * 0.3, -r * 0.9), p + Vector2(r, r * 0.1), p + Vector2(r * 0.4, r * 0.7), p + Vector2(-r * 0.6, r * 0.8)])
				draw_colored_polygon(rock, Color(0.42, 0.40, 0.37, 0.55))
				draw_line(p + Vector2(-r * 0.4, -r * 0.7), p + Vector2(r * 0.3, -r * 0.9), Color(0.62, 0.62, 0.6, 0.5), 3.0)
		4:
			# Болото: тёмные лужи и пузыри.
			for i in 7:
				var p := Vector2(fposmod(float(i) * 337.0 + 90.0, ww), fposmod(float(i) * 211.0 + 70.0, wh))
				var r := 44.0 + float(i % 3) * 26.0
				draw_circle(p, r, Color(0.16, 0.30, 0.20, 0.55))
				draw_circle(p, r * 0.72, Color(0.10, 0.22, 0.16, 0.55))
				for k in 3:
					var ph := fposmod(now * 0.35 + float(i) * 0.21 + float(k) * 0.33, 1.0)
					draw_arc(p + Vector2(cos(float(k) * 2.1) * r * 0.5, sin(float(k) * 2.1) * r * 0.4), 4.0 + 14.0 * ph, 0.0, TAU, 12, Color(0.55, 0.75, 0.45, 0.30 * (1.0 - ph)), 1.5)
		5:
			# Пещера: кристаллы со свечением.
			for i in 8:
				var p := Vector2(fposmod(float(i) * 269.0 + 40.0, ww), fposmod(float(i) * 181.0 + 30.0, wh))
				var s := 12.0 + float(i % 4) * 7.0
				var glow := 0.45 + 0.25 * sin(now * 2.2 + float(i))
				draw_circle(p, s * 1.8, Color(0.35, 0.70, 1.0, 0.10 + 0.05 * glow))
				draw_colored_polygon(PackedVector2Array([p + Vector2(-s * 0.5, s), p + Vector2(0.0, -s), p + Vector2(s * 0.5, s)]), Color(0.55, 0.82, 1.0, 0.65))
		6:
			# Мёртвый город: дома по краям и разметка дороги.
			for i in 9:
				var x := fposmod(float(i) * 263.0, ww)
				var wgt := 70.0 + float(i % 3) * 40.0
				draw_rect(Rect2(x, -10.0, wgt, 78.0), Color(0.10, 0.10, 0.12, 0.75))
				draw_rect(Rect2(x + wgt + 24.0, wh - 68.0, wgt, 78.0), Color(0.10, 0.10, 0.12, 0.75))
			for i in 14:
				draw_rect(Rect2(float(i) * (ww / 14.0), wh / 2.0 - 3.0, 46.0, 6.0), Color(0.75, 0.72, 0.55, 0.18))
		7:
			# Подземелье: каменные плиты и отсветы факелов.
			for i in 9:
				draw_line(Vector2(0.0, float(i) * wh / 8.0), Vector2(ww, float(i) * wh / 8.0), Color(0.06, 0.05, 0.04, 0.35), 2.0)
				draw_line(Vector2(float(i) * ww / 8.0, 0.0), Vector2(float(i) * ww / 8.0, wh), Color(0.06, 0.05, 0.04, 0.35), 2.0)
			for i in 4:
				var p := Vector2(140.0 + float(i) * 520.0, 120.0 + float(i % 2) * (wh - 240.0))
				draw_circle(p, 90.0 + 10.0 * sin(now * 3.0 + float(i)), Color(1.0, 0.55, 0.2, 0.10))
				draw_circle(p, 16.0, Color(1.0, 0.6, 0.25, 0.35))
		8:
			# Выжженная земля: светящиеся трещины.
			for i in 5:
				var p := Vector2(fposmod(float(i) * 383.0 + 40.0, ww), fposmod(float(i) * 241.0 + 60.0, wh))
				var pts := PackedVector2Array()
				for k in 6:
					pts.append(p + Vector2(float(k) * 42.0, sin(float(k) * 1.7 + float(i)) * 26.0))
				var pulse := 0.55 + 0.45 * sin(now * 1.6 + float(i))
				draw_polyline(pts, Color(1.0, 0.45, 0.12, 0.30 * pulse), 14.0)
				draw_polyline(pts, Color(1.0, 0.85, 0.4, 0.55 * pulse), 3.0)
		9:
			# Логово Колосса: кости и красная дымка.
			for i in 7:
				var p := Vector2(fposmod(float(i) * 293.0 + 70.0, ww), fposmod(float(i) * 197.0 + 50.0, wh))
				draw_circle(p, 70.0 + 20.0 * sin(now * 1.4 + float(i)), Color(0.45, 0.05, 0.05, 0.10))
				draw_line(p + Vector2(-18.0, 0.0), p + Vector2(18.0, 4.0), Color(0.85, 0.82, 0.7, 0.5), 3.0)
				draw_circle(p + Vector2(-19.0, -1.0), 4.0, Color(0.85, 0.82, 0.7, 0.5))


## Мелкая жизнь карты: пыль, споры, пепел, искры. У каждой локации своя.
func _draw_ambient() -> void:
	if Game.state != Game.State.PLAY and Game.state != Game.State.DEATH \
			and Game.state != Game.State.STORY and Game.state != Game.State.INTERLUDE:
		return
	var now := Time.get_ticks_msec() / 1000.0
	match Game.location_index:
		0, 3:
			# Пыль, летящая по ветру.
			for i in 26:
				var x := fposmod(float(i) * 173.0 + now * (7.0 + float(i % 5)), ww)
				var y := fposmod(float(i) * 97.0 + sin(now * 0.4 + float(i)) * 40.0, wh)
				var a := 0.10 + 0.10 * sin(now * 1.5 + float(i))
				draw_circle(Vector2(x, y), 1.5 + float(i % 3) * 0.6, Color(1.0, 0.92, 0.7, maxf(0.0, a)))
		1, 4:
			# Светлячки и споры.
			for i in 22:
				var x := fposmod(float(i) * 231.0 + sin(now * 0.5 + float(i)) * 60.0, ww)
				var y := fposmod(float(i) * 149.0 + cos(now * 0.4 + float(i) * 1.3) * 50.0, wh)
				var gl := 0.35 + 0.35 * sin(now * 2.4 + float(i) * 1.7)
				draw_circle(Vector2(x, y), 6.0, Color(0.55, 0.9, 0.35, 0.06 + 0.05 * gl))
				draw_circle(Vector2(x, y), 1.8, Color(0.75, 1.0, 0.45, maxf(0.0, gl)))
		2:
			# Пыльца и пух над полем.
			for i in 24:
				var x := fposmod(float(i) * 197.0 + now * (5.0 + float(i % 4)), ww)
				var y := fposmod(float(i) * 131.0 + sin(now * 0.8 + float(i)) * 28.0, wh)
				draw_circle(Vector2(x, y), 2.0, Color(1.0, 0.92, 0.55, 0.28))
		5:
			# Холодная пыль в свете кристаллов.
			for i in 20:
				var x := fposmod(float(i) * 211.0 + sin(now * 0.3 + float(i)) * 30.0, ww)
				var y := fposmod(float(i) * 157.0 + now * (3.0 + float(i % 3)), wh)
				draw_circle(Vector2(x, y), 1.6, Color(0.65, 0.85, 1.0, 0.25))
		6:
			# Пепел, падающий сверху.
			for i in 24:
				var x := fposmod(float(i) * 181.0 + sin(now * 0.6 + float(i)) * 24.0, ww)
				var y := fposmod(float(i) * 113.0 + now * (14.0 + float(i % 4) * 4.0), wh)
				draw_circle(Vector2(x, y), 1.8, Color(0.72, 0.7, 0.66, 0.30))
		7:
			# Угольки от факелов.
			for i in 16:
				var x := fposmod(float(i) * 307.0 + sin(now * 1.2 + float(i)) * 12.0, ww)
				var y := wh - fposmod(float(i) * 71.0 + now * (20.0 + float(i % 3) * 6.0), wh)
				draw_circle(Vector2(x, y), 1.7 + 0.6 * sin(now * 6.0 + float(i)), Color(1.0, 0.6, 0.2, 0.45))
		8:
			# Искры и горячий воздух.
			for i in 20:
				var x := fposmod(float(i) * 257.0 + sin(now * 0.9 + float(i)) * 20.0, ww)
				var y := wh - fposmod(float(i) * 83.0 + now * (26.0 + float(i % 4) * 7.0), wh)
				draw_circle(Vector2(x, y), 1.8, Color(1.0, 0.55, 0.15, 0.50))
			for i in 5:
				var yy := fposmod(float(i) * 233.0 + sin(now * 0.7) * 30.0, wh)
				draw_line(Vector2(0.0, yy), Vector2(ww, yy + 6.0), Color(1.0, 0.55, 0.2, 0.05), 22.0)
		9:
			# Медленные красные искры.
			for i in 18:
				var x := fposmod(float(i) * 271.0 + sin(now * 0.5 + float(i)) * 26.0, ww)
				var y := wh - fposmod(float(i) * 101.0 + now * (9.0 + float(i % 3) * 4.0), wh)
				draw_circle(Vector2(x, y), 2.0, Color(1.0, 0.3, 0.2, 0.35))


func _draw() -> void:
	var offset := Vector2.ZERO
	if shake > 0.0:
		offset = Vector2(rng.randf_range(-shake, shake) * 0.5, rng.randf_range(-shake, shake) * 0.5)
	draw_set_transform(offset, 0.0, Vector2.ONE)
	var mp: Dictionary = Game.LOCATIONS[Game.location_index]
	draw_rect(Rect2(0.0, 0.0, ww, wh), mp.ground)
	var gtex := Game.custom_tex("земля_асфальт" if Game.location_index % 2 == 0 else "земля_треснувшая")
	if gtex != null:
		draw_texture_rect(gtex, Rect2(0.0, 0.0, ww, wh), true, Color(1.0, 1.0, 1.0, 0.55))
	_draw_location_features(mp)
	var btex := Game.custom_tex("арена_бордюр")
	if btex != null:
		var bt := 14.0
		draw_texture_rect(btex, Rect2(0.0, 0.0, ww, bt), true)
		draw_texture_rect(btex, Rect2(0.0, wh - bt, ww, bt), true)
		draw_texture_rect(btex, Rect2(0.0, 0.0, bt, wh), true)
		draw_texture_rect(btex, Rect2(ww - bt, 0.0, bt, wh), true)
	for d in decorations:
		if d.t == 0:
			draw_circle(d.pos, 9.0 * d.s, mp.spot)
			draw_circle(d.pos + Vector2(-2.0, -2.0), 5.0 * d.s, mp.spot2)
		elif d.t == 1:
			for k in 5:
				var a := float(k) / 5.0 * TAU
				draw_line(d.pos, d.pos + Vector2(cos(a), sin(a)) * 8.0 * d.s, mp.grass, 1.5)
		elif d.t == 2:
			draw_line(d.pos, d.pos + Vector2(14.0 * d.s, 4.0 * d.s), mp.crack, 1.0)
			draw_line(d.pos + Vector2(14.0 * d.s, 4.0 * d.s), d.pos + Vector2(26.0 * d.s, -3.0 * d.s), mp.crack, 1.0)
		elif d.t == 3:
			var rock := PackedVector2Array([d.pos + Vector2(-10.0, 4.0) * d.s, d.pos + Vector2(-5.0, -7.0) * d.s, d.pos + Vector2(4.0, -9.0) * d.s, d.pos + Vector2(10.0, -1.0) * d.s, d.pos + Vector2(7.0, 5.0) * d.s, d.pos + Vector2(-4.0, 6.0) * d.s])
			draw_colored_polygon(rock, mp.spot)
			draw_line(d.pos + Vector2(-5.0, -7.0) * d.s, d.pos + Vector2(4.0, -9.0) * d.s, mp.spot2, 2.0)
		elif d.t == 4:
			var bc := Color(0.85, 0.82, 0.7, 0.65)
			draw_line(d.pos + Vector2(-7.0, 0.0) * d.s, d.pos + Vector2(7.0, 2.0) * d.s, bc, 2.5)
			draw_circle(d.pos + Vector2(-8.0, -1.0) * d.s, 2.5 * d.s, bc)
			draw_circle(d.pos + Vector2(8.0, 3.0) * d.s, 2.5 * d.s, bc)
		else:
			var tip: Vector2 = d.pos + Vector2(0.0, -13.0) * d.s
			draw_colored_polygon(PackedVector2Array([d.pos + Vector2(-5.0, 2.0) * d.s, tip, d.pos + Vector2(5.0, 2.0) * d.s]), mp.accent)
			draw_circle(tip, 3.0 * d.s, Color(mp.accent, 0.5))
	_draw_ambient()
	for p in particles:
		var c: Color = p.color
		var life := clampf(p.t / p.max_t, 0.0, 1.0)
		c.a = c.a * life
		if p.has("text"):
			draw_string(ThemeDB.fallback_font, p.pos + Vector2(0.0, (1.0 - life) * 4.0), p.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, int(p.get("tsize", 13)), c)
		elif p.has("ring"):
			var rr: float = float(p.ring) * (1.2 - 0.2 * life)
			draw_arc(p.pos, rr, 0.0, TAU, 32, c, 3.0)
		elif p.has("arc"):
			var pts: PackedVector2Array = p.arc
			draw_polyline(pts, Color(c.r, c.g, c.b, 0.22 * life), 7.0)
			draw_polyline(pts, c, 2.5)
			for ap in [pts[0], pts[pts.size() / 2], pts[pts.size() - 1]]:
				draw_circle(ap, 3.5, Color(1.0, 1.0, 0.85, 0.8 * life))
		elif p.has("pulse"):
			var pr: float = lerpf(float(p.pulse.x), float(p.pulse.y), 1.0 - life)
			draw_circle(p.pos, pr, Color(c.r, c.g, c.b, 0.30 * life))
			draw_arc(p.pos, pr, 0.0, TAU, 40, c, 2.5)
		elif p.has("ghost"):
			var gr: float = float(p.ghost)
			draw_circle(p.pos, gr, Color(c.r, c.g, c.b, 0.22 * life))
			draw_arc(p.pos, gr, 0.0, TAU, 20, Color(c.r, c.g, c.b, 0.55 * life), 2.0)
		elif p.has("shard"):
			var sw: float = float(p.shard.x)
			var sh: float = float(p.shard.y)
			var ca := cos(float(p.get("ang", 0.0)))
			var sa := sin(float(p.get("ang", 0.0)))
			draw_colored_polygon(PackedVector2Array([_rotpt(p.pos, Vector2(-sw, -sh), ca, sa), _rotpt(p.pos, Vector2(sw, -sh), ca, sa), _rotpt(p.pos, Vector2(sw, sh), ca, sa), _rotpt(p.pos, Vector2(-sw, sh), ca, sa)]), c)
		elif p.has("spark"):
			draw_circle(p.pos, float(p.spark), c)
		else:
			draw_rect(Rect2(p.pos.x - 2.0, p.pos.y - 2.0, 4.0, 4.0), c)
	var m := get_global_mouse_position()
	draw_arc(m, 9.0, 0.0, TAU, 24, Color(0.12, 0.08, 0.03, 0.8), 1.5)
	var pl = Game.player
	if is_instance_valid(pl) and pl.reloading > 0.0 and pl.reload_total > 0.0:
		var prog := 1.0 - clampf(pl.reloading / pl.reload_total, 0.0, 1.0)
		draw_arc(m, 15.0, -PI / 2.0, -PI / 2.0 + TAU * prog, 24, Color("ffe9a0"), 3.0)
	if is_instance_valid(pl) and Game.state == Game.State.PLAY:
		var fnt := ThemeDB.fallback_font
		draw_string(fnt, m + Vector2(14.0, 36.0), "%d | %d" % [pl.cur_mag(), pl.reserve], HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15, Color(1.0, 0.95, 0.8, 0.95))
		if pl.reloading > 0.0:
			draw_string(fnt, m + Vector2(14.0, 52.0), "ПЕРЕЗАРЯДКА", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, Color("ffe9a0"))
	for seg in [Vector2(-13.0, 0.0), Vector2(-5.0, 0.0), Vector2(5.0, 0.0), Vector2(13.0, 0.0), Vector2(0.0, -13.0), Vector2(0.0, -5.0), Vector2(0.0, 5.0), Vector2(0.0, 13.0)]:
		draw_line(m + seg * 0.6, m + seg, Color(0.12, 0.08, 0.03, 0.8), 1.5)
	if Game.anomaly_type == "rage":
		draw_rect(Rect2(0.0, 0.0, ww, wh), Color(0.55, 0.05, 0.05, 0.10))
	elif Game.anomaly_type == "rain":
		draw_rect(Rect2(0.0, 0.0, ww, wh), Color(0.4, 0.0, 0.05, 0.12))
		var now := Time.get_ticks_msec() / 1000.0
		for i in 44:
			var rx := fposmod(float(i) * 211.3 + sin(float(i)) * 40.0, ww)
			var ry := fposmod(float(i) * 97.7 + now * 260.0, wh + 40.0) - 20.0
			draw_line(Vector2(rx, ry), Vector2(rx + 3.0, ry + 16.0), Color(0.7, 0.05, 0.05, 0.5), 2.0)
			var ripple := fposmod(now * 1.4 + float(i) * 0.37, 1.0)
			draw_arc(Vector2(fposmod(float(i) * 173.9, ww), wh - 4.0), 2.0 + 5.0 * ripple, 0.0, PI, 10, Color(0.8, 0.1, 0.1, 0.45 * (1.0 - ripple)), 1.5)
	elif Game.anomaly_type == "gold":
		draw_rect(Rect2(0.0, 0.0, ww, wh), Color(0.5, 0.4, 0.05, 0.10))
		var gnow := Time.get_ticks_msec() / 1000.0
		for i in 22:
			var gx := fposmod(float(i) * 331.7 + sin(float(i) * 3.1) * 60.0, ww)
			var gy := fposmod(float(i) * 137.3 + gnow * 90.0, wh + 30.0) - 15.0
			var tw2 := 0.5 + 0.5 * sin(gnow * 6.0 + float(i) * 1.7)
			draw_colored_polygon(PackedVector2Array([Vector2(gx, gy - 4.0 - tw2 * 2.0), Vector2(gx + 2.5, gy), Vector2(gx, gy + 4.0 + tw2 * 2.0), Vector2(gx - 2.5, gy)]), Color(1.0, 0.85, 0.35, 0.45 + 0.4 * tw2))
	if Game.blur_amount > 0.01:
		draw_rect(Rect2(0.0, 0.0, ww, wh), Color(0.25, 0.7, 0.2, 0.30 * Game.blur_amount))
		draw_rect(Rect2(0.0, 0.0, ww, wh), Color(0.1, 0.4, 0.1, 0.20 * Game.blur_amount), false, 8.0)
	if Game.anomaly_bad and Game.anomaly_type != "":
		var badp := 0.14 + 0.06 * sin(Time.get_ticks_msec() / 1000.0 * 4.0)
		draw_rect(Rect2(0.0, 0.0, ww, wh), Color(0.65, 0.04, 0.04, badp), false, 70.0)
	if Game.curse_vignette > 0.0:
		var cv := minf(1.0, Game.curse_vignette / 0.6)
		draw_rect(Rect2(0.0, 0.0, ww, wh), Color(0.5, 0.15, 0.75, 0.30 * cv), false, 60.0)
	if Game.anomaly_type == "fog" and is_instance_valid(Game.player):
		_draw_darkness(_light_centers(), Game.vision_fog)
	elif Game.loc().dark and is_instance_valid(Game.player):
		_draw_darkness(_light_centers(), Game.vision_cave)
	if Game.dbg_draw_zombies:
		for z in Game.process_group("zombies"):
			if is_instance_valid(z):
				draw_arc(z.position, float(z.radius), 0.0, TAU, 24, Color(1.0, 0.2, 0.2, 0.9), 1.5)
	if Game.dbg_draw_player:
		for dpl in Game.process_group("player"):
			if is_instance_valid(dpl):
				draw_arc(dpl.position, float(dpl.radius), 0.0, TAU, 24, Color(0.2, 1.0, 0.3, 0.9), 1.5)
	if Game.dbg_draw_zones:
		for zn in Game.process_group("hit_zones"):
			if is_instance_valid(zn):
				var rv = zn.get("radius")
				if rv == null:
					rv = zn.get("blast_radius")
				if rv == null:
					rv = 8.0
				draw_arc(zn.position, float(rv), 0.0, TAU, 20, Color(1.0, 1.0, 0.2, 0.85), 1.5)
	draw_rect(Rect2(0.0, 0.0, ww, wh), Color(0.12, 0.07, 0.02, 0.25))
	if _fade_t > 0.01:
		draw_rect(Rect2(0.0, 0.0, ww, wh), Color(0.0, 0.0, 0.0, minf(1.0, _fade_t)))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
