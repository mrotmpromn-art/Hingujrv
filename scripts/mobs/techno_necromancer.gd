extends "res://scripts/mobs/boss_base.gd"

## Босс 4 уровня — «Техно-Некромант». Призыватель и телепортер.
## Плазменный веер: каждые 3 сек — веер из 3 зарядов в сторону игрока.
## Фазовый сдвиг: не чаще раза в 8 сек, телепорт + бомбер с фитилём 1.5 сек.
## Купол неуязвимости: раз в 18 сек 2 обелиска, пока живы — босс получает на 60% меньше урона.

const BomberScene := preload("res://scenes/mobs/bomber.tscn")
const ObeliskScene := preload("res://scenes/objects/boss_obelisk.tscn")

@export_group("Плазменный веер")
@export var plasma_interval := 3.0
@export var plasma_count := 3
@export var plasma_spread := 0.5
@export var plasma_speed := 250.0
@export var plasma_damage := 9.0
@export_group("Фазовый сдвиг")
@export var phase_crit_pct := 0.10
@export var phase_cd_time := 8.0
@export var phase_bomber_fuse := 1.5
@export_group("Купол неуязвимости")
@export var dome_interval := 18.0
@export var dome_dr := 0.4

var plasma_cd := 2.0
var phase_cd := 3.0
var dome_cd := 4.0
var prev_obelisks := 0
var teleport_flash := 0.0


func _init() -> void:
	radius = 30.0
	max_hp = 3500.0
	hp = 3500.0
	speed = 42.0
	dmg = 20.0
	xp_value = 18
	is_boss = true
	display_name = "ТЕХНО-НЕКРОМАНТ"


func _dome_active() -> bool:
	return get_tree() != null and Game.physics_group("obelisks").size() > 0


func take_damage(amount: float) -> void:
	if hp <= 0.0:
		return
	var eff := amount * float(Game.loc().armor)
	if _dome_active():
		eff *= dome_dr
	if eff >= max_hp * phase_crit_pct and phase_cd <= 0.0:
		_phase_shift()
	hp -= eff
	hit_t = 0.12
	if hp <= 0.0:
		_die()


func _phase_shift() -> void:
	phase_cd = phase_cd_time
	var bm = spawn_minion(BomberScene, position, 1.0)
	if bm != null:
		bm.fuse = phase_bomber_fuse
	var pt := Vector2(randf_range(120.0, Game.world_w - 120.0), randf_range(120.0, Game.world_h - 120.0))
	var pl = _nearest_player()
	if pl != null and pt.distance_to(pl.position) < 220.0:
		pt = Vector2(Game.world_w - pl.position.x, Game.world_h - pl.position.y).clamp(Vector2(80.0, 80.0), Vector2(Game.world_w - 80.0, Game.world_h - 80.0))
	position = pt
	teleport_flash = 0.35
	vuln_pause(2.25)
	Game.push_msg("НЕКРОМАНТ: ФАЗОВЫЙ СДВИГ! Отойди от бомбы!", Color("c090ff"))
	Sfx.play("boss4_phase")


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
	plasma_cd -= delta * rate_mult * Game.dbg_boss_cd
	phase_cd -= delta * rate_mult * Game.dbg_boss_cd
	dome_cd -= delta * rate_mult * Game.dbg_boss_cd
	teleport_flash = maxf(0.0, teleport_flash - delta)
	if plasma_cd <= 0.0:
		plasma_cd = plasma_interval
		fan(plasma_count, plasma_spread, plasma_speed, plasma_damage, "plasma", 1.1)
		Sfx.play("boss4_plasma")
	var oc := Game.physics_group("obelisks").size()
	if prev_obelisks > 0 and oc == 0:
		vuln_pause(2.5)
		Game.push_msg("Купол пал! Некромант открыт для урона!", Color("a0e0ff"))
	prev_obelisks = oc
	if dome_cd <= 0.0:
		dome_cd = dome_interval
		if not _dome_active():
			for pt in [Vector2(60.0, 60.0), Vector2(Game.world_w - 60.0, Game.world_h - 60.0)]:
				var o = ObeliskScene.instantiate()
				o.position = pt
				Game.net_spawn_node(o)
			prev_obelisks = 2
			Game.push_msg("КУПОЛ НЕУЯЗВИМОСТИ! Уничтожь обелиски!", Color("c090ff"))
			Sfx.play("boss4_phase")
	queue_redraw()


func _draw() -> void:
	super._draw()
	var t := Time.get_ticks_msec() / 1000.0
	if not has_meta("has_custom_img"):
		draw_circle(Vector2(0.0, 6.0), 26.0, Color("20242e"))
		draw_circle(Vector2(0.0, -2.0), 21.0, Color("2a3040"))
		draw_rect(Rect2(-14.0, -12.0, 28.0, 12.0), Color("3a4a6a"))
		draw_line(Vector2(-14.0, -6.0), Vector2(14.0, -6.0), Color(0.44, 0.78, 1.0, 0.6 + 0.4 * sin(t * 6.0)), 2.0)
		draw_circle(Vector2(-7.0, -2.0), 3.0, Color("70c8ff"))
		draw_circle(Vector2(7.0, -2.0), 3.0, Color("70c8ff"))
		for k in 4:
			var a := TAU * float(k) / 4.0 + t * 1.2
			draw_line(Vector2(cos(a), sin(a)) * 24.0, Vector2(cos(a), sin(a)) * 34.0, Color(0.63, 0.56, 1.0, 0.7), 2.0)
	if _dome_active():
		draw_arc(Vector2.ZERO, radius + 16.0 + 3.0 * sin(t * 5.0), 0.0, TAU, 32, Color(0.55, 0.8, 1.0, 0.4), 3.0)
	if teleport_flash > 0.0:
		draw_circle(Vector2.ZERO, radius + 30.0 * (1.0 - teleport_flash / 0.35), Color(0.7, 0.5, 1.0, teleport_flash * 2.0))
