class_name Scout
extends Enemy
## Glimmer Scout: a hovering lantern drone. Telegraphs with a bright eye, then swoops.

var swoop_dir := Vector2.ZERO


func _configure(_p: Dictionary) -> void:
	half = Vector2(11, 9)
	max_hp = 3
	aether = 3
	uses_gravity = false
	detect = 290.0
	tint = Color("c79a5a")
	position.y -= 8


func _think(delta: float, d: Vector2) -> void:
	match st:
		PATROL, ALERT:
			var bob := Vector2(sin(t * 1.3) * 40.0, sin(t * 2.6) * 10.0)
			velocity = velocity.lerp((home + bob - global_position) * 2.0, minf(1.0, delta * 3.0))
			face_player(d)
			if st_t > 1.0 and can_see_player(d):
				set_state(WINDUP)
		WINDUP:
			velocity = velocity.lerp(-d.normalized() * 30.0, minf(1.0, delta * 4.0))
			face_player(d)
			if st_t > 0.55:
				swoop_dir = d.normalized()
				set_state(ATTACK)
				Audio.play("swoop", -6)
		ATTACK:
			velocity = swoop_dir * 330.0
			if st_t > 0.6 or get_slide_collision_count() > 0:
				set_state(RECOVER)
		RECOVER:
			velocity = velocity.lerp((home - global_position) * 1.5, minf(1.0, delta * 2.0))
			if st_t > 1.4:
				set_state(PATROL)


func _art() -> void:
	var flap := sin(t * 18.0) * 6.0
	draw_colored_polygon(PackedVector2Array([Vector2(-4, -3), Vector2(-18, -8 - flap), Vector2(-12, 2)]), Color("e8dcc8", 0.85))
	draw_colored_polygon(PackedVector2Array([Vector2(4, -3), Vector2(18, -8 - flap), Vector2(12, 2)]), Color("e8dcc8", 0.85))
	draw_circle(Vector2.ZERO, 9, tint)
	draw_arc(Vector2.ZERO, 9, 0, TAU, 16, tint.darkened(0.4), 2)
	var eye := Color("fff0a0") if st == WINDUP else Color("ffb84a")
	draw_circle(Vector2(3, 0), 4.0 if st == WINDUP else 3.0, eye)
	draw_line(Vector2(0, 9), Vector2(0, 14), tint.darkened(0.3), 2)
	if st == WINDUP:
		draw_telegraph(st_t / 0.55)
