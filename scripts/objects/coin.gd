extends Node2D

## Монета: выпадает из врагов, разлетается, подпрыгивает, притягивается магнитом.

var vel := Vector2.ZERO
var bounce_t := 0.0
var spin := 0.0
var life := 25.0
var magnet := false
var glint_t := 0.0
var trail_t := 0.0


func _ready() -> void:
	add_to_group("coins")
	# Монеты всегда выше луж на полу.
	z_index = 2
	Game.apply_custom_sprite(self, "монета", 13.0)
	spin = randf_range(0.0, TAU)
	bounce_t = randf_range(0.35, 0.6)
	glint_t = randf_range(0.8, 2.0)


func _physics_process(delta: float) -> void:
	if Game.state != Game.State.PLAY or Game.paused or Game.shop_open:
		queue_redraw()
		return
	if bounce_t > 0.0:
		bounce_t -= delta
		vel = vel.move_toward(Vector2.ZERO, 420.0 * delta)
		position += vel * delta
		position = position.clamp(Vector2(8.0, 8.0), Vector2(Game.world_w - 8.0, Game.world_h - 8.0))
	else:
		var player = null
		var pd := 1000000000.0
		for p in Game.physics_group("player"):
			if p.get("dead") or p.get("downed"):
				continue
			var d = position.distance_to(p.position)
			if d < pd:
				pd = d
				player = p
		if player != null:
			var reach := 46.0 * float(player.get("coin_magnet_mult"))
			if pd < reach:
				magnet = true
			if magnet and pd < 640.0:
				position += (player.position - position).normalized() * 300.0 * delta
				trail_t -= delta
				if trail_t <= 0.0:
					trail_t = 0.04
					Game.fx_sparks(position, Color(1.0, 0.85, 0.35, 0.7), 1, 8.0)
				if pd < 16.0:
					if not Game.net_active or multiplayer.is_server():
						_collect(player)
					return
	spin += delta * 6.0
	life -= delta
	glint_t -= delta
	if glint_t <= 0.0:
		glint_t = randf_range(1.4, 2.4)
		Game.fx_sparks(position + Vector2(randf_range(-3.0, 3.0), randf_range(-6.0, -1.0)), Color(1.0, 0.97, 0.8, 0.9), 1, 14.0)
	if life <= 0.0:
		queue_free()
	queue_redraw()


func _collect(player: Node2D) -> void:
	var peer := int(player.get_multiplayer_authority())
	if Game.net_active and peer != multiplayer.get_unique_id():
		# Хост тоже ведёт счёт монет клиента, иначе магазин у них расходится.
		Game.add_coins(peer, 1)
	player.add_coins(1)
	Game.request_damage_number(position, 1.0, Color("ffd257"))
	Sfx.play_coin()
	queue_free()


func _draw() -> void:
	if has_meta("has_custom_img"):
		return
	var w := absf(cos(spin))
	var r := 6.0
	draw_circle(Vector2.ZERO, r + 1.0, Color(0.35, 0.24, 0.05, 0.5))
	draw_circle(Vector2.ZERO, r * maxf(0.25, w), Color("e8b62a"))
	draw_arc(Vector2.ZERO, r * maxf(0.25, w), 0.0, TAU, 20, Color("9a7414"), 1.5)
	if w > 0.55:
		draw_circle(Vector2(-1.5, -1.5), r * 0.32 * w, Color("ffe08a"))
