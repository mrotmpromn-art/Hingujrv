extends Node2D

## Летящая динамитная шашка: видно полёт от игрока к цели, взрыв при приземлении.

var from := Vector2.ZERO
var to := Vector2.ZERO
var t := 0.0
var dur := 0.55
var done := false


func _ready() -> void:
	z_index = 2
	set_process(true)


func _process(_delta: float) -> void:
	if to.distance_squared_to(from) > 0.01:
		rotation = (to - from).angle() + sin(t * 16.0) * 0.35
	queue_redraw()


func _physics_process(delta: float) -> void:
	if Game.net_active and not is_multiplayer_authority():
		return
	if Game.paused:
		return
	t += delta
	var k := clampf(t / dur, 0.0, 1.0)
	position = from.lerp(to, k) + Vector2(0.0, -sin(k * PI) * 90.0)
	if k >= 1.0 and not done:
		done = true
		var mn = get_tree().get_first_node_in_group("main")
		if mn != null and mn.has_method("explode_dynamite"):
			mn.explode_dynamite(to)
		queue_free()


func _draw() -> void:
	var flame := 0.7 + 0.3 * sin(Time.get_ticks_msec() / 40.0)
	draw_circle(Vector2(0.0, 4.0), 9.0, Color(0.0, 0.0, 0.0, 0.18))
	draw_rect(Rect2(-4.0, -11.0, 8.0, 22.0), Color("b83a2a"))
	draw_rect(Rect2(-4.0, -11.0, 8.0, 4.0), Color("d8d8d8"))
	draw_line(Vector2(4.0, -9.0), Vector2(8.0, -17.0), Color("e8d8a0"), 1.5)
	draw_circle(Vector2(8.5, -19.0), 3.0 + flame, Color(1.0, 0.75, 0.2, 0.9))
	draw_circle(Vector2(8.5, -19.0), 1.6 + flame * 0.5, Color(1.0, 0.95, 0.7, 0.95))
