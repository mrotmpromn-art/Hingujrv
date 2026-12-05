extends Node2D

## Кислотный плевок плевуна: летит, наносит урон игроку при касании.

const W := 960.0
const H := 640.0

var velocity := Vector2.ZERO
var damage := 8.0
var lifetime := 2.0
var mirror := false


func _physics_process(delta: float) -> void:
	if Game.state == Game.State.PLAY:
		position += velocity * delta
		lifetime -= delta
		if lifetime <= 0.0 or position.x < -20.0 or position.x > W + 20.0 or position.y < -20.0 or position.y > H + 20.0:
			queue_free()
			return
		var player = null
		var pd := 1000000000.0
		for p in get_tree().get_nodes_in_group("player"):
			var d = position.distance_to(p.position)
			if d < pd:
				pd = d
				player = p
		if not mirror and player != null and pd < player.radius + 5.0:
			player.take_damage(damage, "кислотный плевок мутанта")
			Game.request_blood(position, Color("9adf3a"), 6)
			queue_free()
			return
	queue_redraw()


func _draw() -> void:
	draw_circle(Vector2.ZERO, 5.0, Color(0.55, 0.75, 0.2, 0.85))
	draw_circle(Vector2.ZERO, 2.5, Color(0.8, 0.95, 0.4, 0.9))
