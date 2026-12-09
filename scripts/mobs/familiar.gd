extends "res://scripts/mobs/mob_base.gd"

## Помощник босса — парящий череп-фамильяр. Кружит вокруг игрока и кидает
## элементальные снаряды: огненный шар поджигает, ледяной замедляет.
## Раз в 9 секунд пульс ярости лечит зомби рядом с ним.

const ShotScene := preload("res://scenes/objects/familiar_shot.tscn")

@export_group("Фамильяр")
@export var orbit_distance := 170.0
@export var orbit_speed := 2.2
@export var cast_interval := 3.2
@export var cast_range := 520.0
@export var fire_damage := 7.0
@export var fire_burn_time := 3.0
@export var fire_burn_dps := 5.0
@export var frost_damage := 5.0
@export var frost_slow_time := 2.5
@export var frost_slow_mult := 0.55
@export var shot_speed := 185.0
@export var haste_interval := 9.0
@export var haste_heal_pct := 0.12
@export var haste_radius := 260.0

var cast_cd := 2.0
var haste_cd := 6.0
var cast_index := 0
var cast_flash := 0.0
var pulse_t := 0.0
var angle_t := 0.0


func _init() -> void:
	radius = 12.0
	max_hp = 120.0
	hp = 120.0
	speed = 130.0
	dmg = 0.0
	xp_value = 3
	display_name = "МОЗГ-ФАМИЛЬЯР"


func _ready() -> void:
	super._ready()
	Game.apply_custom_sprite(self, "мозг", 30.0, Vector2(0.0, -2.0))


func _physics_process(delta: float) -> void:
	if Game.net_active and not is_multiplayer_authority():
		wob += 9.0 * delta
		if hp <= 0.0:
			queue_free()
			return
		_animate()
		queue_redraw()
		return
	wob += 9.0 * delta
	hit_t = maxf(0.0, hit_t - delta)
	cast_flash = maxf(0.0, cast_flash - delta)
	pulse_t = maxf(0.0, pulse_t - delta)
	if Game.state != Game.State.PLAY or dormant or hp <= 0.0:
		queue_redraw()
		return
	var player = _nearest_player()
	if player != null:
		angle_t += orbit_speed * delta
		var want: Vector2 = player.position + Vector2(cos(angle_t), sin(angle_t) * 0.6) * orbit_distance
		position += (want - position) * minf(1.0, speed * delta / 40.0)
		position = position.clamp(Vector2(-40.0, -40.0), Vector2(Game.world_w + 40.0, Game.world_h + 40.0))
		cast_cd -= delta
		if cast_cd <= 0.0 and position.distance_to(player.position) < cast_range:
			cast_cd = cast_interval
			cast_flash = 0.35
			_cast(player)
	haste_cd -= delta
	if haste_cd <= 0.0:
		haste_cd = haste_interval
		_haste_pulse()
	queue_redraw()


func _cast(player) -> void:
	var ability := clampi(Game.life, 1, 10)
	if ability == 5:
		_haste_pulse()
		return
	if ability == 10:
		ability = [1, 2, 3, 4, 6, 7, 8, 9][randi_range(0, 7)]
	match ability:
		1:
			_spawn_shot(player, "fire", shot_speed, fire_damage)
		2:
			_spawn_shot(player, "frost", shot_speed, frost_damage)
		3:
			_spawn_fan(player, 6, "fire", 140.0, 5.0, 0.5)
		4:
			_spawn_shot(player, "poison", shot_speed * 0.9, 6.0)
		6:
			_spawn_shot(player, "fire", 320.0, 9.0)
		7:
			_spawn_shot(player, "fire", shot_speed, fire_damage, 0.3)
			_spawn_shot(player, "frost", shot_speed, frost_damage, -0.3)
		8:
			_spawn_fan(player, 8, "frost", 130.0, 5.0, 0.38)
		9:
			_spawn_shot(player, "fire", 110.0, 16.0)


func _spawn_shot(player, mode: String, spd: float, dmg: float, ang_off := 0.0) -> void:
	var a: float = (player.position - position).angle() + ang_off
	var s = ShotScene.instantiate()
	s.mode = mode
	s.position = position + Vector2(cos(a), sin(a)) * (radius + 6.0)
	s.velocity = Vector2(cos(a), sin(a)) * spd
	s.damage = dmg
	s.burn_time = fire_burn_time
	s.burn_dps = fire_burn_dps
	s.slow_time = frost_slow_time
	s.slow_mult = frost_slow_mult
	Game.net_spawn_node(s)
	Sfx.play("spit")


func _spawn_fan(player, count: int, mode: String, spd: float, dmg: float, spread: float) -> void:
	var base: float = (player.position - position).angle()
	for k in count:
		var a: float = base + (float(k) - float(count - 1) / 2.0) * spread
		var s = ShotScene.instantiate()
		s.mode = mode
		s.position = position + Vector2(cos(a), sin(a)) * (radius + 6.0)
		s.velocity = Vector2(cos(a), sin(a)) * spd
		s.damage = dmg
		s.burn_time = fire_burn_time
		s.burn_dps = fire_burn_dps
		s.slow_time = frost_slow_time
		s.slow_mult = frost_slow_mult
		Game.net_spawn_node(s)
	Sfx.play("spit")


func _haste_pulse() -> void:
	var healed := 0
	for z in Game.physics_group("zombies"):
		if z == self or z.hp <= 0.0:
			continue
		if position.distance_to(z.position) < haste_radius:
			z.hp = minf(z.max_hp, z.hp + z.max_hp * haste_heal_pct)
			healed += 1
	if healed > 0:
		pulse_t = 0.6
		Game.push_msg("Фамильяр взревел: зомби рядом восстановили силы!", Color("ffb060"))


func _draw() -> void:
	super._draw()
	if has_meta("has_custom_img"):
		return
	var t := Time.get_ticks_msec() / 1000.0
	var hover := sin(t * 5.0) * 2.0
	var body_col := Color("c8c0a8") if hit_t <= 0.0 else Color(2.0, 1.6, 1.6)
	if cast_flash > 0.0 and cast_index % 2 == 1:
		body_col = Color("a0d0ff")
	elif cast_flash > 0.0:
		body_col = Color("ffb060")
	draw_circle(Vector2(0.0, 10.0), 9.0, Color(0.0, 0.0, 0.0, 0.18))
	draw_circle(Vector2(0.0, hover), 11.0, body_col)
	draw_arc(Vector2(0.0, hover + 2.0), 9.0, 0.15, PI - 0.15, 20, body_col.darkened(0.25), 3.0)
	draw_arc(Vector2(-4.0, hover - 3.0), 5.0, 0.4, 2.6, 14, body_col.darkened(0.3), 1.6)
	draw_arc(Vector2(4.5, hover - 2.0), 4.5, 0.6, 2.9, 14, body_col.darkened(0.3), 1.6)
	draw_arc(Vector2(0.0, hover + 1.0), 6.5, PI + 0.5, TAU - 0.5, 16, body_col.darkened(0.3), 1.6)
	draw_line(Vector2(0.0, hover - 10.0), Vector2(0.0, hover + 9.0), Color("c05a72", 0.8), 1.2)
	draw_circle(Vector2(-4.0, hover - 2.0), 2.0, Color("ff5030") if cast_index % 2 == 0 else Color("40a0ff"))
	draw_circle(Vector2(4.0, hover - 2.0), 2.0, Color("ff5030") if cast_index % 2 == 0 else Color("40a0ff"))
	draw_line(Vector2(-3.0, hover + 11.0), Vector2(-4.0, hover + 16.0), Color("c05a72"), 2.0)
	draw_line(Vector2(3.0, hover + 11.0), Vector2(4.0, hover + 16.0), Color("c05a72"), 2.0)
	if cast_flash > 0.0:
		draw_arc(Vector2(0.0, hover), 14.0 + (0.35 - cast_flash) * 40.0, 0.0, TAU, 24, Color(1.0, 0.7, 0.3, cast_flash * 2.0), 2.0)
	if pulse_t > 0.0:
		var prog := 1.0 - pulse_t / 0.6
		draw_arc(Vector2.ZERO, haste_radius * prog, 0.0, TAU, 48, Color(1.0, 0.65, 0.25, (1.0 - prog) * 0.6), 3.0)
