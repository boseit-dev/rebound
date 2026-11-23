class_name Mite
extends Enemy
## Cinder Mite: scuttles toward Kael and detonates. Knock it into other foes or cracked stone.

var fuse := -1.0


func _configure(_p: Dictionary) -> void:
	half = Vector2(9, 8)
	max_hp = 1
	aether = 1
	detect = 230.0
	contact = 0
	tint = Color("8a7a6a")


func _think(delta: float, d: Vector2) -> void:
	if fuse >= 0.0:
		fuse += delta
		velocity.x = move_toward(velocity.x, 0, 600 * delta)
		if int(fuse * (8 + fuse * 20)) % 2 == 0:
			Audio.play("beep", -12, 0.0, 1.0 + fuse)
		if fuse > 0.75:
			_explode()
		return
	match st:
		PATROL:
			patrol(30.0)
			if can_see_player(d):
				set_state(ALERT)
		ALERT:
			face_player(d)
			velocity.x = facing * 150.0 * speed_mult()
			if is_on_floor() and edge_ahead():
				velocity.x = 0.0
			if d.length() < 46:
				fuse = 0.0


func take_hit(dmg: int, dir: Vector2, kind: String, at: Vector2) -> bool:
	if st == DEAD:
		return false
	kb = Vector2(dir.x * 420.0, -200.0)
	if fuse < 0.0:
		fuse = 0.5
	flash = 0.1
	Audio.play("hit", -4)
	return true


func _explode() -> void:
	var c := global_position
	world.explosion(c, 72.0, 1, 4)
	die(true)


func _art() -> void:
	var hot := fuse >= 0.0 and int(fuse * (8 + fuse * 20)) % 2 == 0
	var s := sin(t * 20.0) * 2.0
	draw_line(Vector2(-6, 4), Vector2(-9 + s, 8), tint.darkened(0.4), 2)
	draw_line(Vector2(6, 4), Vector2(9 - s, 8), tint.darkened(0.4), 2)
	draw_circle(Vector2(0, 0), 8, Color("ff7a3a") if hot else tint)
	draw_arc(Vector2(0, 0), 8, 0, TAU, 14, tint.darkened(0.4), 2)
	draw_line(Vector2(0, -8), Vector2(2, -13), Color("5a4a3a"), 2)
	draw_circle(Vector2(2, -13), 2.5, Color("ffe07a") if hot or int(t * 3) % 2 == 0 else Color("ff9a3a"))
	draw_circle(Vector2(4, -1), 1.6, Color("ffcf6a"))
