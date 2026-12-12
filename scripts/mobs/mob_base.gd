extends Node2D

## Базовый моб: преследование, атака, плевки (для дальнобойных),
## полоса HP, анимация конечностей, смерть с наградой.

signal mob_died(mob)

const AcidScene := preload("res://scenes/objects/acid.tscn")
var projectile_scene: PackedScene = AcidScene

@export var radius := 13.0
@export var max_hp := 60.0
@export var hp := 60.0
@export var speed := 50.0
@export var dmg := 12.0
@export var xp_value := 1
var dormant := false
var is_boss := false
var drops_weapon := -1
var display_name := "ГЛАВНЫЙ ЗОМБАРЬ"
@export var ranged := false
@export var preferred_range := 230.0
@export_group("ИИ моба")
@export var attack_interval := 0.9
@export var spit_interval := 2.2
@export var spit_range := 340.0
@export var spit_speed := 216.0
@export var charge_interval := 5.3
@export var charge_time := 1.15
@export var charge_boost := 2.6
@export var static_hold := false
var no_knockback := false
var vuln_t := 0.0
var hit_t := 0.0
var zburn_t := 0.0
var zburn_dps := 0.0
var zslow_t := 0.0
var zslow_mult := 1.0
var zpoison_t := 0.0
var zpoison_dps := 0.0
var atk_cd := 0.0
var spit_cd := 1.0
var wob := 0.0
var charge_cd := 5.0
var charging := 0.0
@export var technique := "chase"
@export var flank_side := 1.0
var pack_boost_t := 0.0

var visual: Node2D = null
var arm_l: Polygon2D = null
var arm_r: Polygon2D = null
var head: Sprite2D = null
var head_base_y := 0.0


## Своя картинка моба: если в папке custom лежит <имя>.png, она рисуется
## поверх стандартной графики (высота ~2.6 радиуса, пропорции сохранены).
func apply_custom_image(slug: String) -> void:
	Game.apply_custom_sprite(self, slug, radius * 2.6, Vector2(0.0, -2.0))


func _ready() -> void:
	add_to_group("zombies")
	# Зомби и босы рисуются выше лужи/зоны на земле (у них z_index = 0).
	z_index = 1
	wob = randf_range(0.0, TAU)
	visual = get_node_or_null("Visual") as Node2D
	arm_l = get_node_or_null("Visual/ArmL") as Polygon2D
	arm_r = get_node_or_null("Visual/ArmR") as Polygon2D
	head = get_node_or_null("Visual/Head") as Sprite2D
	if head != null:
		head_base_y = head.position.y


func _nearest_player():
	var best = null
	var bd := 1000000000.0
	for p in Game.physics_group("player"):
		if not is_instance_valid(p) or p.get("dead"):
			continue
		var d = position.distance_squared_to(p.position)
		if d < bd:
			bd = d
			best = p
	return best


func wake_up() -> void:
	dormant = false
	modulate = Color.WHITE


func apply_status(kind: String, time: float, power: float) -> void:
	match kind:
		"burn":
			if zburn_t <= 0.0:
				zburn_t = time
				zburn_dps = power
				Sfx.play("burn", 0.3)
		"slow":
			Sfx.play("freeze", 0.4)
			power = _slow_power(power)
			if zslow_t > 0.0:
				zslow_mult = minf(zslow_mult, power)
			else:
				zslow_mult = power
			zslow_t = maxf(zslow_t, time)
		"poison":
			zpoison_t = maxf(zpoison_t, time)
			zpoison_dps = maxf(zpoison_dps, power)


func _slow_power(power: float) -> float:
	return power


func _move_dir_override(_player, _d: float, _dir: Vector2) -> Vector2:
	return Vector2.ZERO


## Техника сближения: chase — прямо на игрока, intercept — бежит на упреждение
## (угадывает, куда игрок пойдёт, по его скорости), flank — заходит по дуге сбоку.
func _technique_dir(player, d: float, dir: Vector2) -> Vector2:
	if technique == "intercept":
		var vel = player.get("vel")
		if vel != null and vel.length() > 10.0:
			var lead := clampf(d / 260.0, 0.25, 0.8)
			var tgt: Vector2 = (player.position + vel * lead).clamp(Vector2(10.0, 10.0), Vector2(Game.world_w - 10.0, Game.world_h - 10.0))
			var off := tgt - position
			if off.length() > 1.0:
				return off.normalized()
	elif technique == "flank":
		var side := Vector2(-dir.y, dir.x) * flank_side
		var arc := clampf(d * 0.45, 20.0, 150.0)
		var foff: Vector2 = player.position + side * arc - position
		if foff.length() > 1.0:
			return foff.normalized()
	return dir


func _extra_ai(_delta: float, _player, _d: float, _dir: Vector2, _slow: float) -> void:
	pass


func _on_melee_hit(player) -> void:
	Game.request_blood(player.position + Vector2(0.0, -10.0), Color("c02020"), 6)
	Game.fx_dust(player.position + Vector2(0.0, 6.0), 2)


var _dying := false


func take_damage(amount: float) -> void:
	if hp <= 0.0:
		return
	hp -= amount * float(Game.loc().armor)
	hit_t = 0.12
	_alert_pack()
	if hp <= 0.0:
		_die()


## Взаимодействие зомби между собой: раненый поднимает тревогу —
## соседние зомби получают ускорение и прут к игроку всей стаей.
func _alert_pack() -> void:
	if is_boss:
		return
	var my_pos := position
	for z in Game.physics_group("zombies"):
		if z == self or not is_instance_valid(z) or z.hp <= 0.0 or z.is_boss:
			continue
		if z.get("pack_boost_t") == null:
			continue
		if my_pos.distance_squared_to(z.position) < 5625.0:
			z.receive_alert()


func receive_alert() -> void:
	if dormant or pack_boost_t > 0.0:
		return
	pack_boost_t = 2.2
	Sfx.play("growl", 1.0)


func take_damage_from(amount: float, _from_pos: Vector2) -> void:
	take_damage(amount)


func _die() -> void:
	if _dying:
		return
	_dying = true
	Game.on_mob_killed(xp_value)
	Sfx.play("die")
	Game.fx_pulse(position, Color(0.42, 0.55, 0.25), radius * 0.4, radius * 2.2, 0.35)
	Game.fx_shard(position, Color("6a8a34"), 3, 90.0)
	Game.fx_smoke(position, 2, Color(0.3, 0.4, 0.2, 0.45))
	mob_died.emit(self)
	_begin_dissolve()


## Плавное растворение: зомби сразу выходит из игры, но 0.45 с тает на экране.
func _begin_dissolve() -> void:
	remove_from_group("zombies")
	set_physics_process(false)
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.45)
	tw.parallel().tween_property(self, "scale", scale * 1.2, 0.45)
	tw.tween_callback(queue_free)


func _dark_hidden() -> bool:
	if not (Game.loc().dark or Game.anomaly_type == "fog"):
		return false
	var vr: float = Game.vision_fog if Game.anomaly_type == "fog" else Game.vision_cave
	var pl = _nearest_player()
	if pl == null:
		return false
	return position.distance_to(pl.position) > vr


func _separate_from_zombies() -> void:
	if is_boss or not Game.dbg_zombie_collision:
		return
	if Engine.get_physics_frames() % 2 != int(get_instance_id() % 2):
		return
	var my_pos := position
	for z in Game.physics_group("zombies"):
		if z == self or not is_instance_valid(z) or z.hp <= 0.0 or z.is_boss:
			continue
		var min_d: float = (radius + float(z.radius)) * maxf(0.1, Game.dbg_separate_mult)
		var dist_sq := my_pos.distance_squared_to(z.position)
		if dist_sq > 0.000001 and dist_sq < min_d * min_d:
			var dist := sqrt(dist_sq)
			position += (my_pos - z.position) / dist * ((min_d - dist) * 0.5)


func _physics_process(delta: float) -> void:
	if _dying:
		queue_redraw()
		return
	if Game.net_active and not is_multiplayer_authority():
		wob += 9.0 * delta
		if hp <= 0.0:
			queue_free()
			return
		visible = not _dark_hidden()
		_animate()
		queue_redraw()
		return
	if Game.paused:
		queue_redraw()
		return
	wob += 9.0 * delta
	hit_t = maxf(0.0, hit_t - delta)
	if zburn_t > 0.0:
		zburn_t -= delta
		hp -= zburn_dps * delta
		if hp <= 0.0:
			_die()
			return
	if zpoison_t > 0.0:
		zpoison_t -= delta
		hp -= zpoison_dps * delta
		if hp <= 0.0:
			_die()
			return
	if zslow_t > 0.0:
		zslow_t -= delta
		if zslow_t <= 0.0:
			zslow_mult = 1.0
	if vuln_t > 0.0:
		vuln_t -= delta
	var slow := (zslow_mult if zslow_t > 0.0 else 1.0) * (0.45 if vuln_t > 0.0 else 1.0)
	var see := 0.75 if Game.anomaly_type == "fog" else 1.0
	var sp_r := spit_range * (0.5 if Game.anomaly_type == "fog" else 1.0)
	var player = _nearest_player()
	if player == null or Game.state != Game.State.PLAY or dormant:
		_animate()
		queue_redraw()
		return
	var to_player = player.position - position
	var d = maxf(to_player.length(), 0.001)
	var dir = to_player / d
	if visual != null:
		visual.scale.x = -1.0 if to_player.x < 0.0 else 1.0

	if is_boss:
		charge_cd -= delta
		if charge_cd <= 0.0 and charging <= 0.0:
			charging = charge_time
			charge_cd = charge_interval
			Game.push_msg("Зомбарь яростно мчится к тебе!", Color("ff8080"))
		if charging > 0.0:
			charging -= delta

	var boost := charge_boost if charging > 0.0 else 1.0
	var want_close = radius + player.radius + 2.0
	if ranged:
		if not static_hold:
			var off := position.x < 16.0 or position.y < 16.0 or position.x > Game.world_w - 16.0 or position.y > Game.world_h - 16.0
			if d > preferred_range or off:
				position += dir * speed * slow * Game.anomaly_speed_mult * see * delta
			elif d < preferred_range * 0.5:
				var back: Vector2 = position - dir * speed * 0.7 * slow * Game.anomaly_speed_mult * see * delta
				if back.x > 20.0 and back.y > 20.0 and back.x < Game.world_w - 20.0 and back.y < Game.world_h - 20.0:
					position = back
		spit_cd -= delta
		if d < sp_r and spit_cd <= 0.0:
			spit_cd = spit_interval
			_spit(dir)
	else:
		pack_boost_t = maxf(0.0, pack_boost_t - delta)
		var pack := 1.3 if pack_boost_t > 0.0 else 1.0
		var mdir := _technique_dir(player, d, dir)
		var mv := _move_dir_override(player, d, dir)
		if mv != Vector2.ZERO:
			position += mv * speed * slow * pack * Game.anomaly_speed_mult * see * delta
		elif d > want_close * 0.8 or charging > 0.0:
			position += mdir * speed * slow * boost * pack * Game.anomaly_speed_mult * see * delta
		atk_cd -= delta
		if d < want_close and atk_cd <= 0.0:
			atk_cd = attack_interval
			Sfx.play("zatk", 0.5)
			var cause := "удар главного зомбаря" if is_boss else "зомби разорвали тебя"
			player.take_damage(dmg, cause)
			_on_melee_hit(player)
	_extra_ai(delta, player, d, dir, slow)
	position = position.clamp(Vector2(-40.0, -40.0), Vector2(Game.world_w + 40.0, Game.world_h + 40.0))
	_separate_from_zombies()
	visible = not _dark_hidden()

	_animate()
	queue_redraw()


func _animate() -> void:
	var swing := sin(wob)
	if arm_l != null:
		arm_l.rotation = swing * 0.25
	if arm_r != null:
		arm_r.rotation = -swing * 0.25
	if head != null:
		head.position.y = head_base_y + sin(wob * 2.0) * 0.8
	modulate = Color(1.7, 1.2, 1.2) if hit_t > 0.0 else Color.WHITE
	if visual != null:
		if hit_t > 0.0:
			if not (visual.material is ShaderMaterial):
				visual.material = Game.hit_flash_material()
			visual.material.set_shader_parameter("flash", clampf(hit_t / 0.12, 0.0, 1.0) * 0.85)
		elif visual.material != null:
			visual.material = null


func _spit(dir: Vector2) -> void:
	var a = projectile_scene.instantiate()
	a.position = position + dir * (radius + 6.0)
	a.velocity = dir * spit_speed * Game.dbg_proj_speed
	a.damage = maxf(1.0, dmg)
	Game.net_spawn_node(a)
	Sfx.play("spit")


func _draw() -> void:
	if _dark_hidden():
		return
	if zburn_t > 0.0:
		for k in 3:
			var fa := fposmod(wob + float(k) * 2.1, TAU)
			var fh := 8.0 + 6.0 * sin(wob * 3.0 + float(k) * 2.0)
			draw_circle(Vector2(cos(fa) * radius * 0.6, -fh - sin(wob + float(k)) * 3.0), 2.2, Color(1.0, 0.5, 0.15, 0.7))
			draw_circle(Vector2(cos(fa + 1.5) * radius * 0.5, -fh - 6.0), 1.5, Color("ff8030"))
	if zslow_t > 0.0:
		for k in 4:
			var ca := TAU * float(k) / 4.0 + wob * 0.2
			var cp := Vector2(cos(ca), sin(ca)) * (radius * 0.8)
			draw_colored_polygon(PackedVector2Array([cp + Vector2(-2.0, 3.0), cp + Vector2(0.0, -4.0), cp + Vector2(2.0, 3.0)]), Color("7fc8ff", 0.75))
	if hp < max_hp and not dormant:
		var w := maxf(30.0, radius * 2.4)
		var frac := clampf(hp / max_hp, 0.0, 1.0)
		draw_rect(Rect2(-w * 0.5, -radius - 16.0, w, 4.0), Color(0.0, 0.0, 0.0, 0.55))
		draw_rect(Rect2(-w * 0.5, -radius - 16.0, w * frac, 4.0), Color("c02020") if frac < 0.35 else Color("8adf5a"))
	if pack_boost_t > 0.0 and not dormant:
		draw_string(ThemeDB.fallback_font, Vector2(-6.0, -radius - 22.0), "!", HORIZONTAL_ALIGNMENT_CENTER, 12.0, 14, Color("ff7a30", 0.6 + 0.4 * sin(wob * 12.0)))
	if dormant:
		draw_string(ThemeDB.fallback_font, Vector2(-20.0, -radius - 24.0), "z z z", HORIZONTAL_ALIGNMENT_CENTER, 40.0, 12, Color(1.0, 1.0, 1.0, 0.6))
		var player = _nearest_player()
		if player != null and position.distance_to(player.position) < 60.0:
			var size := ThemeDB.fallback_font.get_string_size("E — забрать ружьё", HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
			draw_rect(Rect2(-size.x / 2.0 - 6.0, -radius - 48.0, size.x + 12.0, 18.0), Color(0.08, 0.055, 0.024, 0.8))
			draw_string(ThemeDB.fallback_font, Vector2(-size.x / 2.0, -radius - 35.0), "E — забрать ружьё", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("ffe9a0"))
