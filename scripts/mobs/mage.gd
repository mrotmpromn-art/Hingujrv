extends "res://scripts/mobs/mob_base.gd"

## Зомби-маг: держит дистанцию, каждые 5 секунд накладывает на игрока
## проклятие (3 секунды, 3% HP в секунду). За 3 секунды до каста —
## фиолетовая аура. Смерть мага прекращает проклятия.

@export var cast_interval := 5.0
@export var curse_time := 3.0
@export var curse_hp_pct := 0.03
@export var cast_range := 400.0
@export var aura_time := 3.0

var cast_cd := 5.0


func _init() -> void:
	radius = 13.0
	max_hp = 55.0
	hp = 55.0
	speed = 40.0
	dmg = 6.0
	xp_value = 4
	ranged = true
	preferred_range = 250.0
	display_name = "ЗОМБИ-МАГ"


func _spit(_dir: Vector2) -> void:
	pass


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if Game.state != Game.State.PLAY or hp <= 0.0 or dormant:
		return
	cast_cd -= delta
	if cast_cd <= 0.0:
		cast_cd = cast_interval
		var player = _nearest_player()
		if player != null and position.distance_to(player.position) < cast_range:
			player._start_poison("проклятие зомби-мага", curse_time, player.max_hp * curse_hp_pct)
			Game.request_blood(position, Color("b060ff"), 8)
			Sfx.play("spit")
	queue_redraw()


func _draw() -> void:
	super._draw()
	draw_polygon(PackedVector2Array([Vector2(-10.0, 12.0), Vector2(-7.0, -8.0), Vector2(0.0, -12.0), Vector2(7.0, -8.0), Vector2(10.0, 12.0)]), PackedColorArray([Color("4a3468"), Color("5c4480"), Color("5c4480"), Color("5c4480"), Color("4a3468")]))
	draw_circle(Vector2(0.0, -14.0), 6.0, Color("8a68b8"))
	draw_circle(Vector2(-2.0, -15.0), 1.2, Color("e0c0ff"))
	draw_circle(Vector2(2.0, -15.0), 1.2, Color("e0c0ff"))
	draw_line(Vector2(10.0, -6.0), Vector2(16.0, -18.0), Color("3a2a54"), 2.5)
	draw_circle(Vector2(16.0, -19.0), 3.0, Color("c090ff"))
	if cast_cd <= aura_time and cast_cd > 0.0:
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * 10.0)
		draw_circle(Vector2.ZERO, 22.0 + pulse * 7.0, Color(0.7, 0.4, 1.0, 0.22))
		draw_arc(Vector2.ZERO, 28.0, 0.0, TAU, 32, Color(0.7, 0.4, 1.0, 0.55), 2.0)
