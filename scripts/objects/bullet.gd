extends Node2D

## Пуля: летит, пробивает (pierce), при splash наносит урон по площади.

var velocity := Vector2.ZERO
var damage := 20.0
var splash := 0.0
var splash_radius := 0.0
var pierce := 1
var lifetime := 1.6
var hit_ids := {}
var shooter = null


func _physics_process(delta: float) -> void:
	if Game.state == Game.State.PLAY:
		position += velocity * delta
		lifetime -= delta
		if lifetime <= 0.0 or position.x < -20.0 or position.x > Game.world_w + 20.0 or position.y < -20.0 or position.y > Game.world_h + 20.0:
			queue_free()
			return
		for z in get_tree().get_nodes_in_group("zombies"):
			if hit_ids.has(z.get_instance_id()):
				continue
			if position.distance_to(z.position) < z.radius + 3.0:
				_hit(z)
				if pierce <= 0:
					queue_free()
					return
		if Game.game_mode == 2 and shooter != null:
			for p in get_tree().get_nodes_in_group("player"):
				if p == shooter or p.hp <= 0.0:
					continue
				if position.distance_to(p.position) < p.radius + 4.0:
					p.take_damage(damage, "выстрел соперника")
					Game.request_blood(position, Color("ff6050"), 6)
					queue_free()
					return
	queue_redraw()


func _hit(z: Node2D) -> void:
	hit_ids[z.get_instance_id()] = true
	pierce -= 1
	z.take_damage(damage)
	if z.has_method("apply_status"):
		if Game.wbuff_fire > 0.0 and randf() < Game.wbuff_fire:
			z.apply_status("burn", 2.0, 6.0)
		if Game.wbuff_frost > 0.0 and randf() < Game.wbuff_frost:
			z.apply_status("slow", 2.0, 0.5)
		if Game.wbuff_poison > 0.0 and randf() < Game.wbuff_poison:
			z.apply_status("poison", 3.0, 4.0)
	Game.request_blood(position, Color("6a8a34"), 5)
	Sfx.play("hit")
	if splash > 0.0:
		Sfx.play("boom")
		Game.request_blood(position, Color("ff9040"), 16)
		for other in get_tree().get_nodes_in_group("zombies"):
			if other != z and position.distance_to(other.position) < splash_radius + other.radius:
				other.take_damage(splash)


func _draw() -> void:
	var dirv := velocity.normalized()
	draw_line(-dirv * 9.0, Vector2.ZERO, Color(1.0, 0.85, 0.4, 0.4), 2.0)
	if splash > 0.0:
		draw_circle(Vector2.ZERO, 4.5, Color("ff7040"))
		draw_circle(Vector2.ZERO, 2.5, Color("ffd75a"))
	else:
		draw_circle(Vector2.ZERO, 3.0, Color("ffd75a"))
