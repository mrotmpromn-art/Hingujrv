extends Node2D

## Ледяной осколок Криоманта: рикошетит от границ карты заданное число раз.

var velocity := Vector2.ZERO
var damage := 10.0
var bounces := 2
var lifetime := 4.0


func _physics_process(delta: float) -> void:
	if Game.net_active and not is_multiplayer_authority():
		queue_redraw()
		return
	if Game.state != Game.State.PLAY or Game.paused:
		queue_redraw()
		return
	position += velocity * delta
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
		return
	if position.x < 6.0:
		position.x = 6.0
		velocity.x = absf(velocity.x)
		_bounce()
	elif position.x > Game.world_w - 6.0:
		position.x = Game.world_w - 6.0
		velocity.x = -absf(velocity.x)
		_bounce()
	if position.y < 6.0:
		position.y = 6.0
		velocity.y = absf(velocity.y)
		_bounce()
	elif position.y > Game.world_h - 6.0:
		position.y = Game.world_h - 6.0
		velocity.y = -absf(velocity.y)
		_bounce()
	for p in Game.physics_group("player"):
		if p.hp > 0.0 and position.distance_to(p.position) < float(p.radius) + 7.0:
			p.take_damage(damage, "ледяной осколок")
			p._start_slow(1.5, 0.7)
			Game.request_blood(position, Color("7fc8ff"), 6)
			queue_free()
			return
	queue_redraw()


func _bounce() -> void:
	if bounces > 0:
		bounces -= 1
		Sfx.play("hit")
	else:
		queue_free()


func _draw() -> void:
	if has_meta("has_custom_img"):
		return
	var dirv := velocity.normalized()
	var pts := PackedVector2Array([dirv * 10.0, dirv.rotated(2.5) * 5.0, -dirv * 7.0, dirv.rotated(-2.5) * 5.0])
	draw_colored_polygon(pts, Color(0.7, 0.88, 1.0, 0.95))
	draw_circle(Vector2.ZERO, 4.0, Color(0.9, 0.97, 1.0, 0.8))


func _ready() -> void:
	Game.apply_custom_sprite(self, "рикошет", 20.0)
