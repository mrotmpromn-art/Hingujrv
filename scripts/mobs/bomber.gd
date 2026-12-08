extends "res://scripts/mobs/mob_base.gd"

## Зомби-бомбер: быстрый, с шашками динамита. Вблизи игрока начинает мигать
## красным и через 0.8 сек подрывает себя. Взрыв (при смерти или самоподрыве):
## сильный урон игроку + 20% макс. HP всем зомби вокруг (кроме боссов).
## Подрыв одного бомбера вызывает цепную реакцию других.

@export var explosion_radius := 110.0
@export var explosion_dmg_mult := 3.0
@export var zombie_dmg_pct := 0.2
@export var fuse_time := 0.8

var fuse := -1.0


func _init() -> void:
	radius = 14.0
	max_hp = 55.0
	hp = 55.0
	speed = 73.0
	dmg = 10.0
	xp_value = 2
	display_name = "ЗОМБИ-БОМБЕР"


func _extra_ai(delta: float, player, d: float, _dir: Vector2, _slow: float) -> void:
	if fuse > 0.0:
		fuse -= delta
		if fuse <= 0.0:
			_die()
		return
	if player != null and d < radius + float(player.radius) + 10.0:
		fuse = fuse_time


func _die() -> void:
	var player = _nearest_player()
	if player != null and position.distance_to(player.position) < explosion_radius:
		player.take_damage(maxf(6.0, dmg * explosion_dmg_mult), "взрыв зомби-бомбера")
	for z in Game.physics_group("zombies"):
		if z == self or z.hp <= 0.0 or z.is_boss:
			continue
		if position.distance_to(z.position) < explosion_radius:
			z.take_damage(z.max_hp * zombie_dmg_pct)
			Game.fx_sparks(z.position, Color("ff5040"), 3, 90.0)
	Game.fx_pulse(position, Color("ff6030"), 18.0, explosion_radius * 1.15, 0.4)
	Game.fx_flame(position, 10)
	Game.fx_smoke(position, 6, Color(0.25, 0.2, 0.18, 0.55))
	Game.fx_shake(8.0)
	Game.request_blood(position, Color("ff8040"), 26)
	Sfx.play("boom")
	super._die()


func _draw() -> void:
	super._draw()
	var fast := fuse > 0.0
	var rate := 16.0 if fast else 8.0
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * rate)
	if fast:
		draw_circle(Vector2.ZERO, radius + 6.0, Color(1.0, 0.15, 0.1, 0.25 + pulse * 0.35))
	if has_meta("has_custom_img"):
		return
	draw_circle(Vector2(0.0, 2.0), 12.0, Color("7a6a4a"))
	draw_circle(Vector2(0.0, 2.0), 7.0, Color(1.0, 0.45, 0.2, 0.5 + pulse * 0.4))
	for dy in [-9.0, -5.0, -1.0]:
		draw_rect(Rect2(-3.0 + dy * 0.3, dy, 6.0, 3.5), Color("a03028"))
		draw_rect(Rect2(-3.0 + dy * 0.3, dy, 6.0, 1.2), Color("c04838"))
		draw_line(Vector2(3.0 + dy * 0.3, dy + 1.5), Vector2(6.0 + dy * 0.3, dy), Color("d8c8a0"), 1.0)
	draw_circle(Vector2(0.0, -11.0), 6.0, Color("a85848"))
	draw_circle(Vector2(-2.0, -12.0), 1.2, Color("ffd0a0"))
	draw_circle(Vector2(2.0, -12.0), 1.2, Color("ffd0a0"))
	draw_line(Vector2(0.0, -17.0), Vector2(3.0, -22.0), Color("603820", 0.9), 2.0)
	draw_circle(Vector2(3.5, -23.0), 1.5 + pulse * 1.5, Color("ffb040"))
