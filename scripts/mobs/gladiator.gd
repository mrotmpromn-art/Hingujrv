extends "res://scripts/mobs/boss_base.gd"

## Босс 6 уровня — «Мутант-Гладиатор». Защитник-разрушитель.
## Непробиваемый щит: 4 секунды лобовые атаки отражаются осколками, обходи сзади.
## Цепной захват: цепь притягивает игрока, наносит урон и оглушает на 1 секунду.

const ChainScene := preload("res://scenes/objects/chain_shot.tscn")

@export_group("Непробиваемый щит")
@export var shield_interval := 10.0
@export var shield_time := 3.0
@export var shield_slow := 0.4
@export_group("Цепной захват")
@export var chain_interval := 9.0
@export var chain_speed := 380.0
@export var chain_damage := 24.0

var shield_cd := 5.0
var chain_cd := 3.0
var shield_t := -1.0
var shield_dir := Vector2.RIGHT


func _init() -> void:
	radius = 36.0
	max_hp = 4200.0
	hp = 4200.0
	speed = 44.0
	dmg = 30.0
	xp_value = 22
	is_boss = true
	display_name = "МУТАНТ-ГЛАДИАТОР"


func take_damage_from(amount: float, from_pos: Vector2) -> void:
	if shield_t > 0.0 and hp > 0.0:
		var to_hit := (from_pos - position).normalized()
		if to_hit.dot(shield_dir) > 0.25:
			var pl = _nearest_player()
			var base := 0.0
			if pl != null:
				base = (pl.position - position).angle()
			for k in 3:
				orb(base + randf_range(-0.3, 0.3), 200.0, 5.0, "fire", 0.7)
			Sfx.play("boss6_shield")
			Game.request_blood(position + shield_dir * (radius + 8.0), Color("ffd070"), 6)
			return
	super.take_damage_from(amount, from_pos)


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
	shield_cd -= delta * rate_mult * Game.dbg_boss_cd
	chain_cd -= delta * rate_mult * Game.dbg_boss_cd
	if shield_t > 0.0:
		shield_t -= delta
		if shield_t <= 0.0:
			vuln_pause(2.5)
		apply_status("slow", 0.2, shield_slow)
	elif shield_cd <= 0.0:
		var pl = _nearest_player()
		if pl != null:
			shield_dir = (pl.position - position).normalized()
			shield_t = shield_time
			shield_cd = shield_interval
			Game.push_msg("ГЛАДИАТОР ЗАКРЫЛСЯ ЩИТОМ! Обойди сзади!", Color("ffb060"))
			Sfx.play("boss6_shield")
	if chain_cd <= 0.0:
		chain_cd = chain_interval
		var pl2 = _nearest_player()
		if pl2 != null:
			var c = ChainScene.instantiate()
			c.position = position + (pl2.position - position).normalized() * (radius + 8.0)
			c.velocity = (pl2.position - position).normalized() * chain_speed
			c.damage = chain_damage
			c.owner_boss = self
			Game.net_spawn_node(c)
			Game.push_msg("ЦЕПНОЙ ЗАХВАТ!", Color("ffb060"))
			Sfx.play("boss6_chain")
			vuln_pause(2.25)
	queue_redraw()


func _draw() -> void:
	super._draw()
	var t := Time.get_ticks_msec() / 1000.0
	if not has_meta("has_custom_img"):
		draw_circle(Vector2(0.0, 8.0), 32.0, Color("3a2a10"))
		draw_circle(Vector2(0.0, -2.0), 26.0, Color("5a6a2a"))
		draw_circle(Vector2(-9.0, -6.0), 6.0, Color("c8d090"))
		draw_circle(Vector2(9.0, -6.0), 6.0, Color("c8d090"))
		draw_circle(Vector2(-9.0, -6.0), 2.6, Color("ff5040"))
		draw_circle(Vector2(9.0, -6.0), 2.6, Color("ff5040"))
		draw_line(Vector2(-12.0, 6.0), Vector2(12.0, 6.0), Color("2a1c08"), 5.0)
	if shield_t > 0.0:
		var a := shield_dir.angle()
		var pulse := 0.5 + 0.3 * absf(sin(t * 10.0))
		draw_arc(Vector2.ZERO, radius + 14.0, a - 0.8, a + 0.8, 24, Color(0.85, 0.8, 0.55, pulse), 12.0)
		draw_arc(Vector2.ZERO, radius + 14.0, a - 0.8, a + 0.8, 24, Color(1.0, 0.95, 0.7, 0.9), 3.0)
		draw_line(Vector2.ZERO, shield_dir * (radius + 20.0), Color(1.0, 0.9, 0.6, 0.4), 2.0)
