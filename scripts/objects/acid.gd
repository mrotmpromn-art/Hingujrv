extends Node2D

## Кислотный плевок плевуна: летит, при попадании в игрока или в конце полёта
## взрывается и оставляет кислотную лужу.

var velocity := Vector2.ZERO
var damage := 8.0
var lifetime := 2.0
var pool_time := 3.0
var pool_dps_mult := 1.2

const PoolScene := preload("res://scenes/objects/acid_pool.tscn")


func _physics_process(delta: float) -> void:
	if Game.net_active and not is_multiplayer_authority():
		queue_redraw()
		return
	if Game.state == Game.State.PLAY and not Game.paused:
		position += velocity * delta
		lifetime -= delta
		var splash := lifetime <= 0.0
		if position.x < -20.0 or position.x > Game.world_w + 20.0 or position.y < -20.0 or position.y > Game.world_h + 20.0:
			queue_free()
			return
		var player = null
		var pd := 1000000000.0
		for p in Game.physics_group("player"):
			var d = position.distance_to(p.position)
			if d < pd:
				pd = d
				player = p
		if player != null and pd < player.radius + 5.0:
			player.take_damage(damage, "кислотный плевок мутанта")
			Game.request_blood(position, Color("9adf3a"), 6)
			splash = true
		if splash:
			_splash()
			queue_free()
			return
	queue_redraw()


func _splash() -> void:
	var pool = PoolScene.instantiate()
	pool.position = position
	pool.dps = maxf(1.0, damage * pool_dps_mult)
	pool.duration = pool_time
	Game.net_spawn_node(pool)
	Sfx.play("spit")


func _draw() -> void:
	if has_meta("has_custom_img"):
		return
	draw_circle(Vector2.ZERO, 5.0, Color(0.55, 0.75, 0.2, 0.85))
	draw_circle(Vector2.ZERO, 2.5, Color(0.8, 0.95, 0.4, 0.9))


func _ready() -> void:
	Game.apply_custom_sprite(self, "кислота", 14.0)
	add_to_group("hit_zones")
