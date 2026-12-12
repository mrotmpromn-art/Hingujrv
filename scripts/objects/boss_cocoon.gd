extends Node2D

## Кокон Королевы Роя: если не уничтожить за hatch_time секунд,
## из него вылупляются быстрые летающие мозги.

const FamiliarScene := preload("res://scenes/mobs/familiar.tscn")

var hp := 60.0
var radius := 15.0
var hatch_time := 3.0
var hatch_count := 2

var t := 0.0
var hit_t := 0.0


func _physics_process(delta: float) -> void:
	if Game.net_active and not is_multiplayer_authority():
		if hp <= 0.0:
			queue_free()
			return
		queue_redraw()
		return
	if Game.paused:
		return
	if Game.state != Game.State.PLAY:
		queue_redraw()
		return
	hit_t = maxf(0.0, hit_t - delta)
	t += delta
	if t >= hatch_time:
		_hatch()
	queue_redraw()


func take_damage(amount: float) -> void:
	if hp <= 0.0:
		return
	hp -= amount
	hit_t = 0.12
	if hp <= 0.0:
		Game.push_msg("Кокон уничтожен!", Color("c0ff90"))
		Game.request_blood(position, Color("9adf3a"), 10)
		queue_free()


func _hatch() -> void:
	for k in hatch_count:
		var f = FamiliarScene.instantiate()
		var a := TAU * float(k) / float(maxi(1, hatch_count)) + randf_range(0.0, 1.0)
		f.position = position + Vector2(cos(a), sin(a)) * 24.0
		f.max_hp = maxf(20.0, f.max_hp * Game.weaken)
		f.hp = f.max_hp
		f.speed = 150.0
		var f_spawned = Game.net_spawn_node(f)
		if is_instance_valid(f_spawned) and get_parent().has_method("_on_mob_died"):
			f_spawned.mob_died.connect(Callable(get_parent(), "_on_mob_died"))
	Sfx.play("squish")
	Game.fx_pulse(position, Color("ff70a0"), 16.0, 70.0, 0.4)
	Game.push_msg("Из коконов вылупились мозги!", Color("ff90c0"))
	queue_free()


func _draw() -> void:
	var pulse := 1.0 + 0.08 * sin(Time.get_ticks_msec() / 1000.0 * 8.0)
	if not has_meta("has_custom_img"):
		draw_circle(Vector2.ZERO, radius * pulse, Color(1.5, 1.2, 1.4) if hit_t > 0.0 else Color(0.55, 0.3, 0.45))
		draw_circle(Vector2.ZERO, radius * 0.55, Color(0.75, 0.45, 0.6))
		draw_arc(Vector2.ZERO, radius + 3.0, 0.0, TAU, 20, Color(0.9, 0.6, 0.75, 0.6), 1.5)
	var frac := clampf(1.0 - t / hatch_time, 0.0, 1.0)
	if frac < 0.4:
		var glow := (0.4 - frac) / 0.4
		draw_circle(Vector2.ZERO, radius + 12.0 + 4.0 * sin(Time.get_ticks_msec() / 1000.0 * 14.0), Color(1.0, 0.45, 0.75, 0.10 + 0.22 * glow))
	draw_arc(Vector2.ZERO, radius + 7.0, -PI / 2.0, -PI / 2.0 + TAU * frac, 20, Color("ff70a0"), 2.5)


func _ready() -> void:
	Game.apply_custom_sprite(self, "кокон", radius * 2.4)
