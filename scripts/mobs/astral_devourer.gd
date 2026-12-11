extends "res://scripts/mobs/boss_base.gd"

## Босс 5 уровня — «Астральный Пожиратель». Атака по площади.
## Шахматный залп: 3 снаряда подряд с угловым отклонением, крупные и медленные.
## Гравитационная сингулярность: чёрная дыра в центре арены на 4 секунды.

const HoleScene := preload("res://scenes/objects/black_hole.tscn")

@export_group("Шахматный залп")
@export var burst_interval := 3.5
@export var burst_count := 3
@export var burst_gap := 0.22
@export var burst_speed := 95.0
@export var burst_size := 1.6
@export var burst_deviation := 0.14
@export var burst_damage := 8.0
@export_group("Гравитационная сингулярность")
@export var hole_interval := 12.0
@export var hole_duration := 4.0

var burst_cd := 2.0
var burst_queue := 0
var burst_shot_cd := 0.0
var burst_shot_i := 0
var burst_base_angle := 0.0
var hole_cd := 6.0


func _init() -> void:
	radius = 40.0
	max_hp = 3850.0
	hp = 3850.0
	speed = 34.0
	dmg = 22.0
	xp_value = 20
	is_boss = true
	display_name = "АСТРАЛЬНЫЙ ПОЖИРАТЕЛЬ"
	ranged = true
	preferred_range = 300.0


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
	if burst_queue > 0:
		burst_shot_cd -= delta
		if burst_shot_cd <= 0.0:
			burst_shot_cd = burst_gap
			var offs := [-burst_deviation, burst_deviation, 0.0]
			_fire_burst(burst_base_angle + offs[burst_shot_i % 3])
			burst_shot_i += 1
			burst_queue -= 1
	else:
		burst_cd -= delta * rate_mult * Game.dbg_boss_cd
		if burst_cd <= 0.0:
			burst_cd = burst_interval
			var bpl = _nearest_player()
			if bpl != null:
				burst_base_angle = (bpl.position - position).angle()
				burst_queue = burst_count
				burst_shot_i = 0
				burst_shot_cd = 0.0
	hole_cd -= delta * rate_mult * Game.dbg_boss_cd
	if hole_cd <= 0.0:
		hole_cd = hole_interval
		var h = HoleScene.instantiate()
		h.position = Vector2(Game.world_w / 2.0, Game.world_h / 2.0)
		h.duration = hole_duration
		Game.net_spawn_node(h)
		Game.push_msg("ГРАВИТАЦИОННАЯ СИНГУЛЯРНОСТЬ! Держись от центра!", Color("c090ff"))
		Sfx.play("boss5_hole")
		vuln_pause(2.5)
	queue_redraw()


func _fire_burst(angle: float) -> void:
	orb(angle, burst_speed, burst_damage, "frost", burst_size)
	Sfx.play("boss5_burst")


func _draw() -> void:
	super._draw()
	if has_meta("has_custom_img"):
		return
	var t := Time.get_ticks_msec() / 1000.0
	var wob_l := sin(t * 3.0) * 2.0
	draw_circle(Vector2(0.0, 6.0), 36.0, Color("1a1030"))
	draw_circle(Vector2(-13.0, -6.0 + wob_l), 15.0, Color("241845"))
	draw_circle(Vector2(13.0, -4.0 - wob_l), 17.0, Color("2a1c50"))
	draw_circle(Vector2.ZERO, 12.0 + 2.0 * sin(t * 5.0), Color(0.55, 0.35, 0.95, 0.8))
	draw_circle(Vector2.ZERO, 6.0, Color(0.1, 0.0, 0.2))
	for e in [Vector2(-18.0, -14.0 + wob), Vector2(18.0, -12.0 - wob)]:
		draw_circle(e, 4.0, Color("d0a0ff"))
		draw_circle(e, 1.8, Color("201040"))
	for k in 6:
		var a := TAU * float(k) / 6.0 + t * 0.8
		draw_line(Vector2(cos(a), sin(a)) * radius, Vector2(cos(a), sin(a)) * (radius + 10.0), Color(0.6, 0.4, 1.0, 0.5), 2.0)
