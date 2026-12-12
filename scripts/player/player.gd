extends Node2D

## Игрок: движение, прицел, арсенал оружия (пистолет…ракетница),
## общий запас патронов, инвентарь (консервы, рыба, аптечка), ботинки.

signal died(cause: String)
signal shot_fired
signal hurt
signal rifle_taken

const BulletScene := preload("res://scenes/objects/bullet.tscn")

@export_group("Персонаж")
@export var body_size := 1.0 : set = _set_body_size
@export var speed_mult := 1.0
@export_group("Еда и аптечка")
@export var food_heal := 25.0
@export var food_poison_chance := 0.3
@export var food_poison_dmg := 25.0
@export var medkit_heal := 50.0
@export_group("Супер-сила")
@export var super_cost_hp := 20.0
@export var super_min_hp := 20.0
@export var super_dmg_base := 45.0
@export var super_dmg_per_level := 15.0
@export var super_radius_base := 160.0
@export var super_radius_per_level := 0.0  # радиус не растёт с уровнем: всегда 160
@export var super_cooldown := 12.0
@export var super_cap_pct := 0.6
@export_group("Ботинки")
@export var boots_bonus_pct := 12.0
@export var boots_cap_pct := 50.0
@export_group("Рывок (SHIFT)")
@export var dash_cd_time := 1.2
@export var dash_speed_mult := 3.0
@export var dash_time := 0.18
@export var dash_invuln_time := 0.35

const W := 1920.0
const H := 1080.0
const UI_S := 1080.0 / 640.0
const HOTBAR := Rect2((1920.0 - 400.0 * UI_S) * 0.5, 542.0 * UI_S, 400.0 * UI_S, 86.0 * UI_S)
const POISON_TIME := 3.2
const POISON_DPS := 33.0

var player_index := 0
var radius := 13.0
@export var max_hp := 100.0
var hp := 100.0
var speed := 156.0
var damage_bonus := 0.0
var has_rifle := false
var weapons_unlocked := 1
var weapon_index := 0
var mags: Array = []
var reload_left: Array = []
var reserve := 0
var fire_cd := 0.0
var reloading := 0.0
var reload_total := 1.0
var invuln := 0.0
var dead := false
var walk_t := 0.0
var aim := 0.0
var tick_frame := 0
var inv_canned := 0
var inv_fish := 0
var inv_medkit := 0
var boots_count := 0
var boots_applied_pct := 0.0
var poison_time := 0.0
var poison_dps := 33.0
var poison_cause := ""
var poison_puff_cd := 0.0
var burn_time := 0.0
var burn_dps := 6.0
var burn_cause := ""
var slow_time := 0.0
var slow_mult := 1.0
var stun_time := 0.0
var god_mode := false
var super_cd := 0.0
var super_cd_max := 1.0
var super_ring_t := -1.0
var super_ring_radius := 0.0
var dash_cd := 0.0
var dashing := 0.0
var dash_dir := Vector2.ZERO
var radius_base := 13.0
var muzzle_t := 0.0
var dash_ghosts: Array = []
var ghost_t := 0.0
var run_dust_t := 0.0
var prev_reloading := 0.0
var heart_t := 0.0
var vel := Vector2.ZERO
var prev_pos := Vector2.ZERO
var shop_dmg_mult := 1.0
var shop_speed_mult := 1.0
var dash_cd_reduce := 0.0
var coin_magnet_mult := 1.0
var has_dynamite := false
var dynamite_t := 0.0

## Сеть (кооп): состояние нокдауна/воскрешения и интерполяция удалённого игрока.
const DOWNED_TIME := 15.0
const REVIVE_TIME := 3.0
var net_pos := Vector2.ZERO
var coop_tint := Color.WHITE
var _puppet_gun_idx := -1
var downed := false
var downed_t := 0.0
var downed_pulse_t := 1.2
var revive_progress := 0.0
var reviving := false

var visual: Node2D = null


func _set_body_size(v: float) -> void:
	body_size = maxf(0.4, v)
var gun: Node2D = null
var leg_l: Polygon2D = null
var leg_r: Polygon2D = null


func _enter_tree() -> void:
	if Game.net_active and str(name).is_valid_int():
		set_multiplayer_authority(str(name).to_int())


func _ready() -> void:
	add_to_group("player")
	# Игрок всегда выше лужи/зоны на земле (у них z_index = 0).
	z_index = 1
	visual = get_node_or_null("Visual") as Node2D
	gun = get_node_or_null("Visual/Gun") as Node2D
	leg_l = get_node_or_null("Visual/LegL") as Polygon2D
	leg_r = get_node_or_null("Visual/LegR") as Polygon2D
	var body_s := get_node_or_null("Visual/Body") as Sprite2D
	if body_s != null:
		body_default_tex = body_s.texture
		body_default_scale = body_s.scale
		body_default_pos = body_s.position
	if gun != null:
		gun.visible = false
	apply_skin()
	_setup_sprite_states()
	setup_weapons()
	scale = Vector2.ONE * body_size
	radius = radius * body_size
	radius_base = radius
	speed = speed * maxf(0.2, speed_mult)
	speed *= float(Game.loc().pspeed)
	hp = max_hp
	_apply_shop_bonus()
	prev_pos = position
	if Game.net_active:
		coop_tint = Color(1.25, 0.9, 0.55) if str(name) != "1" else Color.WHITE
	var mn = get_tree().get_first_node_in_group("main")
	if mn != null:
		died.connect(mn._on_player_died.bind(player_index))
		shot_fired.connect(mn._on_player_shot)
		hurt.connect(mn._on_player_hurt)
	if Game.net_active and is_multiplayer_authority():
		Game.player = self
	elif not Game.net_active and (Game.player == null or not is_instance_valid(Game.player)):
		Game.player = self


## Покупки из магазина переносятся на каждую новую жизнь игрока.
func _apply_shop_bonus() -> void:
	shop_dmg_mult = float(Game.shop_bonus.get("dmg", 1.0))
	shop_speed_mult = float(Game.shop_bonus.get("speed", 1.0))
	coin_magnet_mult = float(Game.shop_bonus.get("magnet", 1.0))
	dash_cd_reduce = float(Game.shop_bonus.get("dash", 0.0))
	max_hp += float(Game.shop_bonus.get("hp_add", 0.0))
	hp = max_hp
	has_dynamite = bool(Game.shop_bonus.get("dynamite", false))
	dynamite_t = 0.0


## Сброс покупок магазина (только дебаг): hp_add — сколько максимума HP дали покупки.
func clear_shop_bonus(hp_add := 0.0) -> void:
	shop_dmg_mult = 1.0
	shop_speed_mult = 1.0
	coin_magnet_mult = 1.0
	dash_cd_reduce = 0.0
	has_dynamite = false
	dynamite_t = 0.0
	if hp_add > 0.0:
		max_hp = maxf(10.0, max_hp - hp_add)
	hp = minf(hp, max_hp) if hp > 0.0 else max_hp


func _net_peer_id() -> int:
	return str(name).to_int() if str(name).is_valid_int() else 1


## Этот игрок управляется с этой машины? (локальный игрок или одиночная игра)
func _local_input() -> bool:
	return player_index == 0 or Game.game_mode == 1 or (Game.net_active and is_multiplayer_authority())


var body_default_tex: Texture2D = null
var body_default_scale := Vector2.ONE
var body_default_pos := Vector2.ZERO

## SVG-спрайты состояний игрока (assets/sprites/player); ключи: idle/run/dash/downed.
var spr_state_tex: Dictionary = {}
var spr_state_cur := ""


func _setup_sprite_states() -> void:
	var suffix := "_p2" if player_index == 1 else ""
	for st in ["idle", "run", "dash", "downed"]:
		var t := Game.custom_tex("player_" + st + suffix)
		if t != null:
			spr_state_tex[st] = t
	if spr_state_tex.is_empty():
		return
	var body_s := get_node_or_null("Visual/Body") as Sprite2D
	var head_s := get_node_or_null("Visual/Head") as Node2D
	if body_s != null:
		var k := 44.0 * Game.MODEL_SCALE / maxf(1.0, float((spr_state_tex["idle"] as Texture2D).get_height()))
		body_s.texture = spr_state_tex["idle"]
		body_s.scale = Vector2(k, k)
		body_s.position = Vector2(0.0, 0.0)
		body_s.modulate = Color.WHITE
	if head_s != null:
		head_s.visible = false
	if leg_l != null:
		leg_l.visible = false
	if leg_r != null:
		leg_r.visible = false
	spr_state_cur = "idle"


func apply_skin() -> void:
	if not spr_state_tex.is_empty():
		_setup_sprite_states()
		return
	var s: Dictionary = Game.SKINS[wrapi(Game.skin_index + player_index, 0, Game.SKINS.size())]
	var body_s := get_node_or_null("Visual/Body") as Sprite2D
	var head_s := get_node_or_null("Visual/Head") as Sprite2D
	if s.get("custom", false) and Game.custom_skin != null:
		_apply_custom_skin(body_s, head_s, s.legs)
		return
	if body_s != null:
		body_s.texture = body_default_tex
		body_s.scale = body_default_scale
		body_s.position = body_default_pos
		body_s.modulate = s.body
	if head_s != null:
		head_s.visible = true
		head_s.modulate = s.head
	if leg_l != null:
		leg_l.color = s.legs
	if leg_r != null:
		leg_r.color = s.legs


func _apply_custom_skin(body_s: Sprite2D, head_s: Sprite2D, legs_col: Color) -> void:
	if body_s == null:
		return
	var tex := Game.custom_skin
	var th := maxf(1.0, float(tex.get_height()))
	var k := 34.0 * Game.MODEL_SCALE / th
	body_s.texture = tex
	body_s.scale = Vector2(k, k)
	body_s.position = Vector2(0.0, 4.0 - th * k * 0.5)
	body_s.modulate = Color.WHITE
	if head_s != null:
		head_s.visible = false
	if leg_l != null:
		leg_l.color = legs_col
	if leg_r != null:
		leg_r.color = legs_col


func setup_weapons() -> void:
	if Game.game_mode == 1:
		weapons_unlocked = Game.WEAPONS.size()
	else:
		weapons_unlocked = clampi(Game.cleared + 1, 1, Game.WEAPONS.size())
	weapon_index = mini(weapon_index, weapons_unlocked - 1)
	mags.clear()
	reload_left.clear()
	for i in weapons_unlocked:
		mags.append(Game.WEAPONS[i].mag)
		reload_left.append(0.0)


func weapon() -> Dictionary:
	return Game.WEAPONS[weapon_index]


func cur_mag() -> int:
	if weapon_index < mags.size():
		return mags[weapon_index]
	return 0


func cur_reload() -> float:
	if weapon_index < reload_left.size():
		return reload_left[weapon_index]
	return 0.0


func cycle_weapon(dir: int) -> void:
	if not has_rifle or weapons_unlocked <= 1:
		return
	weapon_index = wrapi(weapon_index + dir, 0, weapons_unlocked)
	_build_gun()
	Sfx.play("reload")


func select_weapon(i: int) -> void:
	if not has_rifle or i < 0 or i >= weapons_unlocked or i == weapon_index:
		return
	weapon_index = i
	_build_gun()
	Sfx.play("reload")


func _physics_process(delta: float) -> void:
	if Game.net_active and not is_multiplayer_authority():
		_net_puppet_tick(delta)
		queue_redraw()
		return
	if Game.net_active and dead:
		queue_redraw()
		return
	if Game.state == Game.State.PLAY and not Game.paused:
		_tick(delta)
	queue_redraw()


## Удалённый игрок: плавная интерполяция к сетевой позиции (MultiplayerSynchronizer пишет net_pos).
func _net_puppet_tick(delta: float) -> void:
	position = position.lerp(net_pos, minf(1.0, delta * 14.0))
	if gun != null and weapon_index != _puppet_gun_idx:
		_puppet_gun_idx = weapon_index
		_build_gun()
	_animate()


func _tick(delta: float) -> void:
	tick_frame += 1
	net_pos = position
	position = position.clamp(Vector2(10.0, 10.0), Vector2(Game.world_w - 10.0, Game.world_h - 10.0))
	if downed:
		downed_t -= delta
		if downed_t <= 0.0:
			_die("напарник не успел на помощь")
			return
		downed_pulse_t -= delta
		if downed_pulse_t <= 0.0:
			downed_pulse_t = 1.2
			Sfx.play("heart")
		_tick_revive(delta)
	if god_mode and not dead:
		hp = max_hp
	stun_time = maxf(0.0, stun_time - delta)
	if stun_time > 0.0:
		_animate()
		return
	var dir := Vector2.ZERO
	radius = radius_base * Game.dbg_player_radius
	dash_cd = maxf(0.0, dash_cd - delta)
	if dashing > 0.0:
		dashing -= delta
		position += dash_dir * speed * dash_speed_mult * Game.dbg_player_speed * delta
		position = position.clamp(Vector2(10.0, 10.0), Vector2(Game.world_w - 10.0, Game.world_h - 10.0))
	if _local_input():
		if Input.is_physical_key_pressed(KEY_W):
			dir.y -= 1.0
		if Input.is_physical_key_pressed(KEY_S):
			dir.y += 1.0
		if Input.is_physical_key_pressed(KEY_A):
			dir.x -= 1.0
		if Input.is_physical_key_pressed(KEY_D):
			dir.x += 1.0
	else:
		if Input.is_physical_key_pressed(KEY_UP):
			dir.y -= 1.0
		if Input.is_physical_key_pressed(KEY_DOWN):
			dir.y += 1.0
		if Input.is_physical_key_pressed(KEY_LEFT):
			dir.x -= 1.0
		if Input.is_physical_key_pressed(KEY_RIGHT):
			dir.x += 1.0
	if dashing > 0.0:
		ghost_t -= delta
		if ghost_t <= 0.0:
			ghost_t = 0.03
			dash_ghosts.append({"pos": position, "t": 0.3, "max_t": 0.3})
	for gi in range(dash_ghosts.size() - 1, -1, -1):
		dash_ghosts[gi].t -= delta
		if dash_ghosts[gi].t <= 0.0:
			dash_ghosts.remove_at(gi)
	muzzle_t = maxf(0.0, muzzle_t - delta)
	var slow := slow_mult if slow_time > 0.0 else 1.0
	if dir != Vector2.ZERO and dashing <= 0.0:
		position += dir.normalized() * speed * shop_speed_mult * (0.3 if downed else 1.0) * Game.anomaly_pspeed_mult * slow * Game.dbg_player_speed * delta
		position = position.clamp(Vector2(10.0, 10.0), Vector2(Game.world_w - 10.0, Game.world_h - 10.0))
		walk_t += 0.3
		run_dust_t -= delta
		if run_dust_t <= 0.0:
			run_dust_t = 0.14
			Game.fx_dust(position + Vector2(0.0, 10.0), 1)
			Sfx.play("step", 0.3)
	if _local_input() and (player_index == 0 or Game.net_active):
		aim = (get_global_mouse_position() - position).angle()
	elif dir != Vector2.ZERO:
		aim = dir.angle()
	else:
		aim = _p2_aim()
	invuln = maxf(0.0, invuln - delta)
	if Game.anomaly_heal_p > 0.0 and hp > 0.0:
		hp = minf(max_hp, hp + Game.anomaly_heal_p * delta)
	if hp > 0.0 and hp / max_hp < 0.3:
		heart_t -= delta
		if heart_t <= 0.0:
			heart_t = 0.9
			Sfx.play("heart")
	var burn := float(Game.loc().burn)
	if burn > 0.0 and hp > 0.0:
		hp -= burn * delta
		if hp <= 0.0:
			_die("испепеляющий жар")
	if burn_time > 0.0:
		burn_time -= delta
		hp -= burn_dps * delta
		if hp <= 0.0:
			_die(burn_cause)
	if slow_time > 0.0:
		slow_time -= delta
		if slow_time <= 0.0:
			slow_mult = 1.0
	fire_cd = maxf(0.0, fire_cd - delta)
	super_cd = maxf(0.0, super_cd - delta)
	if super_ring_t >= 0.0:
		super_ring_t += delta
		if super_ring_t > 0.5:
			super_ring_t = -1.0
	for i in reload_left.size():
		if reload_left[i] > 0.0:
			reload_left[i] = maxf(0.0, reload_left[i] - delta)
			if reload_left[i] <= 0.0:
				var w: Dictionary = Game.WEAPONS[i]
				var cap := 999999 if Game.dbg_infinite_ammo else reserve
				var take := mini(int(w.mag) - int(mags[i]), cap)
				mags[i] = int(mags[i]) + take
				reserve -= take
				if i == weapon_index:
					Sfx.play("reload")
					Sfx.play_reload(i)
	reloading = cur_reload()
	reload_total = _reload_time(weapon())
	if prev_reloading > 0.0 and reloading <= 0.0 and _local_input() and Game.state == Game.State.PLAY:
		Game.fx_pulse(get_global_mouse_position(), Color("6adf4a"), 6.0, 22.0, 0.28)
	prev_reloading = reloading
	var firing := false
	if _local_input():
		firing = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	else:
		firing = Input.is_physical_key_pressed(KEY_SLASH)
	if firing and has_rifle and fire_cd <= 0.0 and reloading <= 0.0 and not downed and not Game.weapon_select_open:
		if player_index == 1 or not HOTBAR.has_point(get_global_mouse_position()):
			if cur_mag() > 0 or Game.dbg_infinite_ammo:
				if not Game.dbg_infinite_ammo:
					mags[weapon_index] = cur_mag() - 1
				fire_cd = float(weapon().interval) / maxf(0.05, Game.dbg_fire_rate)
				_shoot()
			else:
				if reserve <= 0:
					Sfx.play("dry", 0.4)
				_reload()
	if has_rifle and cur_reload() <= 0.0 and cur_mag() <= 0 and (reserve > 0 or Game.dbg_infinite_ammo) and not Game.weapon_select_open and not downed:
		_reload()
	if has_dynamite and dynamite_t > 0.0:
		dynamite_t = maxf(0.0, dynamite_t - delta)
	if poison_time > 0.0:
		poison_time -= delta
		hp -= poison_dps * delta
		poison_puff_cd -= delta
		if poison_puff_cd <= 0.0:
			poison_puff_cd = 0.2
			Game.request_blood(position + Vector2(randf_range(-8.0, 8.0), -14.0), Color("7dff6a"), 1)
		if hp <= 0.0:
			_die(poison_cause)
	if Game.net_active:
		reviving = _local_input() and not downed and not dead and Input.is_physical_key_pressed(KEY_E) and _near_downed_partner()
	if delta > 0.0:
		vel = (position - prev_pos) / delta
		prev_pos = position
	_animate()


func _animate() -> void:
	if visual == null:
		return
	_update_sprite_state()
	# Бег — шаг и лёгкое покачивание, стойка — медленное дыхание.
	var moving := vel.length() > 20.0
	var bt := Time.get_ticks_msec() / 1000.0
	var breath := 0.0
	if not moving:
		breath = sin(bt * 2.2)
	visual.position.y = sin(walk_t) * 1.5 * (1.0 if moving else 0.0) + breath * 0.6
	visual.scale.y = 1.0 + breath * 0.015
	visual.position.x = -cos(aim) * 2.0 if muzzle_t > 0.0 else 0.0
	if leg_l != null:
		leg_l.rotation = sin(walk_t) * 0.35
	if leg_r != null:
		leg_r.rotation = -sin(walk_t) * 0.35
	visual.scale.x = -1.0 if cos(aim) < 0.0 else 1.0
	if gun != null:
		gun.rotation = aim if visual.scale.x > 0.0 else PI - aim
	var mcol := Color.WHITE
	if poison_time > 0.0:
		mcol = Color(0.72, 1.15, 0.62)
	elif burn_time > 0.0:
		mcol = Color(1.4, 0.85, 0.55)
	elif slow_time > 0.0:
		mcol = Color(0.65, 0.8, 1.3)
	elif invuln > 0.0 and tick_frame % 8 < 4:
		mcol = Color(1.7, 1.2, 1.2)
	elif downed:
		mcol = Color(1.4, 0.6, 0.6)
	visual.modulate = mcol * coop_tint


func _update_sprite_state() -> void:
	if spr_state_tex.is_empty() or spr_state_cur == "":
		return
	var st := "idle"
	if downed:
		st = "downed"
	elif dashing > 0.0:
		st = "dash"
	elif vel.length() > 20.0:
		st = "run"
	if st == spr_state_cur:
		return
	spr_state_cur = st
	var body_s := get_node_or_null("Visual/Body") as Sprite2D
	if body_s != null and spr_state_tex.has(st):
		body_s.texture = spr_state_tex[st]


func _unhandled_input(event: InputEvent) -> void:
	if Game.state != Game.State.PLAY:
		return
	if Game.paused:
		return
	if Game.weapon_select_open:
		if _local_input() and event is InputEventKey and event.pressed and not event.echo:
			if event.physical_keycode >= KEY_1 and event.physical_keycode <= KEY_5:
				_submit_weapon_choice(int(event.physical_keycode) - int(KEY_1))
				get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if not _local_input() and Game.game_mode == 1:
			match event.physical_keycode:
				KEY_PERIOD:
					_reload()
				KEY_COMMA:
					interact()
				KEY_M, KEY_SHIFT:
					use_super()
				_:
					pass
			return
		match event.physical_keycode:
			KEY_R:
				_reload()
			KEY_1:
				eat("canned")
			KEY_2:
				eat("fish")
			KEY_3:
				use_medkit()
			KEY_E:
				interact()
			KEY_Q:
				cycle_weapon(1)
			KEY_SPACE, KEY_F:
				use_super()
			KEY_SHIFT:
				dash()
			KEY_F10:
				god_mode = not god_mode
				Game.push_msg("БЕССМЕРТИЕ: ВКЛ (тест)" if god_mode else "БЕССМЕРТИЕ: ВЫКЛ", Color("a0ffd0"))
			_:
				pass
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			cycle_weapon(-1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cycle_weapon(1)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			if throw_dynamite_at(get_global_mouse_position()):
				get_viewport().set_input_as_handled()


## Рывок: быстрый бросок в направлении движения (или прицела) с i-frames.
func dash() -> void:
	if dashing > 0.0 or dash_cd > 0.0 or downed or stun_time > 0.0 or Game.weapon_select_open:
		return
	var mv := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W):
		mv.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S):
		mv.y += 1.0
	if Input.is_physical_key_pressed(KEY_A):
		mv.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D):
		mv.x += 1.0
	dash_dir = mv.normalized() if mv != Vector2.ZERO else Vector2(cos(aim), sin(aim))
	dashing = dash_time
	dash_cd = maxf(0.1, dash_cd_time - dash_cd_reduce)
	invuln = maxf(invuln, dash_invuln_time)
	Game.fx_pulse(position, Color(0.7, 0.85, 1.0), 10.0, 36.0, 0.3)
	# Призрачный шлейф: 5 затухающих силуэтов позади рывка.
	for i in 5:
		Game.fx_ghost(position - dash_dir * (10.0 + float(i) * 9.0), 12.0 - float(i) * 1.2, Color(0.6, 0.78, 1.0, 0.55 - float(i) * 0.08))
	Game.fx_shake(3.0)
	Game.request_blood(position, Color("dfe8ff"), 3)
	Sfx.play("dash")


func _shoot() -> void:
	var w: Dictionary = weapon()
	muzzle_t = 0.06
	Game.request_blood(position + Vector2(cos(aim), sin(aim)) * 30.0, Color("ffe08a") if float(w.splash) <= 0.0 else Color("ffc46a"), 8 if float(w.splash) > 0.0 else 4)
	Game.fx_light(position + Vector2(cos(aim), sin(aim)) * 26.0, Color(1.0, 0.85, 0.5))
	# Дымок из ствола: выстрел выглядит мягче и объёмнее.
	Game.fx_smoke(position + Vector2(cos(aim), sin(aim)) * 34.0, 1, Color(0.62, 0.58, 0.5, 0.35))
	Game.fx_shell(position + Vector2(cos(aim), sin(aim)) * 12.0, Vector2(cos(aim + PI / 2.0), sin(aim + PI / 2.0)))
	if gun != null:
		gun.position = Vector2(-4.0, 0.0)
		var rtw := create_tween()
		rtw.tween_property(gun, "position", Vector2.ZERO, 0.09)
	var pellets := int(w.pellets)
	for k in pellets:
		var a := aim + randf_range(-float(w.spread), float(w.spread))
		var b = BulletScene.instantiate()
		b.position = position + Vector2(cos(a), sin(a)) * 20.0
		b.velocity = Vector2(cos(a), sin(a)) * float(w.speed)
		b.damage = float(w.dmg) * Game.weapon_dmg_mult * Game.dbg_weapon_dmg * shop_dmg_mult + damage_bonus
		b.splash = float(w.splash)
		b.splash_radius = float(w.radius)
		b.pierce = int(w.pierce)
		b.buff_kind = Game.weapon_buff_for(weapon_index, self)
		b.shooter = self
		if Game.net_active and not multiplayer.is_server():
			var mn = get_tree().get_first_node_in_group("main")
			if mn != null:
				mn.rpc_id(1, "rpc_request_shot", b.position, b.velocity, b.damage, b.splash, b.splash_radius, b.pierce, b.buff_kind)
		else:
			Game.net_spawn_node(b)
	shot_fired.emit()
	Sfx.play_shot(weapon_index)


func _reload_time(w: Dictionary) -> float:
	var rl = w.get("reload")
	var base := float(rl if rl != null else 15.0)
	if Game.weapon_buff_for(weapon_index, self) == "reload":
		base = maxf(0.1, base - 5.0)
	return maxf(0.1, base * Game.anomaly_reload_mult / maxf(0.05, Game.dbg_fire_rate))


func _reload() -> void:
	if not has_rifle or cur_reload() > 0.0:
		return
	var w: Dictionary = weapon()
	if cur_mag() >= int(w.mag) or (reserve <= 0 and not Game.dbg_infinite_ammo):
		Sfx.play("dry", 0.4)
		return
	reload_left[weapon_index] = _reload_time(w)
	Sfx.play_reload(weapon_index)


func eat(kind: String) -> void:
	if kind == "canned":
		if inv_canned <= 0:
			return
		inv_canned -= 1
		if randf() < food_poison_chance:
			Game.push_msg("Этот консерв протух… −%d HP" % int(food_poison_dmg), Color("9adf8a"))
			_food_poison("отравление протухшими консервами")
			return
		hp = minf(hp + food_heal, max_hp)
		Game.push_msg("+%d HP. Консервы были съедобны." % int(food_heal), Color("c0ffd0"))
		Sfx.play("pick")
	else:
		if inv_fish <= 0:
			return
		inv_fish -= 1
		if randf() < food_poison_chance:
			Game.push_msg("Рыба была протухшей… −%d HP" % int(food_poison_dmg), Color("9adf8a"))
			_food_poison("отравление съеденной рыбой")
			return
		hp = minf(hp + food_heal, max_hp)
		Game.push_msg("+%d HP. Рыба, на удивление, свежая." % int(food_heal), Color("c0ffd0"))
		Sfx.play("pick")


func use_medkit() -> void:
	if inv_medkit <= 0:
		return
	if hp >= max_hp:
		Game.push_msg("Аптечка не нужна: здоровье полное.")
		return
	inv_medkit -= 1
	hp = minf(hp + medkit_heal, max_hp)
	Game.fx_text(position, "+%d" % int(medkit_heal), Color("6adf4a"), 15)
	Game.fx_pulse(position, Color("6adf4a"), 8.0, 26.0, 0.35)
	Game.push_msg("+%d HP. Аптечка выручила." % int(medkit_heal), Color("c0ffd0"))
	Sfx.play("heal")


func use_super() -> void:
	if not has_rifle:
		Game.push_msg("Сначала найди ружьё (E).", Color("c7b48a"))
		return
	if super_cd > 0.0:
		Game.push_msg("Супер-сила не готова: ещё %d с" % int(ceil(super_cd)), Color("c7b48a"))
		return
	if hp <= super_min_hp:
		Game.push_msg("Слишком мало здоровья: супер-сила забирает %d HP." % int(super_cost_hp), Color("ff8080"))
		return
	hp -= super_cost_hp
	var lvl := Game.player_level
	super_ring_radius = super_radius_base + super_radius_per_level * float(lvl - 1)
	var dmg := super_dmg_base + super_dmg_per_level * float(lvl - 1) + damage_bonus
	var zhp := (55.0 + 5.0 * float(Game.life - 1)) * Game.weaken
	dmg = minf(dmg, zhp * super_cap_pct)
	super_cd_max = super_cooldown
	super_cd = super_cd_max
	super_ring_t = 0.0
	if Game.net_active and not multiplayer.is_server():
		var mn = get_tree().get_first_node_in_group("main")
		if mn != null:
			mn.rpc_id(1, "rpc_request_super", position, super_ring_radius, dmg)
	else:
		for z in Game.physics_group("zombies"):
			if z.is_boss:
				continue
			var zrad: float = super_ring_radius + float(z.radius)
			if position.distance_squared_to(z.position) < zrad * zrad:
				z.take_damage(dmg)
				if z.hp > 0.0 and not z.no_knockback:
					var push = (z.position - position).normalized()
					z.position += push * 60.0
	Game.request_blood(position, Color("ffd0a0"), 24)
	Sfx.play("shock")
	Sfx.play("boom")
	hurt.emit()
	Game.push_msg("СУПЕР-СИЛА (ур. %d): урон %d, радиус %d, −%d HP" % [lvl, int(dmg), int(super_ring_radius), int(super_cost_hp)], Color("ffe08a"))


func apply_boots() -> void:
	var new_pct := minf(boots_applied_pct + boots_bonus_pct, boots_cap_pct)
	if new_pct <= boots_applied_pct:
		Game.push_msg("Предел ботинок: скорость больше не растёт (+%d%% макс)." % int(boots_cap_pct), Color("c7b48a"))
		return
	speed = speed / (1.0 + boots_applied_pct / 100.0) * (1.0 + new_pct / 100.0)
	boots_applied_pct = new_pct
	boots_count += 1
	if leg_l != null:
		leg_l.color = Color("5c3d1c")
	if leg_r != null:
		leg_r.color = Color("4a2f14")
	Game.push_msg("Ботинки: +%d%% к скорости (всего +%d%%)" % [int(boots_bonus_pct), new_pct], Color("ffe9a0"))
	Sfx.play("pick")


func _p2_aim() -> float:
	var target = null
	var best := 420.0 * 420.0
	var group := "player" if Game.game_mode == 1 else "zombies"
	for n in Game.physics_group(group):
		if n == self or n.hp <= 0.0:
			continue
		var d = position.distance_squared_to(n.position)
		if d < best:
			best = d
			target = n
	if target == null:
		return aim
	return (target.position - position).angle()


func _start_poison(cause: String, time := POISON_TIME, dps := POISON_DPS) -> void:
	if Game.net_active and not is_multiplayer_authority():
		rpc_id(get_multiplayer_authority(), "net_status", "poison", time, dps, cause)
		return
	poison_time = time
	poison_dps = dps
	poison_cause = cause


func _start_burn(cause: String, time := 3.0, dps := 6.0) -> void:
	if Game.net_active and not is_multiplayer_authority():
		rpc_id(get_multiplayer_authority(), "net_status", "burn", time, dps, cause)
		return
	burn_time = maxf(burn_time, time)
	burn_dps = maxf(burn_dps, dps)
	burn_cause = cause


func _start_slow(time := 2.5, mult := 0.55) -> void:
	if Game.net_active and not is_multiplayer_authority():
		rpc_id(get_multiplayer_authority(), "net_status", "slow", time, mult, "")
		return
	if slow_time > 0.0:
		slow_mult = minf(slow_mult, mult)
	else:
		slow_mult = mult
	slow_time = maxf(slow_time, time)


## Плавное снятие HP (лазеры, лучи, зоны) — маршрутизируется владельцу игрока.
func drain_hp(amount: float, cause := "мир пустоши") -> void:
	if Game.net_active and not is_multiplayer_authority():
		rpc_id(get_multiplayer_authority(), "net_drain", amount, cause)
		return
	if dead or downed or god_mode:
		return
	hp -= amount
	hurt.emit()
	if hp <= 0.0:
		_down_or_die(cause)


func apply_stun(t: float) -> void:
	if Game.net_active and not is_multiplayer_authority():
		rpc_id(get_multiplayer_authority(), "net_stun", t)
		return
	stun_time = maxf(stun_time, t)


func _food_poison(cause: String) -> void:
	if god_mode:
		return
	hp -= food_poison_dmg
	invuln = 0.4
	Sfx.play("hurt")
	hurt.emit()
	if hp <= 0.0:
		_die(cause)
	Game.push_msg("Ты чувствуешь, как яд расстекается по телу…", Color("9adf8a"))
	Sfx.play("hurt")


func interact() -> void:
	if Game.net_active and not multiplayer.is_server():
		var mn = get_tree().get_first_node_in_group("main")
		if mn != null:
			mn.rpc_id(1, "rpc_request_interact")
		for p in Game.physics_group("pickup"):
			if (p.kind == "rifle" or p.kind == "pistol") and position.distance_to(p.position) < 60.0:
				give_rifle()
				return
		for z in Game.physics_group("zombies"):
			if z.dormant and position.distance_squared_to(z.position) < 3600.0:
				give_rifle()
				return
		return
	do_interact()


## Логика взаимодействия (подбор оружия у мёртвого). На хосте вызывается и за клиентов.
func do_interact() -> void:
	for p in Game.physics_group("pickup"):
		if (p.kind == "rifle" or p.kind == "pistol") and position.distance_to(p.position) < 60.0:
			if Game.net_active and not multiplayer.is_server():
				return
			p.queue_free()
			give_rifle()
			Game.push_msg("Пистолет в руках. Пора.", Color("ffe9a0"))
			return
	for z in Game.physics_group("zombies"):
		if z.dormant and position.distance_squared_to(z.position) < 3600.0:
			if Game.net_active and not multiplayer.is_server():
				return
			z.wake_up()
			give_rifle()
			Game.push_msg("Ты забрал ружьё у бывшего человека.", Color("ffe9a0"))
			Game.push_msg("Он открыл глаза. Он больше не спит.", Color("ff8080"))
			return


func give_rifle() -> void:
	has_rifle = true
	reserve = Game.start_reserve
	setup_weapons()
	weapon_index = 0
	if gun != null:
		gun.visible = true
	_build_gun()
	Sfx.play("pick")
	rifle_taken.emit()


func unlock_weapon(idx: int) -> void:
	if idx < 0 or idx >= Game.WEAPONS.size():
		return
	Game.last_weapon_unlocked = idx
	if idx >= weapons_unlocked:
		weapons_unlocked = idx + 1
		while mags.size() < weapons_unlocked:
			mags.append(Game.WEAPONS[mags.size()].mag)
			reload_left.append(0.0)
	Game.cleared = maxi(Game.cleared, idx)
	Game.push_msg("НОВОЕ ОРУЖИЕ: %s (слот %d)" % [Game.WEAPONS[idx].name, idx + 1], Color("ffe9a0"))
	Sfx.play("levelup")
	weapon_index = idx
	_build_gun()
	Game.weapon_card_t = 300


func take_damage(dmg: float, cause: String) -> void:
	if Game.net_active and not is_multiplayer_authority():
		rpc_id(get_multiplayer_authority(), "net_damage", dmg, cause)
		return
	if dead or downed or invuln > 0.0 or god_mode:
		return
	hp -= dmg
	invuln = 0.5
	Game.damage_vignette = 0.22
	Sfx.play("hurt")
	hurt.emit()
	if hp <= 0.0:
		_down_or_die(cause)


## В коопе падение HP до нуля — нокдаун на 15 секунд; финальная смерть только после него.
func _down_or_die(cause: String) -> void:
	if god_mode:
		hp = max_hp
		return
	if Game.net_active and not downed and not dead:
		downed = true
		hp = 0.0
		downed_t = DOWNED_TIME
		revive_progress = 0.0
		invuln = 0.0
		Sfx.play("death")
		Game.push_msg("Напарник в нокдауне! Подойди и держи E (3 сек) — или он погибнет.", Color("ff8080"))
		return
	_die(cause)


func _revive_me() -> void:
	downed = false
	revive_progress = 0.0
	hp = max_hp * 0.5
	invuln = 1.5
	Game.push_msg("Напарник поднят! +50% HP.", Color("9adf8a"))
	Game.fx_pulse(position, Color("7aff90"), 20.0, 130.0, 0.7)
	Game.fx_text(position + Vector2(0.0, -28.0), "+50%", Color("8aff9a"), 16)
	Sfx.play("revive")


func _near_downed_partner() -> bool:
	for p in Game.physics_group("player"):
		if p != self and is_instance_valid(p) and p.get("downed") and not p.get("dead"):
			if position.distance_squared_to(p.position) < 3600.0:
				return true
	return false


## Шкала воскрешения: наполняется, пока живой напарник держит E рядом (3 секунды).
func _tick_revive(delta: float) -> void:
	var helper := false
	for p in Game.physics_group("player"):
		if p != self and is_instance_valid(p) and p.get("reviving") and not p.get("dead") and not p.get("downed"):
			if position.distance_squared_to(p.position) < 3600.0:
				helper = true
				break
	if helper:
		revive_progress = minf(1.0, revive_progress + delta / REVIVE_TIME)
		if revive_progress >= 1.0:
			_revive_me()
	else:
		revive_progress = maxf(0.0, revive_progress - delta * 0.5)


func _submit_weapon_choice(choice: int) -> void:
	if not Game.weapon_select_open:
		return
	var mn = get_tree().get_first_node_in_group("main")
	if mn == null:
		return
	if Game.net_active and not multiplayer.is_server():
		mn.rpc_id(1, "rpc_weapon_choice", choice)
		Game.weapon_choices[multiplayer.get_unique_id()] = choice
	else:
		mn.submit_weapon_choice(_net_peer_id(), choice)


## Эффект предмета, применённый хостом (лут подбирает первый коснувшийся).
func apply_pickup(kind: String, windex: int) -> void:
	match kind:
		"ammo":
			reserve += Game.ammo_per_pickup
			Game.push_msg("+%d патронов (общий запас)" % Game.ammo_per_pickup, Color("ffe9a0"))
		"medkit":
			inv_medkit += 1
			Game.push_msg("Подобрана аптечка (3 — использовать)", Color("c0ffd0"))
		"canned":
			inv_canned += 1
			Game.push_msg("Подобраны консервы (1 — съесть)")
		"fish":
			inv_fish += 1
			Game.push_msg("Подобрана рыба. Есть риск… (2 — съесть)")
		"boots":
			apply_boots()
		"weapon":
			unlock_weapon(windex)
		"wbuff":
			var bk: String = Game.apply_weapon_buff(weapon_index)
			if bk != "":
				Game.push_msg("БАФ ОРУЖИЯ: %s — %s" % [Game.WBUFF_INFO[bk].name, Game.WBUFF_INFO[bk].desc], Color("ffd060"))
			else:
				Game.push_msg("Бафов больше нет — все уже использованы.", Color("c7b48a"))
	Sfx.play("pick")


func _from_server() -> bool:
	return multiplayer.get_remote_sender_id() == 1


@rpc("any_peer", "call_remote", "reliable")
func net_damage(dmg: float, cause: String) -> void:
	if _from_server():
		take_damage(dmg, cause)


@rpc("any_peer", "call_remote", "reliable")
func net_drain(amount: float, cause: String) -> void:
	if _from_server():
		drain_hp(amount, cause)


@rpc("any_peer", "call_remote", "reliable")
func net_stun(t: float) -> void:
	if _from_server():
		apply_stun(t)


@rpc("any_peer", "call_remote", "reliable")
func net_status(kind: String, time: float, power: float, cause: String) -> void:
	if not _from_server():
		return
	match kind:
		"slow":
			_start_slow(time, power)
		"burn":
			_start_burn(cause, time, power)
		"poison":
			_start_poison(cause, time, power)


@rpc("any_peer", "call_remote", "reliable")
func net_unlock_weapon(idx: int) -> void:
	if _from_server():
		unlock_weapon(idx)


@rpc("any_peer", "call_remote", "reliable")
func net_pickup(kind: String, windex: int) -> void:
	if _from_server():
		apply_pickup(kind, windex)


## Покупка магазина: хост проверил и списал монеты, здесь — только эффект.
@rpc("any_peer", "call_remote", "reliable")
func net_shop_item(id: String) -> void:
	if not _from_server():
		return
	Game.shop_bought[id] = true
	Game.add_shop_bonus(id)
	var mn = get_tree().get_first_node_in_group("main")
	if mn != null and mn.has_method("apply_shop_item_local"):
		mn.apply_shop_item_local(id, self)


func add_coins(n: int) -> void:
	if Game.net_active and get_multiplayer_authority() != multiplayer.get_unique_id():
		net_add_coins.rpc_id(get_multiplayer_authority(), n)
	else:
		net_add_coins(n)


@rpc("any_peer", "call_local", "reliable")
func net_add_coins(n: int) -> void:
	if n == 0:
		return
	# 1 — команда от хоста, 0 — прямой локальный вызов (без RPC).
	# Раньше локальный вызов на хосте тоже отбрасывался: монеты в коопе не шли никому.
	if not Game.net_active or multiplayer.get_remote_sender_id() <= 1:
		Game.add_coins(get_multiplayer_authority(), n)


func coins() -> int:
	return Game.coins_of(get_multiplayer_authority())


## Динамит кидается правой кнопкой мыши в точку прицела. Перезарядка 15 секунд.
func throw_dynamite_at(target: Vector2) -> bool:
	if not has_dynamite or downed or dead or dynamite_t > 0.0 or Game.weapon_select_open:
		return false
	if not _local_input():
		return false
	var mn = get_tree().get_first_node_in_group("main")
	if mn == null:
		return false
	dynamite_t = 15.0
	if Game.net_active and not multiplayer.is_server():
		mn.rpc_id(1, "rpc_request_dynamite", position, target)
	else:
		mn.throw_dynamite(position, target)
	Sfx.play("dash")
	return true


func apply_level_up() -> void:
	match (Game.player_level - 1) % 3:
		0:
			max_hp += 15.0
			hp = minf(hp + 15.0, max_hp)
			Game.push_msg("УРОВЕНЬ %d: +15 макс. HP" % Game.player_level, Color("ffe9a0"))
		1:
			speed *= 1.12
			Game.push_msg("УРОВЕНЬ %d: +12%% к скорости" % Game.player_level, Color("ffe9a0"))
		2:
			damage_bonus += 6.0
			Game.push_msg("УРОВЕНЬ %d: +6 к урону" % Game.player_level, Color("ffe9a0"))
	Sfx.play("levelup")


func _die(cause: String) -> void:
	if dead:
		return
	if god_mode:
		hp = max_hp
		return
	dead = true
	downed = false
	hp = 0.0
	if Game.net_active:
		visible = false
	died.emit(cause)


func _build_gun() -> void:
	if gun == null:
		return
	for c in gun.get_children():
		c.queue_free()
	var wt := Game.custom_tex(Game.weapon_slug(weapon_index))
	if wt != null:
		var spr := Sprite2D.new()
		var k := 32.0 / maxf(1.0, float(wt.get_width()))
		spr.texture = wt
		spr.scale = Vector2(k, k)
		spr.position = Vector2(15.0, 0.0)
		gun.add_child(spr)
		return
	var parts: Array = []
	match weapon_index:
		0:
			parts = [
				{"p": [Vector2(2, -3), Vector2(26, -3), Vector2(26, 1), Vector2(2, 1)], "c": Color("9aa3ad")},
				{"p": [Vector2(2, 1), Vector2(9, 1), Vector2(8, 9), Vector2(1, 9)], "c": Color("4a4f57")},
			]
		1:
			parts = [
				{"p": [Vector2(4, -4), Vector2(34, -4), Vector2(34, -1), Vector2(4, -1)], "c": Color("5c6470")},
				{"p": [Vector2(4, 0), Vector2(34, 0), Vector2(34, 3), Vector2(4, 3)], "c": Color("5c6470")},
				{"p": [Vector2(2, 3), Vector2(14, 3), Vector2(12, 11), Vector2(0, 11)], "c": Color("8a5a33")},
			]
		2:
			parts = [
				{"p": [Vector2(2, -3), Vector2(32, -3), Vector2(32, 1), Vector2(2, 1)], "c": Color("3f4650")},
				{"p": [Vector2(8, 1), Vector2(14, 1), Vector2(12, 13), Vector2(6, 13)], "c": Color("2e333b")},
				{"p": [Vector2(0, 1), Vector2(8, 1), Vector2(6, 9), Vector2(-4, 9)], "c": Color("8a5a33")},
			]
		3:
			parts = [
				{"p": [Vector2(2, -2), Vector2(42, -2), Vector2(42, 1), Vector2(2, 1)], "c": Color("6b4a2f")},
				{"p": [Vector2(10, -7), Vector2(24, -7), Vector2(24, -3), Vector2(10, -3)], "c": Color("2a2e35")},
				{"p": [Vector2(2, 1), Vector2(10, 1), Vector2(9, 8), Vector2(1, 8)], "c": Color("4a3524")},
			]
		4:
			parts = [
				{"p": [Vector2(2, -4), Vector2(36, -4), Vector2(36, 2), Vector2(2, 2)], "c": Color("454c55")},
				{"p": [Vector2(14, -6), Vector2(24, -6), Vector2(24, -4), Vector2(14, -4)], "c": Color("6d7683")},
				{"p": [Vector2(2, 2), Vector2(10, 2), Vector2(9, 10), Vector2(1, 10)], "c": Color("33383f")},
			]
		5:
			parts = [
				{"p": [Vector2(0, -5), Vector2(30, -5), Vector2(30, 3), Vector2(0, 3)], "c": Color("4e5741")},
				{"p": [Vector2(30, -3), Vector2(36, -3), Vector2(36, 1), Vector2(30, 1)], "c": Color("2f3529")},
				{"p": [Vector2(2, 3), Vector2(10, 3), Vector2(9, 10), Vector2(1, 10)], "c": Color("3a4031")},
			]
		6:
			parts = [
				{"p": [Vector2(2, -3), Vector2(28, -3), Vector2(28, 1), Vector2(2, 1)], "c": Color("3c4450")},
				{"p": [Vector2(12, -9), Vector2(18, -9), Vector2(18, -3), Vector2(12, -3)], "c": Color("7fdfff")},
				{"p": [Vector2(22, -8), Vector2(27, -8), Vector2(27, -3), Vector2(22, -3)], "c": Color("7fdfff")},
				{"p": [Vector2(2, 1), Vector2(9, 1), Vector2(8, 9), Vector2(1, 9)], "c": Color("2b303a")},
			]
		7:
			parts = [
				{"p": [Vector2(4, -5), Vector2(38, -5), Vector2(38, 2), Vector2(4, 2)], "c": Color("2f343c")},
				{"p": [Vector2(38, -4), Vector2(46, -4), Vector2(46, 1), Vector2(38, 1)], "c": Color("23272e")},
				{"p": [Vector2(6, 2), Vector2(14, 2), Vector2(13, 11), Vector2(5, 11)], "c": Color("454c55")},
			]
		8:
			parts = [
				{"p": [Vector2(2, -4), Vector2(40, -4), Vector2(40, 0), Vector2(2, 0)], "c": Color("8f7fe8")},
				{"p": [Vector2(2, 1), Vector2(40, 1), Vector2(40, 5), Vector2(2, 5)], "c": Color("6c5cd6")},
				{"p": [Vector2(40, -5), Vector2(48, -2.5), Vector2(40, 0)], "c": Color("d9ccff")},
			]
		_:
			parts = [
				{"p": [Vector2(0, -6), Vector2(34, -6), Vector2(34, 4), Vector2(0, 4)], "c": Color("55603f")},
				{"p": [Vector2(34, -3), Vector2(44, -3), Vector2(44, 1), Vector2(34, 1)], "c": Color("3c452e")},
				{"p": [Vector2(30, -10), Vector2(38, -10), Vector2(38, -6), Vector2(30, -6)], "c": Color("c94f4f")},
			]
	for part in parts:
		var poly := Polygon2D.new()
		poly.polygon = part.p
		poly.color = part.c
		gun.add_child(poly)


func _draw() -> void:
	draw_circle(Vector2(0.0, 15.0), 9.0, Color(0.0, 0.0, 0.0, 0.18))
	if invuln > 0.0:
		var ivp := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * 24.0)
		draw_arc(Vector2.ZERO, 15.0 + 2.0 * ivp, 0.0, TAU, 24, Color(0.7, 0.85, 1.0, 0.35 + 0.25 * ivp), 2.0)
	for g in dash_ghosts:
		var ga: float = clampf(g.t / g.max_t, 0.0, 1.0) * 0.35
		draw_circle(g.pos - position, 10.0, Color(0.7, 0.85, 1.0, ga))
	if muzzle_t > 0.0 and has_rifle:
		var md := Vector2(cos(aim), sin(aim))
		var mp := md * 34.0
		draw_colored_polygon(PackedVector2Array([mp + md * 14.0, mp + md.rotated(2.4) * 7.0, mp + md.rotated(-2.4) * 7.0]), Color(1.0, 0.9, 0.4, 0.85))
		draw_circle(mp + md * 6.0, 6.0, Color(1.0, 0.75, 0.25, 0.7))
	if Game.game_mode == 1 or Game.net_active:
		var pid := _net_peer_id()
		var pcol := Color("ffe9a0") if pid == 1 else Color("ffa040")
		draw_string(ThemeDB.fallback_font, Vector2(-30.0, -50.0), "P1" if pid == 1 else "P2", HORIZONTAL_ALIGNMENT_CENTER, 60.0, 10, pcol)
		draw_rect(Rect2(-16.0, -46.0, 32.0, 4.0), Color(0.0, 0.0, 0.0, 0.55))
		draw_rect(Rect2(-16.0, -46.0, 32.0 * clampf(hp / max_hp, 0.0, 1.0), 4.0), Color("ff5040") if hp <= 30.0 else Color("6adf4a"))
	if downed:
		draw_rect(Rect2(-8.0, -42.0, 16.0, 4.0), Color("ff3030"))
		draw_rect(Rect2(-2.0, -48.0, 4.0, 16.0), Color("ff3030"))
		draw_arc(Vector2.ZERO, 21.0, -PI / 2.0, -PI / 2.0 + TAU * revive_progress, 24, Color("7adf6a"), 3.0)
		draw_string(ThemeDB.fallback_font, Vector2(-20.0, -34.0), "%d" % int(ceil(maxf(0.0, downed_t))), HORIZONTAL_ALIGNMENT_CENTER, 40.0, 11, Color("ff8080"))
	draw_string(ThemeDB.fallback_font, Vector2(-20.0, -28.0), "УР. %d" % Game.player_level, HORIZONTAL_ALIGNMENT_CENTER, 40.0, 10, Color(1.0, 1.0, 1.0, 0.8))
	if boots_count > 0:
		draw_rect(Rect2(-8.0, 20.0, 7.0, 5.0), Color("5c3d1c"))
		draw_rect(Rect2(1.0, 20.0, 7.0, 5.0), Color("4a2f14"))
		draw_rect(Rect2(-9.0, 24.0, 9.0, 2.5), Color("3a2a14"))
		draw_rect(Rect2(0.0, 24.0, 9.0, 2.5), Color("3a2a14"))
	if super_ring_t >= 0.0:
		var prog := clampf(super_ring_t / 0.5, 0.0, 1.0)
		var rr := super_ring_radius * (0.25 + 0.75 * prog)
		draw_arc(Vector2.ZERO, rr, 0.0, TAU, 48, Color(1.0, 0.88, 0.4, 1.0 - prog), 4.0)
		draw_arc(Vector2.ZERO, rr * 0.7, 0.0, TAU, 40, Color(1.0, 0.7, 0.2, (1.0 - prog) * 0.5), 2.0)
	if super_cd > 0.0:
		var left := 1.0 - super_cd / super_cd_max
		draw_arc(Vector2.ZERO, 22.0, -PI / 2.0, -PI / 2.0 + TAU * left, 24, Color(1.0, 0.85, 0.35, 0.5), 2.0)
