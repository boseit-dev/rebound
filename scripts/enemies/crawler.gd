class_name Crawler
extends Enemy
## Mossback Crawler: a shelled scavenger that patrols ledges. Teaches basic attacks and pogo.


func _configure(_p: Dictionary) -> void:
	half = Vector2(14, 10)
	max_hp = 4
	aether = 2
	tint = Color("7a8a5a") if level.style != "depths" else Color("8a6a52")
	facing = -1 if randf() < 0.5 else 1


func _think(_delta: float, _d: Vector2) -> void:
	patrol(55.0 * speed_mult())


func _art() -> void:
	var step := sin(t * 10.0)
	for i in 3:
		var lx := -8.0 + i * 8.0
		draw_line(Vector2(lx, 4), Vector2(lx + 3 + step * (2 if i % 2 == 0 else -2), 10), tint.darkened(0.5), 2)
	var shell := PackedVector2Array()
	for k in 13:
		var a := PI + PI * k / 12.0
		shell.append(Vector2(cos(a) * 15.0, sin(a) * 13.0 + 5.0))
	draw_colored_polygon(shell, tint)
	draw_arc(Vector2(0, 5), 11, PI + 0.3, TAU - 0.3, 10, tint.lightened(0.25), 2)
	draw_rect(Rect2(-15, 3, 30, 4), tint.darkened(0.35))
	draw_circle(Vector2(12, 0), 5, tint.darkened(0.2))
	draw_circle(Vector2(14, -1), 1.8, Color("ffcf6a"))
	for k in 3:
		draw_circle(Vector2(-6 + k * 6, -6 + absf(k - 1) * 2.0), 2.5, level.pal.top)
