extends "res://scripts/mobs/boss_base.gd"

## Босс 3 уровня — «Криомант». Повелитель холода.
## Ледяная тюрьма: сужающееся кольцо шипов вокруг игрока, выход через проход,
## иначе заморозка на 1.5 сек. Снежный буран: веер из 5 осколков с рикошетом x2.

const ShardScene := preload("res://scenes/objects/ricochet_shard.tscn")

@export_group("Ледяная тюрьма")
@export var prison_interval := 9.0
@export var prison_start_r := 200.0
@export var prison_end_r := 70.0
@export var prison_time := 2.5
@export var freeze_time := 1.0
@export_group("Снежный буран")
@export var blizzard_interval := 6.0
@export var blizzard_count := 5
@export var shard_speed := 240.0
@export var shard_damage := 10.0

var prison_cd := 5.0
var blizzard_cd := 3.0
var prison_state := 0
var prison_center := Vector2.ZERO
var prison_gap := 0.0
var prison_r := 0.0
var prison_t := 0.0


func _init() -> void:
	radius = 30.0
	max_hp = 3150.0
	hp = 3150.0
	speed = 40.0
	dmg = 20.0
	xp_value = 17
	is_boss = true
	display_name = "КРИОМАНТ"
	ranged = true
	preferred_range = 260.0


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
	prison_cd -= delta * rate_mult * Game.dbg_boss_cd
	blizzard_cd -= delta * rate_mult * Game.dbg_boss_cd
	if prison_state == 0 and prison_cd <= 0.0:
		var pl = _nearest_player()
		if pl != null:
			prison_center = pl.position
			prison_gap = randf_range(0.0, TAU)
			prison_state = 1
			prison_t = 0.0
			Game.push_msg("КРИОМАНТ: ЛЕДЯНАЯ ТЮРЬМА! Беги через проход!", Color("a0d0ff"))
			Sfx.play("boss3_prison")
	elif prison_state == 1:
		prison_t += delta
		prison_r = lerpf(prison_start_r, prison_end_r, clampf(prison_t / prison_time, 0.0, 1.0))
		var pl2 = _nearest_player()
		if pl2 != null:
			var off: Vector2 = pl2.position - prison_center
			var d := off.length()
			if absf(d - prison_r) < 14.0:
				var ang := off.angle()
				if absf(wrapf(ang - prison_gap, -PI, PI)) > 0.38:
					pl2.position = prison_center + off / maxf(d, 0.01) * (prison_r - 16.0)
		if prison_t >= prison_time:
			prison_state = 0
			prison_cd = prison_interval
			var pl3 = _nearest_player()
			if pl3 != null and pl3.position.distance_to(prison_center) < prison_end_r + 20.0:
				pl3.apply_stun(freeze_time)
				Game.push_msg("ЗАМОРОЗКА! Ты вмерз в лёд!", Color("a0d0ff"))
				Sfx.play("boss3_prison")
			vuln_pause(2.5)
	if blizzard_cd <= 0.0:
		blizzard_cd = blizzard_interval
		fan(blizzard_count, 0.7, shard_speed, shard_damage, "frost")
		vuln_pause(2.25)
		for s in get_parent().get_children():
			if s.get_script() != null and str(s.get_script().resource_path).ends_with("ricochet_shard.gd"):
				s.bounces = 2
		Game.push_msg("СНЕЖНЫЙ БУРАН!", Color("a0d0ff"))
		Sfx.play("boss3_blizzard")
	queue_redraw()


func _draw() -> void:
	super._draw()
	var t := Time.get_ticks_msec() / 1000.0
	if not has_meta("has_custom_img"):
		draw_circle(Vector2(0.0, 6.0), 26.0, Color("1e3040"))
		draw_circle(Vector2(0.0, -2.0), 21.0, Color("2a4a60"))
		draw_circle(Vector2(-7.0, -8.0), 3.0, Color("cfeaff"))
		draw_circle(Vector2(7.0, -8.0), 3.0, Color("cfeaff"))
		draw_circle(Vector2(0.0, 0.0), 5.0, Color(0.5, 0.78, 1.0, 0.6 + 0.3 * sin(t * 4.0)))
		for k in 5:
			var a := TAU * float(k) / 5.0 + t * 0.6
			draw_line(Vector2(cos(a), sin(a)) * 20.0, Vector2(cos(a), sin(a)) * 30.0, Color(0.75, 0.9, 1.0, 0.8), 2.0)
	if prison_state == 1:
		var pulse := 0.5 + 0.35 * absf(sin(t * 8.0))
		draw_arc(prison_center - position, prison_r, prison_gap + 0.38, prison_gap + TAU - 0.38, 48, Color(0.6, 0.85, 1.0, pulse), 8.0)
		draw_arc(prison_center - position, prison_r, prison_gap + 0.38, prison_gap + TAU - 0.38, 48, Color(0.9, 0.97, 1.0, 0.9), 2.0)
		var spikes := int(prison_r * 0.25)
		for k in spikes:
			var a := prison_gap + 0.38 + (TAU - 0.76) * float(k) / float(maxi(1, spikes))
			var dirv := Vector2(cos(a), sin(a))
			draw_line(prison_center - position + dirv * (prison_r - 7.0), prison_center - position + dirv * (prison_r + 7.0), Color(0.9, 0.97, 1.0, 0.9), 3.0)
		draw_arc(prison_center - position, prison_end_r, 0.0, TAU, 30, Color(0.5, 0.8, 1.0, 0.25), 1.5)
