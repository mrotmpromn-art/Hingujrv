extends "res://scripts/mobs/mob_base.gd"

## Зомби-картошка: коренастый, подплотный, катится к цели.

func _init() -> void:
	radius = 14.0
	max_hp = 85.0
	hp = 85.0
	speed = 40.0
	dmg = 15.0
	xp_value = 3
