extends Node2D

## HUD: панели HP/опыта и инвентаря внизу экрана, волна сверху,
## оверлеи меню, сюжета, смерти, зачистки и финала.

const W := 960.0
const H := 640.0

var t := 0.0

@onready var font: Font = ThemeDB.fallback_font


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _blink() -> bool:
	return fmod(t, 1.0) < 0.66


func _center(text: String, y: float, size: int, color: Color) -> void:
	draw_string(font, Vector2(0.0, y), text, HORIZONTAL_ALIGNMENT_CENTER, W, size, color)


func _panel(rect: Rect2) -> void:
	draw_rect(rect, Color(0.08, 0.055, 0.024, 0.75))


func _draw() -> void:
	match Game.state:
		Game.State.MENU:
			_draw_menu()
		Game.State.STORY:
			_draw_story()
		Game.State.PLAY:
			_draw_play_hud()
		Game.State.DEATH:
			_draw_play_hud()
			_draw_death()
		Game.State.INTERLUDE:
			_draw_play_hud()
			_draw_interlude()
		Game.State.GAMEOVER:
			_draw_gameover()
		Game.State.ENDING:
			_draw_ending()


func _draw_menu() -> void:
	draw_rect(Rect2(0.0, 0.0, W, H), Color(0.04, 0.03, 0.015, 0.72))
	_center("ПУСТОШЬ ПОМНИТ", 130.0, 48, Color("c8a03a"))
	_center("10 уровней · 12 жизней · зомбарь Лукашенко ждёт в конце", 172.0, 15, Color("8a6f3c"))
	var rows := [
		"Уровень старта: %d" % Game.start_level,
		"Скин: %s" % Game.SKINS[Game.skin_index].name,
		"Сложность: %s" % ("ХАРДКОР" if Game.hardcore else "Норма"),
	]
	for i in rows.size():
		var sel: bool = i == Game.menu_row
		var col := Color("ffe9a0") if sel else Color("c7b48a")
		var text: String = rows[i]
		if sel:
			text = "· " + text + " ·"
		_center(text, 225.0 + i * 34.0, 18, col)
	_center("W/S — строка   A/D — изменить   ENTER — старт", 345.0, 13, Color("8a6f3c"))
	var lines := [
		"WASD — движение · мышь — прицел · ЛКМ — огонь",
		"R — перезарядка · E — подобрать · 1 — консервы · 2 — рыба · 3 — аптечка",
		"Ходячие, бегуны, здоровяки, плевуны. На 10-м уровне — картошка.",
	]
	for i in lines.size():
		_center(lines[i], 400.0 + i * 26.0, 14, Color("c7b48a"))
	if _blink():
		_center("[ ENTER — начать ]", H - 50.0, 20, Color("e8d5a8"))


func _draw_story() -> void:
	draw_rect(Rect2(0.0, 0.0, W, H), Color("0d0b08"))
	_center("ПУСТОШЬ ПОМНИТ", 110.0, 26, Color("8a6f3c"))
	_center("— жизнь №%d —" % Game.life, 145.0, 14, Color("6b5a3e"))
	var shown := int(Game.story_chars)
	for i in Game.story_lines.size():
		if shown <= 0:
			break
		var line: String = Game.story_lines[i]
		var part := line.substr(0, mini(shown, line.length()))
		_center(part, 220.0 + i * 42.0, 17, Color("e8d5a8") if i == Game.story_lines.size() - 1 else Color("c7b48a"))
		shown -= line.length()
	if Game.story_done:
		if _blink():
			_center("[ ENTER — в пустошь ]", H - 70.0, 15, Color("8a6f3c"))
	else:
		_center("[ ENTER — пропустить ]", H - 70.0, 12, Color("5a4c34"))


func _draw_play_hud() -> void:
	if not is_instance_valid(Game.player):
		return
	var p = Game.player

	var lx := 12.0
	var ly := H - 98.0
	_panel(Rect2(lx, ly, 250.0, 86.0))
	draw_rect(Rect2(lx + 8.0, ly + 8.0, 234.0, 12.0), Color("3a2c16"))
	var hp_col := Color("6adf4a") if p.poison_time > 0.0 else (Color("ff3030") if p.hp <= 30.0 else Color("c04a3a"))
	draw_rect(Rect2(lx + 8.0, ly + 8.0, 234.0 * clampf(p.hp / p.max_hp, 0.0, 1.0), 12.0), hp_col)
	draw_string(font, Vector2(lx + 8.0, ly + 36.0), "HP %d/%d" % [maxi(0, ceili(p.hp)), int(p.max_hp)], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("f2e4c0"))
	draw_rect(Rect2(lx + 8.0, ly + 44.0, 234.0, 6.0), Color("2a3a16"))
	var frac := clampf(float(Game.player_xp) / float(Game.xp_needed()), 0.0, 1.0)
	draw_rect(Rect2(lx + 8.0, ly + 44.0, 234.0 * frac, 6.0), Color("8adf5a"))
	draw_string(font, Vector2(lx + 8.0, ly + 68.0), "Ур. %d · XP %d/%d · Убито: %d" % [Game.player_level, Game.player_xp, Game.xp_needed(), Game.total_kills], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("f2e4c0"))
	draw_string(font, Vector2(lx + 8.0, ly + 82.0), "Уровень %d из %d" % [Game.life, Game.BOSS_LIFE], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("c7b48a"))

	var rx := W - 232.0
	_panel(Rect2(rx, ly, 220.0, 86.0))
	if p.has_rifle:
		var ammo_text := "ПЕРЕЗАРЯДКА…" if p.reloading > 0.0 else "%d / %d" % [p.mag, p.reserve]
		draw_string(font, Vector2(rx, ly + 22.0), ammo_text, HORIZONTAL_ALIGNMENT_CENTER, 220.0, 15, Color("f2e4c0"))
		draw_string(font, Vector2(rx, ly + 44.0), "консервы x%d · рыба x%d" % [p.inv_canned, p.inv_fish], HORIZONTAL_ALIGNMENT_CENTER, 220.0, 12, Color("f2e4c0"))
		draw_string(font, Vector2(rx, ly + 62.0), "аптечка x%d (клавиша 3)" % p.inv_medkit, HORIZONTAL_ALIGNMENT_CENTER, 220.0, 12, Color("c0ffd0"))
	else:
		draw_string(font, Vector2(rx, ly + 30.0), "Найди ружьё", HORIZONTAL_ALIGNMENT_CENTER, 220.0, 14, Color("f2e4c0"))
		draw_string(font, Vector2(rx, ly + 52.0), "(жёлтая метка E)", HORIZONTAL_ALIGNMENT_CENTER, 220.0, 12, Color("f2e4c0"))
	draw_string(font, Vector2(rx, ly + 80.0), "Жизни: %d/%d · Смертей: %d" % [Game.lives_left, Game.MAX_LIVES, Game.deaths], HORIZONTAL_ALIGNMENT_CENTER, 220.0, 12, Color("c7b48a"))

	var zw := 300.0
	_panel(Rect2(W / 2.0 - zw / 2.0, 12.0, zw, 24.0))
	var wtext := "Волна %d/%d · Убито: %d" % [Game.wave_index, Game.WAVES_PER_LIFE, Game.total_kills]
	draw_string(font, Vector2(W / 2.0 - zw / 2.0, 29.0), wtext, HORIZONTAL_ALIGNMENT_CENTER, zw, 13, Color("f2e4c0"))
	_panel(Rect2(W / 2.0 - zw / 2.0, 40.0, zw, 20.0))
	var ztext := "зомби ослаблены на " + str(Game.weaken_pct()) + "%" if Game.weaken < 1.0 else "зомби в полной силе"
	draw_string(font, Vector2(W / 2.0 - zw / 2.0, 54.0), ztext, HORIZONTAL_ALIGNMENT_CENTER, zw, 12, Color("9adf8a") if Game.weaken < 1.0 else Color("d0c090"))

	if is_instance_valid(Game.boss):
		var b = Game.boss
		_panel(Rect2(W / 2.0 - 210.0, 66.0, 420.0, 30.0))
		draw_rect(Rect2(W / 2.0 - 200.0, 72.0, 400.0, 12.0), Color("3a1616"))
		draw_rect(Rect2(W / 2.0 - 200.0, 72.0, 400.0 * clampf(b.hp / b.max_hp, 0.0, 1.0), 12.0), Color("c02020"))
		_center(str(b.display_name), 108.0, 13, Color("ffd0d0"))

	for i in Game.messages.size():
		var m: Dictionary = Game.messages[i]
		var mc: Color = m.color
		mc.a = clampf(m.t / 60.0, 0.0, 1.0)
		draw_string(font, Vector2(14.0, H - 118.0 - (Game.messages.size() - 1 - i) * 18.0), m.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, mc)

	if p.poison_time > 0.0:
		var pulse := 0.18 + sin(t * 18.0) * 0.08
		draw_rect(Rect2(0.0, 0.0, W, H), Color(0.23, 0.63, 0.16, pulse))
		_center("ОТРАВЛЕНИЕ!", 90.0, 22, Color("c8ffc0"))


func _draw_death() -> void:
	draw_rect(Rect2(0.0, 0.0, W, H), Color(0.16, 0.016, 0.016, 0.72))
	_center("ТЫ ПОГИБ", 240.0, 44, Color("ff5a4a"))
	_center("Причина: " + Game.last_death_cause, 295.0, 16, Color("e8b0a0"))
	_center("Но пустошь не отпускает. Придёт другой. И другой.", 345.0, 15, Color("c7b48a"))
	_center("Зомби стали слабее на 15%  (всего −" + str(Game.weaken_pct()) + "%)", 385.0, 15, Color("9adf8a"))
	_center("Осталось жизней: %d из %d" % [Game.lives_left, Game.MAX_LIVES], 420.0, 15, Color("ffe9a0"))
	if _blink():
		_center("[ ENTER — новая жизнь ]", 470.0, 18, Color("e8d5a8"))


func _draw_gameover() -> void:
	draw_rect(Rect2(0.0, 0.0, W, H), Color(0.09, 0.02, 0.02, 0.85))
	_center("ВСЕ ЖИЗНИ ИСЧЕРПАНЫ", 230.0, 44, Color("ff5a4a"))
	_center("Пустошь забрала все тела. Но вирус не умирает — он просто ждёт.", 295.0, 16, Color("c7b48a"))
	_center("Последняя причина: " + Game.last_death_cause, 335.0, 14, Color("e8b0a0"))
	_center("Убито: %d · Смертей: %d · Дошёл до уровня %d" % [Game.total_kills, Game.deaths, Game.life], 375.0, 15, Color("c7b48a"))
	_center("Подсказка: в меню можно выбрать уровень старта ближе к боссу.", 415.0, 13, Color("8a6f3c"))
	if _blink():
		_center("[ ENTER — в меню ]", 470.0, 18, Color("e8d5a8"))


func _draw_interlude() -> void:
	draw_rect(Rect2(0.0, 0.0, W, H), Color(0.04, 0.08, 0.024, 0.7))
	_center("ПУСТОШЬ ЗАЧИЩЕНА", 250.0, 36, Color("9adf8a"))
	_center("Ты выжил. Но тело изнашивается, а пустошь — бесконечна.", 310.0, 16, Color("c7b48a"))
	_center("Ты чувствуешь: впереди нечто худшее, чем все они вместе.", 345.0, 16, Color("c7b48a"))
	if _blink():
		_center("[ ENTER — дальше ]", 430.0, 18, Color("e8d5a8"))


func _draw_ending() -> void:
	draw_rect(Rect2(0.0, 0.0, W, H), Color("0d0b08"))
	var lines := Game.ending_lines()
	var y := 150.0
	var last := lines.size() - 1
	for i in mini(Game.end_line + 1, lines.size()):
		var text: String = lines[i]
		if i == Game.end_line:
			text = lines[i].substr(0, Game.end_chars)
		if text == "":
			y += 44.0
			continue
		if i == last - 1:
			_center(text, y, 40, Color("c04a3a"))
			y += 80.0
		else:
			_center(text, y, 18, Color("d8c9a0") if i >= 2 else Color("c7b48a"))
			y += 44.0
	if Game.end_line >= last and _blink():
		_center("[ ENTER — вернуться в начало ]", H - 60.0, 15, Color("8a6f3c"))
