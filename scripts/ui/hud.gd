extends Node2D

## HUD: скруглённые панели, иконки вместо текста, пауза, бафы по краям экрана.
## Правая панель удалена — патроны теперь под курсором, жизни слева.

const S := 1080.0 / 640.0
const W := 1920.0 / S
const H := 640.0

var t := 0.0
var shop_anim := 0.0
var _drag_slider := ""
var _hover_tag := ""
var shop_prev_bought := {}
var shop_flash := {}

@onready var font: Font = ThemeDB.fallback_font

## Прозрачные зоны нажатия поверх нарисованных кнопок магазина.
var shop_hit: Control = null
var shop_hits: Array = []


func _ready() -> void:
	_build_shop_hits()


## Настоящие Control-зоны: клик ловит GUI, а не ручная проверка координат.
func _build_shop_hits() -> void:
	shop_hit = Control.new()
	shop_hit.name = "ShopHits"
	shop_hit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shop_hit.visible = false
	add_child(shop_hit)
	for i in range(3):
		shop_hits.append(_make_shop_hit(func() -> void: _shop_buy(i)))
	shop_hits.append(_make_shop_hit(_shop_refresh))
	shop_hits.append(_make_shop_hit(_shop_continue))


func _make_shop_hit(cb: Callable) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.mouse_entered.connect(func() -> void: Sfx.play("ui_hover"))
	c.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			get_viewport().set_input_as_handled()
			cb.call())
	shop_hit.add_child(c)
	return c


## Зоны совпадают с нарисованными кнопками; видны только когда магазин открыт.
func _update_shop_hits() -> void:
	if shop_hit == null:
		return
	var on: bool = Game.state == Game.State.PLAY and Game.shop_open
	shop_hit.visible = on
	if not on:
		return
	for i in range(3):
		var r := _shop_buy_rect(i)
		shop_hits[i].position = r.position
		shop_hits[i].size = r.size
		shop_hits[i].mouse_filter = Control.MOUSE_FILTER_STOP
	var rr := _shop_refresh_rect()
	shop_hits[3].position = rr.position
	shop_hits[3].size = rr.size
	var rc := _shop_continue_rect()
	shop_hits[4].position = rc.position
	shop_hits[4].size = rc.size


func _shop_buy(i: int) -> void:
	if i < 0 or i >= Game.shop_items.size():
		return
	var mn = get_tree().get_first_node_in_group("main")
	if mn != null:
		mn.buy_shop_item(i)


func _shop_refresh() -> void:
	var mn = get_tree().get_first_node_in_group("main")
	if mn != null:
		mn.refresh_shop()


func _shop_continue() -> void:
	var mn = get_tree().get_first_node_in_group("main")
	if mn != null:
		mn.shop_continue()


func _process(delta: float) -> void:
	t += delta
	# Тактильный клик при наведении на кнопки паузы и шестерёнки.
	var tag := ""
	if Game.state == Game.State.PLAY and not Game.shop_open:
		var mp := to_local(get_global_mouse_position())
		if _pause_rect().has_point(mp):
			tag = "pause"
		elif _gear_rect().has_point(mp):
			tag = "gear"
	if tag != _hover_tag:
		_hover_tag = tag
		if tag != "":
			Sfx.play("ui_hover")
	if Game.shop_open:
		shop_anim = minf(1.0, shop_anim + delta * 3.5)
		for k in shop_flash.keys():
			shop_flash[k] = float(shop_flash[k]) - delta
			if float(shop_flash[k]) <= 0.0:
				shop_flash.erase(k)
	else:
		shop_anim = 0.0
		shop_prev_bought.clear()
	_update_shop_hits()
	queue_redraw()


func _blink() -> bool:
	return fmod(t, 1.0) < 0.66


func _hotbar_rect() -> Rect2:
	return Rect2(W / 2.0 - 200.0, H - 98.0, 400.0, 86.0)


func _pause_rect() -> Rect2:
	return Rect2(W - 56.0, 12.0, 44.0, 36.0)


## Ползунки громкости в меню паузы.
func _music_slider_rect() -> Rect2:
	return Rect2(W / 2.0 - 160.0, H / 2.0 - 18.0, 320.0, 14.0)


func _sfx_slider_rect() -> Rect2:
	return Rect2(W / 2.0 - 160.0, H / 2.0 + 30.0, 320.0, 14.0)


func _gear_rect() -> Rect2:
	return Rect2(W - 108.0, 12.0, 44.0, 36.0)


func _net_leave_rect() -> Rect2:
	return Rect2(W / 2.0 - 140.0, H / 2.0 + 58.0, 280.0, 34.0)


func _unhandled_input(event: InputEvent) -> void:
	if Game.state != Game.State.PLAY:
		return
	var mpos := to_local(get_global_mouse_position())
	if Game.paused:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				if _music_slider_rect().grow(8.0).has_point(mpos):
					_drag_slider = "music"
					_apply_slider("music", mpos.x)
					get_viewport().set_input_as_handled()
					return
				if _sfx_slider_rect().grow(8.0).has_point(mpos):
					_drag_slider = "sfx"
					_apply_slider("sfx", mpos.x)
					get_viewport().set_input_as_handled()
					return
			else:
				_drag_slider = ""
		elif event is InputEventMouseMotion and _drag_slider != "":
			_apply_slider(_drag_slider, mpos.x)
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _pause_rect().has_point(mpos):
			if Game.net_active:
				var mn = get_tree().get_first_node_in_group("main")
				if mn != null:
					mn.request_pause_toggle()
			else:
				Game.paused = not Game.paused
			Sfx.play("ui")
			get_viewport().set_input_as_handled()
			return
		if Game.net_active and Game.paused and _net_leave_rect().has_point(mpos):
			var mn2 = get_tree().get_first_node_in_group("main")
			if mn2 != null:
				mn2.request_leave_session()
			Sfx.play("ui")
			get_viewport().set_input_as_handled()
			return
		if _gear_rect().has_point(mpos):
			for dp in get_tree().get_nodes_in_group("debug_panel"):
				dp.toggle()
				Sfx.play("ui")
				get_viewport().set_input_as_handled()
				return
		var pl = Game.player
		if _hotbar_rect().has_point(mpos) and is_instance_valid(pl):
			var idx := int((mpos.x - _hotbar_rect().position.x - 6.0) / 39.0)
			if idx >= 0 and idx < 10:
				pl.select_weapon(idx)
				Sfx.play("ui")
				get_viewport().set_input_as_handled()


func _apply_slider(kind: String, x: float) -> void:
	var r := _music_slider_rect() if kind == "music" else _sfx_slider_rect()
	var v := clampf((x - r.position.x) / r.size.x, 0.0, 1.0)
	if kind == "music":
		Sfx.set_music_volume(v)
	else:
		Sfx.set_sfx_volume(v)


## Два ползунка с подписями и мгновенным сохранением.
func _draw_volume_sliders() -> void:
	_draw_one_slider(_music_slider_rect(), "Музыка", Sfx.music_volume)
	_draw_one_slider(_sfx_slider_rect(), "Звуки", Sfx.sfx_volume)


func _draw_one_slider(r: Rect2, label: String, v: float) -> void:
	draw_string(font, Vector2(r.position.x, r.position.y - 8.0), "%s — %d%%" % [label, int(round(v * 100.0))], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("e8d5a8"))
	_rrect(Rect2(r.position, r.size), 7.0, Color(0.16, 0.12, 0.07, 0.95))
	_rrect(Rect2(r.position, Vector2(r.size.x * v, r.size.y)), 7.0, Color("e8b62a"))
	draw_circle(Vector2(r.position.x + r.size.x * v, r.position.y + r.size.y * 0.5), 8.0, Color("ffe08a"))


func _center(text: String, y: float, size: int, color: Color) -> void:
	draw_string(font, Vector2(0.0, y), text, HORIZONTAL_ALIGNMENT_CENTER, W, size, color)


func _rrect(rect: Rect2, r: float, col: Color) -> void:
	r = minf(r, minf(rect.size.x, rect.size.y) * 0.5)
	var pts := PackedVector2Array()
	var cs := [
		[rect.position + Vector2(r, r), PI],
		[rect.position + Vector2(rect.size.x - r, r), PI * 1.5],
		[rect.position + Vector2(rect.size.x - r, rect.size.y - r), 0.0],
		[rect.position + Vector2(r, rect.size.y - r), PI * 0.5],
	]
	for c in cs:
		for k in 5:
			var a: float = c[1] + PI * 0.5 * float(k) / 4.0
			pts.append(c[0] + Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(pts, col)


func _rrect_line(rect: Rect2, r: float, col: Color, width: float) -> void:
	r = minf(r, minf(rect.size.x, rect.size.y) * 0.5)
	var pts := PackedVector2Array()
	var cs := [
		[rect.position + Vector2(r, r), PI],
		[rect.position + Vector2(rect.size.x - r, r), PI * 1.5],
		[rect.position + Vector2(rect.size.x - r, rect.size.y - r), 0.0],
		[rect.position + Vector2(r, rect.size.y - r), PI * 0.5],
	]
	for c in cs:
		for k in 5:
			var a: float = c[1] + PI * 0.5 * float(k) / 4.0
			pts.append(c[0] + Vector2(cos(a), sin(a)) * r)
	pts.append(pts[0])
	draw_polyline(pts, col, width)


func _panel(rect: Rect2) -> void:
	_rrect(rect, 10.0, Color(0.08, 0.055, 0.024, 0.78))


func _draw() -> void:
	if Game.state == Game.State.PLAY and Game.shop_open:
		_draw_play_hud()
		_draw_shop()
		return
	match Game.state:
		Game.State.MENU:
			_draw_menu()
		Game.State.LOBBY:
			_draw_lobby()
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


func _gun_parts(idx: int) -> Array:
	match idx:
		0:
			return [
				{"p": [Vector2(2, -3), Vector2(26, -3), Vector2(26, 1), Vector2(2, 1)], "c": Color("9aa3ad")},
				{"p": [Vector2(2, 1), Vector2(9, 1), Vector2(8, 9), Vector2(1, 9)], "c": Color("4a4f57")},
			]
		1:
			return [
				{"p": [Vector2(4, -4), Vector2(34, -4), Vector2(34, -1), Vector2(4, -1)], "c": Color("5c6470")},
				{"p": [Vector2(4, 0), Vector2(34, 0), Vector2(34, 3), Vector2(4, 3)], "c": Color("5c6470")},
				{"p": [Vector2(2, 3), Vector2(14, 3), Vector2(12, 11), Vector2(0, 11)], "c": Color("8a5a33")},
			]
		2:
			return [
				{"p": [Vector2(2, -3), Vector2(32, -3), Vector2(32, 1), Vector2(2, 1)], "c": Color("3f4650")},
				{"p": [Vector2(8, 1), Vector2(14, 1), Vector2(12, 13), Vector2(6, 13)], "c": Color("2e333b")},
				{"p": [Vector2(0, 1), Vector2(8, 1), Vector2(6, 9), Vector2(-4, 9)], "c": Color("8a5a33")},
			]
		3:
			return [
				{"p": [Vector2(2, -2), Vector2(42, -2), Vector2(42, 1), Vector2(2, 1)], "c": Color("6b4a2f")},
				{"p": [Vector2(10, -7), Vector2(24, -7), Vector2(24, -3), Vector2(10, -3)], "c": Color("2a2e35")},
				{"p": [Vector2(2, 1), Vector2(10, 1), Vector2(9, 8), Vector2(1, 8)], "c": Color("4a3524")},
			]
		4:
			return [
				{"p": [Vector2(2, -4), Vector2(36, -4), Vector2(36, 2), Vector2(2, 2)], "c": Color("454c55")},
				{"p": [Vector2(14, -6), Vector2(24, -6), Vector2(24, -4), Vector2(14, -4)], "c": Color("6d7683")},
				{"p": [Vector2(2, 2), Vector2(10, 2), Vector2(9, 10), Vector2(1, 10)], "c": Color("33383f")},
			]
		5:
			return [
				{"p": [Vector2(0, -5), Vector2(30, -5), Vector2(30, 3), Vector2(0, 3)], "c": Color("4e5741")},
				{"p": [Vector2(30, -3), Vector2(36, -3), Vector2(36, 1), Vector2(30, 1)], "c": Color("2f3529")},
				{"p": [Vector2(2, 3), Vector2(10, 3), Vector2(9, 10), Vector2(1, 10)], "c": Color("3a4031")},
			]
		6:
			return [
				{"p": [Vector2(2, -3), Vector2(28, -3), Vector2(28, 1), Vector2(2, 1)], "c": Color("3c4450")},
				{"p": [Vector2(12, -9), Vector2(18, -9), Vector2(18, -3), Vector2(12, -3)], "c": Color("7fdfff")},
				{"p": [Vector2(22, -8), Vector2(27, -8), Vector2(27, -3), Vector2(22, -3)], "c": Color("7fdfff")},
				{"p": [Vector2(2, 1), Vector2(9, 1), Vector2(8, 9), Vector2(1, 9)], "c": Color("2b303a")},
			]
		7:
			return [
				{"p": [Vector2(4, -5), Vector2(38, -5), Vector2(38, 2), Vector2(4, 2)], "c": Color("2f343c")},
				{"p": [Vector2(38, -4), Vector2(46, -4), Vector2(46, 1), Vector2(38, 1)], "c": Color("23272e")},
				{"p": [Vector2(6, 2), Vector2(14, 2), Vector2(13, 11), Vector2(5, 11)], "c": Color("454c55")},
			]
		8:
			return [
				{"p": [Vector2(2, -4), Vector2(40, -4), Vector2(40, 0), Vector2(2, 0)], "c": Color("8f7fe8")},
				{"p": [Vector2(2, 1), Vector2(40, 1), Vector2(40, 5), Vector2(2, 5)], "c": Color("6c5cd6")},
				{"p": [Vector2(40, -5), Vector2(48, -2.5), Vector2(40, 0)], "c": Color("d9ccff")},
			]
	return [
		{"p": [Vector2(0, -6), Vector2(34, -6), Vector2(34, 4), Vector2(0, 4)], "c": Color("55603f")},
		{"p": [Vector2(34, -3), Vector2(44, -3), Vector2(44, 1), Vector2(34, 1)], "c": Color("3c452e")},
		{"p": [Vector2(30, -10), Vector2(38, -10), Vector2(38, -6), Vector2(30, -6)], "c": Color("c94f4f")},
	]


## Своя иконка оружия (custom/<имя оружия>.png); false — если картинки нет.
## Картинка вписывается в рамку max_h × max_w, поэтому не выходит за слот.
func _custom_weapon_icon(idx: int, center: Vector2, max_h: float, max_w := 100000.0) -> bool:
	if idx < 0 or idx >= Game.WEAPONS.size():
		return false
	var tex := Game.custom_tex(Game.weapon_slug(idx))
	if tex == null:
		return false
	var tw := maxf(1.0, float(tex.get_width()))
	var th := maxf(1.0, float(tex.get_height()))
	var k := minf(max_h / th, max_w / tw)
	var w := tw * k
	var h := th * k
	draw_texture_rect(tex, Rect2(center - Vector2(w * 0.5, h * 0.5), Vector2(w, h)), false)
	return true


func _weapon_icon(idx: int, center: Vector2, scl: float) -> void:
	for part in _gun_parts(idx):
		var pts := PackedVector2Array()
		for v in part.p:
			pts.append(center + (Vector2(v.x, v.y) - Vector2(24.0, 1.5)) * scl)
		draw_colored_polygon(pts, part.c)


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
		var pill := Rect2(W / 2.0 - 190.0, 205.0 + i * 30.0, 380.0, 26.0)
		if sel:
			_rrect(pill, 13.0, Color(0.35, 0.27, 0.09, 0.85))
			_rrect_line(pill, 13.0, Color("ffe9a0"), 1.5)
		_center(rows[i], 224.0 + i * 30.0, 17, col)
	_center("W/S — строка   A/D — изменить   ENTER — старт", 356.0, 13, Color("8a6f3c"))
	if Game.SKINS[Game.skin_index].get("custom", false):
		var ok := Game.custom_skin != null
		_center("Свой скин: " + Game.custom_skin_status(), 378.0, 13, Color("9adf8a") if ok else Color("ff8060"))
	else:
		_center("Свои картинки: %d найдено — имена файлов в custom/СПИСОК КАРТИНОК.txt" % Game.custom_files_found(), 378.0, 13, Color("c7b48a"))
	if Game.SKINS[Game.skin_index].get("custom", false) and Game.custom_skin != null:
		var tex := Game.custom_skin
		var tw := float(tex.get_width())
		var th := float(maxf(1.0, float(tex.get_height())))
		var ph := 44.0
		var pw := tw * ph / th
		draw_texture_rect(tex, Rect2(W - 70.0 - pw, 205.0, pw, ph), false, Color.WHITE)
	var lines := [
		"WASD — движение · мышь — прицел · ЛКМ — огонь · R — перезарядка · E — подобрать",
		"ПРОБЕЛ — супер-сила · 1/2/3 — еда и аптечка · ESC — пауза",
		"Хиллеры лечат, маги травят, бомберы взрываются, броневики держат удар.",
		"На 3-м — Лукашенко, на 5-м — Зомби-масса, на 10-м — Колосс. Запоминай комбо!",
	]
	for i in lines.size():
		_center(lines[i], 396.0 + i * 26.0, 14, Color("c7b48a"))
	if _blink():
		_center("[ ENTER — начать ]", H - 50.0, 20, Color("e8d5a8"))


## Лобби кооператива: выбор роли, панель хоста, панель клиента.
func _draw_lobby() -> void:
	draw_rect(Rect2(0.0, 0.0, W, H), Color(0.04, 0.03, 0.015, 0.9))
	_center("КООПЕРАТИВ (2 ИГРОКА)", 90.0, 34, Color("c8a03a"))
	var pan := Rect2(W / 2.0 - 250.0, 130.0, 500.0, 380.0)
	_panel(pan)
	_rrect_line(pan, 12.0, Color("6b5a3e"), 2.0)
	if Net.active:
		if Net.is_host():
			_center("ПАНЕЛЬ ХОСТА", 170.0, 20, Color("ffe9a0"))
			_center("Ваш адрес (продиктуйте напарнику):", 215.0, 14, Color("c7b48a"))
			_center(Net.host_address_line(), 250.0, 24, Color("9adf8a"))
			var extra := ""
			for a in Net.local_addresses():
				if a != Net.host_address_line().split(":")[0]:
					extra += "  " + a
			if extra != "":
				_center("Также: " + extra.strip_edges(), 280.0, 12, Color("8a6f3c"))
			_center("Порт: %d (UDP)" % Net.lobby_port, 306.0, 13, Color("8a6f3c"))
			if Net.client_id() == 0:
				_center("Не подключается? Разрешите Godot в брандмауэре хоста", 328.0, 11, Color("c78a6a"))
				_center("и попробуйте каждый адрес из списка «Также».", 344.0, 11, Color("c78a6a"))
			_center(Net.lobby_status, 368.0, 15, Color("ffe9a0") if _blink() else Color("c7b48a"))
			if Net.client_id() > 0:
				_center("[ ENTER — начать матч ]", 400.0, 18, Color("9adf8a") if _blink() else Color("6adf4a"))
			_center("ESC — отмена", 430.0, 12, Color("6b5a3e"))
		else:
			_center("ПАНЕЛЬ КЛИЕНТА", 170.0, 20, Color("ffe9a0"))
			_center("Соединение установлено. Ожидание старта матча…", 230.0, 15, Color("ffe9a0") if _blink() else Color("c7b48a"))
			_center("ESC — отключиться", 430.0, 12, Color("6b5a3e"))
		_center(Net.lobby_error, H - 60.0, 14, Color("ff8060"))
		return
	if Net.lobby_role == 0:
		_center("Выберите роль (W/S), затем ENTER:", 200.0, 16, Color("c7b48a"))
		var roles := ["ХОСТ — создать игру", "КЛИЕНТ — подключиться к хосту"]
		for i in roles.size():
			_center(roles[i], 260.0 + i * 44.0, 19, Color("ffe9a0") if _blink() else Color("c7b48a"))
		_center("ESC — назад в меню", 430.0, 12, Color("6b5a3e"))
	elif Net.lobby_role == 1:
		_center("ПАНЕЛЬ ХОСТА", 200.0, 20, Color("ffe9a0"))
		_center("[ ENTER — создать игру на порту %d ]" % Net.lobby_port, 280.0, 17, Color("9adf8a") if _blink() else Color("6adf4a"))
		_center("ESC — назад", 430.0, 12, Color("6b5a3e"))
	else:
		_center("ПАНЕЛЬ КЛИЕНТА", 200.0, 20, Color("ffe9a0"))
		_center("IP хоста (введите цифры и точки):", 250.0, 14, Color("c7b48a"))
		var ipd := Rect2(W / 2.0 - 180.0, 268.0, 360.0, 40.0)
		_rrect(ipd, 8.0, Color(0.02, 0.02, 0.02, 0.85))
		_rrect_line(ipd, 8.0, Color("ffe9a0"), 1.5)
		var cur := Net.lobby_ip + ("_" if _blink() else "")
		_center(cur, 294.0, 20, Color("9adf8a"))
		_center("Порт: %d · [ ENTER — подключиться ]" % Net.lobby_port, 350.0, 15, Color("ffe9a0") if _blink() else Color("c7b48a"))
		_center("Для двух окон на одном ПК введите 127.0.0.1", 380.0, 12, Color("8a6f3c"))
		_center("Хост должен сначала создать игру, затем вы подключаетесь", 398.0, 11, Color("c78a6a"))
		_center("ESC — назад", 430.0, 12, Color("6b5a3e"))
	if Net.lobby_error != "":
		_center(Net.lobby_error, H - 40.0, 14, Color("ff8060"))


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

	_panel(Rect2(12.0, 12.0, 96.0, 30.0))
	draw_circle(Vector2(30.0, 27.0), 8.0, Color("e8b62a"))
	draw_arc(Vector2(30.0, 27.0), 8.0, 0.0, TAU, 16, Color("9a7414"), 1.5)
	draw_circle(Vector2(27.5, 24.5), 2.5, Color("ffe08a"))
	draw_string(font, Vector2(44.0, 32.0), str(p.coins()), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("ffd257"))

	var lx := 12.0
	var ly := H - 98.0
	_panel(Rect2(lx, ly, 250.0, 86.0))
	_rrect(Rect2(lx + 8.0, ly + 8.0, 234.0, 12.0), 6.0, Color("3a2c16"))
	var hp_col := Color("6adf4a") if p.poison_time > 0.0 else (Color("ff3030") if p.hp <= 30.0 else Color("c04a3a"))
	_rrect(Rect2(lx + 8.0, ly + 8.0, 234.0 * clampf(p.hp / p.max_hp, 0.0, 1.0), 12.0), 6.0, hp_col)
	draw_string(font, Vector2(lx + 8.0, ly + 36.0), "HP %d/%d" % [maxi(0, ceili(p.hp)), int(p.max_hp)], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("f2e4c0"))
	_rrect(Rect2(lx + 8.0, ly + 44.0, 234.0, 6.0), 3.0, Color("2a3a16"))
	var frac := clampf(float(Game.player_xp) / float(Game.xp_needed()), 0.0, 1.0)
	_rrect(Rect2(lx + 8.0, ly + 44.0, 234.0 * frac, 6.0), 3.0, Color("8adf5a"))
	draw_string(font, Vector2(lx + 8.0, ly + 68.0), "Ур. %d · XP %d/%d · Убито: %d" % [Game.player_level, Game.player_xp, Game.xp_needed(), Game.total_kills], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("f2e4c0"))
	for k in Game.MAX_LIVES:
		var hx := lx + 16.0 + float(k) * 20.0
		var alive: bool = k < Game.lives_left
		var hcol := Color("ff4050") if alive else Color(0.3, 0.2, 0.18, 0.7)
		draw_circle(Vector2(hx, ly + 78.0), 5.0, hcol)
		draw_polygon(PackedVector2Array([Vector2(hx - 7.0, ly + 74.0), Vector2(hx, ly + 70.0), Vector2(hx + 7.0, ly + 74.0), Vector2(hx, ly + 83.0)]), PackedColorArray([hcol, hcol, hcol, hcol]))
	var boots_txt := "ботинки +%d%%" % (p.boots_count * int(p.boots_bonus_pct)) if p.boots_count > 0 else ""
	draw_string(font, Vector2(lx + 100.0, ly + 82.0), "Уровень %d/%d %s" % [Game.life, Game.BOSS_LIFE, boots_txt], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("c7b48a"))

	_draw_hotbar(p)
	_draw_pause_button()
	_draw_edge_buffs(p)

	var zw := 380.0
	_panel(Rect2(W / 2.0 - zw / 2.0, 12.0, zw, 24.0))
	var wtext := "%s · Волна %d/%d · Убито: %d" % [str(Game.loc().name), Game.wave_index, Game.WAVES_PER_LIFE, Game.total_kills]
	draw_string(font, Vector2(W / 2.0 - zw / 2.0, 29.0), wtext, HORIZONTAL_ALIGNMENT_CENTER, zw, 13, Color("f2e4c0"))
	_panel(Rect2(W / 2.0 - zw / 2.0, 40.0, zw, 20.0))
	var ztext := "зомби ослаблены на " + str(Game.weaken_pct()) + "%" if Game.weaken < 1.0 else "зомби в полной силе"
	draw_string(font, Vector2(W / 2.0 - zw / 2.0, 54.0), ztext, HORIZONTAL_ALIGNMENT_CENTER, zw, 12, Color("9adf8a") if Game.weaken < 1.0 else Color("d0c090"))

	if is_instance_valid(Game.boss):
		var b = Game.boss
		_panel(Rect2(W / 2.0 - 210.0, 66.0, 420.0, 30.0))
		_rrect(Rect2(W / 2.0 - 200.0, 72.0, 400.0, 12.0), 6.0, Color("3a1616"))
		_rrect(Rect2(W / 2.0 - 200.0, 72.0, 400.0 * clampf(b.hp / b.max_hp, 0.0, 1.0), 12.0), 6.0, Color("c02020"))
		_center(str(b.display_name), 108.0, 13, Color("ffd0d0"))
	if Game.anomaly_type != "":
		var apulse := 0.5 + 0.5 * sin(t * 6.0)
		var abad: bool = Game.anomaly_bad
		var acol := Color("ff5040") if abad else Color("6adf6a")
		var abg := Color(0.2, 0.04, 0.04, 0.75) if abad else Color(0.04, 0.18, 0.05, 0.75)
		var ap := Rect2(W / 2.0 - 170.0, 100.0, 340.0, 22.0)
		_rrect(ap, 11.0, abg)
		_rrect_line(ap, 11.0, Color(acol, 0.4 + 0.4 * apulse), 2.0)
		draw_string(font, Vector2(W / 2.0 - 170.0, 116.0), "!! АНОМАЛИЯ: %s (%d с)" % [Game.anomaly_name, int(ceil(Game.anomaly_t))], HORIZONTAL_ALIGNMENT_CENTER, 340.0, 13, Color("ffe0d0") if abad else Color("d0ffd0"))

	for i in Game.messages.size():
		var m: Dictionary = Game.messages[i]
		var mc: Color = m.color
		mc.a = clampf(m.t / 60.0, 0.0, 1.0)
		draw_string(font, Vector2(14.0, H - 118.0 - (Game.messages.size() - 1 - i) * 18.0), m.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, mc)

	if p.poison_time > 0.0:
		var pulse := 0.18 + sin(t * 18.0) * 0.08
		draw_rect(Rect2(0.0, 0.0, W, H), Color(0.23, 0.63, 0.16, pulse))
	if p.burn_time > 0.0:
		var pulse2 := 0.16 + sin(t * 22.0) * 0.08
		draw_rect(Rect2(0.0, 0.0, W, H), Color(0.85, 0.35, 0.05, pulse2))
	if p.slow_time > 0.0:
		var pulse3 := 0.14 + sin(t * 14.0) * 0.07
		draw_rect(Rect2(0.0, 0.0, W, H), Color(0.2, 0.45, 0.85, pulse3))
	if p.hp / p.max_hp < 0.3 and p.hp > 0.0:
		var vp := 0.22 + 0.14 * sin(t * 9.0)
		var vc := Color(0.75, 0.05, 0.05, vp)
		var band := 46.0
		draw_rect(Rect2(0.0, 0.0, W, band), vc)
		draw_rect(Rect2(0.0, H - band, W, band), vc)
		draw_rect(Rect2(0.0, band, band, H - band * 2.0), vc)
		draw_rect(Rect2(W - band, band, band, H - band * 2.0), vc)
		_center("ЗДОРОВЬЕ НА ИСХОДЕ!", H - 150.0, 15, Color("ff6a5a", 0.6 + 0.3 * sin(t * 9.0)))
	if Game.net_active:
		_draw_partner_ui(p)
	if Game.weapon_card_t > 0 and not Game.weapon_select_open:
		_draw_weapon_card()
	if Game.weapon_select_open:
		_draw_weapon_select()
	if Game.damage_vignette > 0.0:
		var da := clampf(Game.damage_vignette / 0.22, 0.0, 1.0) * 0.42
		var db := 54.0
		var dc := Color(0.75, 0.06, 0.05, da)
		draw_rect(Rect2(0.0, 0.0, W, db), dc)
		draw_rect(Rect2(0.0, H - db, W, db), dc)
		draw_rect(Rect2(0.0, db, db, H - db * 2.0), dc)
		draw_rect(Rect2(W - db, db, db, H - db * 2.0), dc)
	if Game.paused:
		draw_rect(Rect2(0.0, 0.0, W, H), Color(0.0, 0.0, 0.0, 0.55))
		_center("ПАУЗА", H / 2.0 - 120.0, 46, Color("ffe9a0"))
		_center("ESC или кнопка — продолжить", H / 2.0 - 80.0, 16, Color("c7b48a"))
		_draw_volume_sliders()
		if Game.net_active:
			var lr := _net_leave_rect()
			var hov: bool = lr.has_point(to_local(get_global_mouse_position()))
			_rrect(lr, 10.0, Color(0.3, 0.08, 0.06, 0.9) if hov else Color(0.16, 0.05, 0.04, 0.9))
			_rrect_line(lr, 10.0, Color("ff8060"), 1.5)
			_center("Отключиться и выйти в меню", H / 2.0 + 81.0, 15, Color("ffd0c0"))
			_center("O — отключиться (кооп)", H / 2.0 + 108.0, 12, Color("8a6f3c"))


func _draw_pause_button() -> void:
	var r := _pause_rect()
	var hovered: bool = r.has_point(to_local(get_global_mouse_position()))
	_rrect(r, 9.0, Color(0.14, 0.1, 0.05, 0.85) if not hovered else Color(0.24, 0.18, 0.08, 0.9))
	_rrect_line(r, 9.0, Color("ffe9a0"), 1.5)
	var bc := Color("ffe9a0")
	if Game.paused:
		draw_polygon(PackedVector2Array([Vector2(r.position.x + 15.0, r.position.y + 9.0), Vector2(r.position.x + 15.0, r.position.y + 27.0), Vector2(r.position.x + 31.0, r.position.y + 18.0)]), PackedColorArray([bc, bc, bc]))
	else:
		draw_rect(Rect2(r.position.x + 14.0, r.position.y + 9.0, 5.0, 18.0), bc)
		draw_rect(Rect2(r.position.x + 25.0, r.position.y + 9.0, 5.0, 18.0), bc)
	_draw_gear_button()


func _draw_gear_button() -> void:
	var r := _gear_rect()
	var hovered: bool = r.has_point(to_local(get_global_mouse_position()))
	_rrect(r, 9.0, Color(0.14, 0.1, 0.05, 0.85) if not hovered else Color(0.24, 0.18, 0.08, 0.9))
	_rrect_line(r, 9.0, Color("ffe9a0"), 1.5)
	var c := Vector2(r.position.x + 22.0, r.position.y + 18.0)
	var gc := Color("ffe9a0")
	draw_arc(c, 6.0, 0.0, TAU, 16, gc, 2.5)
	for k in 6:
		var a := TAU * float(k) / 6.0
		draw_line(c + Vector2(cos(a), sin(a)) * 5.0, c + Vector2(cos(a), sin(a)) * 10.0, gc, 2.5)
	draw_circle(c, 2.2, gc)


func _buff_badge(pos: Vector2, col: Color, glyph: String) -> void:
	draw_circle(pos, 13.0, Color(0.06, 0.05, 0.03, 0.8))
	draw_circle(pos, 13.0, Color(col, 0.25))
	draw_arc(pos, 13.0, 0.0, TAU, 24, col, 2.0)
	draw_string(font, pos + Vector2(-4.0, 5.0), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)


func _draw_edge_buffs(p) -> void:
	var y := 170.0
	if Game.anomaly_type != "":
		var col := Color("ff5040") if Game.anomaly_bad else Color("6adf6a")
		_buff_badge(Vector2(28.0, y), col, "!")
		y += 34.0
	if p.poison_time > 0.0:
		_buff_badge(Vector2(28.0, y), Color("7adf4a"), "Я")
		y += 34.0
	if p.burn_time > 0.0:
		_buff_badge(Vector2(28.0, y), Color("ff8030"), "О")
		y += 34.0
	if p.slow_time > 0.0:
		_buff_badge(Vector2(28.0, y), Color("7fc8ff"), "С")
		y += 34.0
	if p.has_dynamite:
		_buff_badge(Vector2(28.0, y), Color("ffb040"), "Д")
		var dyn_txt := "ПКМ" if p.dynamite_t <= 0.0 else "%dс" % int(ceil(p.dynamite_t))
		draw_string(font, Vector2(42.0, y + 4.0), dyn_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("ffb040"))
		y += 34.0
	if p.has_rifle:
		var bk := Game.weapon_buff_for(p.weapon_index, p)
		if bk != "" and Game.WBUFF_INFO.has(bk):
			var glyph := "З"
			if bk == "burn":
				glyph = "П"
			elif bk == "lightning":
				glyph = "М"
			elif bk == "reload":
				glyph = "R"
			_buff_badge(Vector2(W - 28.0, 170.0), Game.WBUFF_INFO[bk].color, glyph)


func _draw_hotbar(p) -> void:
	var hb := _hotbar_rect()
	_panel(hb)
	draw_string(font, Vector2(hb.position.x + 6.0, hb.position.y + 14.0), "ОРУЖИЕ (Q/E, колесо или клик)", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("8a6f3c"))
	var cur_name: String = p.weapon().name if p.has_rifle else "—"
	var cbk: String = Game.weapon_buff_for(p.weapon_index, p) if p.has_rifle else ""
	var suffix: String = str(Game.WBUFF_INFO[cbk].name) if cbk != "" else ""
	var nw: float = font.get_string_size(cur_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var sw: float = font.get_string_size(suffix, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var name_x: float = hb.position.x + hb.size.x - 6.0 - nw - ((sw + 18.0) if suffix != "" else 0.0)
	draw_string(font, Vector2(name_x, hb.position.y + 14.0), cur_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("ffe9a0"))
	if suffix != "":
		_draw_buff_shard(Vector2(name_x + nw + 8.0, hb.position.y + 10.0), Game.WBUFF_INFO[cbk].color, true)
		draw_string(font, Vector2(name_x + nw + 18.0, hb.position.y + 14.0), suffix, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Game.WBUFF_INFO[cbk].color)
	for i in 10:
		var slot := Rect2(hb.position.x + 6.0 + i * 39.0, hb.position.y + 20.0, 36.0, 28.0)
		var locked: bool = i >= p.weapons_unlocked
		var selected: bool = i == p.weapon_index and p.has_rifle
		var bg := Color("5a4516") if selected else Color(0.16, 0.13, 0.07, 0.9)
		if locked:
			bg = Color(0.08, 0.07, 0.05, 0.6)
		_rrect(slot, 6.0, bg)
		_rrect_line(slot, 6.0, Color("ffe9a0") if selected else Color(0.35, 0.28, 0.15, 1.0), 1.5)
		if not locked:
			if not _custom_weapon_icon(i, slot.position + slot.size / 2.0 + Vector2(0.0, 2.0), 22.0, 30.0):
				_weapon_icon(i, slot.position + slot.size / 2.0 + Vector2(0.0, 2.0), 0.55)
			draw_string(font, Vector2(slot.position.x, slot.position.y + 10.0), str((i + 1) % 10), HORIZONTAL_ALIGNMENT_CENTER, 36.0, 9, Color(1.0, 1.0, 1.0, 0.55))
		else:
			draw_string(font, Vector2(slot.position.x, slot.position.y + 19.0), "✕", HORIZONTAL_ALIGNMENT_CENTER, 36.0, 13, Color(0.4, 0.36, 0.3, 0.7))
		if i < p.reload_left.size() and p.reload_left[i] > 0.0:
			var rl = Game.WEAPONS[i].get("reload")
			var base: float = float(rl if rl != null else 15.0)
			if Game.weapon_buff_for(i, p) == "reload":
				base = maxf(0.1, base - 5.0)
			var prog := 1.0 - clampf(p.reload_left[i] / base, 0.0, 1.0)
			_rrect(Rect2(slot.position.x + 2.0, slot.position.y + slot.size.y - 5.0, slot.size.x - 4.0, 3.0), 1.5, Color(0.0, 0.0, 0.0, 0.5))
			_rrect(Rect2(slot.position.x + 2.0, slot.position.y + slot.size.y - 5.0, (slot.size.x - 4.0) * prog, 3.0), 1.5, Color("ffe9a0"))
		var bk: String = Game.weapon_buff_for(i, p)
		if bk != "":
			_draw_buff_shard(Vector2(slot.position.x + slot.size.x / 2.0, slot.position.y + slot.size.y + 4.0), Game.WBUFF_INFO[bk].color, selected)
	_item_icon("canned", Vector2(hb.position.x + 28.0, hb.position.y + 66.0), p.inv_canned, "1")
	_item_icon("fish", Vector2(hb.position.x + 106.0, hb.position.y + 66.0), p.inv_fish, "2")
	_item_icon("medkit", Vector2(hb.position.x + 184.0, hb.position.y + 66.0), p.inv_medkit, "3")
	_item_icon("ammo", Vector2(hb.position.x + 282.0, hb.position.y + 66.0), p.reserve, "")


func _draw_buff_shard(pos: Vector2, col: Color, bright: bool) -> void:
	var a := 1.0 if bright else 0.85
	var cc := Color(col.r, col.g, col.b, a)
	draw_polygon(PackedVector2Array([Vector2(pos.x, pos.y - 4.5), Vector2(pos.x + 3.5, pos.y), Vector2(pos.x, pos.y + 4.5), Vector2(pos.x - 3.5, pos.y)]), PackedColorArray([cc, cc, cc, cc]))
	draw_circle(pos, 1.2, Color(1.0, 1.0, 1.0, 0.85 * a))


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


## Мини-виджет напарника и стрелка-маркер, если он за экраном.
func _draw_partner_ui(p) -> void:
	var partner = null
	for pl in Game.process_group("player"):
		if is_instance_valid(pl) and pl != p:
			partner = pl
	if not is_instance_valid(partner):
		return
	var wx := 274.0
	var wy := H - 98.0
	_panel(Rect2(wx, wy, 190.0, 62.0))
	var pname: String = "P1" if partner.get_multiplayer_authority() == 1 else "P2"
	var stat := "жив"
	var scol := Color("6adf4a")
	if partner.get("dead"):
		stat = "мёртв"
		scol = Color("ff4050")
	elif partner.get("downed"):
		stat = "нокдаун %d" % int(ceil(float(partner.downed_t)))
		scol = Color("ffa040")
	draw_string(font, Vector2(wx + 10.0, wy + 18.0), "%s — напарник (%s)" % [pname, stat], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, scol)
	_rrect(Rect2(wx + 10.0, wy + 26.0, 170.0, 10.0), 5.0, Color("3a2c16"))
	var hpf: float = clampf(float(partner.hp) / maxf(1.0, float(partner.max_hp)), 0.0, 1.0)
	_rrect(Rect2(wx + 10.0, wy + 26.0, 170.0 * hpf, 10.0), 5.0, Color("c04a3a") if hpf < 0.3 else Color("6adf4a"))
	if partner.get("downed"):
		var rev: float = clampf(float(partner.revive_progress), 0.0, 1.0)
		_rrect(Rect2(wx + 10.0, wy + 42.0, 170.0 * rev, 6.0), 3.0, Color("ffe9a0"))
		draw_string(font, Vector2(wx + 10.0, wy + 58.0), "Держите E рядом, чтобы поднять", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("c7b48a"))
		for k in 5:
			var sly := wy + randf_range(2.0, 60.0)
			var slx := wx + randf_range(0.0, 60.0)
			draw_line(Vector2(slx, sly), Vector2(slx + randf_range(20.0, 90.0), sly), Color(0.7, 0.8, 1.0, randf_range(0.08, 0.25)), 1.0)
	# маркер за экраном
	var canvas_x: Vector2 = get_viewport().get_canvas_transform() * partner.global_position
	var sc := Vector2(canvas_x.x / S, canvas_x.y / S)
	var margin := 26.0
	if sc.x < margin or sc.x > W - margin or sc.y < margin or sc.y > H - margin:
		var cx: float = clampf(sc.x, margin, W - margin)
		var cy: float = clampf(sc.y, margin, H - margin)
		var dirv := Vector2(cx - W / 2.0, cy - H / 2.0).normalized()
		var tip := Vector2(cx, cy)
		draw_colored_polygon(PackedVector2Array([tip, tip - dirv.rotated(0.4) * 16.0, tip - dirv.rotated(-0.4) * 16.0]), Color("ffb040"))
		var dist := int(p.position.distance_to(partner.position) / 10.0)
		draw_string(font, tip - dirv * 30.0 + Vector2(-14.0, 4.0), "%dм" % dist, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("ffe9a0"))
		draw_string(font, tip - dirv * 30.0 + Vector2(-14.0, 16.0), "%s" % pname, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("ffd080"))


## Окно выбора бафа нового оружия (кооп): каждый игрок выбирает индивидуально.
func _draw_weapon_select() -> void:
	var widx := clampi(Game.last_weapon_unlocked, 0, Game.WEAPONS.size() - 1)
	var wname: String = str(Game.WEAPONS[widx].name)
	var pan := Rect2(W / 2.0 - 240.0, H / 2.0 - 150.0, 480.0, 300.0)
	_panel(pan)
	_rrect_line(pan, 12.0, Color("ffe9a0"), 2.0)
	_center("НОВОЕ ОРУЖИЕ: %s" % wname, H / 2.0 - 112.0, 20, Color("ffe9a0"))
	_center("Выберите персональный баф (клавиши 1-5):", H / 2.0 - 84.0, 13, Color("c7b48a"))
	var opts := ["Без бафа"]
	for k in Game.WBUFF_KINDS:
		var info: Dictionary = Game.WBUFF_INFO[k]
		opts.append("%s — %s" % [info.name, info.desc])
	for i in opts.size():
		var chosen := false
		for k in Game.weapon_choices:
			if int(Game.weapon_choices[k]) == i:
				chosen = true
		var oc := Color("9adf8a") if chosen else Color("e8d5a8")
		_center("%d. %s" % [i + 1, opts[i]], H / 2.0 - 50.0 + i * 40.0, 14, oc)
	var mine := -1
	var myid: int = multiplayer.get_unique_id()
	if Game.weapon_choices.has(myid):
		mine = int(Game.weapon_choices[myid])
	if mine >= 0:
		_center("Вы выбрали. Ожидание напарника…", H / 2.0 + 130.0, 14, Color("ffe9a0") if _blink() else Color("c7b48a"))


## Всплывающая плашка при выдаче нового оружия (5 сек, сверху по центру).
func _draw_weapon_card() -> void:
	var widx := clampi(Game.last_weapon_unlocked, 0, Game.WEAPONS.size() - 1)
	var w: Dictionary = Game.WEAPONS[widx]
	var win := Rect2(W / 2.0 - 230.0, 132.0, 460.0, 118.0)
	var fade: float = clampf(float(Game.weapon_card_t) / 30.0, 0.0, 1.0)
	_rrect(win, 14.0, Color(0.07, 0.06, 0.03, 0.92 * fade))
	_rrect_line(win, 14.0, Color(Color("ffe9a0"), fade), 2.0)
	_center("НОВОЕ ОРУЖИЕ", 156.0, 14, Color(Color("ffe9a0"), fade))
	if not _custom_weapon_icon(widx, Vector2(W / 2.0 - 140.0, 200.0), 60.0, 150.0):
		_weapon_icon(widx, Vector2(W / 2.0 - 140.0, 200.0), 2.0)
	draw_string(font, Vector2(W / 2.0 - 30.0, 188.0), str(w.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(Color("f2e4c0"), fade))
	draw_string(font, Vector2(W / 2.0 - 30.0, 212.0), "Урон: %d · Магазин: %d" % [int(float(w.dmg)), int(w.mag)], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(Color("ff9a6a"), fade))
	var bk := Game.weapon_buff_for(widx, Game.player)
	if bk != "" and Game.WBUFF_INFO.has(bk):
		var info: Dictionary = Game.WBUFF_INFO[bk]
		draw_string(font, Vector2(W / 2.0 - 30.0, 234.0), "БАФ: %s — %s" % [info.name, info.desc], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(info.color, fade))
	else:
		draw_string(font, Vector2(W / 2.0 - 30.0, 234.0), "Без бафа", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(Color("8a6f3c"), fade))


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
	if Game.game_mode == 1:
		_center("ПОБЕДИЛ ИГРОК %d" % Game.arena_winner, 240.0, 48, Color("ffe9a0"))
		_center("Причина: " + Game.last_death_cause, 310.0, 16, Color("e8b0a0"))
		if _blink():
			_center("[ ENTER — в меню ]", 470.0, 18, Color("e8d5a8"))
		return
	_center("ВСЕ ЖИЗНИ ИСЧЕЗЛИ", 230.0, 44, Color("ff5a4a"))
	_center("Пустошь забрала все тела. Но вирус не умирает — он просто ждёт.", 295.0, 16, Color("c7b48a"))
	_center("Последняя причина: " + Game.last_death_cause, 335.0, 14, Color("e8b0a0"))
	_center("Убито: %d · Смертей: %d · Дошёл до уровня %d" % [Game.total_kills, Game.deaths, Game.life], 375.0, 15, Color("c7b48a"))
	if _blink():
		_center("[ ENTER — в меню ]", 470.0, 18, Color("e8d5a8"))


func _draw_interlude() -> void:
	draw_rect(Rect2(0.0, 0.0, W, H), Color(0.04, 0.08, 0.024, 0.7))
	_center("ПУСТОШЬ ЗАЧИЩЕНА", 140.0, 36, Color("9adf8a"))
	var widx := Game.last_weapon_unlocked
	if widx >= 0 and widx < Game.WEAPONS.size():
		var w: Dictionary = Game.WEAPONS[widx]
		var win := Rect2(W / 2.0 - 240.0, 180.0, 480.0, 250.0)
		_rrect(win, 16.0, Color(0.07, 0.06, 0.03, 0.92))
		_rrect_line(win, 16.0, Color("ffe9a0"), 2.0)
		_center("НОВОЕ ОРУЖИЕ", 212.0, 16, Color("ffe9a0"))
		if not _custom_weapon_icon(widx, Vector2(W / 2.0, 275.0), 96.0, 300.0):
			_weapon_icon(widx, Vector2(W / 2.0, 275.0), 3.2)
		_center(str(w.name), 340.0, 24, Color("f2e4c0"))
		_center("Урон: %d" % int(float(w.dmg)), 368.0, 16, Color("ff9a6a"))
		var bk := Game.weapon_buff_for(widx)
		if bk != "" and Game.WBUFF_INFO.has(bk):
			var info: Dictionary = Game.WBUFF_INFO[bk]
			_center("БАФ: %s — %s" % [info.name, info.desc], 396.0, 13, info.color)
		else:
			_center("Без бафа", 396.0, 13, Color("8a6f3c"))
	else:
		_center("Ты выжил. Но тело изнашивается, а пустошь — бесконечна.", 280.0, 16, Color("c7b48a"))
		_center("Ты чувствуешь: впереди нечто худшее, чем все они вместе.", 315.0, 16, Color("c7b48a"))
	if _blink():
		_center("[ ENTER — дальше ]", 470.0, 18, Color("e8d5a8"))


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


func _shop_pool_item(id: String) -> Dictionary:
	for it in Game.SHOP_POOL:
		if it.id == id:
			return it
	return {}


func _shop_card_rect(i: int) -> Rect2:
	return Rect2(W / 2.0 - 315.0 + float(i) * 210.0, 150.0, 190.0, 300.0)


func _shop_buy_rect(i: int) -> Rect2:
	var card := _shop_card_rect(i)
	return Rect2(card.position.x + 15.0, card.position.y + 240.0, card.size.x - 30.0, 36.0)


func _shop_refresh_rect() -> Rect2:
	return Rect2(W / 2.0 - 140.0, 466.0, 280.0, 30.0)


func _shop_continue_rect() -> Rect2:
	return Rect2(W / 2.0 - 160.0, 508.0, 320.0, 44.0)


func _shop_coins() -> int:
	if is_instance_valid(Game.player):
		return Game.player.coins()
	return Game.coins_of(multiplayer.get_unique_id())


func _draw_shop() -> void:
	draw_rect(Rect2(0.0, 0.0, W, H), Color(0.02, 0.015, 0.008, 0.72 * shop_anim))
	var sc := 0.88 + 0.12 * (1.0 - pow(1.0 - shop_anim, 2.0))
	draw_set_transform(Vector2(W / 2.0, H / 2.0) * (1.0 - sc), 0.0, Vector2(sc, sc))
	var win := Rect2(W / 2.0 - 340.0, 56.0, 680.0, 512.0)
	_panel(win)
	_rrect_line(win, 14.0, Color("c8a03a"), 2.5)
	_center("МАГАЗИН", 96.0, 28, Color("c8a03a"))
	var coins := _shop_coins()
	draw_circle(Vector2(W / 2.0 - 62.0, 122.0), 9.0, Color("e8b62a"))
	draw_arc(Vector2(W / 2.0 - 62.0, 122.0), 9.0, 0.0, TAU, 16, Color("9a7414"), 1.5)
	draw_string(font, Vector2(W / 2.0 - 46.0, 128.0), str(coins), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("ffd257"))
	var myid := multiplayer.get_unique_id()
	var i_continue: bool = Game.shop_continue_done.has(myid)
	var mpos := to_local(get_global_mouse_position())
	for i in Game.shop_items.size():
		var card := _shop_card_rect(i)
		var item := _shop_pool_item(str(Game.shop_items[i]))
		if item.is_empty():
			continue
		var key := str(Game.shop_items[i])
		var bought: bool = Game.shop_bought.has(key)
		if not bool(shop_prev_bought.get(key, false)) and bought:
			shop_flash[key] = 0.45
		shop_prev_bought[key] = bought
		var price := Game.shop_price(str(item.id))
		var afford := coins >= price
		var hov := (not bought) and card.grow(4.0).has_point(mpos)
		if hov:
			card = card.grow(6.0)
		_rrect(card, 12.0, Color(0.11, 0.085, 0.04, 0.95))
		_rrect_line(card, 12.0, Color("ffe9a0") if not bought else Color(0.4, 0.34, 0.18), 1.5)
		_shop_icon(str(item.id), Vector2(card.position.x + card.size.x / 2.0, card.position.y + 62.0))
		if hov:
			_rrect(card, 12.0, Color(1.0, 0.95, 0.75, 0.07))
		var name_s: String = str(item.name)
		if name_s.length() > 16:
			name_s = name_s.substr(0, 15) + "…"
		draw_string(font, Vector2(card.position.x + 8.0, card.position.y + 118.0), name_s, HORIZONTAL_ALIGNMENT_CENTER, card.size.x - 16.0, 14, Color("f2e4c0") if not bought else Color(0.6, 0.55, 0.42))
		var desc_s: String = str(item.desc)
		if desc_s.length() > 28:
			desc_s = desc_s.substr(0, 27) + "…"
		draw_string(font, Vector2(card.position.x + 8.0, card.position.y + 142.0), desc_s, HORIZONTAL_ALIGNMENT_CENTER, card.size.x - 16.0, 11, Color("c7b48a"))
		draw_circle(Vector2(card.position.x + card.size.x / 2.0 - 24.0, card.position.y + 176.0), 8.0, Color("e8b62a"))
		draw_arc(Vector2(card.position.x + card.size.x / 2.0 - 24.0, card.position.y + 176.0), 8.0, 0.0, TAU, 16, Color("9a7414"), 1.5)
		var pcol := Color("ff6a5a") if (not afford and not bought) else Color("ffd257")
		draw_string(font, Vector2(card.position.x + 8.0, card.position.y + 182.0), str(price), HORIZONTAL_ALIGNMENT_CENTER, card.size.x - 16.0, 18, pcol)
		var btn := Rect2(card.position.x + 15.0, card.position.y + 240.0, card.size.x - 30.0, 36.0)
		var bcol := Color(0.16, 0.13, 0.07, 0.95)
		var btxt := "КУПИТЬ"
		var bfg := Color("ffe9a0")
		if bought:
			btxt = "КУПЛЕНО ✓"
			bfg = Color(0.5, 0.45, 0.32)
			bcol = Color(0.08, 0.07, 0.05, 0.9)
		elif not afford:
			bfg = Color(0.45, 0.4, 0.3)
			bcol = Color(0.08, 0.07, 0.05, 0.9)
		_rrect(btn, 8.0, bcol)
		_rrect_line(btn, 8.0, bfg, 1.2)
		draw_string(font, btn.position + Vector2(0.0, 24.0), btxt, HORIZONTAL_ALIGNMENT_CENTER, btn.size.x, 14, bfg)
		if shop_flash.has(key):
			var fa: float = clampf(float(shop_flash[key]) / 0.45, 0.0, 1.0)
			_rrect(card, 12.0, Color(1.0, 1.0, 0.9, 0.45 * fa))
	var rbtn := _shop_refresh_rect()
	var r_ok := not Game.shop_refresh_used and coins >= 15
	var rfg := Color("9adf8a") if r_ok else Color(0.45, 0.4, 0.3)
	_rrect(rbtn, 8.0, Color(0.08, 0.07, 0.05, 0.9) if not r_ok else Color(0.12, 0.16, 0.09, 0.95))
	_rrect_line(rbtn, 8.0, rfg, 1.2)
	draw_string(font, rbtn.position + Vector2(0.0, 21.0), "ОБНОВИТЬ ТОВАРЫ — 15" + ("" if not Game.shop_refresh_used else "  (исп.)"), HORIZONTAL_ALIGNMENT_CENTER, rbtn.size.x, 13, rfg)
	var cbtn := _shop_continue_rect()
	_rrect(cbtn, 12.0, Color(0.2, 0.16, 0.06, 0.97))
	_rrect_line(cbtn, 12.0, Color("ffe9a0"), 2.0)
	var ctxt := "ПРОДОЛЖИТЬ"
	if i_continue:
		ctxt = "ЖДЁМ НАПАРНИКА…" if Game.net_active else "ПРОДОЛЖИТЬ"
	draw_string(font, cbtn.position + Vector2(0.0, 29.0), ctxt, HORIZONTAL_ALIGNMENT_CENTER, cbtn.size.x, 18, Color("ffe9a0") if _blink() else Color("e8d5a8"))
	draw_set_transform(Vector2.ZERO)


func _shop_icon(id: String, pos: Vector2) -> void:
	match id:
		"medkit":
			draw_rect(Rect2(pos.x - 17.0, pos.y - 13.0, 34.0, 26.0), Color("e8e8e8"))
			draw_rect(Rect2(pos.x - 17.0, pos.y - 13.0, 34.0, 26.0), Color("909090"), false, 1.5)
			draw_rect(Rect2(pos.x - 3.0, pos.y - 9.0, 6.0, 18.0), Color("cc3333"))
			draw_rect(Rect2(pos.x - 9.0, pos.y - 3.0, 18.0, 6.0), Color("cc3333"))
		"armor":
			draw_colored_polygon(PackedVector2Array([Vector2(pos.x, pos.y - 18.0), Vector2(pos.x + 16.0, pos.y - 10.0), Vector2(pos.x + 12.0, pos.y + 8.0), Vector2(pos.x, pos.y + 18.0), Vector2(pos.x - 12.0, pos.y + 8.0), Vector2(pos.x - 16.0, pos.y - 10.0)]), Color("5a7ac0"))
			draw_colored_polygon(PackedVector2Array([Vector2(pos.x, pos.y - 12.0), Vector2(pos.x + 10.0, pos.y - 6.0), Vector2(pos.x + 7.0, pos.y + 5.0), Vector2(pos.x, pos.y + 12.0), Vector2(pos.x - 7.0, pos.y + 5.0), Vector2(pos.x - 10.0, pos.y - 6.0)]), Color("8ab0e8"))
		"ammo":
			for k in 3:
				var x := pos.x - 14.0 + float(k) * 14.0
				draw_rect(Rect2(x - 4.0, pos.y - 6.0, 8.0, 16.0), Color("c8a03a"))
				draw_polygon(PackedVector2Array([Vector2(x - 4.0, pos.y - 6.0), Vector2(x, pos.y - 16.0), Vector2(x + 4.0, pos.y - 6.0)]), PackedColorArray([Color("e0c060"), Color("e0c060"), Color("e0c060")]))
				draw_rect(Rect2(x - 4.0, pos.y + 4.0, 8.0, 4.0), Color("7a6414"))
		"insoles":
			draw_colored_polygon(PackedVector2Array([Vector2(pos.x + 4.0, pos.y - 20.0), Vector2(pos.x - 8.0, pos.y + 2.0), Vector2(pos.x - 1.0, pos.y + 2.0), Vector2(pos.x - 4.0, pos.y + 20.0), Vector2(pos.x + 8.0, pos.y - 4.0), Vector2(pos.x + 1.0, pos.y - 4.0)]), Color("ffe040"))
		"magnet":
			draw_arc(pos, 13.0, PI, TAU, 16, Color("d04a3a"), 7.0)
			draw_rect(Rect2(pos.x - 16.5, pos.y, 7.0, 12.0), Color("d04a3a"))
			draw_rect(Rect2(pos.x + 9.5, pos.y, 7.0, 12.0), Color("d04a3a"))
			draw_rect(Rect2(pos.x - 16.5, pos.y + 10.0, 7.0, 5.0), Color("d8d8d8"))
			draw_rect(Rect2(pos.x + 9.5, pos.y + 10.0, 7.0, 5.0), Color("d8d8d8"))
		"dynamite":
			draw_rect(Rect2(pos.x - 6.0, pos.y - 14.0, 12.0, 28.0), Color("c03a2a"))
			draw_rect(Rect2(pos.x - 6.0, pos.y - 14.0, 12.0, 5.0), Color("e8d8a0"))
			draw_line(Vector2(pos.x, pos.y - 14.0), Vector2(pos.x + 6.0, pos.y - 20.0), Color("8a6f3c"), 2.0)
			draw_circle(Vector2(pos.x + 6.0, pos.y - 20.0), 2.5, Color("ffb040"))
		"discount":
			draw_string(font, Vector2(pos.x - 20.0, pos.y + 10.0), "%", HORIZONTAL_ALIGNMENT_CENTER, 40.0, 36, Color("9adf8a"))
		"wbuff":
			var pts := PackedVector2Array()
			for k in 10:
				var a := -PI * 0.5 + TAU * float(k) / 10.0
				var rr := 18.0 if k % 2 == 0 else 8.0
				pts.append(pos + Vector2(cos(a), sin(a)) * rr)
			draw_colored_polygon(pts, Color("ffe040"))
			draw_circle(pos, 4.0, Color("fff6c8"))
		_:
			draw_circle(pos, 12.0, Color("c8a03a"))
