extends Node2D

## Красный маркер прицеливания: преследует цель, через warn секунд — взрыв по площади.

var warn := 1.5
var blast_radius := 70.0
var damage := 18.0
var track := 0.6
var cause := "ракетный удар"

var t := 0.0


func _physics_process(delta: float) -> void:
	if Game.net_active and not is_multiplayer_authority():
		queue_redraw()
		return
	if Game.paused:
		return
	if Game.state != Game.State.PLAY:
		queue_redraw()
		return
	t += delta
	if t < warn:
		if track > 0.0:
			for p in Game.physics_group("player"):
				if p.hp > 0.0:
					position = position.lerp(p.position, clampf(track * delta * 2.2, 0.0, 1.0))
		queue_redraw()
		return
	for p in Game.physics_group("player"):
		if p.hp > 0.0 and position.distance_to(p.position) < blast_radius + float(p.radius):
			p.take_damage(damage, cause)
	Game.request_blood(position, Color("ff7040"), 18)
	Sfx.play("boom")
	queue_free()


func _draw() -> void:
	var k := clampf(t / maxf(0.01, warn), 0.0, 1.0)
	var pulse := 0.4 + 0.4 * absf(sin(Time.get_ticks_msec() / 1000.0 * 9.0))
	draw_circle(Vector2.ZERO, blast_radius, Color(1.0, 0.15, 0.1, 0.10 + 0.10 * pulse))
	draw_arc(Vector2.ZERO, blast_radius, 0.0, TAU, 30, Color(1.0, 0.2, 0.1, 0.85), 2.5)
	draw_arc(Vector2.ZERO, blast_radius * (1.0 - k), 0.0, TAU, 24, Color(1.0, 0.35, 0.2, 0.7), 3.0)
	draw_circle(Vector2.ZERO, 6.0, Color(1.0, 0.3, 0.15, pulse + 0.3))


func _ready() -> void:
	add_to_group("hit_zones")
