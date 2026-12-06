extends "res://scripts/mobs/mob_base.gd"

## Зомби-хиллер: каждые 5 секунд лечит всех зомби на 10% их здоровья.
## За 2.5 секунды до лечения вокруг него появляется жёлтая аура.
## Смерть хиллера прекращает лечение (он просто исчезает из группы).

@export var heal_interval := 5.0
@export var heal_pct := 0.10
@export var aura_time := 2.5
@export var heal_radius := 260.0

var heal_cd := 5.0


func _init() -> void:
	radius = 13.0
	max_hp = 70.0
	hp = 70.0
	speed = 42.0
	dmg = 8.0
	xp_value = 3
	display_name = "ЗОМБИ-ХИЛЛЕР"


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if Game.state != Game.State.PLAY or hp <= 0.0 or dormant:
		return
	heal_cd -= delta
	if heal_cd <= 0.0:
		heal_cd = heal_interval
		var healed := 0
		for z in get_tree().get_nodes_in_group("zombies"):
			if z.hp > 0.0 and z.max_hp > 0.0 and z.hp < z.max_hp and position.distance_to(z.position) <= heal_radius:
				z.hp = minf(z.hp + z.max_hp * heal_pct, z.max_hp)
				healed += 1
		if healed > 0:
			Game.request_blood(position, Color("ffe86a"), 10)
			Sfx.play("heal")
	queue_redraw()


func _draw() -> void:
	super._draw()
	draw_circle(Vector2(0.0, 3.0), 11.0, Color("9ab87a"))
	draw_rect(Rect2(-9.0, -6.0, 18.0, 16.0), Color("f0f0ec"))
	draw_rect(Rect2(-9.0, -6.0, 18.0, 16.0), Color("c8c8c0"), false, 1.5)
	draw_line(Vector2(0.0, -3.0), Vector2(0.0, 4.0), Color("e04040"), 3.0)
	draw_line(Vector2(-3.5, 0.5), Vector2(3.5, 0.5), Color("e04040"), 3.0)
	draw_rect(Rect2(-7.0, -4.0, 3.0, 8.0), Color("dcdcd4"))
	draw_rect(Rect2(4.0, -4.0, 3.0, 8.0), Color("dcdcd4"))
	draw_rect(Rect2(-6.5, -19.0, 13.0, 5.0), Color("f8f8f4"))
	draw_line(Vector2(-2.5, -16.5), Vector2(2.5, -16.5), Color("e04040"), 2.0)
	draw_line(Vector2(0.0, -19.0), Vector2(0.0, -14.0), Color("e04040"), 2.0)
	draw_circle(Vector2(0.0, -13.5), 6.0, Color("a8c088"))
	draw_circle(Vector2(-2.0, -14.5), 1.2, Color("2a2a1a"))
	draw_circle(Vector2(2.0, -14.5), 1.2, Color("2a2a1a"))
	if heal_cd <= aura_time and heal_cd > 0.0:
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * 10.0)
		draw_circle(Vector2.ZERO, 48.0 + pulse * 14.0, Color(1.0, 0.9, 0.3, 0.20))
		draw_arc(Vector2.ZERO, 60.0, 0.0, TAU, 40, Color(1.0, 0.85, 0.2, 0.55), 2.5)
		draw_arc(Vector2.ZERO, heal_radius, 0.0, TAU, 56, Color(1.0, 0.9, 0.3, 0.18), 1.5)
