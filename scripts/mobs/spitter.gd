extends "res://scripts/mobs/mob_base.gd"

## Плевун: дальнобойный артиллерист. Держит дистанцию 60-70% ширины экрана,
## отступает при сближении. Раз в 3.5 сек плюёт кислотой: сгусток взрывается
## и оставляет кислотную лужу на 3 секунды (периодический урон при наступании).

@export var pool_time := 3.0
@export var pool_dps_mult := 1.2

const PoolScene := preload("res://scenes/objects/acid_pool.tscn")


func _init() -> void:
	radius = 12.0
	max_hp = 44.0
	hp = 44.0
	speed = 55.0
	dmg = 9.0
	xp_value = 3
	ranged = true
	preferred_range = 620.0
	spit_interval = 3.5
	spit_range = 660.0
	display_name = "ПЛЕВУН"


func _spit(dir: Vector2) -> void:
	var a = projectile_scene.instantiate()
	a.position = position + dir * (radius + 6.0)
	a.velocity = dir * spit_speed
	a.damage = maxf(1.0, dmg)
	a.set("pool_time", pool_time)
	a.set("pool_dps_mult", pool_dps_mult)
	get_parent().add_child(a)
	Sfx.play("spit")
