class_name Warden
extends Enemy
## Aegis Warden: tower shield always turned toward Kael. Break the shield with a charged
## strike, a slam or a returned shot, or hit it from behind.

var shield := true
var shield_t := 0.0


func _configure(_p: Dictionary) -> void:
	half = Vector2(12, 20)
	max_hp = 6
	aether = 6
	heavy = true
	detect = 260.0
	tint = Color("8a8070")


func _think(delta: float, d: Vector2) -> void:
	if not shield:
		shield_t -= delta
		if shield_t <= 0.0:
			shield = true
	match st:
		PATROL:
			patrol(35.0)
			if can_see_player(d):
				set_state(ALERT)
		ALERT:
			if st_t > 0.15:
				face_player(d)
			var want := 0.0
			if absf(d.x) > 60:
				want = facing * 60.0 * speed_mult()
			if is_on_floor() and (edge_ahead() or wall_ahead()):
				want = 0.0
			velocity.x = want
			if absf(d.x) < 74 and absf(d.y) < 40 and st_t > 0.5:
				set_state(WINDUP)
				Audio.play("telegraph", -8)
		WINDUP:
			velocity.x = 0.0
			if st_t > 0.5:
				set_state(ATTACK)
				var r := Rect2(global_position + Vector2(facing * 8 - (78 if facing < 0 else 0), -10), Vector2(78, 18))
				world.fxa.streak(global_position + Vector2(facing * 10, -2), global_position + Vector2(facing * 84, -2), Color(1, 0.9, 0.7), 0.15, 4)
				Audio.play("swing", -4, 0.1, 0.8)
				if player.hurt_rect().intersects(r) and player.receive_attack(1, global_position, true) == 2:
					shield = false
					shield_t = 3.0
					stagger(1.2)
		ATTACK:
			if st_t > 0.2:
				set_state(RECOVER)
		RECOVER:
			if st_t > 0.7:
				set_state(ALERT)


func _blocks(dir: Vector2, kind: String) -> bool:
	if not shield or st == STUN:
		return false
	var front := dir.x == 0.0 or signf(dir.x) == -facing
	if front and kind in ["charged", "slam", "reflect", "shock"]:
		shield = false
		shield_t = 3.5
		world.fx.burst(global_position + Vector2(facing * 14, 0), Color("c8b890"), 14, 260, 0.6, 3, 600)
		Audio.play("shield_break")
		stagger(1.0)
		return true
	return front and kind != "down"


func _art() -> void:
	draw_rect(Rect2(-8, 6, 6, 14), tint.darkened(0.4))
	draw_rect(Rect2(2, 6, 6, 14), tint.darkened(0.4))
	draw_rect(Rect2(-9, -12, 18, 20), tint)
	draw_circle(Vector2(0, -16), 7, tint.darkened(0.1))
	draw_rect(Rect2(0, -18, 7, 2.5), Color("ffcf6a"))
	var poke := 0.0
	if st == ATTACK:
		poke = 26.0
	elif st == WINDUP:
		poke = -6.0 * minf(1.0, st_t / 0.3)
	draw_line(Vector2(-4 + poke, -2), Vector2(30 + poke, -2), Color("6a5a48"), 2)
	draw_colored_polygon(PackedVector2Array([Vector2(30 + poke, -6), Vector2(40 + poke, -2), Vector2(30 + poke, 2)]), Color("d8d0c0"))
	if shield:
		draw_rect(Rect2(10, -20, 9, 38), Color("a89878"))
		draw_rect(Rect2(10, -20, 9, 38), Color("5a4a38"), false, 2)
		draw_circle(Vector2(14.5, -1), 3, Color("d8c8a0"))
	if st == WINDUP:
		draw_telegraph(st_t / 0.5)
