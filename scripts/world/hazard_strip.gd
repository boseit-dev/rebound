class_name HazardStrip
extends Node2D
## Animated lava pools and gravity-inversion fields. Logic lives in the tile grid; this only draws.

var kind := Level.LAVA
var level: Level
var rect: Rect2
var t := 0.0


func _ready() -> void:
	z_index = 2 if kind == Level.LAVA else -1
	if kind == Level.LAVA:
		var n := maxi(1, int(rect.size.x / 200.0))
		for i in n:
			level.add_light(Vector2(rect.position.x + (i + 0.5) * rect.size.x / n, rect.position.y), Color(1.0, 0.45, 0.15), 260, 0.9, self)


func _process(delta: float) -> void:
	t += delta
	var cam := get_viewport().get_camera_2d()
	if cam and absf(cam.global_position.x - rect.get_center().x) < rect.size.x * 0.5 + 700:
		queue_redraw()


func _draw() -> void:
	if kind == Level.LAVA:
		var top := rect.position.y + 6
		var pts := PackedVector2Array()
		var steps := int(rect.size.x / 8)
		for i in steps + 1:
			var x := rect.position.x + i * 8.0
			pts.append(Vector2(x, top + sin(x * 0.05 + t * 2.2) * 2.5 + sin(x * 0.13 - t * 3.1) * 1.5))
		var body := pts.duplicate()
		body.append(rect.end)
		body.append(Vector2(rect.position.x, rect.end.y))
		draw_colored_polygon(body, Color("c2340f"))
		draw_rect(Rect2(rect.position + Vector2(0, 14), Vector2(rect.size.x, rect.size.y - 14)), Color("8a1e0a"))
		draw_polyline(pts, Color("ffd36a"), 3)
		for i in int(rect.size.x / 48):
			var bx := rect.position.x + fposmod(i * 47.3 + t * 9, rect.size.x)
			var ph := fposmod(t * 0.8 + i * 0.37, 1.0)
			draw_circle(Vector2(bx, top + 10 - ph * 10), 3 * (1.0 - ph), Color(1, 0.8, 0.4, 1.0 - ph))
	else:
		var c := Color(0.75, 0.45, 1.0, 0.10 + 0.04 * sin(t * 2.0))
		draw_rect(rect, c)
		var a := Color(0.9, 0.7, 1.0, 0.35)
		for i in int(rect.size.x / 24):
			var x := rect.position.x + 12 + i * 24
			var ph := fposmod(t * 0.7 + Level.hash2(i, 3) , 1.0)
			# arrows drift upward: inverted gravity cue that does not rely on colour
			var y := rect.end.y - ph * rect.size.y
			draw_polyline(PackedVector2Array([Vector2(x - 5, y + 5), Vector2(x, y), Vector2(x + 5, y + 5)]), Color(a, a.a * sin(ph * PI)), 2)
		draw_line(rect.position, Vector2(rect.end.x, rect.position.y), Color(0.9, 0.7, 1.0, 0.5), 2)
		draw_line(Vector2(rect.position.x, rect.end.y), rect.end, Color(0.9, 0.7, 1.0, 0.5), 2)
