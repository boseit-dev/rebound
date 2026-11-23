class_name Crusher
extends WorldObject
## Piston that drops from the ceiling on a cycle. It shudders before falling.

var top := 0.0
var bottom := 0.0
var period := 3.0
var offset := 0.0
var y := 0.0
var width := 2


func _setup(m: Dictionary) -> void:
	period = float(params.get("period", 3.0))
	offset = float(params.get("delay", 0.0))
	width = int(params.get("w", 2))
	var lv: Level = world.level
	var cx: int = m.cell.x
	var cy: int = m.cell.y
	top = position.y - Level.T * 0.5
	var fy := cy
	while fy < lv.h and not lv.is_solid_cell(cx, fy):
		fy += 1
	bottom = fy * Level.T
	position.x += (width - 1) * Level.T * 0.5
	z_index = 3


func _physics_process(delta: float) -> void:
	t += delta
	var ph := fposmod(t + offset, period) / period
	var span := bottom - top
	var drop := 0.0
	if ph < 0.6:
		drop = 0.0
	elif ph < 0.68:
		drop = pow((ph - 0.6) / 0.08, 2.0)
	elif ph < 0.78:
		drop = 1.0
	else:
		drop = 1.0 - (ph - 0.78) / 0.22
	var prev := y
	y = top + 14 + drop * (span - 14 - 34)
	if prev < y and drop >= 1.0 and prev < top + span - 50:
		world.shake(0.15)
		Audio.play("heavy_hit", -10)
		world.fx.burst(Vector2(position.x, bottom - 2), Color(0.8, 0.75, 0.7), 8, 200, 0.4, 3, 500)
	var r := Rect2(position.x - width * 16 + 4, y, width * 32 - 8, 34)
	if drop > 0.05 and player().hurt_rect().intersects(r):
		player().receive_attack(1, Vector2(position.x, y), false)
	queue_redraw()


func _draw() -> void:
	var ph := fposmod(t + offset, period) / period
	var jit := Vector2(randf_range(-1.5, 1.5), 0) if ph > 0.45 and ph < 0.6 else Vector2.ZERO
	var w := width * 32.0
	draw_rect(Rect2(Vector2(-10, top - position.y) + jit, Vector2(20, y - top)), Color("4a4448"))
	var hy := y - position.y
	draw_rect(Rect2(Vector2(-w * 0.5, hy) + jit, Vector2(w, 34)), Color("8a7a70"))
	for i in int(w / 10):
		draw_colored_polygon(PackedVector2Array([Vector2(-w * 0.5 + i * 10, hy + 34), Vector2(-w * 0.5 + i * 10 + 5, hy + 42), Vector2(-w * 0.5 + i * 10 + 10, hy + 34)]) , Color("d8d0c0"))
	draw_rect(Rect2(Vector2(-w * 0.5, hy) + jit, Vector2(w, 6)), Color("e0a050"))
