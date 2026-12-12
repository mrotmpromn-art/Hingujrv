extends Node2D

## Кислотная лужа: остаётся от плевка плевуна, 3 секунды наносит
## периодический урон игроку, наступившему в неё.

var dps := 10.0
var duration := 3.0
var pool_radius := 46.0
var tick_t := 0.0
var evap_t := 0.35


func _physics_process(delta: float) -> void:
	if Game.net_active and not is_multiplayer_authority():
		queue_redraw()
		return
	if Game.state == Game.State.PLAY and not Game.paused:
		duration -= delta
		if duration <= 0.0:
			queue_free()
			return
		evap_t -= delta
		if evap_t <= 0.0:
			evap_t = 0.35
			Game.fx_smoke(position + Vector2(randf_range(-pool_radius * 0.6, pool_radius * 0.6), randf_range(-10.0, 4.0)), 1, Color(0.5, 0.8, 0.2, 0.35))
		tick_t -= delta
		if tick_t <= 0.0:
			tick_t = 0.5
			for p in Game.physics_group("player"):
				if position.distance_to(p.position) <= pool_radius + float(p.radius) * 0.5:
					p.take_damage(dps * 0.5, "кислотная лужа")
					Game.request_blood(p.position, Color("9adf3a"), 3)
	queue_redraw()


func _draw() -> void:
	if has_meta("has_custom_img"):
		return
	var fade := clampf(duration / 1.0, 0.0, 1.0)
	# Пятно лежит на полу: сплющиваем круг по вертикали.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.62))
	draw_circle(Vector2.ZERO, pool_radius, Color(0.5, 0.75, 0.15, 0.10 * fade))
	draw_circle(Vector2.ZERO, pool_radius * 0.7, Color(0.62, 0.85, 0.22, 0.10 * fade))
	draw_arc(Vector2.ZERO, pool_radius, 0.0, TAU, 36, Color(0.7, 0.95, 0.3, 0.22 * fade), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _ready() -> void:
	# Лужа лежит на земле: персонажи и зомби рисуются выше (z_index = 1).
	z_index = 0
	var cs := Game.apply_custom_sprite(self, "лужа_кислоты", pool_radius * 2.0)
	if cs != null:
		# Пятно на полу: сплющено и полупрозрачно, чтобы не закрывать дроп.
		cs.scale = Vector2(cs.scale.x, cs.scale.y * 0.62)
		cs.modulate = Color(1.0, 1.0, 1.0, 0.55)
	Game.fx_shard(position, Color("9adf3a"), 4, 90.0)
