extends "res://scripts/mobs/boss_base.gd"

## Босс 10 уровня — «Архитектор Апокалипсиса». Финальный босс (HP x5.5).
## Смена реальности: раз в 25 сек запускает Тьму / Кровавый дождь / Землетрясение на 6 сек;
## следующая погода — не раньше чем через 15 сек после окончания предыдущей.
## Лазерная сетка: 3 вращающихся луча циклами (5 сек вкл / 4 сек выкл);
## во время лучей мозги не призываются; лазеры и Землетрясение не работают одновременно.
## Фаза Ярости: ниже 30% HP — скорость x1.25, перезарядка способностей -20%.

const FamiliarScene := preload("res://scenes/mobs/familiar.tscn")

@export_group("Смена реальности")
@export var weather_interval := 25.0
@export var weather_time := 6.0
@export_group("Лазерная сетка")
@export var beam_dps := 15.0
@export var beam_len := 620.0
@export var beam_spin := 0.6
@export var beam_count := 3
@export var laser_on_time := 5.0
@export var laser_off_time := 4.0
@export var brain_interval := 6.0
@export var brain_count := 3
@export_group("Фаза Ярости")
@export var rage_threshold := 0.3
@export var rage_speed_mult := 1.25
@export var rage_rate_mult := 1.25

var weather_cd := 8.0
var beam_angle := 0.0
var laser_on := true
var laser_t := 5.0
var brain_cd := 4.0
var raged := false
var fx_ember_t := 0.0


func _init() -> void:
	radius = 46.0
	max_hp = 9900.0
	hp = 9900.0
	speed = 26.0
	dmg = 28.0
	xp_value = 40
	is_boss = true
	is_final = true
	display_name = "АРХИТЕКТОР АПОКАЛИПСИСА"



func _physics_process(delta: float) -> void:
	if Game.net_active and not is_multiplayer_authority():
		wob += 9.0 * delta
		if hp <= 0.0:
			queue_free()
			return
		_animate()
		queue_redraw()
		return
	super._physics_process(delta)
	if Game.state != Game.State.PLAY or hp <= 0.0 or dormant:
		return
	var rm := rate_mult
	beam_angle += beam_spin * delta
	weather_cd -= delta * rm * Game.dbg_boss_cd
	laser_t -= delta
	if laser_t <= 0.0:
		if laser_on:
			laser_on = false
			laser_t = laser_off_time
			vuln_pause(2.5)
		else:
			laser_on = true
			laser_t = laser_on_time
	brain_cd -= delta * rm * Game.dbg_boss_cd
	if not raged and hp <= max_hp * rage_threshold:
		raged = true
		rate_mult = rage_rate_mult
		speed *= rage_speed_mult
		Game.push_msg("АРХИТЕКТОР СБРАСЫВАЕТ БРОНЮ — ФАЗА ЯРОСТИ!", Color("ff5040"))
		Sfx.play("boss10_weather")
		fx_ember_t = 0.0
	if raged:
		fx_ember_t -= delta
		if fx_ember_t <= 0.0:
			fx_ember_t = 0.12
			Game.fx_flame(position + Vector2(randf_range(-radius * 0.7, radius * 0.7), randf_range(-radius * 0.5, radius * 0.2)), 1)
	if weather_cd <= 0.0:
		weather_cd = weather_interval
		var kinds := ["fog", "rain"]
		var pick: String = kinds[randi_range(0, kinds.size() - 1)]
		var names := {"fog": "ТЬМА", "rain": "КРОВАВЫЙ ДОЖДЬ"}
		Game.anomaly_type = pick
		Game.anomaly_name = names[pick]
		Game.anomaly_t = weather_time
		Game.anomaly_bad = true
		Game.anomaly_speed_mult = 1.0
		Game.anomaly_heal = 0.0
		Game.anomaly_pspeed_mult = 1.0
		Game.anomaly_reload_mult = 1.0
		Game.anomaly_heal_p = 0.0
		Game.push_msg("АРХИТЕКТОР МЕНЯЕТ РЕАЛЬНОСТЬ: %s!" % names[pick], Color("ff5040"))
		Sfx.play("boss10_weather")
		vuln_pause(2.25)
	if not laser_on:
		brain_cd -= delta * rm * Game.dbg_boss_cd
		if brain_cd <= 0.0:
			brain_cd = brain_interval
			for k in brain_count:
				var side := randi_range(0, 3)
				var pt := Vector2(randf_range(60.0, Game.world_w - 60.0), randf_range(60.0, Game.world_h - 60.0))
				if side == 0:
					pt = Vector2(randf_range(0.0, Game.world_w), 30.0)
				elif side == 1:
					pt = Vector2(randf_range(0.0, Game.world_w), Game.world_h - 30.0)
				elif side == 2:
					pt = Vector2(30.0, randf_range(0.0, Game.world_h))
				else:
					pt = Vector2(Game.world_w - 30.0, randf_range(0.0, Game.world_h))
				var f = FamiliarScene.instantiate()
				f.position = pt
				f.max_hp = maxf(20.0, f.max_hp * (1.0 + (Game.life - 1) * 0.15) * Game.weaken)
				f.hp = f.max_hp
				f.speed = 150.0 * (0.6 + 0.4 * Game.weaken)
				var f_spawned = Game.net_spawn_node(f)
				if is_instance_valid(f_spawned) and get_parent().has_method("_on_mob_died"):
					f_spawned.mob_died.connect(Callable(get_parent(), "_on_mob_died"))
			Game.push_msg("Волна летающих мозгов!", Color("ff90c0"))
			Sfx.play("boss10_brains")
	if laser_on:
		for p in Game.physics_group("player"):
			if p.hp <= 0.0:
				continue
			for k in beam_count:
				var dirv := Vector2(cos(beam_angle + TAU * float(k) / float(beam_count)), sin(beam_angle + TAU * float(k) / float(beam_count)))
				var off: Vector2 = p.position - position
				var along: float = clampf(off.dot(dirv), 0.0, beam_len)
				var closest := position + dirv * along
				if p.position.distance_to(closest) < 12.0 + float(p.radius) * 0.5:
					p.drain_hp(beam_dps * delta)
					Game.request_blood(p.position, Color("ff5040"), 1)
					if p.hp <= 0.0:
						p._die("лазерная сетка Архитектора")
	queue_redraw()


func _draw() -> void:
	super._draw()
	var t := Time.get_ticks_msec() / 1000.0
	var pulse := 0.5 + 0.3 * absf(sin(t * 6.0))
	if raged:
		draw_circle(Vector2.ZERO, radius + 14.0 + 4.0 * sin(t * 9.0), Color(1.0, 0.25, 0.15, 0.18))
		draw_arc(Vector2.ZERO, radius + 22.0 + 5.0 * sin(t * 7.0), 0.0, TAU, 40, Color(1.0, 0.35, 0.2, 0.45), 3.0)
	if not has_meta("has_custom_img"):
		draw_circle(Vector2(0.0, 10.0), 42.0, Color("16121e"))
		draw_circle(Vector2(0.0, -4.0), 36.0, Color("221a30"))
		for k in 6:
			var a := TAU * float(k) / 6.0 + t * 0.5
			draw_line(Vector2(cos(a), sin(a)) * 30.0, Vector2(cos(a), sin(a)) * 44.0, Color(0.44, 0.78, 1.0, 0.6), 2.5)
		draw_circle(Vector2.ZERO, 14.0 + 2.0 * sin(t * 5.0), Color(0.45, 0.75, 1.0, 0.7 * pulse))
		draw_circle(Vector2.ZERO, 6.0, Color(0.9, 0.97, 1.0, 0.8))
	if laser_on:
		for k in beam_count:
			var dirv := Vector2(cos(beam_angle + TAU * float(k) / float(beam_count)), sin(beam_angle + TAU * float(k) / float(beam_count)))
			var width := 7.0 + 2.0 * sin(t * 24.0)
			draw_line(Vector2.ZERO, dirv * beam_len, Color(1.0, 0.2, 0.15, 0.30), width * 2.2)
			draw_line(Vector2.ZERO, dirv * beam_len, Color(1.0, 0.55, 0.4, 0.75), width)
			draw_line(Vector2.ZERO, dirv * beam_len, Color(1.0, 0.95, 0.85, 0.9), width * 0.35)
