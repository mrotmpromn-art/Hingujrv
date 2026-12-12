extends "res://scripts/mobs/boss_base.gd"

## Босс 1 уровня — «Мясник». Танк-берсерк.
## Сейсмический рывок: красная полоса 1.2 сек, потом рывок с огненным следом.
## На 50% HP — рёв и кольцо из 8 быстрых зомби.

const RunnerScene := preload("res://scenes/mobs/runner.tscn")

@export_group("Сейсмический рывок")
@export var dash_interval := 7.0
@export var dash_warn := 1.2
@export var dash_speed := 720.0
@export var dash_time := 0.38
@export var trail_dps := 7.0
@export_group("Призыв стаи")
@export var pack_count := 8

var dash_cd := 4.0
var dash_phase := 0
var phase_t := 0.0
var dash_dir := Vector2.RIGHT
var trail_t := 0.0
var enraged := false


func _init() -> void:
	radius = 34.0
	max_hp = 2450.0
	hp = 2450.0
	speed = 48.0
	dmg = 26.0
	xp_value = 15
	is_boss = true
	display_name = "МЯСНИК"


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
	dash_cd -= delta * rate_mult * Game.dbg_boss_cd
	if dash_phase == 0 and dash_cd <= 0.0:
		var pl = _nearest_player()
		if pl != null:
			dash_dir = (pl.position - position).normalized()
			dash_phase = 1
			phase_t = 0.0
			Game.push_msg("МЯСНИК: СЕЙСМИЧЕСКИЙ РЫВОК!", Color("ff8060"))
			Sfx.play("boss1_charge")
	elif dash_phase == 1:
		phase_t += delta
		if phase_t >= dash_warn:
			dash_phase = 2
			phase_t = 0.0
			Sfx.play("boss1_charge")
	elif dash_phase == 2:
		phase_t += delta
		position += dash_dir * dash_speed * delta
		position = position.clamp(Vector2(-40.0, -40.0), Vector2(Game.world_w + 40.0, Game.world_h + 40.0))
		trail_t -= delta
		if trail_t <= 0.0:
			trail_t = 0.05
			spawn_zone(position, 26.0, 3.0, trail_dps, Color(1.0, 0.4, 0.1, 0.4), 0.75, "огненный след мясника")
		if phase_t >= dash_time:
			dash_phase = 0
			dash_cd = dash_interval
			vuln_pause(2.25)
	if not enraged and hp <= max_hp * 0.5:
		enraged = true
		Game.push_msg("МЯСНИК РЫЧИТ И ЗОВЁТ СТАЮ!", Color("ff6060"))
		Sfx.play("boss1_roar")
		for k in pack_count:
			var a := TAU * float(k) / float(maxi(1, pack_count))
			spawn_minion(RunnerScene, position + Vector2(cos(a), sin(a)) * (radius + 44.0), 1.25)
	queue_redraw()


func _draw() -> void:
	super._draw()
	var t := Time.get_ticks_msec() / 1000.0
	var pulse := 0.35 + 0.4 * absf(sin(t * 9.0))
	if not has_meta("has_custom_img"):
		draw_circle(Vector2(0.0, 6.0), 30.0, Color("5a1e1e"))
		draw_circle(Vector2(0.0, -4.0), 24.0, Color("6e2626"))
		draw_rect(Rect2(-20.0, -16.0, 40.0, 22.0), Color("3a1414"))
		draw_line(Vector2(-14.0, -8.0), Vector2(-4.0, -8.0), Color("d0d0d0"), 3.0)
		draw_line(Vector2(4.0, -8.0), Vector2(14.0, -8.0), Color("d0d0d0"), 3.0)
		draw_circle(Vector2(-8.0, 2.0), 3.0, Color("ffd040"))
		draw_circle(Vector2(8.0, 2.0), 3.0, Color("ffd040"))
		draw_line(Vector2(-10.0, 12.0), Vector2(10.0, 12.0), Color("802020"), 4.0)
	if dash_phase == 1:
		var half := dash_dir * 560.0
		draw_line(Vector2.ZERO, half, Color(1.0, 0.2, 0.1, pulse), 40.0)
		draw_line(Vector2.ZERO, half, Color(1.0, 0.45, 0.2, 0.9), 3.0)
	elif dash_phase == 2:
		draw_circle(Vector2.ZERO, 30.0, Color(1.0, 0.5, 0.1, 0.4))
	if enraged:
		draw_arc(Vector2.ZERO, radius + 8.0 + 3.0 * sin(t * 6.0), 0.0, TAU, 24, Color(1.0, 0.25, 0.15, 0.5), 2.0)
