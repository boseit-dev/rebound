class_name Knight
extends Enemy
## Sundered Knight: an elite with three telegraphed attacks: a dash slash (parry it),
## a leap that sends shockwaves both ways, and a parryable crescent wave.

var move := ""
var leap_vx := 0.0


func _configure(_p: Dictionary) -> void:
	half = Vector2(14, 23)
	max_hp = 24
	aether = 18
	heavy = true
	detect = 360.0
	tint = Color("5a4a6a")


func _think(delta: float, d: Vector2) -> void:
	match st:
		PATROL:
			velocity.x = 0.0
			if can_see_player(d):
				set_state(ALERT)
		ALERT:
			face_player(d)
			var dist := absf(d.x)
			velocity.x = facing * 70.0 * speed_mult() if dist > 140 else (-facing * 40.0 if dist < 70 else 0.0)
			if is_on_floor() and (edge_ahead() or wall_ahead()):
				velocity.x = 0.0
			if st_t > 0.9:
				var r := randf()
				move = "dash" if (dist < 200 and r < 0.5) else ("leap" if r < 0.75 else "wave")
				set_state(WINDUP)
				Audio.play("telegraph", -4)
		WINDUP:
			velocity.x = 0.0
			var wind := 0.55 if move == "dash" else 0.65
			if st_t > wind:
				set_state(ATTACK)
				match move:
					"dash":
						Audio.play("dash", -2, 0.05, 0.7)
					"leap":
						leap_vx = clampf(d.x * 1.4, -320, 320)
						velocity.y = -620.0
						Audio.play("jump", -2, 0.05, 0.6)
					"wave":
						var from := global_position + Vector2(facing * 20, 4)
						Projectile.spawn(world, from, Vector2(facing * 260.0 * speed_mult(), 0), {"source": self, "dmg": 1, "radius": 10.0})
						Audio.play("shoot", -2, 0.05, 0.7)
		ATTACK:
			match move:
				"dash":
					velocity.x = facing * 380.0 * speed_mult()
					var r := Rect2(global_position + Vector2(facing * 6 - (46 if facing < 0 else 0), -20), Vector2(46, 36))
					if player.hurt_rect().intersects(r):
						var res := player.receive_attack(1, global_position, true)
						if res == 2:
							stagger(1.6)
							return
					if st_t > 0.35 or wall_ahead() or edge_ahead():
						set_state(RECOVER)
				"leap":
					velocity.x = leap_vx
					if st_t > 0.15 and is_on_floor():
						var f := global_position + Vector2(0, half.y)
						GroundWave.spawn(world, f, 1, {"color": Color(0.8, 0.6, 1.0)})
						GroundWave.spawn(world, f, -1, {"color": Color(0.8, 0.6, 1.0)})
						world.shake(0.3)
						Audio.play("slam", -4)
						set_state(RECOVER)
				_:
					if st_t > 0.3:
						set_state(RECOVER)
		RECOVER:
			velocity.x = 0.0
			if st_t > 0.75:
				set_state(ALERT)


func _art() -> void:
	var cape := PackedVector2Array([Vector2(-6, -16), Vector2(-20 - sin(t * 3.0) * 3.0, 18), Vector2(-4, 14)])
	draw_colored_polygon(cape, Color("2e223a"))
	draw_rect(Rect2(-9, 6, 7, 17), tint.darkened(0.4))
	draw_rect(Rect2(2, 6, 7, 17), tint.darkened(0.4))
	draw_colored_polygon(PackedVector2Array([Vector2(-11, 8), Vector2(-10, -16), Vector2(10, -16), Vector2(11, 8)]), tint)
	draw_line(Vector2(-4, -12), Vector2(3, 2), Color("c48aff"), 1.5)
	draw_circle(Vector2(0, -21), 8, tint.lightened(0.1))
	draw_colored_polygon(PackedVector2Array([Vector2(-2, -29), Vector2(2, -38), Vector2(5, -28)]), tint.lightened(0.2))
	draw_rect(Rect2(1, -23, 8, 2.5), Color("d89aff"))
	var ang := -0.4
	if st == WINDUP:
		ang = -2.2 if move != "dash" else 2.6
	elif st == ATTACK:
		ang = 0.3
	var hand := Vector2(4, -8)
	var tip := hand + Vector2(cos(ang), sin(ang)) * 34.0
	draw_line(hand, tip, Color("d8c8ff") if st == WINDUP else Color("a89ac8"), 3)
	if st == WINDUP:
		draw_line(hand, tip, Color(1, 1, 1, 0.5 + 0.5 * sin(t * 30.0)), 1.5)
		draw_telegraph(st_t / 0.6)
