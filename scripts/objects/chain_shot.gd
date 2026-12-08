extends Node2D

## Цепь Мутанта-Гладиатора: при попадании тянет игрока к боссу,
## потом наносит урон и оглушает на 1 секунду.

var velocity := Vector2.ZERO
var damage := 24.0
var pull_speed := 340.0
var pull_time := 0.5
var stun_time := 1.0
var owner_boss: Node2D = null

var state := 0
var pull_t := 0.0
var pulled: Node2D = null
var lifetime := 1.4


func _physics_process(delta: float) -> void:
	if Game.net_active and not is_multiplayer_authority():
		queue_redraw()
		return
	if Game.state != Game.State.PLAY or Game.paused:
		queue_redraw()
		return
	if state == 0:
		position += velocity * delta
		lifetime -= delta
		if lifetime <= 0.0 or position.x < -20.0 or position.x > Game.world_w + 20.0 or position.y < -20.0 or position.y > Game.world_h + 20.0:
			queue_free()
			return
		for p in Game.physics_group("player"):
			if p.hp > 0.0 and position.distance_to(p.position) < float(p.radius) + 10.0:
				pulled = p
				state = 1
				pull_t = pull_time
				Sfx.play("boss")
				Game.push_msg("ЦЕПНОЙ ЗАХВАТ!", Color("ffb060"))
				break
	else:
		pull_t -= delta
		if pulled == null or not is_instance_valid(pulled) or pulled.hp <= 0.0:
			queue_free()
			return
		if owner_boss != null and is_instance_valid(owner_boss):
			var off: Vector2 = owner_boss.position - pulled.position
			if off.length() > 24.0:
				pulled.position += off.normalized() * minf(pull_speed * delta, off.length() - 20.0)
		if pull_t <= 0.0:
			pulled.take_damage(damage, "цепной захват")
			pulled.apply_stun(stun_time)
			Game.request_blood(pulled.position, Color("ff9060"), 10)
			queue_free()
			return
	queue_redraw()


func _draw() -> void:
	if has_meta("has_custom_img"):
		return
	if state == 1 and owner_boss != null and is_instance_valid(owner_boss):
		var off: Vector2 = owner_boss.position - position
		for k in 6:
			var mid := off * (float(k) / 6.0)
			draw_circle(mid, 4.0, Color(0.6, 0.55, 0.45))
	var dirv := velocity.normalized() if state == 0 else Vector2.ZERO
	draw_circle(Vector2.ZERO, 8.0, Color(0.55, 0.5, 0.4))
	draw_circle(Vector2.ZERO, 4.0, Color(0.75, 0.7, 0.55))
	if state == 0:
		draw_line(-dirv * 14.0, dirv * 4.0, Color(0.6, 0.55, 0.45), 4.0)


func _ready() -> void:
	Game.apply_custom_sprite(self, "цепь", 22.0)
