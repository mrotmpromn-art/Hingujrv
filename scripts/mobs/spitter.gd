extends "res://scripts/mobs/mob_base.gd"

## Плевун: держит дистанцию и плюёт кислотой.


func _init() -> void:
	radius = 12.0
	max_hp = 45.0
	hp = 45.0
	speed = 42.0
	dmg = 9.0
	xp_value = 3
	ranged = true
	preferred_range = 240.0
