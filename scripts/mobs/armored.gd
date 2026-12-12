extends "res://scripts/mobs/mob_base.gd"

## Зомби-броневик: самый медленный и очень живучий. Баллистическая защита:
## прямой урон пулями режется на 50% (искры + рикошет), но процентный урон
## от поджога/молний, взрывов бомберов и разломов проходит полностью.
## Прикрывает собой слабых зомби за своей спиной.

@export var armor_factor := 0.5


func _init() -> void:
	radius = 15.0
	max_hp = 192.0
	hp = 192.0
	speed = 30.0
	dmg = 18.0
	xp_value = 3
	display_name = "ЗОМБИ-БРОНЕВИК"


func take_damage_from(amount: float, _from_pos: Vector2) -> void:
	hp -= amount * armor_factor * float(Game.loc().armor)
	hit_t = 0.12
	Game.fx_sparks(position + Vector2(0.0, -8.0), Color("ffe0a0"), 5, 160.0)
	Game.fx_shard(position, Color("c8d0d8"), 2, 130.0)
	Sfx.play("hit")
	if hp <= 0.0:
		_die()


func _draw() -> void:
	super._draw()
	if has_meta("has_custom_img"):
		return
	draw_circle(Vector2(0.0, 3.0), 13.0, Color("5a6258"))
	draw_rect(Rect2(-9.0, -6.0, 18.0, 14.0), Color("3a4636"))
	draw_polygon(PackedVector2Array([Vector2(-9.0, -6.0), Vector2(9.0, -6.0), Vector2(7.0, 8.0), Vector2(-7.0, 8.0)]), PackedColorArray([Color("2c352a"), Color("33402f"), Color("33402f"), Color("2c352a")]))
	draw_rect(Rect2(-4.5, -4.0, 9.0, 5.0), Color("1e2620"))
	draw_rect(Rect2(-8.0, 0.0, 3.5, 5.0), Color("1e2620"))
	draw_rect(Rect2(4.5, 0.0, 3.5, 5.0), Color("1e2620"))
	draw_line(Vector2(-9.0, -6.0), Vector2(9.0, -6.0), Color("55624f"), 2.0)
	draw_line(Vector2(-6.0, 2.0), Vector2(6.0, 2.0), Color("55624f"), 1.5)
	draw_rect(Rect2(-6.0, -18.0, 12.0, 5.0), Color("586058"))
	draw_circle(Vector2(0.0, -14.0), 6.0, Color("6a7268"))
	draw_circle(Vector2(-2.0, -15.0), 1.2, Color("ff6050"))
	draw_circle(Vector2(2.0, -15.0), 1.2, Color("ff6050"))
