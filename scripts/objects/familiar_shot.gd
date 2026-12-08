extends Node2D

## Элементальный снаряд: fire — огненный шар (поджигает игрока),
## frost — ледяной шар (замедляет игрока). Медленный, легко увернуться.

@export var mode := "fire"
var velocity := Vector2.ZERO
var damage := 7.0
var size := 1.0
var lifetime := 5.0
var burn_time := 3.0
var burn_dps := 5.0
var slow_time := 2.5
var slow_mult := 0.55
var poison_time := 2.0
var poison_dps := 4.0


func _physics_process(delta: float) -> void:
	if Game.net_active and not is_multiplayer_authority():
		if hp <= 0.0:
			queue_free()
			return
		queue_redraw()
		return
	if Game.state == Game.State.PLAY and not Game.paused:
		position += velocity * delta
		lifetime -= delta
		if lifetime <= 0.0 or position.x < -20.0 or position.x > Game.world_w + 20.0 or position.y < -20.0 or position.y > Game.world_h + 20.0:
			queue_free()
			return
		for p in Game.physics_group("player"):
			if position.distance_to(p.position) < p.radius + 6.0 * size:
				var hp_before: float = p.hp
				if mode == "fire":
					p.take_damage(damage, "огненный шар фамильяра")
					p._start_burn("огонь фамильяра", burn_time, burn_dps)
				elif mode == "frost":
					p.take_damage(damage, "ледяной шар фамильяра")
					p._start_slow(slow_time, slow_mult)
				elif mode == "plasma":
					p.take_damage(damage, "плазменный заряд некроманта")
				else:
					p.take_damage(damage, "ядовитый шар фамильяра")
					p._start_poison("яд фамильяра", poison_time, poison_dps)
				Game.request_blood(position, Color("ff9040") if mode == "fire" else Color("7fc8ff"), 6)
				if p.hp <= 0.0 and hp_before > 0.0:
					pass
				queue_free()
				return
	queue_redraw()


func _draw() -> void:
	if has_meta("has_custom_img"):
		return
	var s := size
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * 9.0)
	draw_circle(Vector2.ZERO, (11.0 + 2.5 * pulse) * s, Color(1.0, 0.35, 0.25, 0.13 + 0.1 * pulse))
	if mode == "fire":
		var flick := 1.0 + 0.15 * sin(Time.get_ticks_msec() / 1000.0 * 14.0)
		draw_circle(Vector2.ZERO, 8.0 * flick * s, Color(1.0, 0.5, 0.15, 0.35))
		draw_circle(Vector2.ZERO, 5.5 * s, Color(1.0, 0.45, 0.1, 0.9))
		draw_circle(Vector2.ZERO, 2.8 * s, Color(1.0, 0.9, 0.5))
	elif mode == "frost":
		draw_circle(Vector2.ZERO, 8.0 * s, Color(0.45, 0.75, 1.0, 0.35))
		draw_circle(Vector2.ZERO, 5.5 * s, Color(0.5, 0.8, 1.0, 0.9))
		draw_circle(Vector2.ZERO, 2.8 * s, Color(0.9, 0.97, 1.0))
	elif mode == "plasma":
		draw_circle(Vector2.ZERO, 8.0 * s, Color(0.4, 0.9, 1.0, 0.35))
		draw_circle(Vector2.ZERO, 5.5 * s, Color(0.45, 0.85, 1.0, 0.9))
		draw_circle(Vector2.ZERO, 2.8 * s, Color(0.95, 1.0, 1.0))
	else:
		draw_circle(Vector2.ZERO, 8.0 * s, Color(0.7, 0.4, 1.0, 0.35))
		draw_circle(Vector2.ZERO, 5.5 * s, Color(0.75, 0.45, 1.0, 0.9))
		draw_circle(Vector2.ZERO, 2.8 * s, Color(0.9, 0.8, 1.0))


func _ready() -> void:
	add_to_group("hit_zones")
	Game.apply_custom_sprite(self, "снаряд_фамильяра", 20.0 * size)
