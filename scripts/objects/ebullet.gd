extends Node2D

## Пуля оружейника: летит в игрока и наносит урон при касании.

var velocity := Vector2.ZERO
var damage := 10.0
var lifetime := 2.5
var t := 0.0


func _physics_process(delta: float) -> void:
	if Game.net_active and not is_multiplayer_authority():
		queue_redraw()
		return
	if Game.state == Game.State.PLAY and not Game.paused:
		t += delta
		position += velocity * delta
		lifetime -= delta
		if lifetime <= 0.0 or position.x < -20.0 or position.x > Game.world_w + 20.0 or position.y < -20.0 or position.y > Game.world_h + 20.0:
			queue_free()
			return
		for p in Game.physics_group("player"):
			if p.hp <= 0.0:
				continue
			if position.distance_to(p.position) < p.radius + 4.0:
				p.take_damage(damage, "пуля оружейника")
				Game.request_blood(position, Color("ff6050"), 5)
				queue_free()
				return
	queue_redraw()


func _draw() -> void:
	if has_meta("has_custom_img"):
		return
	var dirv := velocity.normalized()
	var pulse := 0.5 + 0.5 * sin(t * 10.0)
	draw_line(-dirv * 16.0, Vector2.ZERO, Color(1.0, 0.55, 0.3, 0.55), 3.5)
	draw_circle(Vector2.ZERO, 7.0 + 2.0 * pulse, Color(1.0, 0.4, 0.2, 0.22 + 0.14 * pulse))
	draw_arc(Vector2.ZERO, 6.0 + 2.0 * pulse, 0.0, TAU, 20, Color(1.0, 0.5, 0.25, 0.5 + 0.3 * pulse), 1.5)
	draw_circle(Vector2.ZERO, 3.8, Color("ff8850"))
	draw_circle(Vector2.ZERO, 2.0, Color("ffe8c0"))


func _ready() -> void:
	add_to_group("hit_zones")
	Game.apply_custom_sprite(self, "вражеская_пуля", 18.0)
