extends "res://scripts/mobs/mob_base.gd"

## Обычный зомби: медленный, злой, их всегда много.


func _init() -> void:
	radius = 13.0
	max_hp = 55.0
	hp = 55.0
	speed = 50.0
	dmg = 12.0
	xp_value = 1
