extends "res://scripts/mobs/mob_base.gd"

## Зомби-масса — босс 5-го уровня с механикой в стиле Undertale.
## Атаки идут фиксированными КОМБО, цикл повторяется — комбинации надо
## запоминать: спираль льда → кольцо с проёмом → три волны → прицельный крест.

const ZombieScene := preload("res://scenes/mobs/zombie.tscn")
const HellScene := preload("res://scenes/objects/familiar_shot.tscn")

@export var spawn_interval := 7.0
@export var spawn_count := 3
@export var zombie_cap := 24
@export_group("Комбо (андертаейл)")
@export var hell_enabled := true
@export var combo_pause := 2.2
@export var hell_damage := 7.0
@export var spiral_step_angle := 0.38
@export var spiral_speed := 150.0
@export var ring_count := 20
@export var ring_speed := 135.0
@export var wave_speed := 150.0
@export var gap_telegraph := 1.1
@export var cross_speed := 210.0

@export_group("Очередь (атака)")
@export var burst_interval := 3.5
@export var burst_count := 3
@export var burst_gap := 0.22
@export var burst_speed := 95.0
@export var burst_size := 1.6
@export var burst_deviation := 0.14

var spawn_cd := 7.0
var pattern_index := 0
var pattern_step := 0
var pattern_t := 0.0
var pausing := true
var step_cd := 0.0
var spiral_angle := 0.0
var gap_angle := 0.0
var gap_x := 0.0
var wave_num := 0
var wave_t := 0.0
var aim_pos := Vector2.ZERO
var cross_num := 0
var burst_cd := 2.0
var burst_queue := 0
var burst_shot_cd := 0.0
var burst_shot_i := 0
var burst_base_angle := 0.0


func _init() -> void:
	radius = 38.0
	max_hp = 600.0
	hp = 600.0
	speed = 34.0
	dmg = 22.0
	xp_value = 12
	is_boss = true
	display_name = "ЗОМБИ-МАССА"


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
	spawn_cd -= delta
	if spawn_cd <= 0.0:
		spawn_cd = spawn_interval
		if Game.physics_group("zombies").size() < zombie_cap:
			var main_node = get_parent()
			for k in spawn_count:
				var z = ZombieScene.instantiate()
				z.position = position + Vector2(cos(TAU * float(k) / 3.0 + randf() * TAU), sin(TAU * float(k) / 3.0 + randf() * TAU)) * (radius + 14.0)
				z.max_hp = maxf(10.0, z.max_hp * Game.weaken)
				z.hp = z.max_hp
				z.dmg = maxf(1.0, z.dmg * Game.weaken)
				z.speed = z.speed * 0.9 * (0.6 + 0.4 * Game.weaken)
				var z_spawned = Game.net_spawn_node(z)
				if is_instance_valid(z_spawned):
					z_spawned.mob_died.connect(Callable(main_node, "_on_mob_died"))
			Game.push_msg("Масса выплёвывает зомби!", Color("ff8080"))
			Sfx.play("spit")
	if burst_queue > 0:
		burst_shot_cd -= delta
		if burst_shot_cd <= 0.0:
			burst_shot_cd = burst_gap
			var offs := [-burst_deviation, burst_deviation, 0.0]
			_fire_burst(burst_base_angle + offs[burst_shot_i % 3])
			burst_shot_i += 1
			burst_queue -= 1
	else:
		burst_cd -= delta
		if burst_cd <= 0.0:
			burst_cd = burst_interval
			var bpl = _nearest_player()
			if bpl != null:
				burst_base_angle = (bpl.position - position).angle()
				burst_queue = burst_count
				burst_shot_i = 0
				burst_shot_cd = 0.0
	if hell_enabled:
		_combo_tick(delta)
	queue_redraw()


func _combo_tick(delta: float) -> void:
	if pausing:
		pattern_t -= delta
		if pattern_t <= 0.0:
			pausing = false
			pattern_t = 0.0
			pattern_step = 0
			step_cd = 0.0
			var names := ["СПИРАЛЬ ЛЬДА", "КОЛЬЦО С ПРОЁМОМ", "ТРИ ВОЛНЫ", "ПРИЦЕЛЬНЫЙ КРЕСТ"]
			Game.push_msg("МАССА: %s — запоминай!" % names[pattern_index % 4], Color("a0d0ff"))
			Sfx.play("boss")
		return
	pattern_t += delta
	match pattern_index % 4:
		0:
			_pat_spiral(delta)
		1:
			_pat_gap_ring()
		2:
			_pat_waves(delta)
		3:
			_pat_cross(delta)


func _end_pattern() -> void:
	pausing = true
	pattern_index += 1
	pattern_t = combo_pause


func _fire_orb(angle: float, spd: float) -> void:
	var s = HellScene.instantiate()
	s.mode = "frost"
	s.position = position + Vector2(cos(angle), sin(angle)) * (radius + 8.0)
	s.velocity = Vector2(cos(angle), sin(angle)) * spd
	s.damage = hell_damage
	s.slow_time = 2.5
	Game.net_spawn_node(s)


func _fire_burst(angle: float) -> void:
	var s = HellScene.instantiate()
	s.mode = "frost"
	s.position = position + Vector2(cos(angle), sin(angle)) * (radius + 10.0)
	s.velocity = Vector2(cos(angle), sin(angle)) * burst_speed
	s.damage = hell_damage
	s.slow_time = 2.5
	s.size = burst_size
	Game.net_spawn_node(s)
	Sfx.play("spit")


func _pat_spiral(delta: float) -> void:
	step_cd -= delta
	spiral_angle += spiral_step_angle
	if step_cd <= 0.0:
		step_cd = 0.09
		_fire_orb(spiral_angle, spiral_speed)
		_fire_orb(spiral_angle + PI, spiral_speed)
	if pattern_t >= 3.0:
		_end_pattern()


func _pat_gap_ring() -> void:
	if pattern_step == 0:
		gap_angle = randf_range(0.0, TAU)
		pattern_step = 1
	elif pattern_step == 1 and pattern_t >= gap_telegraph:
		pattern_step = 2
		for k in ring_count:
			var a := TAU * float(k) / float(maxi(1, ring_count))
			if absf(wrapf(a - gap_angle, -PI, PI)) < 0.55:
				continue
			_fire_orb(a, ring_speed)
		Sfx.play("spit")
	elif pattern_step == 2 and pattern_t >= gap_telegraph + 0.8:
		_end_pattern()


func _pat_waves(delta: float) -> void:
	wave_t += delta
	if pattern_step == 0:
		gap_x = randf_range(140.0, Game.world_w - 140.0)
		wave_num = 0
		wave_t = 0.0
		pattern_step = 1
	elif pattern_step == 1:
		if wave_t >= gap_telegraph:
			wave_t = 0.0
			for k in 14:
				var x := 40.0 + float(k) * (Game.world_w - 80.0) / 13.0
				if absf(x - gap_x) < 95.0:
					continue
				var s = HellScene.instantiate()
				s.mode = "frost"
				s.position = Vector2(x, -12.0)
				s.velocity = Vector2(0.0, wave_speed)
				s.damage = hell_damage
				Game.net_spawn_node(s)
			wave_num += 1
			Sfx.play("spit")
			if wave_num >= 3:
				pattern_step = 2
	elif pattern_step == 2 and wave_t >= 0.8:
		_end_pattern()


func _pat_cross(delta: float) -> void:
	wave_t += delta
	if pattern_step == 0:
		aim_pos = Game.player.position if Game.player != null else position
		cross_num = 0
		wave_t = 0.0
		pattern_step = 1
	elif pattern_step == 1:
		if wave_t >= 0.6:
			var base: float = (aim_pos - position).angle()
			for off in [-0.22, 0.0, 0.22]:
				_fire_orb(base + off, cross_speed)
			cross_num += 1
			Sfx.play("spit")
			if cross_num >= 3:
				pattern_step = 2
				wave_t = 0.0
			else:
				aim_pos = Game.player.position if Game.player != null else position
				wave_t = 0.0
	elif pattern_step == 2 and wave_t >= 0.7:
		_end_pattern()


func _draw() -> void:
	super._draw()
	var wob_l := sin(Time.get_ticks_msec() / 1000.0 * 4.0) * 2.0
	if not has_meta("has_custom_img"):
		draw_circle(Vector2(0.0, 4.0), 36.0, Color("3a4a1e"))
		draw_circle(Vector2(-14.0, -6.0 + wob_l), 16.0, Color("4a5c26"))
		draw_circle(Vector2(13.0, -2.0 - wob_l), 18.0, Color("44541f"))
		draw_circle(Vector2(0.0, 10.0), 15.0, Color("50602c"))
		for e in [Vector2(-20.0, -12.0 + wob), Vector2(16.0, -8.0 - wob), Vector2(2.0, -20.0)]:
			draw_circle(e, 3.0, Color("ffd040"))
			draw_circle(e, 1.4, Color("201808"))
		draw_circle(Vector2(0.0, 8.0), 6.0, Color("1a1208"))
	if Game.state != Game.State.PLAY or pausing or not hell_enabled:
		return
	var t := Time.get_ticks_msec() / 1000.0
	var pulse := 0.4 + 0.25 * absf(sin(t * 8.0))
	match pattern_index % 4:
		1:
			if pattern_step == 1:
				draw_arc(Vector2.ZERO, radius + 70.0, gap_angle - 0.55, gap_angle + 0.55, 20, Color(0.5, 0.85, 1.0, pulse), 7.0)
				draw_arc(Vector2.ZERO, radius + 110.0, gap_angle - 0.55, gap_angle + 0.55, 20, Color(0.5, 0.85, 1.0, pulse * 0.6), 3.0)
		2:
			if pattern_step == 1:
				draw_rect(Rect2(gap_x - 95.0, 0.0, 190.0, Game.world_h), Color(0.5, 0.85, 1.0, 0.16))
				draw_rect(Rect2(gap_x - 95.0, 0.0, 190.0, Game.world_h), Color(0.5, 0.85, 1.0, 0.5), false, 2.0)
		3:
			if pattern_step == 1:
				draw_line(Vector2.ZERO, aim_pos - position, Color(1.0, 0.3, 0.2, 0.65), 3.0)
				draw_circle(aim_pos - position, 13.0, Color(1.0, 0.3, 0.2, 0.4))
