extends "res://scripts/mobs/mob_base.gd"

## Здоровяк: огромный, медленный, живучий, бьёт больно.


func _init() -> void:
	radius = 20.0
	max_hp = 165.0
	hp = 165.0
	speed = 27.0
	dmg = 20.0
	xp_value = 4
