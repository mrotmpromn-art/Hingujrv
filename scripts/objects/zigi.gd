extends Node2D

## "Зига" — тёмный зигзаг-снаряд чёрного славянина: летит и наносит урон игроку.

var velocity := Vector2.ZERO
var damage := 8.0
var lifetime := 2.4


func _physics_process(delta: float) -> void:
	if Game.net_active and not is_multiplayer_authority():
		queue_redraw()
		return
	if Game.state == Game.State.PLAY and not Game.paused:
		position += velocity * delta
		rotation = velocity.angle()
		lifetime -= delta
		if lifetime <= 0.0 or position.x < -20.0 or position.x > Game.world_w + 20.0 or position.y < -20.0 or position.y > Game.world_h + 20.0:
			queue_free()
			return
		var player = null
		var pd := 1000000000.0
		for p in Game.physics_group("player"):
			var d = position.distance_to(p.position)
			if d < pd:
				pd = d
				player = p
		if player != null and pd < player.radius + 6.0:
			player.take_damage(damage, "зига чёрного славянина")
			Game.request_blood(position, Color("50405a"), 6)
			queue_free()
			return
	queue_redraw()


func _draw() -> void:
	if has_meta("has_custom_img"):
		return
	draw_line(Vector2(-7.0, -4.0), Vector2(7.0, -4.0), Color("2c2434"), 3.0)
	draw_line(Vector2(7.0, -4.0), Vector2(-7.0, 4.0), Color("403455"), 3.0)
	draw_line(Vector2(-7.0, 4.0), Vector2(7.0, 4.0), Color("2c2434"), 3.0)
	draw_circle(Vector2.ZERO, 2.0, Color("6a5a85"))


func _ready() -> void:
	Game.apply_custom_sprite(self, "зига", 18.0)
