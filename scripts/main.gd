extends Node2D

## Главный узел: мир (песок, декорации, частицы), спавн волн мобов
## по типам из отдельных сцен, связка состояний и прокачки.

const PlayerScene := preload("res://scenes/player/player.tscn")
const PickupScene := preload("res://scenes/objects/pickup.tscn")
const FamiliarScene := preload("res://scenes/mobs/familiar.tscn")
const DebugPanelScript := preload("res://scripts/debug/debug_panel.gd")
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
@export var camera_zoom := 1.0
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

var rng := RandomNumberGenerator.new()
var ww := 1920.0
var wh := 1080.0
var cam: Camera2D = null
var hud_layer: CanvasLayer = null
var dbg_panel: Node = null

@onready var hud = $Hud


func _set_world_size(v: Vector2) -> void:
	world_size = Vector2(maxf(480.0, v.x), maxf(320.0, v.y))


func _ready() -> void:
	add_to_group("main")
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
		if event.physical_keycode == KEY_ESCAPE and Game.state == Game.State.PLAY:
			Game.paused = not Game.paused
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
			if not Game.paused:
				_tick_play(delta)
		Game.State.STORY:
			Game.tick_story()
		Game.State.ENDING:
			Game.tick_ending()
	Game.tick_messages()
	shake = maxf(0.0, shake - 30.0 * delta)
	if cam != null:
		var target := Vector2(ww / 2.0, wh / 2.0)
		var players = []
		if Game.state == Game.State.PLAY or Game.state == Game.State.DEATH:
			players = get_tree().get_nodes_in_group("player")
		if players.size() > 0:
			var acc := Vector2.ZERO
			for pl in players:
				acc += pl.position
			target = acc / float(players.size())
		target.x = clampf(target.x, 480.0, maxf(480.0, ww - 480.0))
		target.y = clampf(target.y, 320.0, maxf(320.0, wh - 320.0))
		cam.position = target
	queue_redraw()


func _on_state_changed(new_state: int) -> void:
	if new_state == Game.State.STORY:
		_start_life()
	elif new_state == Game.State.PLAY and not is_instance_valid(Game.player):
		_start_arena()


func _on_level_up(_lvl: int) -> void:
	var pl = Game.player
	if is_instance_valid(pl):
		pl.apply_level_up()


func _start_life() -> void:
	for child in get_children():
		if child != hud and child != hud_layer and child != dbg_panel:
			child.queue_free()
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
	wave_active = true
	Game.paused = false
	healer_count = 0
	rain_tick_t = rain_tick_interval
	wave_spawned = 0
	wave_break = 0.0
	_spawn_wave_mages()
	if Game.life == 3 or Game.life == 5 or Game.life == Game.BOSS_LIFE:
		wave_quota = int(round(14.0 * (1.0 + (Game.life - 1) * 0.17) * wave_size_mult))
	else:
		wave_quota = int(round((7.0 + Game.wave_index * 2.0) * (1.0 + (Game.life - 1) * 0.17) * wave_size_mult))
	Game.clear_messages()
	Game.push_msg("Локация: %s — %s" % [str(Game.loc().name), str(Game.loc().desc)], Color("ffe9a0"))
	Game.push_msg("Волна 1/%d" % Game.WAVES_PER_LIFE, Color("ffe9a0"))
	Game.boss = null
	_make_decorations()

	var player = PlayerScene.instantiate()
	player.position = Vector2(ww / 2.0, wh / 2.0)
	player.player_index = 0
	add_child(player)
	Game.player = player
	player.died.connect(_on_player_died.bind(0))
	player.shot_fired.connect(_on_player_shot)
	player.hurt.connect(_on_player_hurt)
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
		add_child(ex)
		ex.mob_died.connect(_on_mob_died)


func _tick_anomaly(delta: float) -> void:
	if not anomaly_enabled:
		return
	if Game.anomaly_type != "":
		Game.anomaly_t -= delta
		if Game.anomaly_type == "quake":
			shake = maxf(shake, 3.0)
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
		return
	anomaly_timer -= delta
	if anomaly_timer > 0.0:
		return
	var types := ["rain", "gold", "fog", "adrenaline", "mend"]
	if Game.life >= 2:
		types.insert(rng.randi_range(0, types.size()), "rage")
	var names := {"rage": "БЕШЕНСТВО", "rain": "КРОВАВЫЙ ДОЖДЬ", "quake": "ЗЕМЛЕТРЯСЕНИЕ", "gold": "ЗОЛОТАЯ ЛИХОРАДКА", "fog": "ТЬМА", "adrenaline": "АДРЕНАЛИН", "mend": "РЕГЕНЕРАЦИЯ"}
	var meanings := {"rage": "зомби ускорились", "rain": "зомби лечатся каждые 2 с", "quake": "земля дрожит", "gold": "аптечки падают вдвое чаще", "fog": "видимость падает", "adrenaline": "скорость и перезарядка х2", "mend": "ты лечишься"}
	var bad := {"rage": true, "rain": true, "quake": true, "fog": true, "gold": false, "adrenaline": false, "mend": false}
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


func _tick_play(delta: float) -> void:
	_tick_anomaly(delta)
	if Game.blur_amount > 0.0:
		Game.blur_amount = maxf(0.0, Game.blur_amount - 1.5 * delta)
	if Game.anomaly_type == "rain":
		rain_tick_t -= delta
		if rain_tick_t <= 0.0:
			rain_tick_t = rain_tick_interval
			for z in get_tree().get_nodes_in_group("zombies"):
				if is_instance_valid(z) and z.hp > 0.0 and not z.is_boss:
					z.hp = minf(z.max_hp, z.hp + z.max_hp * rain_heal_pct)
	for i in range(particles.size() - 1, -1, -1):
		particles[i].pos += particles[i].vel * delta
		particles[i].t -= delta
		if particles[i].t <= 0.0:
			particles.remove_at(i)
	crowd_t -= delta
	if crowd_t <= 0.0:
		crowd_t = rng.randf_range(3.0, 7.0)
		var pl = Game.player
		if is_instance_valid(pl):
			for z in get_tree().get_nodes_in_group("zombies"):
				if is_instance_valid(z) and z.hp > 0.0 and not z.is_boss and z.position.distance_to(pl.position) < 420.0:
					Sfx.play("growl" if rng.randf() < 0.6 else "shuffle", 1.0)
					break
	if Game.game_mode == 1:
		arena_timer -= delta
		if arena_timer <= 0.0:
			arena_timer = 8.0
			_spawn_pickup(Vector2(rng.randf_range(200.0, ww - 200.0), rng.randf_range(160.0, wh - 160.0)), "ammo")
		return
	if not wave_active:
		return
	if wave_break > 0.0:
		wave_break -= delta
		if wave_break <= 0.0:
			Game.wave_index += 1
			wave_spawned = 0
			healer_count = 0
			spawn_timer = 0.4
			_spawn_wave_mages()
			if Game.life == 3 or Game.life == 5 or Game.life == Game.BOSS_LIFE:
				wave_quota = int(round(14.0 * (1.0 + (Game.life - 1) * 0.17) * wave_size_mult))
			else:
				wave_quota = int(round((7.0 + Game.wave_index * 2.0) * (1.0 + (Game.life - 1) * 0.17) * wave_size_mult))
			Game.push_msg("Волна %d/%d" % [Game.wave_index, Game.WAVES_PER_LIFE], Color("ffe9a0"))
		return
	if wave_spawned < wave_quota and get_tree().get_nodes_in_group("zombies").size() < Game.dbg_max_zombies:
		spawn_timer -= delta
		if spawn_timer <= 0.0:
			spawn_timer = maxi(22, 80 - Game.life * 6) / 60.0 / maxf(0.1, spawn_rate_mult) * (Game.dbg_spawn_interval / 1.2)
			if Game.hardcore:
				spawn_timer *= 0.7
			_spawn_mob(_pick_mob_type())
	elif get_tree().get_nodes_in_group("zombies").is_empty():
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
	var p := Vector2(-20.0, -20.0)
	for tries in 20:
		var side := rng.randi_range(0, 3)
		if side == 0:
			p = Vector2(rng.randf_range(0.0, ww), -20.0)
		elif side == 1:
			p = Vector2(rng.randf_range(0.0, ww), wh + 20.0)
		elif side == 2:
			p = Vector2(-20.0, rng.randf_range(0.0, wh))
		else:
			p = Vector2(ww + 20.0, rng.randf_range(0.0, wh))
		if is_instance_valid(Game.player) and p.distance_to(Game.player.position) > 240.0:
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
	if type == "runner":
		z.technique = "intercept" if rng.randf() < 0.55 else "flank"
		z.flank_side = -1.0 if rng.randf() < 0.5 else 1.0
	elif type == "zombie" and rng.randf() < 0.15:
		z.technique = "flank"
		z.flank_side = -1.0 if rng.randf() < 0.5 else 1.0
	z.apply_custom_image(MobSlugs.get(type, ""))
	add_child(z)
	z.mob_died.connect(_on_mob_died)
	wave_spawned += 1


func _start_arena() -> void:
	for child in get_children():
		if child != hud and child != hud_layer and child != dbg_panel:
			child.queue_free()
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
	add_child(p1)
	p1.give_rifle()
	p1.died.connect(_on_player_died.bind(0))
	p1.shot_fired.connect(_on_player_shot)
	p1.hurt.connect(_on_player_hurt)
	var p2 = PlayerScene.instantiate()
	p2.position = Vector2(ww - 120.0, wh / 2.0)
	p2.player_index = 1
	add_child(p2)
	p2.give_rifle()
	p2.died.connect(_on_player_died.bind(1))
	p2.shot_fired.connect(_on_player_shot)
	p2.hurt.connect(_on_player_hurt)
	Game.player = p1
	arena_timer = 6.0
	Game.push_msg("АРЕНА: ПОБЕДИ СОПЕРНИКА!", Color("ff8080"))


func _grant_level_weapon() -> void:
	Game.paused = false
	Game.last_weapon_unlocked = Game.life
	var pl = Game.player
	if is_instance_valid(pl):
		pl.unlock_weapon(Game.life)
	_on_weapon_taken()


func _spawn_wave_mages() -> void:
	if Game.life < 6:
		return
	var hard := hardcore_mult if Game.hardcore else 1.0
	var loc: Dictionary = Game.loc()
	var pts := [
		Vector2(40.0, rng.randf_range(80.0, wh - 80.0)),
		Vector2(ww - 40.0, rng.randf_range(80.0, wh - 80.0)),
		Vector2(rng.randf_range(80.0, ww - 80.0), 40.0),
		Vector2(rng.randf_range(80.0, ww - 80.0), wh - 40.0),
	]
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
		z.apply_custom_image(MobSlugs["mage"])
		add_child(z)
		z.mob_died.connect(_on_mob_died)
	if wave_active:
		Game.push_msg("4 мага вышли по краям карты!", Color("c090ff"))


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
	if Game.life == Game.BOSS_LIFE:
		b.position = Vector2(ww / 2.0, -30.0)
	else:
		b.position = _edge_spawn_point()
	add_child(b)
	b.mob_died.connect(_on_mob_died)
	Game.boss = b
	_spawn_familiars(b.position)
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
		add_child(fc)
		fc.mob_died.connect(_on_mob_died)
	Game.push_msg("У босса есть помощник — фамильяр! Огонь жжёт, лёд замедляет.", Color("ffb060"))
	Sfx.play("boss")


func _spawn_pickup(pos: Vector2, kind: String, windex := 0) -> void:
	var p = PickupScene.instantiate()
	p.position = pos
	p.kind = kind
	p.windex = windex
	add_child(p)


## Принудительный запуск аномалии из панели отладки (kind: fog/rain/quake/gold/"" — очистить).
func force_anomaly(kind: String) -> void:
	Game.anomaly_type = kind
	Game.anomaly_t = anomaly_duration if kind != "" else 0.0
	Game.anomaly_speed_mult = anomaly_rage_speed if kind == "rage" else 1.0
	Game.anomaly_pspeed_mult = anomaly_adrenaline_speed if kind == "adrenaline" else 1.0
	Game.anomaly_reload_mult = 0.5 if kind == "adrenaline" else 1.0
	Game.anomaly_heal_p = anomaly_mend_hp if kind == "mend" else 0.0
	Game.anomaly_bad = kind in ["rage", "rain", "quake", "fog"]
	var names := {"rage": "БЕШЕНСТВО", "rain": "КРОВАВЫЙ ДОЖДЬ", "quake": "ЗЕМЛЕТРЯСЕНИЕ", "gold": "ЗОЛОТАЯ ЛИХОРАДКА", "fog": "ТЬМА", "adrenaline": "АДРЕНАЛИН", "mend": "РЕГЕНЕРАЦИЯ"}
	Game.anomaly_name = str(names.get(kind, ""))
	anomaly_timer = rng.randf_range(anomaly_interval_min, anomaly_interval_max)
	if kind == "":
		Game.push_msg("Погода очищена.", Color("c7b48a"))
	else:
		Game.push_msg("!! АНОМАЛИЯ: %s!" % Game.anomaly_name, Color("7adf6a") if not Game.anomaly_bad else Color("ff7060"))


## Мгновенный переход на уровень n (1-10) из панели отладки.
func debug_goto_level(n: int) -> void:
	if Game.state != Game.State.PLAY:
		return
	Game.life = clampi(n, 1, Game.BOSS_LIFE)
	Game.wave_index = 1
	_start_life()


## Спавн босса уровня n без смены уровня.
func debug_spawn_boss(n: int) -> void:
	if Game.state != Game.State.PLAY:
		return
	var prev := Game.life
	Game.life = clampi(n, 1, Game.BOSS_LIFE)
	_spawn_level_boss()
	Game.life = prev


## Спавн любого из 8 типов зомби вне волны.
func debug_spawn_mob(type: String) -> void:
	if Game.state != Game.State.PLAY or not MobScenes.has(type):
		return
	var saved := wave_spawned
	_spawn_mob(type)
	wave_spawned = saved


## Убить всех обычных зомби на экране (не боссов).
func debug_kill_all() -> void:
	for z in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(z) and z.hp > 0.0 and not z.is_boss:
			z._die()


func _on_player_died(cause: String, idx: int = 0) -> void:
	if Game.game_mode == 1:
		Game.last_death_cause = cause
		Game.arena_winner = 1 if idx == 1 else 2
		Game.set_state(Game.State.GAMEOVER)
		return
	Sfx.play("death")
	Game.player_died(cause)


func _on_player_shot() -> void:
	var pl = Game.player
	shake = 8.0 if is_instance_valid(pl) and pl.has_rifle and float(pl.weapon().splash) > 0.0 else 4.0


func _on_player_hurt() -> void:
	shake = 10.0


func _on_mob_died(mob: Node2D) -> void:
	_spawn_blood(mob.position, Color("5a7a2a"), 14)
	if mob == Game.boss:
		Sfx.play("fanfare")
		Game.boss = null
		if mob.get("is_final"):
			Game.boss_defeated()
		else:
			Game.set_state(Game.State.INTERLUDE)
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
	particles.append({
		"pos": pos + Vector2(rng.randf_range(-4.0, 4.0), -12.0),
		"vel": Vector2(rng.randf_range(-8.0, 8.0), -52.0),
		"t": 0.7,
		"max_t": 0.7,
		"color": color,
		"text": str(maxi(1, roundi(amount))),
	})


func _spawn_ring(pos: Vector2, color: Color, radius: float) -> void:
	particles.append({
		"pos": pos,
		"vel": Vector2.ZERO,
		"t": 0.35,
		"max_t": 0.35,
		"color": color,
		"ring": radius,
	})


func _spawn_blood(pos: Vector2, color: Color, count: int) -> void:
	for k in count:
		particles.append({
			"pos": pos + Vector2(rng.randf_range(-4.0, 4.0), rng.randf_range(-4.0, 4.0)),
			"vel": Vector2(rng.randf_range(-180.0, 180.0), rng.randf_range(-180.0, 180.0)),
			"t": rng.randf_range(0.25, 0.6),
			"max_t": 0.6,
			"color": color,
		})


func _draw_darkness(center: Vector2, radius: float) -> void:
	var outer := 2600.0
	var seg := 48
	var step := TAU / float(seg)
	for k in seg:
		var a0 := float(k) * step
		var a1 := float(k + 1) * step
		var poly := PackedVector2Array([
			center + Vector2(cos(a0), sin(a0)) * radius,
			center + Vector2(cos(a1), sin(a1)) * radius,
			center + Vector2(cos(a1), sin(a1)) * outer,
			center + Vector2(cos(a0), sin(a0)) * outer,
		])
		draw_colored_polygon(poly, Color(0.02, 0.02, 0.03, 0.93))


func _make_decorations() -> void:
	decorations.clear()
	for i in 60:
		decorations.append({
			"pos": Vector2(rng.randf_range(0.0, ww), rng.randf_range(0.0, wh)),
			"t": rng.randi_range(0, 2),
			"s": rng.randf_range(0.6, 1.6),
		})


func _draw() -> void:
	var offset := Vector2.ZERO
	if shake > 0.0:
		offset = Vector2(rng.randf_range(-shake, shake) * 0.5, rng.randf_range(-shake, shake) * 0.5)
	draw_set_transform(offset, 0.0, Vector2.ONE)
	var mp: Dictionary = Game.LOCATIONS[Game.location_index]
	draw_rect(Rect2(0.0, 0.0, ww, wh), mp.ground)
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
	for p in particles:
		var c: Color = p.color
		var life := clampf(p.t / p.max_t, 0.0, 1.0)
		c.a = life
		if p.has("text"):
			draw_string(ThemeDB.fallback_font, p.pos + Vector2(0.0, (1.0 - life) * 4.0), p.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13, c)
		elif p.has("ring"):
			var rr: float = float(p.ring) * (1.2 - 0.2 * life)
			draw_arc(p.pos, rr, 0.0, TAU, 32, c, 3.0)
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
	elif Game.anomaly_type == "gold":
		draw_rect(Rect2(0.0, 0.0, ww, wh), Color(0.5, 0.4, 0.05, 0.10))
	if Game.blur_amount > 0.01:
		draw_rect(Rect2(0.0, 0.0, ww, wh), Color(0.25, 0.7, 0.2, 0.30 * Game.blur_amount))
		draw_rect(Rect2(0.0, 0.0, ww, wh), Color(0.1, 0.4, 0.1, 0.20 * Game.blur_amount), false, 8.0)
	if Game.anomaly_type == "fog" and is_instance_valid(Game.player):
		_draw_darkness(Game.player.position, Game.vision_fog)
	elif Game.loc().dark and is_instance_valid(Game.player):
		_draw_darkness(Game.player.position, Game.vision_cave)
	if Game.dbg_draw_zombies:
		for z in get_tree().get_nodes_in_group("zombies"):
			if is_instance_valid(z):
				draw_arc(z.position, float(z.radius), 0.0, TAU, 24, Color(1.0, 0.2, 0.2, 0.9), 1.5)
	if Game.dbg_draw_player:
		for dpl in get_tree().get_nodes_in_group("player"):
			if is_instance_valid(dpl):
				draw_arc(dpl.position, float(dpl.radius), 0.0, TAU, 24, Color(0.2, 1.0, 0.3, 0.9), 1.5)
	if Game.dbg_draw_zones:
		for zn in get_tree().get_nodes_in_group("hit_zones"):
			if is_instance_valid(zn):
				var rv = zn.get("radius")
				if rv == null:
					rv = zn.get("blast_radius")
				if rv == null:
					rv = 8.0
				draw_arc(zn.position, float(rv), 0.0, TAU, 20, Color(1.0, 1.0, 0.2, 0.85), 1.5)
	draw_rect(Rect2(0.0, 0.0, ww, wh), Color(0.12, 0.07, 0.02, 0.25))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
