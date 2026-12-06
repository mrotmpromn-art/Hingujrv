extends "res://scripts/mobs/mob_base.gd"

## Зомби-масса — босс 5-го уровня: гигантский клубок зомби (600 HP).
## Идёт на игрока, бьёт в ближнем бою, каждые 7 секунд выплёвывает 3 обычных зомби.

const ZombieScene := preload("res://scenes/mobs/zombie.tscn")
const HellScene := preload("res://scenes/objects/familiar_shot.tscn")

@export var spawn_interval := 7.0
@export var spawn_count := 3
@export var zombie_cap := 24
@export_group("Шквал (андертаейл)")
@export var hell_enabled := true
@export var hell_interval := 6.0
@export var hell_count := 14
@export var hell_speed := 145.0
@export var hell_damage := 6.0
@export var hell_slow_time := 2.5
@export var hell_telegraph := 1.2

var spawn_cd := 7.0
var hell_cd := 4.0


func _init() -> void:
	radius = 38.0
	max_hp = 600.0
	hp = 600.0
	speed = 34.0
	dmg = 22.0
	xp_value = 12
	is_boss = true
	display_name = "ЗОМБИ-МАССА"


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if Game.state != Game.State.PLAY or hp <= 0.0 or dormant:
		return
	spawn_cd -= delta
	if spawn_cd <= 0.0:
		spawn_cd = spawn_interval
		if get_tree().get_nodes_in_group("zombies").size() < zombie_cap:
			var main_node = get_parent()
			for k in spawn_count:
				var z = ZombieScene.instantiate()
				z.position = position + Vector2(cos(TAU * float(k) / 3.0 + randf() * TAU), sin(TAU * float(k) / 3.0 + randf() * TAU)) * (radius + 14.0)
				z.max_hp = maxf(10.0, z.max_hp * Game.weaken)
				z.hp = z.max_hp
				z.dmg = maxf(1.0, z.dmg * Game.weaken)
				z.speed = z.speed * 0.9 * (0.6 + 0.4 * Game.weaken)
				get_parent().add_child(z)
				z.mob_died.connect(Callable(main_node, "_on_mob_died"))
			Game.push_msg("Масса выплёвывает зомби!", Color("ff8080"))
			Sfx.play("spit")
	if hell_enabled:
		hell_cd -= delta
		if hell_cd <= 0.0:
			hell_cd = hell_interval
			for k in hell_count:
				var a := TAU * float(k) / float(maxi(1, hell_count)) + randf_range(-0.05, 0.05)
				var s = HellScene.instantiate()
				s.mode = "frost"
				s.position = position + Vector2(cos(a), sin(a)) * (radius + 8.0)
				s.velocity = Vector2(cos(a), sin(a)) * hell_speed
				s.damage = hell_damage
				s.slow_time = hell_slow_time
				get_parent().add_child(s)
			Game.push_msg("МАССА ИСПУСКАЕТ ШКВАЛ ЛЬДА! Уворачивайся!", Color("a0d0ff"))
			Sfx.play("spit")
	queue_redraw()


func _draw() -> void:
	super._draw()
	var wob := sin(Time.get_ticks_msec() / 1000.0 * 4.0) * 2.0
	draw_circle(Vector2(0.0, 4.0), 36.0, Color("3a4a1e"))
	draw_circle(Vector2(-14.0, -6.0 + wob), 16.0, Color("4a5c26"))
	draw_circle(Vector2(13.0, -2.0 - wob), 18.0, Color("44541f"))
	draw_circle(Vector2(0.0, 10.0), 15.0, Color("50602c"))
	for e in [Vector2(-20.0, -12.0 + wob), Vector2(16.0, -8.0 - wob), Vector2(2.0, -20.0)]:
		draw_circle(e, 3.0, Color("ffd040"))
		draw_circle(e, 1.4, Color("201808"))
	draw_circle(Vector2(0.0, 8.0), 6.0, Color("1a1208"))
	if hell_enabled and hell_cd <= hell_telegraph and Game.state == Game.State.PLAY:
		var pulse := 0.35 + 0.25 * absf(sin(Time.get_ticks_msec() / 1000.0 * 10.0))
		draw_circle(Vector2.ZERO, radius + 14.0, Color(0.5, 0.8, 1.0, pulse * 0.45))
		draw_arc(Vector2.ZERO, radius + 18.0, 0.0, TAU, 40, Color(0.6, 0.85, 1.0, pulse), 3.0)
