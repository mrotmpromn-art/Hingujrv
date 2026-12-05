extends Node2D

## Зомби: преследует игрока, кусает, после смерти роняет лут.

signal zombie_died(zombie)

const W := 960.0
const H := 640.0

var radius := 13.0
var max_hp := 60.0
var hp := 60.0
var speed := 50.0
var dmg := 12.0
var dormant := false
var is_boss := false
var hit_t := 0.0
var atk_cd := 0.0
var wob := 0.0
var charge_cd := 5.0
var charging := 0.0


func _ready() -> void:
	add_to_group("zombies")
	wob = randf_range(0.0, TAU)


func wake_up() -> void:
	dormant = false


func take_damage(dmg_amount: float) -> void:
	if hp <= 0.0:
		return
	hp -= dmg_amount
	hit_t = 0.1
	if hp <= 0.0:
		_die()


func _die() -> void:
	Game.on_zombie_killed()
	Sfx.play("die")
	zombie_died.emit(self)
	queue_free()


func _physics_process(delta: float) -> void:
	wob += 9.0 * delta
	hit_t = maxf(0.0, hit_t - delta)
	var player: Node2D = get_tree().get_first_node_in_group("player")
	if player == null or Game.state != Game.State.PLAY or dormant:
		queue_redraw()
		return
	var boost := 1.0
	if is_boss:
		charge_cd -= delta
		if charge_cd <= 0.0 and charging <= 0.0:
			charging = 1.15
			charge_cd = 5.3
			Game.push_msg("Зомбарь яростно мчится к тебе!", Color("ff8080"))
		if charging > 0.0:
			charging -= delta
			boost = 2.6
	var dir := (player.position - position).normalized()
	position += dir * speed * boost * delta
	position = position.clamp(Vector2(-40.0, -40.0), Vector2(W + 40.0, H + 40.0))
	atk_cd -= delta
	if position.distance_to(player.position) < radius + player.radius and atk_cd <= 0.0:
		atk_cd = 0.9
		var cause := "удар главного зомбаря" if is_boss else "зомби разорвали тебя"
		player.take_damage(dmg, cause)
	queue_redraw()


func _draw() -> void:
	var sw := sin(wob) * (2.0 if is_boss else 1.5)
	var body := Color("cfe0b0") if hit_t > 0.0 else (Color("4a5a22") if is_boss else Color("5a7a2a"))
	var eye := Color("ff6060") if hit_t > 0.0 else Color("d8d0b0")
	draw_circle(Vector2.ZERO, radius, body)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, Color("2c3a12"), 2.0 if is_boss else 1.5)
	var eye_r := 4.5 if is_boss else 3.0
	draw_circle(Vector2(-radius * 0.3 + sw * 0.3, -radius * 0.25), eye_r, eye)
	draw_circle(Vector2(radius * 0.3 + sw * 0.3, -radius * 0.25), eye_r, eye)
	draw_line(Vector2(-radius * 0.35, radius * 0.35), Vector2(radius * 0.35, radius * 0.35), Color("2c3a12"), 1.5)
	if is_boss:
		draw_circle(Vector2(0.0, -radius - 8.0), 5.0 + sin(wob * 0.7) * 2.0, Color("7a1a1a"))
	if dormant:
		draw_string(ThemeDB.fallback_font, Vector2(-20.0, -24.0), "z z z", HORIZONTAL_ALIGNMENT_CENTER, 40.0, 12, Color(1.0, 1.0, 1.0, 0.55))
		var player: Node2D = get_tree().get_first_node_in_group("player")
		if player != null and position.distance_to(player.position) < 60.0:
			_label("E — забрать ружьё", -36.0)


func _label(text: String, y: float) -> void:
	var size := ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
	draw_rect(Rect2(-size.x / 2.0 - 6.0, y - 13.0, size.x + 12.0, 18.0), Color(0.08, 0.055, 0.024, 0.8))
	draw_string(ThemeDB.fallback_font, Vector2(-size.x / 2.0, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("ffe9a0"))
