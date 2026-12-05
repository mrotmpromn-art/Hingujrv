extends Node2D

## Колосс пустоши — финальный босс 10-го уровня. Голова торчит из-за верхнего
## края экрана (урон проходит только по голове), руки по бокам бьют по земле
## в случайных местах (область одной руки — 35% ширины экрана) с красным
## телеграфом, изо рта вылетают медленные большие снаряды.

signal mob_died(mob)

const MouthScene := preload("res://scenes/objects/mouth_shot.tscn")

const HEAD_R := 55.0

@export_group("Руки")
@export var arm_interval := 6.0
@export var arm_telegraph := 1.3
@export var arm_zone_pct := 0.35
@export var arm_damage := 28.0
@export_group("Пасть")
@export var mouth_interval := 4.5
@export var mouth_speed := 110.0

var hp := 1500.0
var max_hp := 1500.0
var radius := HEAD_R
var xp_value := 30
var is_boss := true
var is_final := true
var display_name := "КОЛОСС ПУСТОШИ"

var arm_cd_l := 4.0
var arm_cd_r := 6.0
var mouth_cd := 3.0


func zone_w() -> float:
	return Game.world_w * clampf(arm_zone_pct, 0.05, 1.0)
var telegraph_l := -1.0
var telegraph_r := -1.0
var zone_l := 0.0
var zone_r := 0.0
var hit_t := 0.0


func _ready() -> void:
	add_to_group("zombies")


func _physics_process(delta: float) -> void:
	if Game.state != Game.State.PLAY or hp <= 0.0:
		queue_redraw()
		return
	hit_t = maxf(0.0, hit_t - delta)
	_arm_tick(delta, true)
	_arm_tick(delta, false)
	mouth_cd -= delta
	if mouth_cd <= 0.0:
		mouth_cd = mouth_interval
		var player = _nearest_player()
		if player != null:
			var m = MouthScene.instantiate()
			m.position = Vector2(Game.world_w / 2.0, 10.0)
			m.velocity = (player.position - m.position).normalized() * mouth_speed
			get_parent().add_child(m)
			Sfx.play("spit")
	queue_redraw()


func _arm_tick(delta: float, left: bool) -> void:
	var cd := arm_cd_l if left else arm_cd_r
	var tel := telegraph_l if left else telegraph_r
	if tel >= 0.0:
		tel -= delta
		if tel <= 0.0:
			tel = -1.0
			cd = arm_interval
			var zone := zone_l if left else zone_r
			var player = _nearest_player()
			if player != null and player.position.x > zone and player.position.x < zone + zone_w():
				player.take_damage(arm_damage, "удар руки Колосса")
			var main_node = get_parent()
			if main_node != null and "shake" in main_node:
				main_node.shake = 14.0
			Game.request_blood(Vector2(zone + zone_w() / 2.0, Game.world_h - 40.0), Color("8a6a40"), 18)
			Sfx.play("boom")
	else:
		cd -= delta
		if cd <= 0.0:
			cd = arm_interval
			tel = arm_telegraph
			var zone := randf_range(zone_w() / 2.0, Game.world_w - zone_w() / 2.0)
			if left:
				zone_l = zone
			else:
				zone_r = zone
	if left:
		arm_cd_l = cd
		telegraph_l = tel
	else:
		arm_cd_r = cd
		telegraph_r = tel


func _nearest_player():
	var best = null
	var bd := 1000000000.0
	for p in get_tree().get_nodes_in_group("player"):
		var d = position.distance_to(p.position)
		if d < bd:
			bd = d
			best = p
	return best


func take_damage(amount: float) -> void:
	if hp <= 0.0:
		return
	hp -= amount
	hit_t = 0.12
	if hp <= 0.0:
		_die()


func _die() -> void:
	Game.on_mob_killed(xp_value)
	Sfx.play("boom")
	Game.request_blood(position, Color("5a7a2a"), 40)
	mob_died.emit(self)
	queue_free()


func _draw() -> void:
	_draw_arm(true)
	_draw_arm(false)
	var head_col := Color("5a7a3a") if hit_t <= 0.0 else Color("c0e0a0")
	draw_circle(Vector2.ZERO, HEAD_R + 6.0, Color("42591f"))
	draw_circle(Vector2.ZERO, HEAD_R, head_col)
	draw_circle(Vector2(-18.0, 10.0), 7.0, Color("ff5040"))
	draw_circle(Vector2(18.0, 10.0), 7.0, Color("ff5040"))
	draw_circle(Vector2(-18.0, 10.0), 3.0, Color("201008"))
	draw_circle(Vector2(18.0, 10.0), 3.0, Color("201008"))
	draw_rect(Rect2(-20.0, 30.0, 40.0, 14.0), Color("201408"))
	for k in 4:
		draw_polygon(PackedVector2Array([Vector2(-18.0 + k * 10.0, 30.0), Vector2(-14.0 + k * 10.0, 30.0), Vector2(-16.0 + k * 10.0, 40.0), Vector2(-20.0 + k * 10.0, 40.0)]), PackedColorArray([Color("d8d0b0"), Color("d8d0b0"), Color("d8d0b0"), Color("d8d0b0")]))


func _draw_arm(left: bool) -> void:
	var tel := telegraph_l if left else telegraph_r
	var zone := zone_l if left else zone_r
	var arm_x := -Game.world_w / 2.0 + 60.0 if left else Game.world_w / 2.0 - 60.0
	var reach_x := zone + zone_w() / 2.0 - position.x
	if tel >= 0.0:
		var pulse := 0.18 + 0.14 * absf(sin(Time.get_ticks_msec() / 1000.0 * 9.0))
		draw_rect(Rect2(zone - position.x, 0.0, zone_w(), Game.world_h), Color(0.9, 0.15, 0.1, pulse))
		draw_rect(Rect2(zone - position.x, 0.0, zone_w(), Game.world_h), Color(1.0, 0.3, 0.2, 0.7), false, 3.0)
	var lift := -140.0 if tel < 0.0 else -40.0 + (1.3 - tel) * 220.0
	var base := Vector2(arm_x, -position.y + 60.0)
	var hand := Vector2(reach_x if tel >= 0.0 else arm_x * 0.3, lift - position.y + 60.0)
	draw_line(base, hand, Color("42591f"), 26.0)
	draw_circle(hand, 20.0, Color("5a7a3a"))
	draw_circle(hand + Vector2(-6.0, -4.0), 6.0, Color("42591f"))
	draw_circle(hand + Vector2(7.0, -2.0), 6.0, Color("42591f"))
