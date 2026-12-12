extends Node2D

## Обелиск Купола неуязвимости: разрушаемая башня. Пока жив хотя бы один,
## Техно-Некромант получает на 80% меньше урона.

var max_hp := 96.0
var hp := 96.0
var radius := 16.0
var hit_t := 0.0


func _ready() -> void:
	add_to_group("obelisks")
	Game.apply_custom_sprite(self, "обелиск", 56.0)


func _physics_process(delta: float) -> void:
	if Game.net_active and not is_multiplayer_authority():
		if hp <= 0.0:
			queue_free()
			return
		queue_redraw()
		return
	hit_t = maxf(0.0, hit_t - delta)
	queue_redraw()


func take_damage(amount: float) -> void:
	if hp <= 0.0:
		return
	hp -= amount
	hit_t = 0.12
	if hp <= 0.0:
		Game.push_msg("Обелиск разрушен!", Color("a0e0ff"))
		Sfx.play("boom")
		Game.fx_pulse(position, Color("a0e0ff"), 12.0, 90.0, 0.35)
		Game.fx_sparks(position, Color("a0e0ff"), 10, 200.0)
		for k in 2:
			Game.fx_arc(position, position + Vector2(randf_range(-130.0, 130.0), randf_range(-170.0, -50.0)), Color("a0e0ff"))
		Game.fx_shake(6.0)
		Game.request_blood(position, Color("a0e0ff"), 14)
		queue_free()
	else:
		Game.fx_sparks(position + Vector2(0.0, -8.0), Color("a0e0ff"), 2, 100.0)


func _draw() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var glow := 0.5 + 0.3 * sin(t * 5.0)
	if not has_meta("has_custom_img"):
		draw_circle(Vector2(0.0, 6.0), 12.0, Color(0.2, 0.22, 0.28))
		var body := PackedVector2Array([Vector2(-9.0, 8.0), Vector2(-5.0, -18.0), Vector2(5.0, -18.0), Vector2(9.0, 8.0)])
		draw_colored_polygon(body, Color(1.6, 1.5, 1.8) if hit_t > 0.0 else Color(0.45, 0.5, 0.62))
		draw_line(Vector2(0.0, -18.0), Vector2(0.0, -30.0), Color(0.6, 0.85, 1.0, glow), 3.0)
		draw_circle(Vector2(0.0, -32.0), 4.0, Color(0.7, 0.95, 1.0, glow))
	var frac := clampf(hp / max_hp, 0.0, 1.0)
	draw_rect(Rect2(-12.0, -42.0, 24.0, 3.0), Color(0.0, 0.0, 0.0, 0.5))
	draw_rect(Rect2(-12.0, -42.0, 24.0 * frac, 3.0), Color("70c8ff"))
