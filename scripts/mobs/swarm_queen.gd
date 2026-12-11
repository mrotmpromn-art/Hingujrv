extends "res://scripts/mobs/boss_base.gd"

## Босс 9 уровня — «Королева Роя». Матка-инфиктор.
## Гнезда паразитов: 3 кокона, если не уничтожить за 3 сек — по 3 летающих мозга.
## Едкая паутина: веер липких снарядов, замедление 50% на 4 секунды.

const CocoonScene := preload("res://scenes/objects/boss_cocoon.tscn")
const WebScene := preload("res://scenes/objects/web_shot.tscn")

@export_group("Гнезда паразитов")
@export var nest_interval := 10.0
@export var nest_count := 3
@export_group("Едкая паутина")
@export var web_interval := 7.0
@export var web_count := 5
@export var web_speed := 240.0

var nest_cd := 4.0
var web_cd := 2.5


func _init() -> void:
	radius = 34.0
	max_hp = 5250.0
	hp = 5250.0
	speed = 36.0
	dmg = 22.0
	xp_value = 28
	is_boss = true
	display_name = "КОРОЛЕВА РОЯ"
	ranged = true
	preferred_range = 280.0


func _physics_process(delta: float) -> void:
	if Game.net_active and not is_multiplayer_authority():
		wob += 9.0 * delta
		if hp <= 0.0:
			queue_free()
			return
		_animate()
		queue_redraw()
		return
	super._physics_process(delta)
	if Game.state != Game.State.PLAY or hp <= 0.0 or dormant:
		return
	nest_cd -= delta * rate_mult * Game.dbg_boss_cd
	web_cd -= delta * rate_mult * Game.dbg_boss_cd
	if nest_cd <= 0.0:
		nest_cd = nest_interval
		for k in nest_count:
			var pt := Vector2(randf_range(100.0, Game.world_w - 100.0), randf_range(100.0, Game.world_h - 100.0))
			var pl = _nearest_player()
			if pl != null and pt.distance_to(pl.position) < 120.0:
				pt = pt + (pt - pl.position).normalized() * 140.0
			var c = CocoonScene.instantiate()
			c.position = pt.clamp(Vector2(60.0, 60.0), Vector2(Game.world_w - 60.0, Game.world_h - 60.0))
			Game.net_spawn_node(c)
		Game.push_msg("КОРОЛЕВА РОЯ ОТКЛАДЫВАЕТ КОКОНЫ! Уничтожь их!", Color("ff90c0"))
		Sfx.play("boss9_nest")
		vuln_pause(2.25)
	if web_cd <= 0.0:
		web_cd = web_interval
		var pl = _nearest_player()
		var base := 0.0
		if pl != null:
			base = (pl.position - position).angle()
		for k in web_count:
			var a := base - 0.3 + 0.6 * float(k) / float(maxi(1, web_count - 1))
			var w = WebScene.instantiate()
			w.position = position + Vector2(cos(a), sin(a)) * (radius + 8.0)
			w.velocity = Vector2(cos(a), sin(a)) * web_speed
			Game.net_spawn_node(w)
		Game.push_msg("ЕДКАЯ ПАУТИНА!", Color("c0ff90"))
		Sfx.play("boss9_web")
		vuln_pause(2.25)
	queue_redraw()


func _draw() -> void:
	super._draw()
	if has_meta("has_custom_img"):
		return
	var t := Time.get_ticks_msec() / 1000.0
	var wob_l := sin(t * 2.5) * 2.0
	draw_circle(Vector2(0.0, 10.0), 30.0, Color("4a2040"))
	draw_circle(Vector2(0.0, -2.0 + wob_l), 26.0, Color("5c2a50"))
	for k in 5:
		var a := -PI / 2.0 + (float(k) - 2.0) * 0.4
		var base := Vector2(cos(a), sin(a)) * 24.0 + Vector2(0.0, -18.0 + wob_l)
		var tip := Vector2(cos(a), sin(a)) * 38.0 + Vector2(0.0, -18.0 + wob_l)
		draw_line(base, tip, Color("ffd040"), 3.5)
		draw_circle(tip, 3.0, Color("ffd040"))
	draw_circle(Vector2(-8.0, -8.0 + wob), 3.4, Color("ff80c0"))
	draw_circle(Vector2(8.0, -8.0 + wob), 3.4, Color("ff80c0"))
	draw_circle(Vector2(0.0, 14.0), 14.0 + 2.0 * sin(t * 4.0), Color(0.75, 0.35, 0.6, 0.7))
