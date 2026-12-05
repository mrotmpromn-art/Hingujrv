extends Node2D

## Пуля: летит, попадает в зомби, исчезает.

const DAMAGE := 34.0
const W := 960.0
const H := 640.0

var velocity := Vector2.ZERO
var lifetime := 1.0


func _physics_process(delta: float) -> void:
	if Game.state == Game.State.PLAY:
		position += velocity * delta
		lifetime -= delta
		if lifetime <= 0.0 or position.x < 0.0 or position.x > W or position.y < 0.0 or position.y > H:
			queue_free()
			return
		for z in get_tree().get_nodes_in_group("zombies"):
			if position.distance_to(z.position) < z.radius + 3.0:
				z.take_damage(DAMAGE)
				Game.request_blood(position, Color("6a8a34"), 5)
				Sfx.play("hit")
				queue_free()
				break
	queue_redraw()


func _draw() -> void:
	draw_circle(Vector2.ZERO, 3.0, Color("ffd75a"))
