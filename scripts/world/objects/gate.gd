class_name Gate
extends StaticBody2D
## A vertical run of gate tiles. Opened by a slam switch or a story event; remembered in the save.

var world
var cells: Array = []
var rect: Rect2
var uid := ""
var open_t := -1.0
var shape: CollisionShape2D


func setup(w, run: Array) -> void:
	world = w
	cells = run
	var c0: Vector2i = run[0]
	var c1: Vector2i = run[run.size() - 1]
	rect = Rect2(c0.x * Level.T, c0.y * Level.T, Level.T, (c1.y - c0.y + 1) * Level.T)
	uid = "gate:%s:%d:%d" % [w.level.rid, c0.x, c0.y]
	collision_layer = Level.LAYER_WORLD
	collision_mask = 0
	shape = CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = rect.size
	shape.shape = rs
	shape.position = rect.get_center()
	add_child(shape)
	add_to_group("gate")
	if Game.is_collected(uid):
		_set_open(true)


func open() -> void:
	if open_t >= 0.0:
		return
	Game.collect(uid)
	Audio.play("gate")
	world.shake(0.2)
	_set_open(false)


func _set_open(instant: bool) -> void:
	open_t = 1.0 if instant else 0.0
	shape.set_deferred("disabled", true)
	for c in cells:
		world.level.set_cell(c.x, c.y, Level.EMPTY)


func _process(delta: float) -> void:
	if open_t >= 0.0 and open_t < 1.0:
		open_t = minf(1.0, open_t + delta * 1.5)
		queue_redraw()


func _draw() -> void:
	var shown := rect.size.y * (1.0 - open_t) if open_t >= 0.0 else rect.size.y
	if shown <= 0.5:
		return
	var r := Rect2(rect.position, Vector2(rect.size.x, shown))
	draw_rect(r, Color("4c4250"))
	for i in 3:
		draw_line(r.position + Vector2(6 + i * 10, 0), r.position + Vector2(6 + i * 10, shown), Color("8a7a90"), 3)
	draw_rect(Rect2(r.position.x, r.end.y - 6, r.size.x, 6), Color("e0a050"))
