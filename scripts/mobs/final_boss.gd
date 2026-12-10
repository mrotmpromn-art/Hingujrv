extends Node2D

## Колосс пустоши — финальный босс 10-го уровня. Голова торчит из-за верхнего края
## экрана (урон проходит только по голове), руки по бокам бьют по земле в случайных
## местах (область одной руки — 35% ширины экрана) с красным телеграфом.
## Атаки изо рта идут фиксированными КОМБО в стиле Undertale — цикл из 4 паттернов,
## комбинации надо запоминать: ОГНЕННЫЙ ДОЖДЬ → СПИРАЛЬ ПАСТИ → ВЕЕР И КОЛЬЦО → СЖАТИЕ.

signal mob_died(mob)

const MouthScene := preload("res://scenes/objects/mouth_shot.tscn")
const HellScene := preload("res://scenes/objects/familiar_shot.tscn")

const HEAD_R := 55.0

@export_group("Руки")
@export var arm_interval := 6.0
@export var arm_telegraph := 1.3
@export var arm_zone_pct := 0.35
@export var arm_damage := 28.0
@export_group("Пасть")
@export var mouth_interval := 4.5
@export var mouth_speed := 110.0
@export_group("Комбо (андертаейл)")
@export var hell_enabled := true
@export var combo_pause := 2.2
@export var hell_damage := 7.0
@export var rain_columns := 4
@export var rain_speed := 170.0
@export var spiral_step_angle := 0.32
@export var spiral_speed := 150.0
@export var fan_count := 5
@export var fan_speed := 165.0
@export var ring_count := 22
@export var ring_speed := 140.0
@export var gap_telegraph := 1.2
@export var squeeze_speed := 120.0

var pattern_index := 0
var pattern_step := 0
var pattern_t := 0.0
var pausing := true
var step_cd := 0.0
var spiral_angle := 0.0
var gap_angle := 0.0
var col_xs: Array = []
var wave_num := 0
var wave_t := 0.0
var aim_pos := Vector2.ZERO
var fan_num := 0

var hp := 1500.0
var max_hp := 1500.0
var radius := HEAD_R
var xp_value := 30
var is_boss := true
var is_final := true
var display_name := "КОЛОСС ПУСТОШИ"

var arm_cd_l := 4.0
var arm_cd_r := 6.0
var mouth_cd := 3.0


func zone_w() -> float:
	return Game.world_w * clampf(arm_zone_pct, 0.05, 1.0)
var telegraph_l := -1.0
var telegraph_r := -1.0
var zone_l := 0.0
var zone_r := 0.0
var hit_t := 0.0


func _ready() -> void:
	add_to_group("zombies")
	# Колосс рисуется выше лужи/зоны на земле (у них z_index = 0).
	z_index = 1


func _mouth_origin() -> Vector2:
	return Vector2(Game.world_w / 2.0, 10.0)


func _physics_process(delta: float) -> void:
	if Game.net_active and not is_multiplayer_authority():
		if hp <= 0.0:
			queue_free()
			return
		queue_redraw()
		return
	if Game.state != Game.State.PLAY or hp <= 0.0:
		queue_redraw()
		return
	hit_t = maxf(0.0, hit_t - delta)
	var player = _nearest_player()
	_arm_tick(delta, true)
	_arm_tick(delta, false)
	mouth_cd -= delta
	if mouth_cd <= 0.0:
		mouth_cd = mouth_interval
		if player != null:
			var m = MouthScene.instantiate()
			m.position = _mouth_origin()
			m.velocity = (player.position - m.position).normalized() * mouth_speed
			Game.net_spawn_node(m)
			Sfx.play("spit")
	if hell_enabled:
		_combo_tick(delta, player)
	queue_redraw()


func _combo_tick(delta: float, player) -> void:
	if pausing:
		pattern_t -= delta
		if pattern_t <= 0.0:
			pausing = false
			pattern_t = 0.0
			pattern_step = 0
			step_cd = 0.0
			var names := ["ОГНЕННЫЙ ДОЖДЬ", "СПИРАЛЬ ПАСТИ", "ВЕЕР И КОЛЬЦО", "СЖАТИЕ"]
			Game.push_msg("КОЛОСС: %s — запоминай!" % names[pattern_index % 4], Color("ffb060"))
			Sfx.play("boss")
		return
	pattern_t += delta
	match pattern_index % 4:
		0:
			_pat_rain(delta)
		1:
			_pat_mouth_spiral(delta)
		2:
			_pat_fan_ring(delta, player)
		3:
			_pat_squeeze(delta)


func _end_combo() -> void:
	pausing = true
	pattern_index += 1
	pattern_t = combo_pause


func _fire_mouth(a: float, spd: float) -> void:
	var s = HellScene.instantiate()
	s.mode = "fire"
	s.position = _mouth_origin() + Vector2(cos(a), sin(a)) * 40.0
	s.velocity = Vector2(cos(a), sin(a)) * spd
	s.damage = hell_damage
	Game.net_spawn_node(s)


func _pat_rain(delta: float) -> void:
	wave_t += delta
	if pattern_step == 0:
		col_xs = []
		for j in rain_columns:
			var base_x: float = (float(j) + 0.5) * Game.world_w / float(maxi(1, rain_columns))
			col_xs.append(clampf(base_x + randf_range(-60.0, 60.0), 40.0, Game.world_w - 40.0))
		wave_num = 0
		wave_t = 0.0
		pattern_step = 1
	elif pattern_step == 1:
		if wave_t >= gap_telegraph:
			wave_t = 0.0
			for cx in col_xs:
				for j in 5:
					var s = HellScene.instantiate()
					s.mode = "fire"
					s.position = Vector2(cx, -12.0 - float(j) * 26.0)
					s.velocity = Vector2(0.0, rain_speed)
					s.damage = hell_damage
					Game.net_spawn_node(s)
			wave_num += 1
			Sfx.play("spit")
			if wave_num >= 2:
				pattern_step = 2
	elif pattern_step == 2 and wave_t >= 0.8:
		_end_combo()


func _pat_mouth_spiral(delta: float) -> void:
	step_cd -= delta
	spiral_angle += spiral_step_angle
	if step_cd <= 0.0:
		step_cd = 0.1
		for arm in 3:
			_fire_mouth(spiral_angle + TAU * float(arm) / 3.0, spiral_speed)
	if pattern_t >= 3.2:
		_end_combo()


func _pat_fan_ring(delta: float, player) -> void:
	wave_t += delta
	if pattern_step == 0:
		aim_pos = player.position if player != null else _mouth_origin() + Vector2(0.0, 200.0)
		fan_num = 0
		wave_t = 0.0
		pattern_step = 1
	elif pattern_step == 1:
		if wave_t >= 0.6:
			var base: float = (aim_pos - _mouth_origin()).angle()
			for k in fan_count:
				_fire_mouth(base + (float(k) - float(fan_count - 1) / 2.0) * 0.2, fan_speed)
			fan_num += 1
			Sfx.play("spit")
			wave_t = 0.0
			if fan_num >= 2:
				pattern_step = 2
				gap_angle = randf_range(0.0, TAU)
			elif player != null:
				aim_pos = player.position
	elif pattern_step == 2:
		wave_t += delta
		if wave_t >= gap_telegraph:
			wave_t = 0.0
			for k in ring_count:
				var a := TAU * float(k) / float(maxi(1, ring_count))
				if absf(wrapf(a - gap_angle, -PI, PI)) < 0.45:
					continue
				_fire_mouth(a, ring_speed)
			Sfx.play("spit")
			pattern_step = 3
	elif pattern_step == 3 and wave_t >= 0.8:
		_end_combo()


func _pat_squeeze(delta: float) -> void:
	wave_t += delta
	if pattern_step == 0:
		gap_angle = randf_range(0.0, TAU)
		wave_t = 0.0
		pattern_step = 1
	elif pattern_step == 1:
		if wave_t >= gap_telegraph:
			wave_t = 0.0
			var center := Vector2(Game.world_w / 2.0, Game.world_h / 2.0)
			for k in 26:
				var a := TAU * float(k) / 26.0
				if absf(wrapf(a - gap_angle, -PI, PI)) < 0.45:
					continue
				var s = HellScene.instantiate()
				s.mode = "fire"
				s.position = center + Vector2(cos(a), sin(a)) * 640.0
				s.velocity = -Vector2(cos(a), sin(a)) * squeeze_speed
				s.damage = hell_damage
				Game.net_spawn_node(s)
			Sfx.play("spit")
			pattern_step = 2
	elif pattern_step == 2 and wave_t >= 1.5:
		_end_combo()


func _arm_tick(delta: float, left: bool) -> void:
	var cd := arm_cd_l if left else arm_cd_r
	var tel := telegraph_l if left else telegraph_r
	if tel >= 0.0:
		tel -= delta
		if tel <= 0.0:
			tel = -1.0
			cd = arm_interval
			var zone := zone_l if left else zone_r
			var player = _nearest_player()
			if player != null and player.position.x > zone and player.position.x < zone + zone_w():
				player.take_damage(arm_damage, "удар руки Колосса")
			var main_node = get_parent()
			if main_node != null and "shake" in main_node:
				main_node.shake = 14.0
			Game.request_blood(Vector2(zone + zone_w() / 2.0, Game.world_h - 40.0), Color("8a6a40"), 18)
			Sfx.play("boom")
	else:
		cd -= delta
		if cd <= 0.0:
			cd = arm_interval
			tel = arm_telegraph
			var zone := randf_range(zone_w() / 2.0, Game.world_w - zone_w() / 2.0)
			if left:
				zone_l = zone
			else:
				zone_r = zone
	if left:
		arm_cd_l = cd
		telegraph_l = tel
	else:
		arm_cd_r = cd
		telegraph_r = tel


func _nearest_player():
	var best = null
	var bd := 1000000000.0
	for p in Game.physics_group("player"):
		var d = position.distance_to(p.position)
		if d < bd:
			bd = d
			best = p
	return best


func take_damage(amount: float) -> void:
	if hp <= 0.0:
		return
	hp -= amount
	hit_t = 0.12
	if hp <= 0.0:
		_die()


func _die() -> void:
	Game.on_mob_killed(xp_value)
	Sfx.play("boom")
	Game.request_blood(position, Color("5a7a2a"), 40)
	mob_died.emit(self)
	queue_free()


func _draw() -> void:
	if not has_meta("has_custom_img"):
		_draw_arm(true)
		_draw_arm(false)
		var head_col := Color("5a7a3a") if hit_t <= 0.0 else Color("c0e0a0")
		draw_circle(Vector2.ZERO, HEAD_R + 6.0, Color("42591f"))
		draw_circle(Vector2.ZERO, HEAD_R, head_col)
		draw_circle(Vector2(-18.0, 10.0), 7.0, Color("ff5040"))
		draw_circle(Vector2(18.0, 10.0), 7.0, Color("ff5040"))
		draw_circle(Vector2(-18.0, 10.0), 3.0, Color("201008"))
		draw_circle(Vector2(18.0, 10.0), 3.0, Color("201008"))
		draw_rect(Rect2(-20.0, 30.0, 40.0, 14.0), Color("201408"))
		for k in 4:
			draw_polygon(PackedVector2Array([Vector2(-18.0 + k * 10.0, 30.0), Vector2(-14.0 + k * 10.0, 30.0), Vector2(-16.0 + k * 10.0, 40.0), Vector2(-20.0 + k * 10.0, 40.0)]), PackedColorArray([Color("d8d0b0"), Color("d8d0b0"), Color("d8d0b0"), Color("d8d0b0")]))
	if Game.state != Game.State.PLAY or pausing or not hell_enabled:
		return
	var t := Time.get_ticks_msec() / 1000.0
	var pulse := 0.4 + 0.25 * absf(sin(t * 8.0))
	var mouth_local := Vector2(0.0, 30.0)
	match pattern_index % 4:
		0:
			if pattern_step == 1:
				for cx in col_xs:
					var lx: float = float(cx) - position.x
					draw_rect(Rect2(lx - 34.0, -position.y, 68.0, float(Game.world_h)), Color(1.0, 0.55, 0.15, 0.14))
					draw_rect(Rect2(lx - 34.0, -position.y, 68.0, float(Game.world_h)), Color(1.0, 0.55, 0.15, 0.55), false, 2.0)
		2:
			if pattern_step == 1:
				draw_line(mouth_local, aim_pos - position, Color(1.0, 0.3, 0.2, 0.65), 3.0)
				draw_circle(aim_pos - position, 13.0, Color(1.0, 0.3, 0.2, 0.4))
			elif pattern_step == 2:
				var mo := _mouth_origin() - position
				draw_arc(mo, 90.0, gap_angle - 0.45, gap_angle + 0.45, 20, Color(0.5, 0.85, 1.0, pulse), 7.0)
				draw_arc(mo, 130.0, gap_angle - 0.45, gap_angle + 0.45, 20, Color(0.5, 0.85, 1.0, pulse * 0.6), 3.0)
		3:
			if pattern_step == 1:
				var c := Vector2(Game.world_w / 2.0, Game.world_h / 2.0) - position
				draw_arc(c, 180.0, gap_angle - 0.45, gap_angle + 0.45, 20, Color(0.5, 0.85, 1.0, pulse), 7.0)
				draw_arc(c, 220.0, gap_angle - 0.45, gap_angle + 0.45, 20, Color(0.5, 0.85, 1.0, pulse * 0.6), 3.0)


func _draw_arm(left: bool) -> void:
	var tel := telegraph_l if left else telegraph_r
	var zone := zone_l if left else zone_r
	var arm_x := -Game.world_w / 2.0 + 60.0 if left else Game.world_w / 2.0 - 60.0
	var reach_x := zone + zone_w() / 2.0 - position.x
	if tel >= 0.0:
		var pulse := 0.18 + 0.14 * absf(sin(Time.get_ticks_msec() / 1000.0 * 9.0))
		draw_rect(Rect2(zone - position.x, 0.0, zone_w(), Game.world_h), Color(0.9, 0.15, 0.1, pulse))
		draw_rect(Rect2(zone - position.x, 0.0, zone_w(), Game.world_h), Color(1.0, 0.3, 0.2, 0.7), false, 3.0)
	var lift := -140.0 if tel < 0.0 else -40.0 + (1.3 - tel) * 220.0
	var base := Vector2(arm_x, -position.y + 60.0)
	var hand := Vector2(reach_x if tel >= 0.0 else arm_x * 0.3, lift - position.y + 60.0)
	draw_line(base, hand, Color("42591f"), 26.0)
	draw_circle(hand, 20.0, Color("5a7a3a"))
	draw_circle(hand + Vector2(-6.0, -4.0), 6.0, Color("42591f"))
	draw_circle(hand + Vector2(7.0, -2.0), 6.0, Color("42591f"))
