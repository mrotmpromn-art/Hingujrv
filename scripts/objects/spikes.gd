extends Node2D

## Шипы из-под земли: сначала светятся (предупреждение), потом выдвигаются
## и наносят урон всем, кто стоит рядом, затем втягиваются обратно.

const WARN_TIME := 1.1
const OUT_TIME := 2.4
const RETRACT_TIME := 0.4
const DAMAGE := 16.0
const HIT_COOLDOWN := 0.8
const RADIUS := 46.0

var phase := 0
var phase_t := 0.0
var hit_cd := 0.0
var mirror := false


func _ready() -> void:
	z_index = -1


func _physics_process(delta: float) -> void:
	phase_t += delta
	hit_cd = maxf(0.0, hit_cd - delta)
	match phase:
		0:
			if phase_t >= WARN_TIME:
				phase = 1
				phase_t = 0.0
				Sfx.play("spit")
		1:
			if not mirror and hit_cd <= 0.0:
				var pl = null
				var pd := 1000000000.0
				for p in get_tree().get_nodes_in_group("player"):
					var d = position.distance_to(p.position)
					if d < pd:
						pd = d
						pl = p
				if pl != null and is_instance_valid(pl) and pd < RADIUS + float(pl.radius):
					pl.take_damage(DAMAGE, "шипы из-под земли")
					hit_cd = HIT_COOLDOWN
			if phase_t >= OUT_TIME:
				phase = 2
				phase_t = 0.0
		2:
			if phase_t >= RETRACT_TIME:
				queue_free()
	queue_redraw()


func _draw() -> void:
	var t := phase_t
	if phase == 0:
		var pulse := 0.5 + 0.5 * sin(t * 14.0)
		var c := Color(1.0, 0.25, 0.2, 0.25 + 0.4 * pulse)
		draw_circle(Vector2.ZERO, RADIUS, Color(1.0, 0.3, 0.2, 0.08 + 0.1 * pulse))
		draw_arc(Vector2.ZERO, RADIUS, 0.0, TAU, 40, c, 2.5)
		for k in 7:
			var a := TAU * float(k) / 7.0 + t * 2.0
			var tip := Vector2(cos(a), sin(a)) * (RADIUS - 8.0)
			draw_line(tip * 0.55, tip, Color(1.0, 0.35, 0.25, 0.5 + 0.4 * pulse), 2.0)
	else:
		var k := 1.0
		if phase == 2:
			k = clampf(1.0 - t / RETRACT_TIME, 0.0, 1.0)
		for j in 7:
			var a := TAU * float(j) / 7.0
			var tip := Vector2(cos(a), sin(a)) * RADIUS * k
			var side_a := a + 0.32
			var side_b := a - 0.32
			var base := Vector2(cos(side_a), sin(side_a)) * 9.0 * k + Vector2(cos(a), sin(a)) * 6.0
			var base2 := Vector2(cos(side_b), sin(side_b)) * 9.0 * k + Vector2(cos(a), sin(a)) * 6.0
			var col := Color("8a7f70") if k < 0.98 else Color("b0a292")
			draw_colored_polygon(PackedVector2Array([base, tip, base2]), col)
			draw_circle(tip, 2.0, Color("3d3630"))
