extends "res://scripts/mobs/mob_base.gd"

## Бегун: тощий, быстрый, хрупкий. Не даёт стоять на месте.


func _init() -> void:
	radius = 10.0
	max_hp = 30.0
	hp = 30.0
	speed = 98.0
	dmg = 8.0
	xp_value = 2
