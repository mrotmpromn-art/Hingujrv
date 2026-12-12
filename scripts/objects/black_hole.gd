extends Node2D

## Гравитационная сингулярность: тянет игрока к центру и искривляет траектории пуль.

var duration := 4.0
var pull := 105.0
var bend := 320.0

var t := 0.0
var fx_frame := 0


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
	if t >= duration:
		queue_free()
		return
	var fade := 1.0 if t < duration - 0.5 else (duration - t) / 0.5
	for p in Game.physics_group("player"):
		if p.hp <= 0.0:
			continue
		var off: Vector2 = position - p.position
		var d: float = off.length()
		if d > 18.0:
			p.position += off / d * minf(pull * fade, d - 16.0) * delta
	for b in Game.physics_group("bullets"):
		var boff: Vector2 = position - b.position
		if boff.length() > 10.0:
			b.velocity += boff.normalized() * bend * fade * delta
	fx_frame += 1
	if fx_frame % 3 == 0:
		Game.fx_suck(position, 90.0, Color(0.7, 0.4, 1.0))
	queue_redraw()


func _draw() -> void:
	if has_meta("has_custom_img"):
		return
	var tsec := Time.get_ticks_msec() / 1000.0
	var pulse := 0.7 + 0.3 * sin(tsec * 10.0)
	draw_circle(Vector2.ZERO, 34.0, Color(0.05, 0.0, 0.1, 0.85))
	draw_circle(Vector2.ZERO, 16.0, Color(0.0, 0.0, 0.0))
	draw_arc(Vector2.ZERO, 44.0 + 4.0 * sin(tsec * 7.0), 0.0, TAU, 30, Color(0.8, 0.4, 1.0, 0.6 * pulse), 2.5)
	draw_arc(Vector2.ZERO, 60.0, tsec * 2.0, tsec * 2.0 + 4.2, 24, Color(0.6, 0.3, 0.9, 0.5), 2.0)
	draw_arc(Vector2.ZERO, 80.0, -tsec * 1.4, -tsec * 1.4 + 3.4, 24, Color(0.5, 0.25, 0.8, 0.35), 2.0)


func _ready() -> void:
	Game.apply_custom_sprite(self, "чёрная_дыра", 120.0)
