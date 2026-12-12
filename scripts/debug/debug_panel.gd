extends CanvasLayer

## Сворачиваемая панель отладки и баланса (~ / F1 или шестерёнка в меню паузы).
## Все изменения применяются мгновенно в реальном времени; рядом с каждым
## ползунком выводится текущее числовое значение.

const MOB_LABELS := [
	["zombie", "Ходячий"],
	["runner", "Бегун"],
	["healer", "Хиллер-медик"],
	["tank", "Здоровяк"],
	["spitter", "Плевун"],
	["bomber", "Бомбер"],
	["mage", "Маг"],
	["armored", "Броневик"],
]

var open := false
var collapsed := false
var pause_on_open := false

var root: Control = null
var body: VBoxContainer = null
var tabs: TabContainer = null
var bindings: Array = []
var shop_stats: Label = null


func _ready() -> void:
	add_to_group("debug_panel")
	layer = 200
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left = -600.0
	panel.offset_top = 56.0
	panel.offset_right = -10.0
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.045, 0.035, 0.9)
	sb.set_corner_radius_all(10)
	sb.border_color = Color(0.9, 0.8, 0.5, 0.35)
	sb.set_border_width_all(1)
	panel.add_theme_stylebox_override("panel", sb)
	root.add_child(panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(560.0, 0.0)
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	var head := HBoxContainer.new()
	var title := Label.new()
	title.text = "DEBUG & BALANCE"
	title.add_theme_font_size_override("font_size", 15)
	head.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	var fold := Button.new()
	fold.text = "—"
	fold.custom_minimum_size = Vector2(32.0, 24.0)
	fold.pressed.connect(_toggle_fold)
	head.add_child(fold)
	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(32.0, 24.0)
	close_btn.pressed.connect(close)
	head.add_child(close_btn)
	box.add_child(head)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 4)
	box.add_child(body)
	tabs = TabContainer.new()
	tabs.custom_minimum_size = Vector2(560.0, 430.0)
	body.add_child(tabs)
	_build_tab_player()
	_build_tab_enemies()
	_build_tab_bosses()
	_build_tab_visual()
	_build_tab_weather()
	_build_tab_audio()
	_build_shop_card(box)
	_build_bottom(box)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.physical_keycode
		if k == KEY_NONE:
			k = event.keycode
		var hit: bool = k == KEY_F1 or k == KEY_QUOTELEFT or event.keycode == KEY_F1 or event.keycode == KEY_QUOTELEFT
		if hit and (open or Game.state == Game.State.PLAY):
			toggle()
			get_viewport().set_input_as_handled()


func toggle() -> void:
	open = not open
	visible = open
	Sfx.play("ui")
	if open:
		_reapply_all()
		if pause_on_open and Game.state == Game.State.PLAY:
			Game.paused = true
	elif pause_on_open and Game.paused:
		Game.paused = false


func close() -> void:
	if open:
		toggle()


func _toggle_fold() -> void:
	collapsed = not collapsed
	tabs.visible = not collapsed


func _main():
	var ms = Game.physics_group("main")
	return ms[0] if ms.size() > 0 else null


func _player():
	return Game.player if is_instance_valid(Game.player) else null


func _reapply_all() -> void:
	for b in bindings:
		if b["kind"] == "slider":
			b["setter"].call(b["sl"].value)
			b["val"].text = b["fmt"] % b["sl"].value
		else:
			b["setter"].call(b["cb"].button_pressed)


func _reset_all() -> void:
	for b in bindings:
		if b["kind"] == "slider":
			b["sl"].value = b["default"]
		else:
			b["cb"].button_pressed = b["default"]
	Game.push_msg("Панель отладки: значения сброшены.", Color("a0ffd0"))


func _export_config() -> void:
	var data := {}
	for b in bindings:
		var label: String = b["label"]
		if b["kind"] == "slider":
			data[label] = b["sl"].value
		else:
			data[label] = b["cb"].button_pressed
	DisplayServer.clipboard_set(JSON.stringify(data, "  "))
	Game.push_msg("Конфиг панели скопирован в буфер обмена.", Color("ffe9a0"))


## --- особые сеттеры (игрок, тьма, лут, бафы) ---

func _set_max_hp(v: float) -> void:
	var p = _player()
	if p != null:
		p.max_hp = v


func _get_god() -> bool:
	var p = _player()
	return bool(p.god_mode) if p != null else false


func _set_god(v: bool) -> void:
	var p = _player()
	if p != null:
		p.god_mode = v


func _set_vision(v: float) -> void:
	Game.vision_fog = v
	Game.vision_cave = v


func _get_loot() -> float:
	var m = _main()
	return float(m.loot_chance_mult) * 100.0 if m != null else 100.0


func _set_loot(v: float) -> void:
	var m = _main()
	if m != null:
		m.loot_chance_mult = v / 100.0


func _kill_all() -> void:
	var m = _main()
	if m != null:
		m.debug_kill_all()


func _spawn_selected(opt: OptionButton) -> void:
	var m = _main()
	if m != null:
		m.debug_spawn_mob(str(MOB_LABELS[opt.selected][0]))


func _goto_level(opt: OptionButton) -> void:
	var m = _main()
	if m != null:
		m.debug_goto_level(opt.selected + 1)


func _spawn_boss(opt: OptionButton) -> void:
	var m = _main()
	if m != null:
		m.debug_spawn_boss(opt.selected + 1)


func _grant_buff() -> void:
	var p = _player()
	if p == null:
		return
	var bk := Game.apply_weapon_buff(p.weapon_index)
	if bk != "":
		Sfx.play("buff")
		Game.push_msg("БАФ: %s — %s" % [Game.WBUFF_INFO[bk]["name"], Game.WBUFF_INFO[bk]["desc"]], Game.WBUFF_INFO[bk]["color"])
	else:
		Game.push_msg("Все бафы уже использованы.", Color("c7b48a"))


func _give_weapon(opt: OptionButton) -> void:
	var p = _player()
	if p != null:
		p.unlock_weapon(opt.selected)


func _give_coins() -> void:
	if is_instance_valid(Game.player):
		Game.player.net_add_coins(100)


func _dbg_open_shop() -> void:
	if Game.shop_open:
		return
	if Game.state != Game.State.PLAY:
		Game.push_msg("Магазин можно открыть только в игре", Color("ff8080"))
		return
	var mn = get_tree().get_first_node_in_group("main")
	if mn != null:
		mn._open_shop()


## --- Магазин: быстрая проверка без прохождения босса ---

func _shop_coins() -> void:
	if is_instance_valid(Game.player):
		Game.player.net_add_coins(500)


func _shop_reroll() -> void:
	if not Game.shop_open:
		Game.push_msg("Сначала открой магазин", Color("ff8080"))
		return
	Game.roll_shop_items()
	Game.shop_bought = {}
	Game.shop_refresh_used = false
	Sfx.play("ui")


func _shop_clear_bought() -> void:
	Game.shop_bought = {}
	Sfx.play("ui")


func _shop_close() -> void:
	var mn = get_tree().get_first_node_in_group("main")
	if mn != null and Game.shop_open:
		mn._close_shop()


func _force(kind: String) -> void:
	var m = _main()
	if m != null:
		m.force_anomaly(kind)


## --- хелперы построения контролов ---

func _slider(parent: Node, label: String, mn: float, mx: float, step: float, default: float, getter: Callable, setter: Callable, fmt := "%.2f") -> void:
	var row := HBoxContainer.new()
	var lbl := Label.new()
	lbl.text = label
	lbl.custom_minimum_size = Vector2(230.0, 0.0)
	lbl.add_theme_font_size_override("font_size", 12)
	row.add_child(lbl)
	var sl := HSlider.new()
	sl.min_value = mn
	sl.max_value = mx
	sl.step = step
	sl.custom_minimum_size = Vector2(170.0, 18.0)
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.value = float(getter.call())
	var val := Label.new()
	val.custom_minimum_size = Vector2(64.0, 0.0)
	val.text = fmt % sl.value
	val.add_theme_font_size_override("font_size", 12)
	sl.value_changed.connect(_on_slider.bind(setter, val, fmt))
	bindings.append({"kind": "slider", "label": label, "sl": sl, "val": val, "fmt": fmt, "getter": getter, "setter": setter, "default": default})
	row.add_child(sl)
	row.add_child(val)
	parent.add_child(row)


func _on_slider(v: float, setter: Callable, val: Label, fmt: String) -> void:
	setter.call(v)
	val.text = fmt % v


func _check(parent: Node, label: String, default: bool, getter: Callable, setter: Callable) -> void:
	var cb := CheckBox.new()
	cb.text = label
	cb.button_pressed = bool(getter.call())
	cb.add_theme_font_size_override("font_size", 12)
	cb.toggled.connect(_on_check.bind(setter))
	bindings.append({"kind": "check", "label": label, "cb": cb, "getter": getter, "setter": setter, "default": default})
	parent.add_child(cb)


func _on_check(v: bool, setter: Callable) -> void:
	setter.call(v)


func _button(parent: Node, label: String, action: Callable) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.add_theme_font_size_override("font_size", 12)
	btn.mouse_entered.connect(func() -> void: Sfx.play("ui_hover"))
	btn.pressed.connect(action)
	parent.add_child(btn)
	return btn


func _gget(prop: String) -> Callable:
	return func() -> float: return float(Game.get(prop))


func _gset(prop: String) -> Callable:
	return func(v: float): Game.set(prop, v)


func _pget(prop: String, fallback: float) -> Callable:
	return func() -> float:
		var p = _player()
		if p == null:
			return fallback
		return float(p.get(prop))


func _pset(prop: String) -> Callable:
	return func(v: float):
		var p = _player()
		if p != null:
			p.set(prop, v)


func _gcheck(prop: String) -> Callable:
	return func() -> bool: return bool(Game.get(prop))


func _gcheck_set(prop: String) -> Callable:
	return func(v: bool): Game.set(prop, v)


## --- вкладки ---

func _tab(title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 5)
	vb.custom_minimum_size = Vector2(530.0, 0.0)
	scroll.add_child(vb)
	tabs.add_child(scroll)
	tabs.set_tab_title(tabs.get_tab_count() - 1, title)
	return vb


func _build_tab_player() -> void:
	var vb := _tab("Игрок и Увороты")
	_slider(vb, "Скорость бега игрока (x)", 0.5, 3.0, 0.05, 1.0, _gget("dbg_player_speed"), _gset("dbg_player_speed"))
	_slider(vb, "Максимальное HP игрока", 20.0, 500.0, 5.0, 100.0, _pget("max_hp", 100.0), _set_max_hp, "%.0f")
	_check(vb, "Режим Бога (бессмертие)", false, _get_god, _set_god)
	_slider(vb, "Урон оружия (глобальный множитель)", 0.1, 10.0, 0.1, 1.0, _gget("dbg_weapon_dmg"), _gset("dbg_weapon_dmg"))
	_slider(vb, "Скорость перезарядки и стрельбы (x)", 0.2, 5.0, 0.05, 1.0, _gget("dbg_fire_rate"), _gset("dbg_fire_rate"))
	_check(vb, "Бесконечные патроны", false, _gcheck("dbg_infinite_ammo"), _gcheck_set("dbg_infinite_ammo"))
	var sep := Label.new()
	sep.text = "— Рывок (SHIFT) —"
	sep.add_theme_font_size_override("font_size", 12)
	vb.add_child(sep)
	_slider(vb, "Перезарядка рывка (сек)", 0.1, 5.0, 0.05, 1.2, _pget("dash_cd_time", 1.2), _pset("dash_cd_time"))
	_slider(vb, "Дальность/скорость рывка (x)", 0.5, 2.5, 0.05, 3.0, _pget("dash_speed_mult", 3.0), _pset("dash_speed_mult"))
	_slider(vb, "I-frames рывка (сек)", 0.1, 1.0, 0.05, 0.35, _pget("dash_invuln_time", 0.35), _pset("dash_invuln_time"))


func _build_tab_enemies() -> void:
	var vb := _tab("Враги и Спавн")
	_slider(vb, "Скорость всех зомби (x)", 0.1, 3.0, 0.05, 1.0, _gget("dbg_zspeed"), _gset("dbg_zspeed"))
	_slider(vb, "HP всех зомби (x)", 0.1, 5.0, 0.05, 1.0, _gget("dbg_zhp"), _gset("dbg_zhp"))
	_slider(vb, "Скорость снарядов врагов (x)", 0.1, 2.5, 0.05, 1.0, _gget("dbg_proj_speed"), _gset("dbg_proj_speed"))
	_slider(vb, "Интервал спавна (сек)", 0.2, 5.0, 0.1, 1.2, _gget("dbg_spawn_interval"), _gset("dbg_spawn_interval"))
	_slider(vb, "Максимум живых зомби", 1.0, 50.0, 1.0, 50.0, _gget("dbg_max_zombies"), _gset("dbg_max_zombies"), "%.0f")
	_button(vb, "Убить всех зомби на экране", _kill_all)
	var row := HBoxContainer.new()
	var spawn_label := Label.new()
	spawn_label.text = "Заспавнить зомби:"
	spawn_label.add_theme_font_size_override("font_size", 12)
	row.add_child(spawn_label)
	var opt := OptionButton.new()
	for pair in MOB_LABELS:
		opt.add_item(str(pair[1]))
	opt.add_theme_font_size_override("font_size", 12)
	row.add_child(opt)
	_button(row, "Заспавнить", _spawn_selected.bind(opt))
	vb.add_child(row)


func _build_tab_bosses() -> void:
	var vb := _tab("Боссы и Уровни")
	var row := HBoxContainer.new()
	var lvl_label := Label.new()
	lvl_label.text = "Уровень (1-10):"
	lvl_label.add_theme_font_size_override("font_size", 12)
	row.add_child(lvl_label)
	var opt := OptionButton.new()
	for k in 10:
		opt.add_item(str(k + 1))
	opt.add_theme_font_size_override("font_size", 12)
	row.add_child(opt)
	_button(row, "Перейти", _goto_level.bind(opt))
	_button(row, "Вызвать босса", _spawn_boss.bind(opt))
	vb.add_child(row)
	_slider(vb, "HP обычных боссов (x)", 1.0, 10.0, 0.1, 1.0, _gget("dbg_boss_hp"), _gset("dbg_boss_hp"))
	_slider(vb, "HP финального босса (x)", 1.0, 15.0, 0.1, 1.0, _gget("dbg_boss_hp_final"), _gset("dbg_boss_hp_final"))
	_slider(vb, "Скорость боссов (x)", 0.2, 2.0, 0.05, 1.0, _gget("dbg_boss_speed"), _gset("dbg_boss_speed"))
	_slider(vb, "Перезарядка суперспособностей (x)", 0.5, 3.0, 0.05, 1.0, _gget("dbg_boss_cd"), _gset("dbg_boss_cd"))
	_slider(vb, "Задержка телеграфов (сек)", 0.2, 4.0, 0.05, 1.0, _gget("dbg_telegraph"), _gset("dbg_telegraph"))


func _build_tab_visual() -> void:
	var vb := _tab("Хитбоксы и Визуал")
	_check(vb, "Показать хитбокс игрока (зелёный)", false, _gcheck("dbg_draw_player"), _gcheck_set("dbg_draw_player"))
	_check(vb, "Показать хитбоксы зомби и боссов (красный)", false, _gcheck("dbg_draw_zombies"), _gcheck_set("dbg_draw_zombies"))
	_check(vb, "Показать зоны атак и снаряды (жёлтый)", false, _gcheck("dbg_draw_zones"), _gcheck_set("dbg_draw_zones"))
	_slider(vb, "Размер хитбокса игрока (x)", 0.3, 1.5, 0.05, 1.0, _gget("dbg_player_radius"), _gset("dbg_player_radius"))
	_check(vb, "Коллизия между зомби", true, _gcheck("dbg_zombie_collision"), _gcheck_set("dbg_zombie_collision"))
	_slider(vb, "Радиус отталкивания зомби (x)", 0.5, 2.0, 0.05, 1.0, _gget("dbg_separate_mult"), _gset("dbg_separate_mult"))
	_slider(vb, "Радиус обзора во время Тьмы (px)", 50.0, 1000.0, 10.0, 120.0, func() -> float: return float(Game.vision_fog), _set_vision, "%.0f")


## Отдельная плашка магазина: видна всегда, даже когда вкладки свёрнуты.
func _build_shop_card(box: VBoxContainer) -> void:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.07, 0.03, 0.92)
	sb.set_corner_radius_all(8)
	sb.border_color = Color(0.85, 0.68, 0.25, 0.6)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(6)
	panel.add_theme_stylebox_override("panel", sb)
	box.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	panel.add_child(vb)
	var head := HBoxContainer.new()
	var title := Label.new()
	title.text = "МАГАЗИН — ПРОВЕРКА"
	title.add_theme_font_size_override("font_size", 13)
	head.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	_button(head, "+500 монет", _shop_coins)
	_button(head, "Открыть", _dbg_open_shop)
	_button(head, "Закрыть", _shop_close)
	vb.add_child(head)
	shop_stats = Label.new()
	shop_stats.add_theme_font_size_override("font_size", 11)
	shop_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(shop_stats)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 3)
	vb.add_child(grid)
	var labels := {
		"armor": "Броня +20 HP",
		"medkit": "Аптечка",
		"ammo": "Патроны +15%",
		"insoles": "Стельки",
		"magnet": "Магнит",
		"dynamite": "Динамит",
		"discount": "Скидка",
		"wbuff": "Баф оружия",
	}
	for it in Game.SHOP_POOL:
		var id := str(it.id)
		var btn := Button.new()
		btn.text = "%s (%d)" % [str(labels.get(id, str(it.name))), int(it.price)]
		btn.add_theme_font_size_override("font_size", 11)
		btn.tooltip_text = "%s — %s" % [str(it.name), str(it.desc)]
		btn.pressed.connect(_shop_test_buy.bind(id))
		btn.custom_minimum_size = Vector2(128.0, 26.0)
		grid.add_child(btn)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	_button(row, "Купить все по очереди", _shop_test_all)
	_button(row, "Другие товары", _shop_reroll)
	_button(row, "Сбросить покупки", _shop_clear_bought)
	_button(row, "Сбросить скидку", _shop_reset_discount)
	_button(row, "Сбросить бонусы", _shop_reset_bonus)
	vb.add_child(row)
	_refresh_shop_stats()


## Покупка в тесте: без списания монет, сразу применяем товар к игроку.
func _shop_test_buy(id: String) -> void:
	var p = _player()
	var mn = _main()
	if p == null or mn == null:
		Game.push_msg("Сначала начни игру", Color("ff8080"))
		return
	mn._apply_shop_item(id, p)
	_refresh_shop_stats()


func _shop_test_all() -> void:
	if _player() == null or _main() == null:
		Game.push_msg("Сначала начни игру", Color("ff8080"))
		return
	for it in Game.SHOP_POOL:
		_shop_test_buy(str(it.id))
	_refresh_shop_stats()


func _refresh_shop_stats() -> void:
	if shop_stats == null:
		return
	var p = _player()
	if p == null:
		shop_stats.text = "Игрока нет — начни игру."
		return
	var buff: String = Game.weapon_buff_for(p.weapon_index, p)
	var buff_name := "нет"
	if buff != "":
		buff_name = str(Game.WBUFF_INFO[buff].get("name", buff))
	shop_stats.text = "HP %d/%d | монеты %d | урон x%.2f | скорость x%.2f | рывок -%.2fс | магнит x%.2f | динамит %s | скидка %d%% | баф: %s" % [
		int(p.hp), int(p.max_hp), p.coins(), float(p.shop_dmg_mult), float(p.shop_speed_mult),
		float(p.dash_cd_reduce), float(p.coin_magnet_mult), "да" if p.has_dynamite else "нет",
		int(round(Game.shop_discount * 100.0)), buff_name]


func _process(_delta: float) -> void:
	if visible and shop_stats != null:
		_refresh_shop_stats()


func _shop_reset_discount() -> void:
	Game.shop_discount = 1.0
	_refresh_shop_stats()
	Sfx.play("ui")


func _shop_reset_bonus() -> void:
	var hp_add := float(Game.shop_bonus.get("hp_add", 0.0))
	Game.reset_shop_bonus()
	var p = _player()
	if p != null:
		p.clear_shop_bonus(hp_add)
	_refresh_shop_stats()
	Sfx.play("ui")


func _get_music_vol() -> float:
	return Sfx.music_volume * 100.0


func _set_music_vol(v: float) -> void:
	Sfx.set_music_volume(v / 100.0)


func _get_sfx_vol() -> float:
	return Sfx.sfx_volume * 100.0


func _set_sfx_vol(v: float) -> void:
	Sfx.set_sfx_volume(v / 100.0)


func _build_tab_audio() -> void:
	var vb := _tab("Звук")
	_slider(vb, "Громкость музыки (%)", 0.0, 100.0, 1.0, 60.0, _get_music_vol, _set_music_vol, "%.0f")
	_slider(vb, "Громкость эффектов SFX (%)", 0.0, 100.0, 1.0, 80.0, _get_sfx_vol, _set_sfx_vol, "%.0f")
	var note := Label.new()
	note.text = "Настройки сохраняются сразу в user://audio_settings.cfg"
	note.add_theme_font_size_override("font_size", 11)
	vb.add_child(note)


func _build_tab_weather() -> void:
	var vb := _tab("Погода и Лут")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	_button(row, "Тьма", _force.bind("fog"))
	_button(row, "Кровавый дождь", _force.bind("rain"))
	_button(row, "Золотая лихорадка", _force.bind("gold"))
	_button(row, "Очистить", _force.bind(""))
	vb.add_child(row)
	var crow := HBoxContainer.new()
	crow.add_theme_constant_override("separation", 4)
	_button(crow, "+100 монет", _give_coins)
	_button(crow, "Открыть магазин", _dbg_open_shop)
	vb.add_child(crow)
	_slider(vb, "Шанс выпадения лута (%)", 0.0, 100.0, 1.0, 100.0, _get_loot, _set_loot, "%.0f")
	_button(vb, "Выдать случайный баф на текущее оружие", _grant_buff)
	var wrow := HBoxContainer.new()
	var wlabel := Label.new()
	wlabel.text = "Оружие:"
	wlabel.add_theme_font_size_override("font_size", 12)
	wrow.add_child(wlabel)
	var wopt := OptionButton.new()
	for w in Game.WEAPONS:
		wopt.add_item(str(w["name"]))
	wopt.add_theme_font_size_override("font_size", 12)
	wrow.add_child(wopt)
	_button(wrow, "Выдать оружие", _give_weapon.bind(wopt))
	vb.add_child(wrow)


func _build_bottom(box: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var reset_btn := Button.new()
	reset_btn.text = "Сбросить всё"
	reset_btn.add_theme_font_size_override("font_size", 12)
	reset_btn.pressed.connect(_reset_all)
	row.add_child(reset_btn)
	var export_btn := Button.new()
	export_btn.text = "Экспортировать конфиг"
	export_btn.add_theme_font_size_override("font_size", 12)
	export_btn.pressed.connect(_export_config)
	row.add_child(export_btn)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var pause_cb := CheckBox.new()
	pause_cb.text = "Пауза при открытии"
	pause_cb.add_theme_font_size_override("font_size", 12)
	pause_cb.toggled.connect(func(v: bool): pause_on_open = v)
	row.add_child(pause_cb)
	box.add_child(row)
