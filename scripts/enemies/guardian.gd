class_name Guardian
extends Enemy
## Bastion Guardian: armoured front, slow hammer. Get behind it, break it with a charged
## strike or slam, or parry the hammer to stagger it.

const REACH := Vector2(64, 52)


func _configure(_p: Dictionary) -> void:
	half = Vector2(16, 21)
	max_hp = 10
	aether = 7
	heavy = true
	contact = 1
	detect = 220.0
	tint = Color("7c7f8f") if level.style != "wilds" else Color("6f8a7c")


func _think(delta: float, d: Vector2) -> void:
	match st:
		PATROL:
			patrol(38.0 * speed_mult())
			if can_see_player(d) and absf(d.y) < 80:
				set_state(ALERT)
		ALERT:
			if st_t > 0.5:
				face_player(d)
			if (edge_ahead() or wall_ahead()) and is_on_floor():
				velocity.x = 0.0
			else:
				velocity.x = facing * 50.0 * speed_mult()
			if absf(d.x) < 78 and absf(d.y) < 50 and signf(d.x) == facing:
				set_state(WINDUP)
				Audio.play("telegraph", -6)
			elif d.length() > detect * 1.6:
				set_state(PATROL)
		WINDUP:
			velocity.x = 0.0
			if st_t > 0.7:
				set_state(ATTACK)
				var r := Rect2(global_position + Vector2(facing * 10 - (REACH.x if facing < 0 else 0), -REACH.y * 0.5), REACH)
				world.fx.burst(global_position + Vector2(facing * 40, 18), tint, 10, 220, 0.4, 3, 700)
				world.shake(0.15)
				Audio.play("heavy_hit", -4)
				if player.hurt_rect().intersects(r):
					if player.receive_attack(1, global_position, true) == 2:
						stagger(1.5)
						return
		ATTACK:
			if st_t > 0.15:
				set_state(RECOVER)
		RECOVER:
			velocity.x = 0.0
			if st_t > 0.9:
				set_state(ALERT)


func _blocks(dir: Vector2, kind: String) -> bool:
	if st == STUN or kind in ["charged", "slam", "reflect", "shock"]:
		return false
	return dir.x != 0.0 and signf(dir.x) == -facing


func _art() -> void:
	var raise := 0.0
	if st == WINDUP:
		raise = minf(1.0, st_t / 0.5)
	elif st == ATTACK:
		raise = -0.6
	draw_rect(Rect2(-12, 4, 9, 17), tint.darkened(0.35))
	draw_rect(Rect2(3, 4, 9, 17), tint.darkened(0.35))
	draw_colored_polygon(PackedVector2Array([Vector2(-16, 6), Vector2(-14, -16), Vector2(14, -16), Vector2(18, 6)]), tint)
	draw_rect(Rect2(10, -18, 8, 26), tint.lightened(0.2))
	draw_line(Vector2(10, -18), Vector2(10, 8), tint.darkened(0.3), 2)
	draw_circle(Vector2(0, -21), 8, tint.darkened(0.15))
	draw_rect(Rect2(1, -23, 8, 3), Color("ffcf6a") if st != STUN else Color("666666"))
	var ang := lerpf(0.6, -2.4, raise)
	var hand := Vector2(-4, -10) + Vector2(cos(ang), sin(ang)) * 14.0
	draw_line(Vector2(-4, -10), hand, tint.darkened(0.2), 4)
	var head := hand + Vector2(cos(ang), sin(ang)) * 14.0
	draw_line(hand, head, Color("4a3a30"), 3)
	draw_rect(Rect2(head - Vector2(8, 6), Vector2(16, 12)), tint.lightened(0.05) if st != WINDUP else Color("ffd38a"))
	if st == WINDUP:
		draw_telegraph(st_t / 0.7)
	if st == STUN:
		for k in 3:
			var a := t * 4.0 + k * TAU / 3.0
			draw_circle(Vector2(cos(a) * 10.0, -34 + sin(a) * 3.0), 2, Color(1, 1, 0.6))
