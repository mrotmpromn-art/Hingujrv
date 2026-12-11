extends "res://scripts/mobs/boss_base.gd"

## Босс 7 уровня — «Безумный Алхимик». Хаотичные аномалии.
## Радиоактивный ранец: ядовитый шлейф, раз в 10 сек взлёт с бомбардировкой.
## Мутагенный взрыв: колба превращает обычных зомби в быстрых бронированных с полным HP.

@export_group("Радиоактивный ранец")
@export var gas_interval := 0.4
@export var gas_dps := 5.0
@export var jet_interval := 10.0
@export var jet_time := 2.5
@export var jet_bomb_interval := 0.3
@export_group("Мутагенный взрыв")
@export var mutagen_interval := 9.0
@export var mutagen_radius := 220.0
@export var mutagen_max := 3
@export var mutagen_warn := 1.2

var gas_cd := 0.5
var jet_cd := 5.0
var jet_t := -1.0
var jet_dir := Vector2.RIGHT
var jet_bomb_t := 0.0
var mutagen_cd := 7.0
var mut_state := 0
var mut_pos := Vector2.ZERO
var mut_t := 0.0


func _init() -> void:
	radius = 30.0
	max_hp = 4550.0
	hp = 4550.0
	speed = 52.0
	dmg = 18.0
	xp_value = 24
	is_boss = true
	display_name = "БЕЗУМНЫЙ АЛХИМИК"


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
	gas_cd -= delta
	jet_cd -= delta * rate_mult * Game.dbg_boss_cd
	mutagen_cd -= delta * rate_mult * Game.dbg_boss_cd
	if jet_t < 0.0:
		if gas_cd <= 0.0:
			gas_cd = gas_interval
			spawn_zone(position, 30.0, 3.0, gas_dps, Color(0.5, 0.9, 0.2, 0.3), 1.0, "ядовитый газ алхимика")
		if jet_cd <= 0.0:
			jet_cd = jet_interval
			jet_t = jet_time
			jet_bomb_t = 0.0
			jet_dir = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized()
			Game.push_msg("АЛХИМИК ВЗЛЕТАЕТ НА РАНЦЕ!", Color("7adf6a"))
			Sfx.play("boss7_jet")
	else:
		jet_t -= delta
		jet_bomb_t -= delta
		position += jet_dir * speed * 2.4 * delta
		position = position.clamp(Vector2(40.0, 40.0), Vector2(Game.world_w - 40.0, Game.world_h - 40.0))
		if jet_bomb_t <= 0.0:
			jet_bomb_t = jet_bomb_interval
			spawn_zone(position + Vector2(randf_range(-60.0, 60.0), randf_range(-60.0, 60.0)), 38.0, 3.0, 8.0, Color(1.0, 0.5, 0.1, 0.4), 1.0, "горючая смесь алхимика")
		if jet_t <= 0.0:
			jet_t = -1.0
			vuln_pause(2.5)
	if mut_state == 0 and mutagen_cd <= 0.0:
		var pl = _nearest_player()
		if pl != null:
			mut_pos = pl.position
			mut_state = 1
			mut_t = 0.0
			Game.push_msg("МУТАГЕННЫЙ ВЗРЫВ!", Color("7adf6a"))
			Sfx.play("boss7_mutagen")
	elif mut_state == 1:
		mut_t += delta
		if mut_t >= mutagen_warn:
			mut_state = 0
			mutagen_cd = mutagen_interval
			var cand: Array = []
			for z in Game.physics_group("zombies"):
				if is_instance_valid(z) and z.hp > 0.0 and not z.is_boss and z.position.distance_to(mut_pos) < mutagen_radius:
					cand.append(z)
			cand.sort_custom(func(a, b): return mut_pos.distance_to(a.position) < mut_pos.distance_to(b.position))
			for z in cand.slice(0, mutagen_max):
				z.speed *= 2.2
				z.hp = z.max_hp
				z.dmg = maxf(1.0, z.dmg * 1.3)
				z.modulate = Color(0.6, 1.4, 0.6)
			Game.request_blood(mut_pos, Color("7adf6a"), 24)
			Sfx.play("boss7_mutagen")
			vuln_pause(2.25)
	queue_redraw()


func _draw() -> void:
	super._draw()
	var t := Time.get_ticks_msec() / 1000.0
	if not has_meta("has_custom_img"):
		draw_circle(Vector2(0.0, 6.0), 26.0, Color("2a3a18"))
		draw_circle(Vector2(0.0, -2.0), 21.0, Color("4a5c20"))
		draw_circle(Vector2(0.0, -8.0), 9.0, Color("c8b090"))
		draw_circle(Vector2(-6.0, -10.0), 2.4, Color("402818"))
		draw_circle(Vector2(6.0, -10.0), 2.4, Color("402818"))
		draw_circle(Vector2(0.0, -2.0), 3.0, Color(0.48, 0.87, 0.42, 0.5 + 0.4 * sin(t * 7.0)))
		draw_rect(Rect2(-22.0, -6.0, 8.0, 18.0), Color("607030"))
		draw_rect(Rect2(14.0, -6.0, 8.0, 18.0), Color("607030"))
	if jet_t > 0.0:
		for k in 3:
			draw_circle(Vector2(randf_range(-8.0, 8.0), 26.0 + randf_range(0.0, 12.0)), 5.0, Color(1.0, 0.6, 0.1, 0.5))
	if mut_state == 1:
		var k := clampf(mut_t / mutagen_warn, 0.0, 1.0)
		var pulse := 0.4 + 0.4 * absf(sin(t * 10.0))
		draw_circle(mut_pos - position, mutagen_radius, Color(0.4, 0.9, 0.3, 0.10 + 0.08 * pulse))
		draw_arc(mut_pos - position, mutagen_radius, 0.0, TAU, 40, Color(0.5, 1.0, 0.35, pulse), 3.0)
		draw_arc(mut_pos - position, mutagen_radius * (1.0 - k), 0.0, TAU, 30, Color(0.6, 1.0, 0.4, 0.7), 2.5)
