extends Node2D

## Липкий снаряд Королевы Роя: почти не ранит, но замедляет игрока на 50% на 4 секунды.

var velocity := Vector2.ZERO
var damage := 3.0
var slow_time := 4.0
var slow_mult := 0.7
var lifetime := 3.0


func _physics_process(delta: float) -> void:
	if Game.net_active and not is_multiplayer_authority():
		queue_redraw()
		return
	if Game.state != Game.State.PLAY or Game.paused:
		queue_redraw()
		return
	position += velocity * delta
	lifetime -= delta
	if lifetime <= 0.0 or position.x < -20.0 or position.x > Game.world_w + 20.0 or position.y < -20.0 or position.y > Game.world_h + 20.0:
		queue_free()
		return
	for p in Game.physics_group("player"):
		if p.hp > 0.0 and position.distance_to(p.position) < float(p.radius) + 8.0:
			p.take_damage(damage, "едкая паутина")
			p._start_slow(slow_time, slow_mult)
			Game.push_msg("Липкая паутина! Скорость -30%!", Color("c0ff90"))
			Game.request_blood(position, Color("c0ff90"), 8)
			queue_free()
			return
	queue_redraw()


func _draw() -> void:
	if has_meta("has_custom_img"):
		return
	draw_circle(Vector2.ZERO, 7.0, Color(0.75, 1.0, 0.55, 0.5))
	draw_circle(Vector2.ZERO, 4.0, Color(0.85, 1.0, 0.65, 0.9))
	for a in [0.4, 1.9, 3.3, 4.8]:
		draw_line(Vector2.ZERO, Vector2(cos(a), sin(a)) * 10.0, Color(0.8, 1.0, 0.6, 0.7), 1.5)


func _ready() -> void:
	Game.apply_custom_sprite(self, "паутина", 22.0)
