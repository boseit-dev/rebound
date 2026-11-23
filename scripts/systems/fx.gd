class_name FX
extends Node2D
## Pooled, code-drawn particles, rings, slashes and floating text in world space.
## Two instances live in each world: one additive (glows, energy), one normal (dust, debris).

const MAX := 420

var parts: Array = [] # {p, v, life, max, size, color, grav, drag, kind, rot, w}
var additive := false


func _init(is_additive := false) -> void:
	additive = is_additive
	z_index = 40
	if additive:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = m


func _add(d: Dictionary) -> void:
	if parts.size() >= MAX:
		parts.pop_front()
	parts.append(d)


func burst(pos: Vector2, color: Color, count := 12, speed := 160.0, life := 0.5, size := 3.0, grav := 300.0, spread := TAU, dir := 0.0) -> void:
	for i in count:
		var a := dir + randf_range(-spread * 0.5, spread * 0.5)
		var s := speed * randf_range(0.35, 1.0)
		_add({"p": pos, "v": Vector2(cos(a), sin(a)) * s, "life": life * randf_range(0.6, 1.0), "max": life,
			"size": size * randf_range(0.6, 1.2), "color": color, "grav": grav, "drag": 2.0, "kind": 0})


func ring(pos: Vector2, color: Color, radius := 60.0, life := 0.35, width := 4.0) -> void:
	_add({"p": pos, "v": Vector2.ZERO, "life": life, "max": life, "size": radius, "color": color, "grav": 0.0,
		"drag": 0.0, "kind": 1, "w": width})


func slash(pos: Vector2, angle: float, radius: float, color: Color, arc := 2.2, life := 0.16, width := 10.0) -> void:
	_add({"p": pos, "v": Vector2.ZERO, "life": life, "max": life, "size": radius, "color": color, "grav": 0.0,
		"drag": 0.0, "kind": 2, "rot": angle, "arc": arc, "w": width})


func text(pos: Vector2, s: String, color: Color, size := 16) -> void:
	_add({"p": pos, "v": Vector2(0, -50), "life": 0.9, "max": 0.9, "size": size, "color": color, "grav": 0.0,
		"drag": 1.5, "kind": 3, "s": s})


func streak(from: Vector2, to: Vector2, color: Color, life := 0.18, width := 6.0) -> void:
	_add({"p": from, "v": Vector2.ZERO, "life": life, "max": life, "size": width, "color": color, "grav": 0.0,
		"drag": 0.0, "kind": 4, "to": to})


func mote(pos: Vector2, color: Color, vel: Vector2, life := 1.2, size := 2.0) -> void:
	_add({"p": pos, "v": vel, "life": life, "max": life, "size": size, "color": color, "grav": -20.0, "drag": 0.5, "kind": 0})


func _process(delta: float) -> void:
	if parts.is_empty():
		return
	var i := parts.size() - 1
	while i >= 0:
		var d: Dictionary = parts[i]
		d.life -= delta
		if d.life <= 0.0:
			parts.remove_at(i)
		else:
			d.v.y += d.grav * delta
			d.v *= maxf(0.0, 1.0 - d.drag * delta)
			d.p += d.v * delta
		i -= 1
	queue_redraw()


func _draw() -> void:
	for d in parts:
		var t: float = d.life / d.max
		var c: Color = d.color
		match int(d.kind):
			0:
				c.a *= t
				draw_circle(d.p, d.size * (0.4 + 0.6 * t), c)
			1:
				c.a *= t
				draw_arc(d.p, d.size * (1.15 - 0.6 * t), 0, TAU, 40, c, d.w * t + 1.0, true)
			2:
				c.a *= minf(1.0, t * 1.6)
				var r: float = d.size
				var a0: float = d.rot - d.arc * 0.5
				var sweep := clampf((1.0 - t) / 0.3, 0.2, 1.0) # the blade sweeps open in the first frames
				var span: float = d.arc * sweep
				var pts := PackedVector2Array()
				var edge := PackedVector2Array()
				var steps := 18
				for k in steps + 1:
					var a: float = a0 + span * k / steps
					pts.append(d.p + Vector2(cos(a), sin(a)) * r)
				edge = pts.duplicate()
				for k in range(steps, -1, -1):
					var a: float = a0 + span * k / steps
					var thick: float = d.w * sin(PI * float(k) / steps) * (0.5 + 0.5 * t)
					pts.append(d.p + Vector2(cos(a), sin(a)) * (r - thick))
				draw_colored_polygon(pts, c)
				draw_polyline(edge, Color(1, 1, 1, c.a), maxf(1.5, d.w * 0.28), true) # bright cutting edge
			3:
				c.a *= minf(1.0, t * 2.0)
				var f: Font = Game.font_bold
				var sz := int(d.size)
				var w := f.get_string_size(d.s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
				draw_string_outline(f, d.p - Vector2(w * 0.5, 0), d.s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 4, Color(0, 0, 0, c.a * 0.6))
				draw_string(f, d.p - Vector2(w * 0.5, 0), d.s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)
			4:
				c.a *= t
				draw_line(d.p, d.to, c, d.size * t, true)
