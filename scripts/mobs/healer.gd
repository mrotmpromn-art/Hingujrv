extends "res://scripts/mobs/mob_base.gd"

## Зомби-хиллер-медик: держится позади толпы рядом с ранеными союзниками.
## Каждые 5 сек — исцеляющий импульс: 1 секунду горит и расширяется жёлтая
## аура, затем все зомби в радиусе (x2 от базового) восстанавливают 10%
## макс. HP. Себя и боссов не лечит. Макс 3 за волну.

@export var heal_interval := 5.0
@export var heal_pct := 0.10
@export var aura_time := 1.0
@export var heal_radius := 260.0

var heal_cd := 5.0


func _init() -> void:
	radius = 13.0
	max_hp = 66.0
	hp = 66.0
	speed = 55.0
	dmg = 6.0
	xp_value = 3
	display_name = "ЗОМБИ-ХИЛЛЕР"


func _move_dir_override(_player, _d: float, _dir: Vector2) -> Vector2:
	var best = null
	var best_missing := 0.0
	for z in Game.physics_group("zombies"):
		if z == self or z.hp <= 0.0 or z.is_boss:
			continue
		var missing: float = float(z.max_hp) - float(z.hp)
		if missing > best_missing:
			best_missing = missing
			best = z
	if best != null:
		var off: Vector2 = best.position - position
		if off.length() > 150.0:
			return off.normalized()
		elif off.length() < 110.0:
			return -off.normalized() * 0.6
	return Vector2.ZERO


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
	heal_cd -= delta
	if heal_cd <= 0.0:
		heal_cd = heal_interval
		var healed := 0
		for z in Game.physics_group("zombies"):
			if z == self or z.is_boss or z.hp <= 0.0 or z.max_hp <= 0.0 or z.hp >= z.max_hp:
				continue
			if position.distance_to(z.position) <= heal_radius:
				z.hp = minf(float(z.hp) + float(z.max_hp) * heal_pct, float(z.max_hp))
				healed += 1
				Game.fx_text(z.position, "+", Color("7aff60"), 14)
		if healed > 0:
			Game.fx_pulse(position, Color("ffe86a"), 30.0, heal_radius * 0.6, 0.5)
			Game.request_blood(position, Color("ffe86a"), 10)
			Sfx.play("heal")
	queue_redraw()


func _draw() -> void:
	super._draw()
	if not has_meta("has_custom_img"):
		draw_circle(Vector2(0.0, 3.0), 11.0, Color("9ab87a"))
		draw_rect(Rect2(-9.0, -6.0, 18.0, 16.0), Color("f0f0ec"))
		draw_rect(Rect2(-9.0, -6.0, 18.0, 16.0), Color("c8c8c0"), false, 1.5)
		draw_line(Vector2(0.0, -3.0), Vector2(0.0, 4.0), Color("e04040"), 3.0)
		draw_line(Vector2(-3.5, 0.5), Vector2(3.5, 0.5), Color("e04040"), 3.0)
		draw_rect(Rect2(-7.0, -4.0, 3.0, 8.0), Color("dcdcd4"))
		draw_rect(Rect2(4.0, -4.0, 3.0, 8.0), Color("dcdcd4"))
		draw_rect(Rect2(-6.5, -19.0, 13.0, 5.0), Color("f8f8f4"))
		draw_line(Vector2(-2.5, -16.5), Vector2(2.5, -16.5), Color("e04040"), 2.0)
		draw_line(Vector2(0.0, -19.0), Vector2(0.0, -14.0), Color("e04040"), 2.0)
		draw_circle(Vector2(0.0, -13.5), 6.0, Color("a8c088"))
		draw_circle(Vector2(-2.0, -14.5), 1.2, Color("2a2a1a"))
		draw_circle(Vector2(2.0, -14.5), 1.2, Color("2a2a1a"))
	if heal_cd <= aura_time and heal_cd > 0.0:
		var k := 1.0 - heal_cd / maxf(0.01, aura_time)
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * 10.0)
		draw_circle(Vector2.ZERO, 40.0 + k * 30.0 + pulse * 10.0, Color(1.0, 0.9, 0.3, 0.20))
		draw_arc(Vector2.ZERO, 48.0 + k * 30.0, 0.0, TAU, 40, Color(1.0, 0.85, 0.2, 0.55), 2.5)
		draw_arc(Vector2.ZERO, heal_radius, 0.0, TAU, 56, Color(1.0, 0.9, 0.3, 0.18), 1.5)
