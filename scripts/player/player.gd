extends Node2D

## Игрок: движение, прицел через узел Gun, стрельба, инвентарь,
## отравление едой и прокачка уровней (Game.add_xp -> apply_level_up).

signal died(cause: String)
signal shot_fired
signal hurt
signal rifle_taken

const BulletScene := preload("res://scenes/objects/bullet.tscn")

const W := 960.0
const H := 640.0
const FIRE_INTERVAL := 0.33
const RELOAD_TIME := 1.2
const POISON_TIME := 3.2
const POISON_DPS := 33.0

var radius := 13.0
var max_hp := 100.0
var hp := 100.0
var speed := 156.0
var damage_bonus := 0.0
var has_rifle := false
var mag := 0
var mag_size := 8
var reserve := 0
var fire_cd := 0.0
var reloading := 0.0
var invuln := 0.0
var walk_t := 0.0
var aim := 0.0
var tick_frame := 0
var inv_canned := 0
var inv_fish := 0
var inv_medkit := 0
var poison_time := 0.0
var poison_cause := ""
var poison_puff_cd := 0.0

var visual: Node2D = null
var gun: Node2D = null
var leg_l: Polygon2D = null
var leg_r: Polygon2D = null


func _ready() -> void:
	add_to_group("player")
	visual = get_node_or_null("Visual") as Node2D
	gun = get_node_or_null("Visual/Gun") as Node2D
	leg_l = get_node_or_null("Visual/LegL") as Polygon2D
	leg_r = get_node_or_null("Visual/LegR") as Polygon2D
	if gun != null:
		gun.visible = false
	apply_skin()


func apply_skin() -> void:
	var s: Dictionary = Game.skin()
	var body_s := get_node_or_null("Visual/Body") as Sprite2D
	var head_s := get_node_or_null("Visual/Head") as Sprite2D
	if body_s != null:
		body_s.modulate = s.body
	if head_s != null:
		head_s.modulate = s.head
	if leg_l != null:
		leg_l.color = s.legs
	if leg_r != null:
		leg_r.color = s.legs


func _physics_process(delta: float) -> void:
	if Game.state == Game.State.PLAY:
		_tick(delta)
	queue_redraw()


func _tick(delta: float) -> void:
	tick_frame += 1
	var dir := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		dir.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		dir.y += 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		dir.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		dir.x += 1.0
	if dir != Vector2.ZERO:
		position += dir.normalized() * speed * delta
		position = position.clamp(Vector2(10.0, 10.0), Vector2(W - 10.0, H - 10.0))
		walk_t += 0.3
	aim = (get_global_mouse_position() - position).angle()
	invuln = maxf(0.0, invuln - delta)
	fire_cd = maxf(0.0, fire_cd - delta)
	if reloading > 0.0:
		reloading -= delta
		if reloading <= 0.0:
			reloading = 0.0
			var take := mini(mag_size - mag, reserve)
			mag += take
			reserve -= take
			Sfx.play("reload")
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and has_rifle and fire_cd <= 0.0 and reloading <= 0.0:
		if mag > 0:
			mag -= 1
			fire_cd = FIRE_INTERVAL
			_shoot()
		else:
			_reload()
	if poison_time > 0.0:
		poison_time -= delta
		hp -= POISON_DPS * delta
		poison_puff_cd -= delta
		if poison_puff_cd <= 0.0:
			poison_puff_cd = 0.2
			Game.request_blood(position + Vector2(randf_range(-8.0, 8.0), -14.0), Color("7dff6a"), 1)
		if hp <= 0.0:
			_die(poison_cause)
	_animate()


func _animate() -> void:
	if visual == null:
		return
	visual.position.y = sin(walk_t) * 1.5
	if leg_l != null:
		leg_l.rotation = sin(walk_t) * 0.35
	if leg_r != null:
		leg_r.rotation = -sin(walk_t) * 0.35
	visual.scale.x = -1.0 if cos(aim) < 0.0 else 1.0
	if gun != null:
		gun.rotation = aim if visual.scale.x > 0.0 else PI - aim
	if poison_time > 0.0:
		visual.modulate = Color(0.72, 1.15, 0.62)
	elif invuln > 0.0 and tick_frame % 8 < 4:
		visual.modulate = Color(1.7, 1.2, 1.2)
	else:
		visual.modulate = Color.WHITE


func _unhandled_input(event: InputEvent) -> void:
	if Game.state != Game.State.PLAY:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_R:
				_reload()
			KEY_1:
				eat("canned")
			KEY_2:
				eat("fish")
			KEY_3:
				use_medkit()
			KEY_E:
				interact()


func _shoot() -> void:
	var a := aim + randf_range(-0.03, 0.03)
	var b = BulletScene.instantiate()
	b.position = position + Vector2(cos(a), sin(a)) * 20.0
	b.velocity = Vector2(cos(a), sin(a)) * 840.0
	b.damage = 34.0 + damage_bonus
	get_parent().add_child(b)
	shot_fired.emit()
	Sfx.play("shot")


func _reload() -> void:
	if not has_rifle or reloading > 0.0 or mag >= mag_size or reserve <= 0:
		return
	reloading = RELOAD_TIME


func eat(kind: String) -> void:
	if kind == "canned":
		if inv_canned <= 0:
			return
		inv_canned -= 1
		if randf() < 0.15:
			Game.push_msg("Этот консерв протух…", Color("9adf8a"))
			_start_poison("отравление протухшими консервами")
			return
		hp = minf(hp + 25.0, max_hp)
		Game.push_msg("+25 HP. Консервы были съедобны.", Color("c0ffd0"))
		Sfx.play("pick")
	else:
		if inv_fish <= 0:
			return
		inv_fish -= 1
		if randf() < 0.35:
			Game.push_msg("Рыба была протухшей…", Color("9adf8a"))
			_start_poison("отравление съеденной рыбой")
			return
		hp = minf(hp + 40.0, max_hp)
		Game.push_msg("+40 HP. Рыба, на удивление, свежая.", Color("c0ffd0"))
		Sfx.play("pick")


func use_medkit() -> void:
	if inv_medkit <= 0:
		return
	if hp >= max_hp:
		Game.push_msg("Аптечка не нужна: здоровье полное.")
		return
	inv_medkit -= 1
	hp = minf(hp + 50.0, max_hp)
	Game.push_msg("+50 HP. Аптечка выручила.", Color("c0ffd0"))
	Sfx.play("heal")


func _start_poison(cause: String) -> void:
	poison_time = POISON_TIME
	poison_cause = cause
	Game.push_msg("Ты чувствуешь, как яд расстекается по телу…", Color("9adf8a"))
	Sfx.play("hurt")


func interact() -> void:
	for p in get_tree().get_nodes_in_group("pickup"):
		if p.kind == "rifle" and position.distance_to(p.position) < 34.0:
			p.queue_free()
			give_rifle()
			Game.push_msg("Ружьё в руках. Пора.", Color("ffe9a0"))
			return
	for z in get_tree().get_nodes_in_group("zombies"):
		if z.dormant and position.distance_to(z.position) < 34.0:
			z.wake_up()
			give_rifle()
			Game.push_msg("Ты забрал ружьё у бывшего человека.", Color("ffe9a0"))
			Game.push_msg("Он открыл глаза. Он больше не спит.", Color("ff8080"))
			return


func give_rifle() -> void:
	has_rifle = true
	mag = mag_size
	reserve = 40
	if gun != null:
		gun.visible = true
	Sfx.play("pick")
	rifle_taken.emit()


func take_damage(dmg: float, cause: String) -> void:
	if invuln > 0.0 or poison_time > 0.0:
		return
	hp -= dmg
	invuln = 0.5
	Sfx.play("hurt")
	hurt.emit()
	if hp <= 0.0:
		_die(cause)


func apply_level_up() -> void:
	match (Game.player_level - 1) % 3:
		0:
			max_hp += 15.0
			hp = minf(hp + 15.0, max_hp)
			Game.push_msg("УРОВЕНЬ %d: +15 макс. HP" % Game.player_level, Color("ffe9a0"))
		1:
			speed *= 1.12
			Game.push_msg("УРОВЕНЬ %d: +12% к скорости" % Game.player_level, Color("ffe9a0"))
		2:
			damage_bonus += 6.0
			Game.push_msg("УРОВЕНЬ %d: +6 к урону ружья" % Game.player_level, Color("ffe9a0"))
	Sfx.play("levelup")


func _die(cause: String) -> void:
	hp = 0.0
	died.emit(cause)


func _draw() -> void:
	draw_circle(Vector2(0.0, 15.0), 9.0, Color(0.0, 0.0, 0.0, 0.18))
