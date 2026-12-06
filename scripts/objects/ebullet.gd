extends Node2D

## Пуля оружейника: летит в игрока и наносит урон при касании.

var velocity := Vector2.ZERO
var damage := 10.0
var lifetime := 2.5


func _physics_process(delta: float) -> void:
	if Game.state == Game.State.PLAY and not Game.paused:
		position += velocity * delta
		lifetime -= delta
		if lifetime <= 0.0 or position.x < -20.0 or position.x > Game.world_w + 20.0 or position.y < -20.0 or position.y > Game.world_h + 20.0:
			queue_free()
			return
		for p in get_tree().get_nodes_in_group("player"):
			if p.hp <= 0.0:
				continue
			if position.distance_to(p.position) < p.radius + 4.0:
				p.take_damage(damage, "пуля оружейника")
				Game.request_blood(position, Color("ff6050"), 5)
				queue_free()
				return
	queue_redraw()


func _draw() -> void:
	var dirv := velocity.normalized()
	draw_line(-dirv * 10.0, Vector2.ZERO, Color(0.9, 0.5, 0.3, 0.5), 3.0)
	draw_circle(Vector2.ZERO, 3.5, Color("ff8850"))
	draw_circle(Vector2.ZERO, 1.8, Color("ffd0a0"))


func _ready() -> void:
	add_to_group("hit_zones")
