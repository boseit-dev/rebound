class_name GearHazard
extends WorldObject
## Spinning saw-gear. params: r (tiles), orbit (tiles), speed (rad/s), dx/dy + period to patrol.

var radius := 30.0
var orbit := 0.0
var speed := 2.0
var travel := Vector2.ZERO
var period := 4.0
var origin := Vector2.ZERO


func _setup(_m: Dictionary) -> void:
	radius = float(params.get("r", 1.0)) * Level.T
	orbit = float(params.get("orbit", 0.0)) * Level.T
	speed = float(params.get("speed", 2.0))
	travel = Vector2(float(params.get("dx", 0)), float(params.get("dy", 0))) * Level.T
	period = float(params.get("period", 4.0))
	origin = position
	z_index = 3


func _physics_process(delta: float) -> void:
	t += delta
	var p := origin
	if orbit > 0.0:
		p += Vector2(cos(t * speed * 0.5), sin(t * speed * 0.5)) * orbit
	if travel != Vector2.ZERO:
		p += travel * (0.5 - 0.5 * cos(TAU * t / period))
	position = p
	var pl := player()
	var r := pl.hurt_rect()
	var c := Vector2(clampf(position.x, r.position.x, r.end.x), clampf(position.y, r.position.y, r.end.y))
	if c.distance_to(position) < radius - 4.0:
		pl.receive_attack(1, position, false)
	queue_redraw()


func _draw() -> void:
	if orbit > 0.0:
		draw_arc(origin - position, orbit, 0, TAU, 40, Color(1, 1, 1, 0.12), 2)
		draw_line(Vector2.ZERO, origin - position, Color("4a4040"), 3)
	var pts := PackedVector2Array()
	var teeth := 10
	for i in teeth * 2:
		var a := t * speed + PI * i / teeth
		var rr := radius if i % 2 == 0 else radius * 0.78
		pts.append(Vector2(cos(a), sin(a)) * rr)
	draw_colored_polygon(pts, Color("b8aca0"))
	draw_circle(Vector2.ZERO, radius * 0.6, Color("6a6060"))
	draw_circle(Vector2.ZERO, radius * 0.2, Color("d8d0c8"))
	for i in 3:
		var a := -t * speed + i * TAU / 3.0
		draw_line(Vector2.ZERO, Vector2(cos(a), sin(a)) * radius * 0.55, Color("4a4040"), 3)
