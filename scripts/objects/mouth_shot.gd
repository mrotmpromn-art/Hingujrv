extends Node2D

## Медленный большой снаряд изо рта Колосса: большой, медленный, больно бьёт.

var velocity := Vector2.ZERO
@export var damage := 18.0
var lifetime := 6.0


func _physics_process(delta: float) -> void:
	if Game.net_active and not is_multiplayer_authority():
		queue_redraw()
		return
	if Game.state == Game.State.PLAY and not Game.paused:
		position += velocity * delta
		lifetime -= delta
		if lifetime <= 0.0 or position.x < -30.0 or position.x > Game.world_w + 30.0 or position.y < -60.0 or position.y > Game.world_h + 30.0:
			queue_free()
			return
		var player = null
		var pd := 1000000000.0
		for p in Game.physics_group("player"):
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
	if has_meta("has_custom_img"):
		return
	draw_circle(Vector2.ZERO, 16.0, Color(0.45, 0.65, 0.25, 0.85))
	draw_circle(Vector2.ZERO, 10.0, Color(0.65, 0.85, 0.35, 0.9))
	draw_circle(Vector2.ZERO, 4.0, Color(0.2, 0.3, 0.1, 0.9))


func _ready() -> void:
	Game.apply_custom_sprite(self, "плевок", 34.0)
