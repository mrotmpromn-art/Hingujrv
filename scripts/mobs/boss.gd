extends "res://scripts/mobs/mob_base.gd"

## Главный зомбарь 10-го уровня: зомбарь Лукашенко.


func _init() -> void:
	radius = 30.0
	max_hp = 900.0
	hp = 900.0
	speed = 63.0
	dmg = 26.0
	xp_value = 15
	is_boss = true
	display_name = "ЗОМБАРЬ ЛУКАШЕНКО"
