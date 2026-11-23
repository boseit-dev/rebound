class_name Caster
extends Enemy
## Lumen Caster: hovering robed construct that fires parryable light. The parry teacher.

var cool := 1.0


func _configure(p: Dictionary) -> void:
	half = Vector2(11, 17)
	max_hp = 5
	aether = 5
	uses_gravity = false
	detect = 440.0
	contact = 1
	tint = Color("8f7ac8")
	cool = float(p.get("delay", 1.2))


func _think(delta: float, d: Vector2) -> void:
	velocity = (home + Vector2(0, sin(t * 2.0) * 6.0) - global_position) * 4.0
	face_player(d)
	match st:
		PATROL, ALERT:
			cool -= delta * speed_mult()
			if cool <= 0.0 and can_see_player(d):
				set_state(WINDUP)
				Audio.play("charge_enemy", -8)
		WINDUP:
			if st_t > 0.75:
				var from := global_position + Vector2(facing * 12, -6)
				var v := (player.global_position - from).normalized() * 210.0 * speed_mult()
				Projectile.spawn(world, from, v, {"source": self, "dmg": 1})
				Audio.play("shoot", -6)
				set_state(RECOVER)
		RECOVER:
			if st_t > 0.4:
				cool = 2.0
				set_state(ALERT)


func _art() -> void:
	var body := PackedVector2Array([Vector2(-11, 16), Vector2(-7, -8), Vector2(0, -14), Vector2(7, -8), Vector2(11, 16), Vector2(0, 12)])
	draw_colored_polygon(body, tint.darkened(0.3))
	draw_colored_polygon(PackedVector2Array([Vector2(-7, -8), Vector2(0, -20), Vector2(7, -8), Vector2(0, -4)]), tint)
	draw_circle(Vector2(2, -11), 2.2, Color("e9e0ff"))
	draw_line(Vector2(9, -14), Vector2(9, 16), Color("6a5a48"), 2)
	var orb := 3.0 + (minf(1.0, st_t / 0.75) * 6.0 if st == WINDUP else 0.0)
	draw_circle(Vector2(9, -16), orb + 2.0, Color(Palettes.PARRYABLE, 0.35))
	draw_circle(Vector2(9, -16), orb, Palettes.PARRYABLE)
	if st == WINDUP:
		draw_telegraph(st_t / 0.75)
