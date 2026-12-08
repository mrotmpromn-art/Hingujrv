extends "res://scripts/mobs/mob_base.gd"

## Бегун: тощий, быстрый, хрупкий. При сближении делает рваные зигзаг-рывки,
## чтобы сбить прицел. Получив урон, не замедляется.


func _init() -> void:
	radius = 10.0
	max_hp = 25.0
	hp = 25.0
	speed = 90.0
	dmg = 10.0
	xp_value = 2
	display_name = "БЕГУН"


var dash_cd := 0.0
var dash_t := 0.0
var dash_side := 1.0
var trail_t := 0.0


func _extra_ai(delta: float, _player, d: float, dir: Vector2, slow: float) -> void:
	dash_cd = maxf(0.0, dash_cd - delta)
	if dash_t > 0.0:
		dash_t -= delta
		trail_t -= delta
		if trail_t <= 0.0:
			trail_t = 0.05
			Game.fx_ghost(position, radius, Color(0.65, 0.9, 0.65, 0.35))
		var zig := dir.rotated(dash_side * 0.6)
		position += zig * speed * 1.7 * slow * Game.anomaly_speed_mult * delta
		return
	if dash_cd <= 0.0 and d > 90.0 and d < 260.0:
		dash_t = 0.35
		dash_cd = 1.6
		dash_side = 1.0 if randf() < 0.5 else -1.0
