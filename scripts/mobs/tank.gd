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


var step_t := 0.0


func _extra_ai(delta: float, _player, _d: float, _dir: Vector2, _slow: float) -> void:
	step_t -= delta
	if step_t <= 0.0:
		step_t = 0.45
		Game.fx_dust(position + Vector2(0.0, radius * 0.6), 2)

