extends "res://scripts/mobs/mob_base.gd"

## Чёрный славянин — метатель зиг из армии владыки (мини-босс 5-го уровня).

const ZigiScene := preload("res://scenes/objects/zigi.tscn")


func _init() -> void:
	radius = 12.0
	max_hp = 60.0
	hp = 60.0
	speed = 74.0
	dmg = 9.0
	xp_value = 3
	ranged = true
	preferred_range = 250.0
	display_name = "ЧЁРНЫЙ СЛАВЯНИН"
	projectile_scene = ZigiScene
