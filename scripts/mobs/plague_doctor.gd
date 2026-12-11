extends "res://scripts/mobs/boss_base.gd"

## Босс 2 уровня — «Чумной Доктор». Токсичный контроллер.
## Ядовитые споры: 4 колбы-лужи (урон + размытие экрана).
## Паразитическое лечение: луч к 3 зомби, высасывает их HP, лечит босса 2%/сек.

@export_group("Ядовитые споры")
@export var flask_interval := 6.0
@export var flask_count := 4
@export var puddle_dps := 9.0
@export var puddle_duration := 4.0
@export_group("Паразитическое лечение")
@export var drain_interval := 9.0
@export var drain_count := 3
@export var drain_pct := 0.04
@export var heal_pct := 0.01

var flask_cd := 3.0
var drain_cd := 5.0
var donors: Array = []
var drain_t := 0.0


func _init() -> void:
	radius = 32.0
	max_hp = 2800.0
	hp = 2800.0
	speed = 38.0
	dmg = 18.0
	xp_value = 16
	is_boss = true
	display_name = "ЧУМНОЙ ДОКТОР"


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
	flask_cd -= delta * rate_mult * Game.dbg_boss_cd
	drain_cd -= delta * rate_mult * Game.dbg_boss_cd
	if flask_cd <= 0.0:
		flask_cd = flask_interval
		var pl = _nearest_player()
		var base: Vector2 = pl.position if pl != null else position
		for k in flask_count:
			var a := TAU * float(k) / float(flask_count) + randf_range(0.0, 1.2)
			var pos := base + Vector2(cos(a), sin(a)) * randf_range(60.0, 200.0)
			pos = pos.clamp(Vector2(50.0, 50.0), Vector2(Game.world_w - 50.0, Game.world_h - 50.0))
			spawn_zone(pos, 52.0, puddle_duration, puddle_dps, Color(0.3, 0.85, 0.25, 0.35), 0.85, "токсичная лужа чумного доктора", true, 0.9)
		Game.push_msg("ЧУМНОЙ ДОКТОР РАЗБРАСЫВАЕТ СПОРЫ!", Color("7adf6a"))
		Sfx.play("boss2_spores")
		vuln_pause(2.25)
	if drain_cd <= 0.0:
		drain_cd = drain_interval
		donors = nearest_zombies(drain_count)
		if donors.size() > 0:
			drain_t = 4.0
			Game.push_msg("Паразитическое лечение — не дай ему высосать зомби!", Color("7adf6a"))
			Sfx.play("boss2_drain")
	if drain_t > 0.0:
		drain_t -= delta
		var alive := 0
		for z in donors:
			if is_instance_valid(z) and z.hp > 0.0:
				alive += 1
				z.hp -= z.max_hp * drain_pct * delta
				if z.hp <= 0.0:
					z._die()
		if alive > 0:
			hp = minf(max_hp, hp + max_hp * heal_pct * delta)
		else:
			drain_t = 0.0
			vuln_pause(2.25)
	queue_redraw()


func _draw() -> void:
	super._draw()
	var t := Time.get_ticks_msec() / 1000.0
	if not has_meta("has_custom_img"):
		draw_circle(Vector2(0.0, 6.0), 27.0, Color("2a3a20"))
		draw_circle(Vector2(0.0, -2.0), 22.0, Color("141618"))
		draw_circle(Vector2(0.0, -6.0), 13.0, Color("0c0e10"))
		var beak_a := 0.2 * sin(t * 3.0)
		var beak := PackedVector2Array([Vector2(6.0, -4.0), Vector2(30.0, 2.0 + beak_a), Vector2(6.0, 4.0)])
		draw_colored_polygon(beak, Color("d8cfa0"))
		draw_circle(Vector2(-6.0, -8.0), 2.6, Color(0.48, 0.87, 0.42, 0.5 + 0.5 * absf(sin(t * 5.0))))
		draw_circle(Vector2(6.0, -8.0), 2.6, Color(0.48, 0.87, 0.42, 0.5 + 0.5 * absf(sin(t * 5.0))))
		draw_circle(Vector2(0.0, -20.0), 4.0, Color(0.48, 0.87, 0.42, 0.4))
	if drain_t > 0.0:
		for z in donors:
			if is_instance_valid(z) and z.hp > 0.0:
				var off: Vector2 = z.position - position
				draw_line(Vector2.ZERO, off, Color(0.3, 0.9, 0.3, 0.5 + 0.3 * sin(t * 10.0)), 3.0)
				draw_circle(off, 6.0, Color(0.4, 1.0, 0.35, 0.5))
