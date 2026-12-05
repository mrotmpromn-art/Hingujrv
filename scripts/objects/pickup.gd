extends Node2D

## Предмет на земле: патроны, аптечка, еда, ружьё.

var kind := "ammo"


func _ready() -> void:
	add_to_group("pickup")


func _physics_process(delta: float) -> void:
	if Game.state == Game.State.PLAY and kind != "rifle":
		var player = get_tree().get_first_node_in_group("player")
		if player != null and position.distance_to(player.position) < 24.0:
			_collect(player)
			return
	queue_redraw()


func _collect(player: Node2D) -> void:
	match kind:
		"ammo":
			player.reserve += 25
			Game.push_msg("+25 патронов (общий запас)", Color("ffe9a0"))
		"medkit":
			player.inv_medkit += 1
			Game.push_msg("Подобрана аптечка (3 — использовать)", Color("c0ffd0"))
		"canned":
			player.inv_canned += 1
			Game.push_msg("Подобраны консервы (1 — съесть)")
		"fish":
			player.inv_fish += 1
			Game.push_msg("Подобрана рыба. Есть риск… (2 — съесть)")
		"boots":
			player.apply_boots()
	Sfx.play("pick")
	queue_free()


func _draw() -> void:
	match kind:
		"rifle":
			draw_line(Vector2(-14.0, 4.0), Vector2(14.0, -4.0), Color("4a3620"), 5.0)
			draw_line(Vector2(2.0, -2.0), Vector2(16.0, -6.0), Color("2c2c2c"), 3.0)
			var player = get_tree().get_first_node_in_group("player")
			if player != null and position.distance_to(player.position) < 60.0:
				_label("E — взять ружьё", -26.0)
		"ammo":
			_box(Color("c8a03a"), "II")
		"medkit":
			_box(Color("e0e0e0"), "M")
		"canned":
			_box(Color("9aa4ae"), "K")
		"fish":
			_box(Color("7aa7c0"), "F")
		"boots":
			draw_rect(Rect2(-5.0, -8.0, 6.0, 12.0), Color("8a5a2a"))
			draw_rect(Rect2(-5.0, 2.0, 12.0, 4.0), Color("6a4520"))


func _box(c: Color, glyph: String) -> void:
	draw_rect(Rect2(-8.0, -8.0, 16.0, 16.0), c)
	draw_rect(Rect2(-8.0, -8.0, 16.0, 16.0), Color(0.0, 0.0, 0.0, 0.33), false, 1.0)
	draw_string(ThemeDB.fallback_font, Vector2(-8.0, 4.0), glyph, HORIZONTAL_ALIGNMENT_CENTER, 16.0, 11, Color("20180c"))


func _label(text: String, y: float) -> void:
	var size := ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
	draw_rect(Rect2(-size.x / 2.0 - 6.0, y - 13.0, size.x + 12.0, 18.0), Color(0.08, 0.055, 0.024, 0.8))
	draw_string(ThemeDB.fallback_font, Vector2(-size.x / 2.0, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("ffe9a0"))
