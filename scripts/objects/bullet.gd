extends Node2D

## Пуля: летит, пробивает (pierce), при splash наносит урон по площади.

var velocity := Vector2.ZERO
var damage := 20.0
var splash := 0.0
var splash_radius := 0.0
var pierce := 1
var buff_kind := ""
var lifetime := 1.6
var hit_ids := {}
var shooter = null


func _ready() -> void:
	add_to_group("bullets")
	Game.apply_custom_sprite(self, "пуля", 16.0)
	# У гранаты и ракеты слышен мягкий свист полёта; звук гаснет вместе со снарядом.
	if splash > 0.0:
		var sp := AudioStreamPlayer.new()
		sp.bus = "SFX"
		sp.stream = Sfx.get_stream("grenade_flight")
		sp.volume_db = -7.0
		sp.pitch_scale = 0.88 if splash > 100.0 else 1.12
		add_child(sp)
		sp.play()


func _physics_process(delta: float) -> void:
	if Game.net_active and not is_multiplayer_authority():
		queue_redraw()
		return
	var spr := get_node_or_null("CustomImg") as Sprite2D
	if spr != null and velocity.length_squared() > 0.01:
		spr.rotation = velocity.angle()
		# Картинка патрона нарисована носиком влево. Добавляем 180 градусов,
		# чтобы носик смотрел по направлению полёта и патрон не летел вверх ногами.
		spr.rotation = velocity.angle() + PI
	if Game.state == Game.State.PLAY and not Game.paused:
		position += velocity * delta
		if buff_kind != "" and Engine.get_physics_frames() % 3 == 0:
			match buff_kind:
				"frost":
					Game.fx_sparks(position, Color("9fd8ff", 0.7), 1, 18.0)
				"burn":
					Game.fx_flame(position, 1)
				"lightning":
					Game.fx_sparks(position, Color("fff0a0", 0.75), 1, 22.0)
		lifetime -= delta
		if lifetime <= 0.0 or position.x < -20.0 or position.x > Game.world_w + 20.0 or position.y < -20.0 or position.y > Game.world_h + 20.0:
			queue_free()
			return
		for o in Game.physics_group("obelisks"):
			if hit_ids.has(o.get_instance_id()):
				continue
			var orad: float = float(o.radius) + 4.0
			if position.distance_squared_to(o.position) < orad * orad:
				hit_ids[o.get_instance_id()] = true
				pierce -= 1
				o.take_damage(damage)
				Sfx.play("hit")
				Game.request_blood(o.position, Color("a0e0ff"), 5)
				if pierce <= 0:
					queue_free()
					return
		for z in Game.physics_group("zombies"):
			if hit_ids.has(z.get_instance_id()):
				continue
			var zrad: float = float(z.radius) + 3.0
			if position.distance_squared_to(z.position) < zrad * zrad:
				_hit(z)
				if pierce <= 0:
					queue_free()
					return
		if Game.game_mode == 1 and shooter != null:
			for p in Game.physics_group("player"):
				if p == shooter or p.hp <= 0.0:
					continue
				var prad: float = float(p.radius) + 4.0
				if position.distance_squared_to(p.position) < prad * prad:
					p.take_damage(damage, "выстрел соперника")
					Game.request_blood(position, Color("ff6050"), 6)
					queue_free()
					return
	queue_redraw()


func _hit(z: Node2D) -> void:
	hit_ids[z.get_instance_id()] = true
	pierce -= 1
	if z.has_method("take_damage_from"):
		z.take_damage_from(damage, global_position)
	else:
		z.take_damage(damage)
	match buff_kind:
		"frost":
			if z.has_method("apply_status"):
				z.apply_status("slow", 2.0, 0.9)
		"burn":
			if z.has_method("apply_status") and float(z.get("zburn_t")) <= 0.0:
				var dps: float = z.max_hp * (0.02 if z.is_boss else 0.05)
				z.apply_status("burn", 3.0, dps)
		"lightning":
			_chain_lightning(z)
	Game.request_blood(position, Color("6a8a34"), 5)
	Game.fx_sparks(global_position, Color("ffd080"), 3, 110.0)
	Sfx.play("hit")
	Game.request_damage_number(global_position, damage, Color(1.0, 0.95, 0.7))
	if splash > 0.0:
		Sfx.play("boom")
		Game.request_blood(position, Color("ff9040"), 16)
		Game.request_ring(global_position, Color("ffb060", 0.8), splash_radius)
		for other in Game.physics_group("zombies"):
			if other != z and position.distance_squared_to(other.position) < (splash_radius + float(other.radius)) * (splash_radius + float(other.radius)):
				other.take_damage(splash)


func _chain_lightning(from: Node2D) -> void:
	var hits := 0
	for other in Game.physics_group("zombies"):
		if other == from or hits >= 4:
			continue
		if hit_ids.has(other.get_instance_id()):
			continue
		var crad: float = 160.0 + float(other.radius)
		if position.distance_squared_to(other.position) < crad * crad:
			other.take_damage(other.max_hp * 0.01)
			Game.fx_arc(global_position, other.global_position, Color("ffe86a"))
			Game.fx_sparks(other.global_position, Color("fff0a0"), 4, 130.0)
			Game.request_blood(other.position, Color("ffe86a"), 3)
			hits += 1
	if hits > 0:
		Sfx.play("thunder", 0.25)
		Sfx.play("hit")


func _draw() -> void:
	if has_meta("has_custom_img"):
		return
	var dirv := velocity.normalized()
	# Светящийся след: широкое мягкое свечение и яркий центр.
	draw_line(-dirv * 30.0, Vector2.ZERO, Color(1.0, 0.85, 0.4, 0.14), 8.0)
	draw_line(-dirv * 20.0, Vector2.ZERO, Color(1.0, 0.85, 0.4, 0.35), 4.0)
	draw_line(-dirv * 11.0, Vector2.ZERO, Color(1.0, 0.92, 0.6, 0.55), 2.0)
	if splash > 0.0:
		draw_circle(Vector2.ZERO, 4.5, Color("ff7040"))
		draw_circle(Vector2.ZERO, 2.5, Color("ffd75a"))
	else:
		var col := Color("ffd75a")
		if buff_kind == "frost":
			col = Color("7fc8ff")
		elif buff_kind == "burn":
			col = Color("ff8030")
		elif buff_kind == "lightning":
			col = Color("fff0a0")
		draw_circle(Vector2.ZERO, 3.0, col)
