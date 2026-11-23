class_name OrnamentLine
extends Control
## A thin brass rule with a diamond in the middle, used to frame headings.


func _draw() -> void:
	var c := UiKit.GOLD
	var y := size.y * 0.5
	var mid := size.x * 0.5
	draw_line(Vector2(0, y), Vector2(mid - 10, y), Color(c, 0.5), 1)
	draw_line(Vector2(mid + 10, y), Vector2(size.x, y), Color(c, 0.5), 1)
	draw_colored_polygon(PackedVector2Array([Vector2(mid, y - 5), Vector2(mid + 5, y), Vector2(mid, y + 5), Vector2(mid - 5, y)]), Color(c, 0.85))
	draw_circle(Vector2(0, y), 1.5, Color(c, 0.5))
	draw_circle(Vector2(size.x, y), 1.5, Color(c, 0.5))
