extends Node2D

## Разлом из землетрясения: 2 секунды красная линия-телеграф, потом земля расходится.
## Наступивший игрок или зомби проваливается (мгновенная гибель); боссы вместо смерти
## получают урон (не чаще раза в секунду, пока стоят в разломе).

@export_group("Разлом")
@export var telegraph_time := 2.0
@export var life_time := 9.0
@export var length := 150.0
@export var width := 26.0
@export var boss_dmg_pct := 0.05

var phase := 0
var phase_t := 0.0
var boss_cd := 0.0
var angle := 0.0


func _ready() -> void:
	z_index = -1
	angle = randf_range(0.0, TAU)


func _physics_process(delta: float) -> void:
	if Game.paused:
		return
	phase_t += delta
	boss_cd = maxf(0.0, boss_cd - delta)
	if phase == 0:
		if phase_t >= telegraph_time:
			phase = 1
			phase_t = 0.0
			Sfx.play("boom")
			Game.request_blood(position, Color("6a5a3a"), 12)
	elif phase == 1:
		_consume()
		if phase_t >= life_time:
			queue_free()
			return
	queue_redraw()


func _dist_to_strip(p: Vector2) -> float:
	var dir := Vector2(cos(angle), sin(angle))
	var local := p - position
	var along: float = clampf(local.dot(dir), -length / 2.0, length / 2.0)
	var closest := position + dir * along
	return p.distance_to(closest)


func _consume() -> void:
	for pl in get_tree().get_nodes_in_group("player"):
		if pl.hp <= 0.0:
			continue
		if _dist_to_strip(pl.position) < width / 2.0 + float(pl.radius) * 0.5:
			pl.hp = 0.0
			pl._die("провалился в разлом")
			Game.request_blood(pl.position, Color("8a6a40"), 20)
	for z in get_tree().get_nodes_in_group("zombies"):
		if z.hp <= 0.0:
			continue
		if _dist_to_strip(z.position) < width / 2.0 + float(z.radius) * 0.5:
			if z.is_boss:
				if boss_cd <= 0.0:
					boss_cd = 1.0
					z.take_damage(z.max_hp * boss_dmg_pct)
					Game.request_blood(z.position, Color("8a6a40"), 10)
			else:
				z._die()


func _draw() -> void:
	var dir := Vector2(cos(angle), sin(angle))
	var half := Vector2(dir.x * length / 2.0, dir.y * length / 2.0)
	if phase == 0:
		var pulse := 0.35 + 0.35 * absf(sin(Time.get_ticks_msec() / 1000.0 * 10.0))
		draw_line(-half, half, Color(1.0, 0.2, 0.1, pulse), width * 0.5)
		draw_line(-half, half, Color(1.0, 0.35, 0.2, 0.85), 2.5)
		return
	var fade := clampf(1.0 - (phase_t - (life_time - 1.0)) / 1.0, 0.0, 1.0) if phase_t > life_time - 1.0 else 1.0
	var col := Color(0.05, 0.035, 0.02, 0.9 * fade)
	var perp := Vector2(-dir.y, dir.x)
	var pts := PackedVector2Array([
		-half + perp * width / 2.0,
		half + perp * width / 2.0,
		half - perp * width / 2.0,
		-half - perp * width / 2.0,
	])
	draw_colored_polygon(pts, col)
	for k in 5:
		var t := -0.4 + 0.2 * float(k)
		var base := dir * (length / 2.0 * t)
		draw_line(base - perp * width * 0.35, base + perp * width * 0.35, Color(0.0, 0.0, 0.0, 0.5 * fade), 2.0)
	draw_line(-half, half, Color(0.0, 0.0, 0.0, 0.6 * fade), 3.0)
