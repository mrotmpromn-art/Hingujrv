extends "res://scripts/mobs/mob_base.gd"

## Здоровяк: огромный, медленный, живучий. Шипастая шкура: иммунитет к
## отбрасыванию и ослабленное замедление. Толчок: отбрасывает игрока и
## накладывает кровотечение (1% макс. HP/сек в течение 2 сек).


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


func _on_melee_hit(player) -> void:
	var push: Vector2 = (player.position - position).normalized()
	player.position += push * 42.0
	player._start_poison("кровотечение от шипов здоровяка", 2.0, player.max_hp * 0.01)
	Game.request_blood(player.position, Color("c03030"), 8)
