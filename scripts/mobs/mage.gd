extends "res://scripts/mobs/mob_base.gd"

## Зомби-маг: почти не двигается, парит на месте, фокусируясь на касте.
## Каждые 5 сек — AoE-проклятие: 1.2 сек фиолетовая аура на маге, одновременно
## в целевой зоне (случайный разброс вокруг игрока) появляется круг проклятия;
## если игрок в круге в момент срабатывания — 3 сек по 3% макс. HP в секунду.

@export var cast_interval := 5.0
@export var curse_time := 3.0
@export var curse_hp_pct := 0.03
@export var cast_range := 400.0
@export var aura_time := 1.2
@export var curse_radius := 90.0

var cast_cd := 5.0
var cast_flash := 0.0
var curse_pending := 0.0
var curse_pos := Vector2.ZERO


func _init() -> void:
	radius = 13.0
	max_hp = 82.0
	hp = 82.0
	speed = 20.0
	dmg = 6.0
	xp_value = 4
	ranged = true
	preferred_range = 250.0
	static_hold = true
	display_name = "ЗОМБИ-МАГ"


func _spit(_dir: Vector2) -> void:
	pass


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
	cast_flash = maxf(0.0, cast_flash - delta)
	if curse_pending > 0.0:
		curse_pending -= delta
		if curse_pending <= 0.0:
			var player = _nearest_player()
			if player != null and player.position.distance_to(curse_pos) <= curse_radius:
				player._start_poison("проклятие зомби-мага", curse_time, player.max_hp * curse_hp_pct)
				Game.curse_vignette = curse_time
				Game.fx_smoke(curse_pos, 5, Color(0.6, 0.3, 0.9, 0.5))
				Game.fx_sparks(curse_pos, Color("b060ff"), 6, 120.0)
				Game.request_blood(curse_pos, Color("b060ff"), 12)
				Sfx.play("spit")
	else:
		cast_cd -= delta
		if cast_cd <= 0.0:
			cast_cd = cast_interval
			var player = _nearest_player()
			if player != null and position.distance_to(player.position) < cast_range:
				curse_pending = curse_time
				cast_flash = aura_time
				var ca := randf_range(0.0, TAU)
				curse_pos = player.position + Vector2(cos(ca), sin(ca)) * randf_range(0.0, 60.0)
				Game.fx_smoke(curse_pos, 3, Color(0.5, 0.25, 0.8, 0.45))
				Sfx.play("spit")
	queue_redraw()


func _draw() -> void:
	super._draw()
	if not has_meta("has_custom_img"):
		draw_polygon(PackedVector2Array([Vector2(-10.0, 12.0), Vector2(-7.0, -8.0), Vector2(0.0, -12.0), Vector2(7.0, -8.0), Vector2(10.0, 12.0)]), PackedColorArray([Color("4a3468"), Color("5c4480"), Color("5c4480"), Color("5c4480"), Color("4a3468")]))
		draw_circle(Vector2(0.0, -14.0), 6.0, Color("6a8a4a"))
		draw_line(Vector2(-6.0, -4.0), Vector2(-13.0, 4.0), Color("5a7a3a"), 4.0)
		draw_line(Vector2(6.0, -4.0), Vector2(13.0, 4.0), Color("5a7a3a"), 4.0)
		draw_circle(Vector2(-13.0, 4.0), 2.5, Color("6a8a4a"))
		draw_circle(Vector2(13.0, 4.0), 2.5, Color("6a8a4a"))
		draw_circle(Vector2(-2.0, -15.0), 1.2, Color("e0c0ff"))
		draw_circle(Vector2(2.0, -15.0), 1.2, Color("e0c0ff"))
		draw_line(Vector2(10.0, -6.0), Vector2(16.0, -18.0), Color("3a2a54"), 2.5)
		draw_circle(Vector2(16.0, -19.0), 3.0, Color("c090ff"))
	if cast_flash > 0.0:
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * 10.0)
		draw_circle(Vector2.ZERO, 22.0 + pulse * 7.0, Color(0.7, 0.4, 1.0, 0.22))
		draw_arc(Vector2.ZERO, 28.0, 0.0, TAU, 32, Color(0.7, 0.4, 1.0, 0.55), 2.0)
	if curse_pending > 0.0 and curse_pos != Vector2.ZERO:
		var cp := curse_pos - position
		var fill := 0.16 + 0.12 * sin(Time.get_ticks_msec() / 1000.0 * 8.0)
		draw_circle(cp, curse_radius, Color(0.65, 0.3, 1.0, fill))
		draw_arc(cp, curse_radius, 0.0, TAU, 40, Color(0.7, 0.4, 1.0, 0.8), 2.5)
		draw_arc(cp, curse_radius * (1.0 - curse_pending / maxf(0.01, curse_time)), 0.0, TAU, 40, Color(0.85, 0.55, 1.0, 0.9), 2.0)
