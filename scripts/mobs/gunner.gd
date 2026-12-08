extends "res://scripts/mobs/mob_base.gd"

## Оружейник — мини-босс в конце уровня. Носит новое оружие и стреляет им,
## но урон пуль уменьшен на 80%. При смерти роняет оружие (drops_weapon).

@export var dmg_cut := 0.2
@export var bullet_speed_min := 240.0
@export var bullet_speed_frac := 0.5


func _init() -> void:
	radius = 16.0
	max_hp = 260.0
	hp = 260.0
	speed = 46.0
	dmg = 10.0
	xp_value = 6
	ranged = true
	preferred_range = 260.0
	is_boss = true
	display_name = "ОРУЖЕЙНИК"


func _spit(dir: Vector2) -> void:
	var widx := clampi(drops_weapon, 0, Game.WEAPONS.size() - 1)
	var w: Dictionary = Game.WEAPONS[widx]
	var b = projectile_scene.instantiate()
	b.position = position + dir * (radius + 10.0)
	b.velocity = dir * maxf(bullet_speed_min, float(w.speed) * bullet_speed_frac)
	b.damage = maxf(1.0, float(w.dmg) * dmg_cut)
	get_parent().add_child(b)
	Sfx.play("shot")


func _draw() -> void:
	super._draw()
	draw_circle(Vector2(0.0, 3.0), 14.0, Color("6a5a3a"))
	draw_rect(Rect2(-10.0, -6.0, 20.0, 16.0), Color("8a744a"))
	draw_circle(Vector2(0.0, -14.0), 7.0, Color("c8b088"))
	draw_circle(Vector2(-2.5, -15.0), 1.3, Color("2a2010"))
	draw_circle(Vector2(2.5, -15.0), 1.3, Color("2a2010"))
	draw_rect(Rect2(-3.0, -19.0, 6.0, 3.0), Color("4a3a20"))
	if has_meta("has_custom_img"):
		return
	var dirv := Vector2.RIGHT
	var player = _nearest_player()
	if player != null:
		dirv = (player.position - position).normalized()
	var gun_dir := dirv if visual == null or visual.scale.x > 0.0 else -dirv
	draw_line(Vector2(6.0, -4.0), Vector2(6.0, -4.0) + gun_dir * 26.0, Color("2a2a2a"), 6.0)
	draw_circle(Vector2(6.0, -4.0) + gun_dir * 26.0, 3.0, Color("1a1a1a"))
