extends Node2D

## Предмет на земле: патроны, аптечка, еда, ружьё.

var kind := "ammo"
var windex := 0
var custom_img: Texture2D = null
var custom_spr: Sprite2D = null


## Имя файла своей картинки для этого предмета (папка custom).
func _custom_slug() -> String:
	match kind:
		"ammo":
			return "патроны"
		"medkit":
			return "аптечка"
		"canned":
			return "консервы"
		"fish":
			return "рыба"
		"boots":
			return "ботинки"
		"wbuff":
			return "бафф"
		"pistol":
			return "пистолет"
		"rifle":
			return "ружьё"
		"weapon":
			return Game.weapon_slug(windex)
	return ""


func _ready() -> void:
	add_to_group("pickup")
	# Дроп всегда выше луж на полу, чтобы лужа не закрывала предмет.
	z_index = 2
	custom_img = Game.custom_tex(_custom_slug())
	if custom_img != null:
		# Ружьё и пистолет — широкие картинки: держим их по ширине, иначе они
		# получаются больше игрока.
		var max_w := 0.0
		if kind == "pistol" or kind == "rifle" or kind == "weapon":
			max_w = 26.0
		custom_spr = Game.apply_custom_sprite(self, _custom_slug(), 24.0, Vector2(0.0, -2.0), max_w)


func _physics_process(_delta: float) -> void:
	if custom_spr != null:
		custom_spr.position.y = -2.0 + sin(Time.get_ticks_msec() / 1000.0 * 3.0) * 0.6
	if Game.state == Game.State.PLAY and not Game.paused and kind != "rifle" and kind != "pistol":
		var player = null
		var pd := 1000000000.0
		for p in Game.physics_group("player"):
			if p.get("dead") or p.get("downed"):
				continue
			var d = position.distance_to(p.position)
			if d < pd:
				pd = d
				player = p
		if player != null and pd < 24.0:
			if not Game.net_active or multiplayer.is_server():
				_collect(player)
			return
	queue_redraw()


## Подбор обрабатывает только сервер (первый коснувшийся), эффект уходит игроку по RPC.
func _collect(player: Node2D) -> void:
	Game.net_player_effect(player, kind, windex)
	if kind == "weapon":
		get_tree().call_group("main", "_on_weapon_taken")
	queue_free()


func _draw() -> void:
	var bob := sin(Time.get_ticks_msec() / 1000.0 * 3.0) * 1.5
	var y := bob
	var pglow := 0.09 + 0.04 * sin(Time.get_ticks_msec() / 1000.0 * 3.0)
	draw_circle(Vector2(0.0, 5.0), 15.0, Color(1.0, 0.95, 0.7, pglow))
	draw_circle(Vector2(0.0, 5.0), 9.0, Color(1.0, 0.95, 0.7, pglow * 0.8))
	if custom_img != null:
		if kind == "pistol" or kind == "rifle":
			var pl = null
			for p in Game.process_group("player"):
				pl = p
				break
			if pl != null and position.distance_to(pl.position) < 60.0:
				_label("E — взять", -26.0)
			return
	match kind:
		"pistol":
			draw_rect(Rect2(-13.0, -6.0 + y, 26.0, 7.0), Color("565a62"))
			draw_rect(Rect2(-13.0, -6.0 + y, 26.0, 2.0), Color("787e88"))
			draw_rect(Rect2(-13.0, -0.5 + y, 26.0, 1.5), Color("33363c"))
			draw_rect(Rect2(13.0, -5.0 + y, 4.0, 4.0), Color("22242a"))
			draw_polygon(PackedVector2Array([Vector2(-13.0, 0.0 + y), Vector2(-4.0, 0.0 + y), Vector2(-6.5, 11.0 + y), Vector2(-15.0, 11.0 + y)]), PackedColorArray([Color("3a3026"), Color("42382c"), Color("332a20"), Color("2c241c")]))
			draw_rect(Rect2(-13.5, 2.5 + y, 10.0, 1.5), Color("1e1a14"))
			draw_arc(Vector2(-3.0, 2.5 + y), 4.0, 0.0, PI, 12, Color("22242a"), 2.0)
			draw_rect(Rect2(-13.0, -6.0 + y, 26.0, 7.0), Color("26282e"), false, 1.0)
			var player = null
			var pd := 1000000000.0
			for p in Game.process_group("player"):
				var d = position.distance_to(p.position)
				if d < pd:
					pd = d
					player = p
			if player != null and pd < 60.0:
				_label("E — взять пистолет", -26.0)
		"rifle":
			draw_line(Vector2(-20.0, 6.0 + y), Vector2(-10.0, -1.0 + y), Color("6a4a28"), 6.0)
			draw_line(Vector2(-10.0, -1.0 + y), Vector2(18.0, -4.0 + y), Color("4a3620"), 5.0)
			draw_line(Vector2(-2.0, -2.5 + y), Vector2(22.0, -5.5 + y), Color("383838"), 3.0)
			draw_line(Vector2(22.0, -5.5 + y), Vector2(24.0, -5.0 + y), Color("2a2a2a"), 4.0)
			draw_rect(Rect2(0.0, -0.5 + y, 8.0, 5.0), Color("30302e"))
			draw_circle(Vector2(-4.0, -4.0 + y), 2.5, Color("c0a040"))
			var player = null
			var pd := 1000000000.0
			for p in Game.process_group("player"):
				var d = position.distance_to(p.position)
				if d < pd:
					pd = d
					player = p
			if player != null and pd < 60.0:
				_label("E — взять ружьё", -26.0)
		"ammo":
			draw_rect(Rect2(-10.0, -6.0 + y, 20.0, 13.0), Color("3e4a2e"))
			draw_rect(Rect2(-10.0, -6.0 + y, 20.0, 13.0), Color("20260f"), false, 1.5)
			draw_rect(Rect2(-10.0, -2.0 + y, 20.0, 4.0), Color("c8a03a"))
			for k in 3:
				draw_rect(Rect2(-6.0 + k * 5.0, -12.0 + y, 3.0, 7.0), Color("c8a03a"))
				draw_polygon(PackedVector2Array([Vector2(-6.0 + k * 5.0, -12.0 + y), Vector2(-4.5 + k * 5.0, -15.0 + y), Vector2(-3.0 + k * 5.0, -12.0 + y)]), PackedColorArray([Color("e0c060"), Color("e0c060"), Color("e0c060")]))
		"medkit":
			draw_rect(Rect2(-11.0, -8.0 + y, 22.0, 16.0), Color("e8e8e8"))
			draw_rect(Rect2(-11.0, -8.0 + y, 22.0, 16.0), Color("909090"), false, 1.5)
			draw_rect(Rect2(-6.0, -8.0 + y, 12.0, 3.0), Color("c0c0c0"))
			draw_rect(Rect2(-2.0, -5.0 + y, 4.0, 10.0), Color("cc3333"))
			draw_rect(Rect2(-5.0, -2.0 + y, 10.0, 4.0), Color("cc3333"))
		"canned":
			draw_rect(Rect2(-7.0, -9.0 + y, 14.0, 18.0), Color("9aa4ae"))
			draw_rect(Rect2(-7.0, -3.0 + y, 14.0, 7.0), Color("b8452e"))
			draw_rect(Rect2(-7.0, -1.0 + y, 14.0, 3.0), Color("e8d8a0"))
			draw_rect(Rect2(-7.5, -9.5 + y, 15.0, 2.0), Color("c8ccd2"))
			draw_rect(Rect2(-7.5, 7.5 + y, 15.0, 2.0), Color("c8ccd2"))
		"fish":
			draw_polygon(PackedVector2Array([Vector2(-12.0, y), Vector2(-6.0, -5.0 + y), Vector2(8.0, -4.0 + y), Vector2(12.0, y), Vector2(8.0, 4.0 + y), Vector2(-6.0, 5.0 + y)]), PackedColorArray([Color("6fa3c8"), Color("8fb8d8"), Color("6fa3c8"), Color("6fa3c8"), Color("8fb8d8"), Color("6fa3c8")]))
			draw_polygon(PackedVector2Array([Vector2(-12.0, y), Vector2(-18.0, -5.0 + y), Vector2(-17.0, y), Vector2(-18.0, 5.0 + y)]), PackedColorArray([Color("5a8ab0"), Color("5a8ab0"), Color("5a8ab0"), Color("5a8ab0")]))
			draw_circle(Vector2(8.0, -1.0 + y), 1.5, Color("202020"))
		"weapon":
			var wname: String = Game.WEAPONS[clampi(windex, 0, Game.WEAPONS.size() - 1)].name
			draw_rect(Rect2(-14.0, -2.0 + y, 30.0, 4.0), Color("3a3a40"))
			draw_rect(Rect2(-14.0, -3.0 + y, 30.0, 1.5), Color("26262c"))
			draw_rect(Rect2(-6.0, 2.0 + y, 6.0, 8.0), Color("26262c"))
			draw_rect(Rect2(-6.0, 2.0 + y, 6.0, 2.5), Color("1a1a1e"))
			draw_rect(Rect2(10.0, -6.0 + y, 5.0, 5.0), Color("2e2e34"))
			draw_circle(Vector2(-2.0, -5.0 + y), 2.0, Color("c0a040"))
			var glow := 0.25 + sin(Time.get_ticks_msec() / 1000.0 * 5.0) * 0.12
			draw_circle(Vector2(0.0, y), 24.0, Color(1.0, 0.91, 0.63, glow))
			var player2 = null
			var pd2 := 1000000000.0
			for p2 in Game.process_group("player"):
				var d2 = position.distance_to(p2.position)
				if d2 < pd2:
					pd2 = d2
					player2 = p2
			if player2 != null and pd2 < 60.0:
				_label(wname, -30.0)
		"wbuff":
			var wglow := 0.3 + sin(Time.get_ticks_msec() / 1000.0 * 6.0) * 0.15
			draw_circle(Vector2(0.0, y), 17.0, Color(1.0, 0.8, 0.3, wglow))
			draw_rect(Rect2(-7.0, -11.0 + y, 14.0, 22.0), Color("6a5a2a"))
			draw_rect(Rect2(-7.0, -11.0 + y, 14.0, 22.0), Color("c8a03a"), false, 1.5)
			draw_circle(Vector2(-3.0, -4.0 + y), 3.0, Color("ff7030"))
			draw_circle(Vector2(3.0, 3.0 + y), 3.0, Color("50a0ff"))
			var wplayer = null
			var wpd := 1000000000.0
			for wp in Game.process_group("player"):
				var wd = position.distance_to(wp.position)
				if wd < wpd:
					wpd = wd
					wplayer = wp
			if wplayer != null and wpd < 60.0:
				_label("БАФ ОРУЖИЯ", -30.0)
		"boots":
			draw_rect(Rect2(-11.0, -9.0 + y, 7.0, 12.0), Color("8a5a2a"))
			draw_rect(Rect2(-12.0, 3.0 + y, 12.0, 5.0), Color("5c3d1c"))
			draw_rect(Rect2(2.0, -9.0 + y, 7.0, 12.0), Color("8a5a2a"))
			draw_rect(Rect2(1.0, 3.0 + y, 12.0, 5.0), Color("5c3d1c"))
			draw_rect(Rect2(-11.0, -11.0 + y, 7.0, 3.0), Color("a0703a"))
			draw_rect(Rect2(2.0, -11.0 + y, 7.0, 3.0), Color("a0703a"))


func _label(text: String, y: float) -> void:
	var size := ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
	draw_rect(Rect2(-size.x / 2.0 - 6.0, y - 13.0, size.x + 12.0, 18.0), Color(0.08, 0.055, 0.024, 0.8))
	draw_string(ThemeDB.fallback_font, Vector2(-size.x / 2.0, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("ffe9a0"))
