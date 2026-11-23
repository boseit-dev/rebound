class_name ChaseWall
extends WorldObject
## The collapsing core during the escape: a wall of unmaking that sweeps right.

var speed := 135.0
var active := false


func _setup(_m: Dictionary) -> void:
	z_index = 45
	visible = false


func start() -> void:
	active = true
	position.x = player().global_position.x - 420.0  # always start behind Kael, even after a checkpoint respawn
	visible = true


func _physics_process(delta: float) -> void:
	if not active:
		return
	t += delta
	var p := player()
	var lag := p.global_position.x - position.x
	position.x += (speed + maxf(0.0, lag - 520.0) * 0.8) * delta
	position.y = p.global_position.y
	if p.global_position.x < position.x + 20 and p.state != Player.S.DEAD:
		p.hurt(3, p.global_position - Vector2(50, 0))
	if int(t * 20) % 3 == 0:
		world.shake(0.05)
	queue_redraw()


func _draw() -> void:
	for i in 12:
		var y := -400.0 + i * 70.0
		draw_rect(Rect2(-900, y, 900 + sin(t * 5.0 + i) * 20.0, 72), Color(0.15, 0.05, 0.25, 0.95))
	for i in 20:
		var y := -400.0 + i * 40.0
		draw_circle(Vector2(sin(t * 7.0 + i * 1.3) * 18.0, y), 14, Color(1.0, 0.5, 0.95, 0.5))
	draw_line(Vector2(0, -400), Vector2(0, 400), Color(1, 0.8, 1, 0.8), 4)
