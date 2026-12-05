extends "res://scripts/mobs/mob_base.gd"

## Зомби-броневик: медленный и толстый, получает вдвое меньше урона
## благодаря ржавому бронелисту на груди.

@export var armor_factor := 0.5


func _init() -> void:
	radius = 15.0
	max_hp = 110.0
	hp = 110.0
	speed = 36.0
	dmg = 14.0
	xp_value = 3
	display_name = "ЗОМБИ-БРОНЕВИК"


func take_damage(amount: float) -> void:
	super.take_damage(amount * armor_factor)


func _draw() -> void:
	super._draw()
	draw_circle(Vector2(0.0, 3.0), 13.0, Color("5a6258"))
	draw_rect(Rect2(-9.0, -6.0, 18.0, 14.0), Color("707878"))
	draw_rect(Rect2(-9.0, -6.0, 18.0, 14.0), Color("4a4f4a"), false, 2.0)
	draw_line(Vector2(-6.0, -1.0), Vector2(6.0, -1.0), Color("3a3f3a"), 1.5)
	draw_line(Vector2(-6.0, 3.0), Vector2(6.0, 3.0), Color("3a3f3a"), 1.5)
	draw_rect(Rect2(-6.0, -18.0, 12.0, 5.0), Color("586058"))
	draw_circle(Vector2(0.0, -14.0), 6.0, Color("6a7268"))
	draw_circle(Vector2(-2.0, -15.0), 1.2, Color("ff6050"))
	draw_circle(Vector2(2.0, -15.0), 1.2, Color("ff6050"))
