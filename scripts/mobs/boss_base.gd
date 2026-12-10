extends "res://scripts/mobs/mob_base.gd"

## Общая база боссов уровней: HP задаётся в main.gd (обычные x6, финальный x10),
## здесь только общие помощники способностей: зоны, маркеры, снаряды, веера.

const ZoneScene := preload("res://scenes/objects/boss_zone.tscn")
const MarkerScene := preload("res://scenes/objects/boss_marker.tscn")
const OrbScene := preload("res://scenes/objects/familiar_shot.tscn")

var is_final := false
var rate_mult := 1.0


## Окно уязвимости: после мощной суперспособности босс 2-2.5 сек двигается медленнее.
func vuln_pause(t := 2.25) -> void:
	vuln_t = maxf(vuln_t, t)


func spawn_zone(pos: Vector2, r: float, dur: float, d: float, col: Color, slowp := 1.0, cause := "опасная зона", do_blur := false, arm := 0.0) -> void:
	var zn = ZoneScene.instantiate()
	zn.position = pos
	zn.radius = r
	zn.duration = dur
	zn.dps = d
	zn.color = col
	zn.slow_mult = slowp
	zn.cause = cause
	zn.blur = do_blur
	zn.arm_time = arm * Game.dbg_telegraph
	if arm > 0.0:
		Sfx.play("warn", 0.5)
	Game.net_spawn_node(zn)


func spawn_marker(pos: Vector2, warn: float, brad: float, dmg_amt: float, trk := 0.6, cause := "ракетный удар") -> void:
	var m = MarkerScene.instantiate()
	m.position = pos
	m.warn = warn * Game.dbg_telegraph
	m.blast_radius = brad
	m.damage = dmg_amt
	m.track = trk
	m.cause = cause
	Sfx.play("warn", 0.5)
	Game.net_spawn_node(m)


func orb(angle: float, spd: float, dmg_amt: float, mode := "frost", size := 1.0) -> void:
	var s = OrbScene.instantiate()
	s.mode = mode
	s.position = position + Vector2(cos(angle), sin(angle)) * (radius + 8.0)
	s.velocity = Vector2(cos(angle), sin(angle)) * spd * Game.dbg_proj_speed
	s.damage = dmg_amt
	s.size = size
	if mode == "frost":
		s.slow_time = 2.5
	elif mode == "poison":
		s.poison_time = 2.0
	Game.net_spawn_node(s)


func fan(count: int, spread: float, spd: float, dmg_amt: float, mode := "frost", size := 1.0, base := 9999.0) -> void:
	var aim := base
	if base > 1000.0:
		var pl = _nearest_player()
		aim = (pl.position - position).angle() if pl != null else 0.0
	for k in count:
		var a := aim - spread / 2.0 + spread * float(k) / float(maxi(1, count - 1))
		orb(a, spd, dmg_amt, mode, size)


func nearest_zombies(count: int) -> Array:
	var list := []
	for z in Game.physics_group("zombies"):
		if z != self and is_instance_valid(z) and z.hp > 0.0 and not z.is_boss:
			list.append(z)
	list.sort_custom(func(a, b): return position.distance_to(a.position) < position.distance_to(b.position))
	return list.slice(0, count)


func spawn_minion(scene: PackedScene, pos: Vector2, speed_mul := 1.0) -> Node:
	var z = scene.instantiate()
	z.position = pos
	z.max_hp = maxf(10.0, z.max_hp * (1.0 + (Game.life - 1) * 0.2) * Game.weaken)
	z.hp = z.max_hp
	z.dmg = maxf(1.0, z.dmg * (1.0 + (Game.life - 1) * 0.15) * Game.weaken)
	z.speed = z.speed * (0.6 + 0.4 * Game.weaken) * speed_mul
	var z_spawned = Game.net_spawn_node(z)
	if not is_instance_valid(z_spawned):
		return z
	if get_parent().has_method("_on_mob_died"):
		z_spawned.mob_died.connect(Callable(get_parent(), "_on_mob_died"))
	return z_spawned
