class_name Charger
extends Enemy
## Thornhorn Charger: paws the ground, then charges. Dodge it into a wall to stun it.


func _configure(_p: Dictionary) -> void:
	half = Vector2(18, 13)
	max_hp = 8
	aether = 6
	heavy = true
	detect = 320.0
	tint = Color("7a5a48") if level.style == "wilds" else Color("6a6a74")


func _think(_delta: float, d: Vector2) -> void:
	match st:
		PATROL, ALERT:
			patrol(45.0 * speed_mult())
			if can_see_player(d) and absf(d.y) < 50 and signf(d.x) == facing and st_t > 0.6:
				set_state(WINDUP)
				Audio.play("telegraph", -6)
		WINDUP:
			velocity.x = 0.0
			if int(st_t * 10) % 2 == 0:
				world.fx.burst(global_position + Vector2(-facing * 12, half.y), Color(0.8, 0.7, 0.6, 0.6), 1, 60, 0.3, 2, 100)
			if st_t > 0.65:
				set_state(ATTACK)
				contact = 2
				Audio.play("charge_roar", -4)
		ATTACK:
			velocity.x = facing * 420.0 * speed_mult()
			if is_on_wall():
				contact = 1
				world.shake(0.25)
				world.fx.burst(global_position + Vector2(facing * 18, 0), tint, 12, 220, 0.5, 3, 500)
				Audio.play("heavy_hit", -2)
				stagger(1.4)
			elif edge_ahead() or st_t > 1.7:
				contact = 1
				set_state(RECOVER)
		RECOVER:
			velocity.x = 0.0
			if st_t > 0.8:
				set_state(ALERT)


func take_hit(dmg: int, dir: Vector2, kind: String, at: Vector2) -> bool:
	return super.take_hit(int(dmg * 1.5) if st == STUN else dmg, dir, kind, at)


func _art() -> void:
	var run := sin(t * (22.0 if st == ATTACK else 8.0)) * 3.0
	for lx in [-12.0, -4.0, 6.0, 13.0]:
		draw_line(Vector2(lx, 4), Vector2(lx + run * (1 if lx > 0 else -1), 13), tint.darkened(0.45), 3)
	draw_colored_polygon(PackedVector2Array([Vector2(-19, 6), Vector2(-16, -9), Vector2(4, -13), Vector2(16, -6), Vector2(18, 6)]), tint)
	for k in 4:
		draw_colored_polygon(PackedVector2Array([Vector2(-14 + k * 6, -9), Vector2(-11 + k * 6, -17), Vector2(-8 + k * 6, -10)]), level.pal.top)
	draw_circle(Vector2(15, -1), 7, tint.darkened(0.15))
	draw_polyline(PackedVector2Array([Vector2(17, -6), Vector2(26, -12), Vector2(28, -4)]), Color("e8dcc0"), 3)
	draw_circle(Vector2(17, -3), 1.8, Color("ff6a4a") if st == WINDUP or st == ATTACK else Color("ffcf6a"))
	if st == WINDUP:
		draw_telegraph(st_t / 0.65)
	if st == STUN:
		for k in 3:
			var a := t * 4.0 + k * TAU / 3.0
			draw_circle(Vector2(cos(a) * 10.0, -24 + sin(a) * 3.0), 2, Color(1, 1, 0.6))
