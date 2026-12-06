extends Node2D

## Элементальный снаряд: fire — огненный шар (поджигает игрока),
## frost — ледяной шар (замедляет игрока). Медленный, легко увернуться.

@export var mode := "fire"
var velocity := Vector2.ZERO
var damage := 7.0
var lifetime := 5.0
var burn_time := 3.0
var burn_dps := 5.0
var slow_time := 2.5
var slow_mult := 0.55


func _physics_process(delta: float) -> void:
	if Game.state == Game.State.PLAY:
		position += velocity * delta
		lifetime -= delta
		if lifetime <= 0.0 or position.x < -20.0 or position.x > Game.world_w + 20.0 or position.y < -20.0 or position.y > Game.world_h + 20.0:
			queue_free()
			return
		for p in get_tree().get_nodes_in_group("player"):
			if position.distance_to(p.position) < p.radius + 6.0:
				var hp_before: float = p.hp
				if mode == "fire":
					p.take_damage(damage, "огненный шар фамильяра")
					p._start_burn("огонь фамильяра", burn_time, burn_dps)
				else:
					p.take_damage(damage, "ледяной шар фамильяра")
					p._start_slow(slow_time, slow_mult)
				Game.request_blood(position, Color("ff9040") if mode == "fire" else Color("7fc8ff"), 6)
				if p.hp <= 0.0 and hp_before > 0.0:
					pass
				queue_free()
				return
	queue_redraw()


func _draw() -> void:
	if mode == "fire":
		var flick := 1.0 + 0.15 * sin(Time.get_ticks_msec() / 1000.0 * 14.0)
		draw_circle(Vector2.ZERO, 8.0 * flick, Color(1.0, 0.5, 0.15, 0.35))
		draw_circle(Vector2.ZERO, 5.5, Color(1.0, 0.45, 0.1, 0.9))
		draw_circle(Vector2.ZERO, 2.8, Color(1.0, 0.9, 0.5))
	else:
		draw_circle(Vector2.ZERO, 8.0, Color(0.45, 0.75, 1.0, 0.35))
		draw_circle(Vector2.ZERO, 5.5, Color(0.5, 0.8, 1.0, 0.9))
		draw_circle(Vector2.ZERO, 2.8, Color(0.9, 0.97, 1.0))
