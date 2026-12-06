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


func _hotbar_rect() -> Rect2:
	return Rect2(280.0, H - 98.0, 400.0, 86.0)


func _unhandled_input(event: InputEvent) -> void:
	if Game.state != Game.State.PLAY:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var mpos := get_global_mouse_position()
		var pl = Game.player
		if _hotbar_rect().has_point(mpos) and is_instance_valid(pl):
			var idx := int((mpos.x - 286.0) / 39.0)
			if idx >= 0 and idx < 10:
				pl.select_weapon(idx)
				get_viewport().set_input_as_handled()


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
	_center("10 уровней · 3 жизни · 3 босса: Лукашенко, Зомби-масса и Колосс", 172.0, 15, Color("8a6f3c"))
	var rows := [
		"Уровень старта: %d" % Game.start_level,
		"Скин: %s" % Game.SKINS[Game.skin_index].name,
		"Сложность: %s" % ("ХАРДКОР" if Game.hardcore else "Норма"),
		"Режим: %s" % Game.MODES[Game.game_mode],
	]
	for i in rows.size():
		var sel: bool = i == Game.menu_row
		var col := Color("ffe9a0") if sel else Color("c7b48a")
		var text: String = rows[i]
		if sel:
			text = "· " + text + " ·"
		_center(text, 225.0 + i * 30.0, 17, col)
	_center("W/S — строка   A/D — изменить   ENTER — старт", 358.0, 13, Color("8a6f3c"))
	var lines := [
		"WASD — движение · мышь — прицел · ЛКМ — огонь",
		"R — перезарядка · E — подобрать · 1 — консервы · 2 — рыба · 3 — аптечка",
"ПРОБЕЛ — супер-сила: −20 HP, мощнее с уровнем, не бьёт боссов",
		"Хиллеры лечат стаю, маги травят, бомберы взрываются, броневики держат удар.",
		"На 3-м уровне — зомбарь Лукашенко с картошкой, на 5-м — Зомби-масса, на 10-м — Колосс.",
		"Игрок 2 (арена): стрелки · / — огонь · . — перезарядка · , — подобрать · M — супер",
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
	var boots_txt := "Ботинки +%d%%" % (p.boots_count * int(p.boots_bonus_pct)) if p.boots_count > 0 else "ботинок нет"
	draw_string(font, Vector2(lx + 8.0, ly + 82.0), "Уровень %d/%d · %s" % [Game.life, Game.BOSS_LIFE, boots_txt], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("c7b48a"))

	var rx := W - 232.0
	_panel(Rect2(rx, ly, 220.0, 86.0))
	if p.has_rifle:
		var wname: String = p.weapon().name
		var ammo_text := "ПЕРЕЗАРЯДКА…" if p.reloading > 0.0 else "%s  %d/%d" % [wname, p.cur_mag(), p.reserve]
		draw_string(font, Vector2(rx, ly + 22.0), ammo_text, HORIZONTAL_ALIGNMENT_CENTER, 220.0, 14, Color("ffe9a0"))
		_item_icon("canned", Vector2(rx + 34.0, ly + 52.0), p.inv_canned, "1")
		_item_icon("fish", Vector2(rx + 108.0, ly + 52.0), p.inv_fish, "2")
		_item_icon("medkit", Vector2(rx + 182.0, ly + 52.0), p.inv_medkit, "3")
	else:
		draw_string(font, Vector2(rx, ly + 30.0), "Найди ружьё", HORIZONTAL_ALIGNMENT_CENTER, 220.0, 14, Color("f2e4c0"))
		draw_string(font, Vector2(rx, ly + 52.0), "(жёлтая метка E)", HORIZONTAL_ALIGNMENT_CENTER, 220.0, 12, Color("f2e4c0"))
	draw_string(font, Vector2(rx, ly + 80.0), "Жизни: %d/%d · Смертей: %d" % [Game.lives_left, Game.MAX_LIVES, Game.deaths], HORIZONTAL_ALIGNMENT_CENTER, 220.0, 12, Color("c7b48a"))

	_draw_hotbar(p)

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
	if Game.anomaly_type != "":
		var apulse := 0.5 + 0.5 * sin(t * 6.0)
		var ap := Rect2(W / 2.0 - 170.0, 100.0, 340.0, 22.0)
		draw_rect(ap, Color(0.2, 0.04, 0.04, 0.75))
		draw_rect(ap, Color(1.0, 0.25, 0.2, 0.4 + 0.4 * apulse), false, 2.0)
		draw_string(font, Vector2(W / 2.0 - 170.0, 116.0), "!! АНОМАЛИЯ: %s (%d с)" % [Game.anomaly_name, int(ceil(Game.anomaly_t))], HORIZONTAL_ALIGNMENT_CENTER, 340.0, 13, Color("ffb0a0"))

	for i in Game.messages.size():
		var m: Dictionary = Game.messages[i]
		var mc: Color = m.color
		mc.a = clampf(m.t / 60.0, 0.0, 1.0)
		draw_string(font, Vector2(14.0, H - 118.0 - (Game.messages.size() - 1 - i) * 18.0), m.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, mc)

	if p.poison_time > 0.0:
		var pulse := 0.18 + sin(t * 18.0) * 0.08
		draw_rect(Rect2(0.0, 0.0, W, H), Color(0.23, 0.63, 0.16, pulse))
		_center("ОТРАВЛЕНИЕ!", 90.0, 22, Color("c8ffc0"))
	if p.burn_time > 0.0:
		var pulse2 := 0.16 + sin(t * 22.0) * 0.08
		draw_rect(Rect2(0.0, 0.0, W, H), Color(0.85, 0.35, 0.05, pulse2))
		_center("ГОРИШЬ!", 64.0, 22, Color("ffd8a0"))
	if p.slow_time > 0.0:
		var pulse3 := 0.14 + sin(t * 14.0) * 0.07
		draw_rect(Rect2(0.0, 0.0, W, H), Color(0.2, 0.45, 0.85, pulse3))
		_center("ЗАМЕДЛЕНИЕ!", 116.0, 20, Color("b0dcff"))


func _draw_hotbar(p) -> void:
	var hb := _hotbar_rect()
	_panel(hb)
	draw_string(font, Vector2(hb.position.x + 6.0, hb.position.y + 14.0), "ОРУЖИЕ (Q/E, колесо или клик)", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("8a6f3c"))
	var cur_name: String = p.weapon().name if p.has_rifle else "—"
	draw_string(font, Vector2(hb.position.x + hb.size.x - 6.0, hb.position.y + 14.0), cur_name, HORIZONTAL_ALIGNMENT_RIGHT, -1, 11, Color("ffe9a0"))
	for i in 10:
		var slot := Rect2(hb.position.x + 6.0 + i * 39.0, hb.position.y + 20.0, 36.0, 28.0)
		var locked: bool = i >= p.weapons_unlocked
		var selected: bool = i == p.weapon_index and p.has_rifle
		var bg := Color("5a4516") if selected else Color(0.16, 0.13, 0.07, 0.9)
		if locked:
			bg = Color(0.08, 0.07, 0.05, 0.6)
		draw_rect(slot, bg)
		var border := Color("ffe9a0") if selected else Color(0.35, 0.28, 0.15, 1.0)
		draw_rect(slot, border, false, 1.5)
		var label := str((i + 1) % 10) if i < p.weapons_unlocked else "✕"
		draw_string(font, Vector2(slot.position.x, slot.position.y + 19.0), label, HORIZONTAL_ALIGNMENT_CENTER, 36.0, 13, Color("f2e4c0") if not locked else Color(0.4, 0.36, 0.3, 0.7))
		if i < p.reload_left.size() and p.reload_left[i] > 0.0:
			var rl = Game.WEAPONS[i].get("reload")
			var prog := 1.0 - clampf(p.reload_left[i] / float(rl if rl != null else 15.0), 0.0, 1.0)
			draw_rect(Rect2(slot.position.x, slot.position.y + slot.size.y - 5.0, slot.size.x, 3.0), Color(0.0, 0.0, 0.0, 0.5))
			draw_rect(Rect2(slot.position.x, slot.position.y + slot.size.y - 5.0, slot.size.x * prog, 3.0), Color("ffe9a0"))
	_item_icon("canned", Vector2(hb.position.x + 28.0, hb.position.y + 66.0), p.inv_canned, "1")
	_item_icon("fish", Vector2(hb.position.x + 106.0, hb.position.y + 66.0), p.inv_fish, "2")
	_item_icon("medkit", Vector2(hb.position.x + 184.0, hb.position.y + 66.0), p.inv_medkit, "3")
	_item_icon("ammo", Vector2(hb.position.x + 282.0, hb.position.y + 66.0), p.reserve, "")


func _item_icon(kind: String, pos: Vector2, count: int, key_label: String) -> void:
	draw_string(font, Vector2(pos.x + 12.0, pos.y + 4.0), "x%d" % count, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("f2e4c0") if count > 0 else Color(0.5, 0.45, 0.35))
	if key_label != "":
		draw_string(font, Vector2(pos.x - 8.0, pos.y + 15.0), "[" + key_label + "]", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.55, 0.47, 0.3))
	var a := 1.0 if count > 0 else 0.35
	match kind:
		"canned":
			draw_rect(Rect2(pos.x - 5.0, pos.y - 7.0, 10.0, 14.0), Color(0.6, 0.64, 0.68, a))
			draw_rect(Rect2(pos.x - 5.0, pos.y - 2.0, 10.0, 5.0), Color(0.72, 0.27, 0.18, a))
			draw_rect(Rect2(pos.x - 5.5, pos.y - 8.0, 11.0, 2.0), Color(0.78, 0.8, 0.83, a))
		"fish":
			draw_polygon(PackedVector2Array([Vector2(pos.x - 8.0, pos.y), Vector2(pos.x - 4.0, pos.y - 4.0), Vector2(pos.x + 6.0, pos.y - 3.0), Vector2(pos.x + 9.0, pos.y), Vector2(pos.x + 6.0, pos.y + 3.0), Vector2(pos.x - 4.0, pos.y + 4.0)]), PackedColorArray([Color(0.44, 0.64, 0.78, a), Color(0.56, 0.72, 0.85, a), Color(0.44, 0.64, 0.78, a), Color(0.44, 0.64, 0.78, a), Color(0.56, 0.72, 0.85, a), Color(0.44, 0.64, 0.78, a)]))
			draw_polygon(PackedVector2Array([Vector2(pos.x - 8.0, pos.y), Vector2(pos.x - 12.0, pos.y - 3.0), Vector2(pos.x - 12.0, pos.y + 3.0)]), PackedColorArray([Color(0.35, 0.54, 0.69, a), Color(0.35, 0.54, 0.69, a), Color(0.35, 0.54, 0.69, a)]))
			draw_circle(Vector2(pos.x + 5.0, pos.y - 1.0), 1.0, Color(0.1, 0.1, 0.1, a))
		"medkit":
			draw_rect(Rect2(pos.x - 8.0, pos.y - 6.0, 16.0, 12.0), Color(0.91, 0.91, 0.91, a))
			draw_rect(Rect2(pos.x - 8.0, pos.y - 6.0, 16.0, 12.0), Color(0.56, 0.56, 0.56, a), false, 1.0)
			draw_rect(Rect2(pos.x - 1.5, pos.y - 4.5, 3.0, 9.0), Color(0.8, 0.2, 0.2, a))
			draw_rect(Rect2(pos.x - 4.5, pos.y - 1.5, 9.0, 3.0), Color(0.8, 0.2, 0.2, a))
		"ammo":
			draw_rect(Rect2(pos.x - 8.0, pos.y - 2.0, 16.0, 7.0), Color(0.24, 0.29, 0.18, a))
			draw_rect(Rect2(pos.x - 8.0, pos.y, 16.0, 2.0), Color(0.78, 0.63, 0.23, a))
			for k in 3:
				draw_rect(Rect2(pos.x - 6.0 + k * 5.0, pos.y - 7.0, 2.5, 5.0), Color(0.78, 0.63, 0.23, a))
		"boots":
			draw_rect(Rect2(pos.x - 8.0, pos.y - 6.0, 6.0, 8.0), Color(0.54, 0.35, 0.16, a))
			draw_rect(Rect2(pos.x + 2.0, pos.y - 6.0, 6.0, 8.0), Color(0.54, 0.35, 0.16, a))
			draw_rect(Rect2(pos.x - 9.0, pos.y + 2.0, 8.0, 3.0), Color(0.36, 0.24, 0.11, a))
			draw_rect(Rect2(pos.x + 1.0, pos.y + 2.0, 8.0, 3.0), Color(0.36, 0.24, 0.11, a))


func _draw_death() -> void:
	draw_rect(Rect2(0.0, 0.0, W, H), Color(0.16, 0.016, 0.016, 0.72))
	_center("ТЫ ПОГИБ", 240.0, 44, Color("ff5a4a"))
	_center("Причина: " + Game.last_death_cause, 295.0, 16, Color("e8b0a0"))
	_center("Но пустошь не отпускает. Придёт другой. И другой.", 345.0, 15, Color("c7b48a"))
	_center("Зомби стали слабее на 5%  (всего −" + str(Game.weaken_pct()) + "%)", 385.0, 15, Color("9adf8a"))
	_center("Осталось жизней: %d из %d" % [Game.lives_left, Game.MAX_LIVES], 420.0, 15, Color("ffe9a0"))
	if _blink():
		_center("[ ENTER — новая жизнь ]", 470.0, 18, Color("e8d5a8"))


func _draw_gameover() -> void:
	draw_rect(Rect2(0.0, 0.0, W, H), Color(0.09, 0.02, 0.02, 0.85))
	if Game.game_mode == 2:
		_center("ПОБЕДИЛ ИГРОК %d" % Game.arena_winner, 240.0, 48, Color("ffe9a0"))
		_center("Причина: " + Game.last_death_cause, 310.0, 16, Color("e8b0a0"))
		if _blink():
			_center("[ ENTER — в меню ]", 470.0, 18, Color("e8d5a8"))
		return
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
