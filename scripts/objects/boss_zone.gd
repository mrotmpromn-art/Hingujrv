extends Node2D

## Универсальная зона босса: лужа/газ/огонь. Во время arm_time «колба летит»,
## потом зона активна: урон игроку по времени, замедление, размытие экрана.

var radius := 40.0
var duration := 4.0
var dps := 8.0
var slow_mult := 1.0
var color := Color(0.3, 0.9, 0.3, 0.3)
var blur := false
var cause := "опасная зона"
var arm_time := 0.0

var age := 0.0


func _physics_process(delta: float) -> void:
	if Game.net_active and not is_multiplayer_authority():
		queue_redraw()
		return
	if Game.paused:
		return
	if Game.state != Game.State.PLAY:
		queue_redraw()
		return
	age += delta
	if age >= arm_time + duration:
		queue_free()
		return
	if age >= arm_time:
		for p in Game.physics_group("player"):
			if p.hp > 0.0 and position.distance_to(p.position) < radius + float(p.radius):
				if slow_mult < 1.0:
					p._start_slow(0.4, slow_mult)
				if blur:
					Game.blur_amount = minf(1.0, Game.blur_amount + 2.5 * delta)
				p.drain_hp(dps * delta)
				if p.hp <= 0.0:
					p._die(cause)
	queue_redraw()


func _draw() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var pulse := 0.75 + 0.25 * sin(t * 6.0)
	if age < arm_time:
		var k := clampf(age / maxf(0.01, arm_time), 0.0, 1.0)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 28, Color(color, 0.5), 2.0)
		draw_circle(Vector2(0.0, -60.0 * (1.0 - k)), 7.0, color)
		return
	# Пятно лежит на полу: сплющено и полупрозрачно, чтобы не закрывать дроп.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.6))
	draw_circle(Vector2.ZERO, radius, Color(color, 0.14 * pulse))
	draw_circle(Vector2.ZERO, radius * 0.6, Color(color, 0.10))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 28, Color(color, 0.3), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _ready() -> void:
	# Зона-лужа лежит на земле: персонажи и зомби рисуются выше (z_index = 1).
	z_index = 0
	add_to_group("hit_zones")
