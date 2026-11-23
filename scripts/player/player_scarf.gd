class_name PlayerScarf
extends Node2D
## Kael's scarf (a small verlet rope that trails momentum) plus dash/overcharge afterimages.
## Drawn unscaled so the rope lives in world space.

const N := 9
const SEG := 5.6
var player: Player
var pts: Array[Vector2] = []
var prev: Array[Vector2] = []


func _ready() -> void:
	z_index = -1
	top_level = false
	for i in N:
		pts.append(player.global_position)
		prev.append(player.global_position)


func _physics_process(delta: float) -> void:
	var p := player
	var anchor := p.global_position + Vector2(-p.facing * 2.0, -21.0 * p.gdir)  # neck of the 1.45x art
	if anchor.distance_to(pts[0]) > 120.0:  # teleported (respawn, dev jump): don't stretch a streak across the screen
		for i in N:
			pts[i] = anchor
			prev[i] = anchor
	pts[0] = anchor
	var wind := Vector2(sin(p.t * 1.7) * 18.0 - p.facing * 10.0, -6.0 * p.gdir)
	for i in range(1, N):
		var v := (pts[i] - prev[i]) * 0.9
		prev[i] = pts[i]
		pts[i] += v + (Vector2(0, 260.0 * p.gdir) + wind) * delta * delta
	for _k in 3:
		for i in range(1, N):
			var d := pts[i] - pts[i - 1]
			var l := d.length()
			if l > 0.001:
				var corr := d * (1.0 - SEG / l)
				if i == 1:
					pts[i] -= corr
				else:
					pts[i] -= corr * 0.5
					pts[i - 1] += corr * 0.5
	if p.state == Player.S.DEAD:
		visible = false
	elif not visible:
		visible = true
		for i in N:
			pts[i] = anchor
			prev[i] = anchor
	queue_redraw()


func _draw() -> void:
	var p := player
	for g in p.ghosts:
		var a: float = g.life / 0.22
		var col := Palettes.OVERCHARGE if p.overcharged() else Palettes.ENERGY
		var c: Vector2 = g.p - global_position
		draw_circle(c + Vector2(0, -12.0 * g.g), 6.0, Color(col, 0.18 * a))
		draw_rect(Rect2(c + Vector2(-5, -6), Vector2(10, 14)), Color(col, 0.14 * a))
	if not visible:
		return
	var inv := global_transform.affine_inverse()
	for i in range(N - 1):
		var w := lerpf(5.5, 2.0, float(i) / N)
		var c := Palettes.SCARF.darkened(0.15 * float(i) / N)
		draw_line(inv * pts[i], inv * pts[i + 1], c, w, true)
	draw_circle(inv * pts[0], 4.4, Palettes.SCARF)
