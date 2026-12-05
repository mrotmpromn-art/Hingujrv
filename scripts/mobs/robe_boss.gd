extends "res://scripts/mobs/mob_base.gd"

## Владыка в бело-красной рясе — глава армии чёрных славян (мини-босс 5-го уровня).

const ZigiScene := preload("res://scenes/objects/zigi.tscn")


func _init() -> void:
	radius = 22.0
	max_hp = 400.0
	hp = 400.0
	speed = 54.0
	dmg = 16.0
	xp_value = 10
	ranged = true
	preferred_range = 280.0
	is_boss = true
	display_name = "ВЛАДЫКА В БЕЛО-КРАСНОЙ РЯСЕ"
	projectile_scene = ZigiScene
