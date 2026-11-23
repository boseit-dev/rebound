class_name Mover
extends AnimatableBody2D
## Moving platform. params: w (tiles), dx/dy (tiles of travel), period (s), phase (0..1).

var world
var width := 3
var travel := Vector2(5, 0)
var period := 4.0
var phase := 0.0
var origin := Vector2.ZERO
var t := 0.0


func setup(w, m: Dictionary) -> void:
	world = w
	var p: Dictionary = m.params
	width = int(p.get("w", 3))
	travel = Vector2(float(p.get("dx", 5)), float(p.get("dy", 0))) * Level.T
	period = float(p.get("period", 4.0))
	phase = float(p.get("phase", 0.0))
	origin = m.pos + Vector2((width - 1) * Level.T * 0.5, -Level.T * 0.5 + 6)
	position = origin
	collision_layer = Level.LAYER_WORLD
	collision_mask = 0
	sync_to_physics = true
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = Vector2(width * Level.T, 12)
	cs.shape = rs
	add_child(cs)


func _physics_process(delta: float) -> void:
	t += delta
	var k := 0.5 - 0.5 * cos(TAU * (t / period + phase))
	position = origin + travel * k
	queue_redraw()


func _draw() -> void:
	var wpx := width * Level.T
	var col: Color = world.level.pal.oneway.lightened(0.1)
	draw_rect(Rect2(-wpx * 0.5, -6, wpx, 12), col)
	draw_line(Vector2(-wpx * 0.5, -6), Vector2(wpx * 0.5, -6), col.lightened(0.35), 2)
	draw_rect(Rect2(-wpx * 0.5, 6, wpx, 3), col.darkened(0.4))
	for i in width:
		draw_circle(Vector2(-wpx * 0.5 + 16 + i * Level.T, 0), 2.5, Palettes.ENERGY)
