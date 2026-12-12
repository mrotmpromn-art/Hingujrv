extends "res://scripts/mobs/boss_base.gd"

## Босс 8 уровня — «Кибер-Разрушитель». Тяжёлое вооружение.
## Ракетный залп: 6 самонаводящихся ракет с красными маркерами за 1.5 сек.
## Орбитальный лазер: прицел 2 сек, потом луч преследует игрока 4 секунды.

@export_group("Ракетный залп")
@export var missile_interval := 8.0
@export var missile_count := 6
@export var missile_gap := 0.25
@export var missile_warn := 1.5
@export var missile_radius := 70.0
@export var missile_damage := 18.0
@export_group("Орбитальный лазер")
@export var laser_interval := 14.0
@export var laser_aim_time := 2.0
@export var laser_fire_time := 4.0
@export var laser_dps := 20.0
@export var laser_turn := 1.2

var missile_cd := 3.0
var missile_queue := 0
var missile_shot_cd := 0.0
var laser_cd := 6.0
var laser_state := 0
var laser_t := 0.0
var laser_angle := 0.0


func _init() -> void:
	radius = 34.0
	max_hp = 4900.0
	hp = 4900.0
	speed = 30.0
	dmg = 24.0
	xp_value = 26
	is_boss = true
	display_name = "КИБЕР-РАЗРУШИТЕЛЬ"
	ranged = true
	preferred_range = 320.0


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
	missile_cd -= delta * rate_mult * Game.dbg_boss_cd
	laser_cd -= delta * rate_mult * Game.dbg_boss_cd
	var pl = _nearest_player()
	if missile_queue > 0:
		missile_shot_cd -= delta
		if missile_shot_cd <= 0.0:
			missile_shot_cd = missile_gap
			missile_queue -= 1
			var target: Vector2 = pl.position + Vector2(randf_range(-40.0, 40.0), randf_range(-40.0, 40.0)) if pl != null else position
			spawn_marker(target, missile_warn, missile_radius, missile_damage, 0.5, "ракетный удар кибер-разрушителя")
			if missile_queue <= 0:
				vuln_pause(2.25)
	elif missile_cd <= 0.0:
		missile_cd = missile_interval
		missile_queue = missile_count
		missile_shot_cd = 0.0
		Game.push_msg("РАКЕТНЫЙ ЗАЛП! Беги с маркеров!", Color("ff8060"))
		Sfx.play("boss8_missiles")
	if laser_state == 0 and laser_cd <= 0.0 and pl != null:
		laser_state = 1
		laser_t = 0.0
		laser_angle = (pl.position - position).angle()
		Game.push_msg("ОРБИТАЛЬНЫЙ ЛАЗЕР НАВОДИТСЯ!", Color("ff6050"))
		Sfx.play("boss8_laser")
	elif laser_state == 1:
		laser_t += delta
		if pl != null:
			laser_angle = (pl.position - position).angle()
		if laser_t >= laser_aim_time:
			laser_state = 2
			laser_t = 0.0
			Sfx.play("boss8_laser")
	elif laser_state == 2:
		laser_t += delta
		if pl != null:
			var want: float = (pl.position - position).angle()
			laser_angle += clampf(wrapf(want - laser_angle, -PI, PI), -laser_turn * delta * rate_mult, laser_turn * delta * rate_mult)
		var dirv := Vector2(cos(laser_angle), sin(laser_angle))
		for p in Game.physics_group("player"):
			if p.hp <= 0.0:
				continue
			var off: Vector2 = p.position - position
			var along: float = clampf(off.dot(dirv), 0.0, 2000.0)
			var closest := position + dirv * along
			if p.position.distance_to(closest) < 14.0 + float(p.radius) * 0.5:
				p.drain_hp(laser_dps * delta)
				Game.request_blood(p.position, Color("ff5040"), 1)
				if p.hp <= 0.0:
					p._die("орбитальный лазер")
		if laser_t >= laser_fire_time:
			laser_state = 0
			laser_cd = laser_interval
			vuln_pause(2.5)
	queue_redraw()


func _draw() -> void:
	super._draw()
	var t := Time.get_ticks_msec() / 1000.0
	if not has_meta("has_custom_img"):
		draw_circle(Vector2(0.0, 6.0), 30.0, Color("20242a"))
		draw_circle(Vector2(0.0, -2.0), 25.0, Color("3a4250"))
		draw_rect(Rect2(-18.0, -10.0, 36.0, 10.0), Color("505a6a"))
		draw_circle(Vector2(-8.0, -5.0), 3.0, Color("ff5040", 0.5 + 0.5 * sin(t * 8.0)))
		draw_circle(Vector2(0.0, -5.0), 3.0, Color("ff5040", 0.5 + 0.5 * sin(t * 8.0 + 1.0)))
		draw_circle(Vector2(8.0, -5.0), 3.0, Color("ff5040", 0.5 + 0.5 * sin(t * 8.0 + 2.0)))
		for k in 3:
			draw_line(Vector2(-14.0 + k * 14.0, 8.0), Vector2(-14.0 + k * 14.0, 18.0), Color("606878"), 4.0)
	if laser_state == 1:
		var dirv := Vector2(cos(laser_angle), sin(laser_angle))
		draw_line(Vector2.ZERO, dirv * 2000.0, Color(1.0, 0.2, 0.15, 0.3 + 0.2 * sin(t * 14.0)), 2.0)
		draw_circle(dirv * 2000.0, 8.0, Color(1.0, 0.3, 0.2, 0.5))
	elif laser_state == 2:
		var dirv := Vector2(cos(laser_angle), sin(laser_angle))
		var width := 10.0 + 3.0 * sin(t * 30.0)
		draw_line(Vector2.ZERO, dirv * 2000.0, Color(1.0, 0.25, 0.15, 0.5), width * 2.4)
		draw_line(Vector2.ZERO, dirv * 2000.0, Color(1.0, 0.6, 0.4, 0.95), width)
		draw_line(Vector2.ZERO, dirv * 2000.0, Color(1.0, 0.95, 0.85, 0.95), width * 0.4)
