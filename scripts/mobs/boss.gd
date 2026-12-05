extends "res://scripts/mobs/mob_base.gd"

## Главный зомбарь: гора гниющего мяса с рывками.


func _init() -> void:
	radius = 30.0
	max_hp = 650.0
	hp = 650.0
	speed = 63.0
	dmg = 26.0
	xp_value = 15
	is_boss = true
