extends Node2D

## Медленный большой снаряд изо рта Колосса: большой, медленный, больно бьёт.

const W := 960.0
const H := 640.0

var velocity := Vector2.ZERO
var damage := 18.0
var lifetime := 6.0


func _physics_process(delta: float) -> void:
	if Game.state == Game.State.PLAY:
		position += velocity * delta
		lifetime -= delta
		if lifetime <= 0.0 or position.x < -30.0 or position.x > W + 30.0 or position.y < -60.0 or position.y > H + 30.0:
			queue_free()
			return
		var player = null
		var pd := 1000000000.0
		for p in get_tree().get_nodes_in_group("player"):
			var d = position.distance_to(p.position)
			if d < pd:
				pd = d
				player = p
		if player != null and pd < player.radius + 14.0:
			player.take_damage(damage, "снаряд из пасти Колосса")
			Game.request_blood(position, Color("9adf3a"), 8)
			queue_free()
			return
	queue_redraw()


func _draw() -> void:
	draw_circle(Vector2.ZERO, 16.0, Color(0.45, 0.65, 0.25, 0.85))
	draw_circle(Vector2.ZERO, 10.0, Color(0.65, 0.85, 0.35, 0.9))
	draw_circle(Vector2.ZERO, 4.0, Color(0.2, 0.3, 0.1, 0.9))
