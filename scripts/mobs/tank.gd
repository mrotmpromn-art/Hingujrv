extends "res://scripts/mobs/mob_base.gd"

## Здоровяк: огромный, медленный, живучий. Шипастая шкура: иммунитет к
## отбрасыванию и ослабленное замедление.


func _init() -> void:
	radius = 20.0
	max_hp = 248.0
	hp = 248.0
	speed = 43.0
	dmg = 24.0
	xp_value = 4
	display_name = "ЗДОРОВЯК"
	no_knockback = true


func _slow_power(power: float) -> float:
	return 1.0 - (1.0 - power) * 0.5

