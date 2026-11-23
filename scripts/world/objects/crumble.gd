class_name Crumble
extends StaticBody2D
## Crumbling ledge: shakes when stood on, falls away, then reforms.

var world
var rect: Rect2
var shape: CollisionShape2D
var timer := -1.0
var gone := 0.0
var t := 0.0


func setup(w, r: Rect2) -> void:
	world = w
	rect = r
	collision_layer = Level.LAYER_WORLD
	collision_mask = 0
	shape = CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = Vector2(r.size.x, 16)
	shape.shape = rs
	shape.position = r.position + Vector2(r.size.x * 0.5, 8)
	add_child(shape)


func _physics_process(delta: float) -> void:
	t += delta
	if gone > 0.0:
		gone -= delta
		if gone <= 0.0 and not world.player.hurt_rect().intersects(rect):
			shape.set_deferred("disabled", false)
			Audio.play("crumble", -12, 0.1, 1.4)
		queue_redraw()
		return
	var p: Player = world.player
	var f := p.feet()
	if timer < 0.0 and p.is_on_floor() and f.x > rect.position.x - 6 and f.x < rect.end.x + 6 and absf(f.y - rect.position.y) < 6:
		timer = 0.0
		Audio.play("crumble", -10, 0.1, 1.2)
	if timer >= 0.0:
		timer += delta
		if timer > 0.45:
			timer = -1.0
			gone = 2.6
			shape.set_deferred("disabled", true)
			world.fx.burst(rect.get_center(), world.level.pal.rock, 14, 120, 0.8, 3.5, 700)
			Audio.play("crumble", -4)
	queue_redraw()


func _draw() -> void:
	if gone > 0.0:
		if gone < 0.6:
			draw_rect(Rect2(rect.position, Vector2(rect.size.x, 12)), Color(world.level.pal.rock, 0.3 * (1.0 - gone / 0.6)))
		return
	var jit := Vector2(randf_range(-1.5, 1.5), 0) if timer >= 0.0 else Vector2.ZERO
	var c: Color = world.level.pal.rock.lightened(0.05)
	var n := int(rect.size.x / 16)
	for i in n:
		var o := rect.position + Vector2(i * 16, 0) + jit
		draw_colored_polygon(PackedVector2Array([o, o + Vector2(16, 0), o + Vector2(14, 14), o + Vector2(2, 12)]), c.darkened(0.08 * (i % 2)))
	draw_line(rect.position + jit, rect.position + Vector2(rect.size.x, 0) + jit, world.level.pal.edge, 2)
	for i in n:
		draw_line(rect.position + Vector2(i * 16 + 8, 3) + jit, rect.position + Vector2(i * 16 + 10, 10) + jit, c.darkened(0.4), 1)
