class_name Enemy
extends CharacterBody2D
## Shared enemy behaviour: activation range, a small state machine, hurt/knockback/death,
## contact damage, body-check rebounds and loot. Subclasses implement _think() and _art().

enum { IDLE, PATROL, ALERT, WINDUP, ATTACK, RECOVER, STUN, DEAD }

var world
var player: Player
var level: Level
var hp := 4
var max_hp := 4
var half := Vector2(12, 12)
var facing := -1
var st := PATROL
var st_t := 0.0
var flash := 0.0
var kb := Vector2.ZERO
var uses_gravity := true
var contact := 1
var detect := 260.0
var aether := 3
var t := 0.0
var dead_t := 0.0
var home := Vector2.ZERO
var heavy := false # resists knockback
var tint := Color.WHITE
var _dmg_cd := 0.0
var hit_sq := 0.0 # squash on each hit, decays


func setup(w, pos: Vector2, params: Dictionary = {}) -> void:
	world = w
	player = w.player
	level = w.level
	position = pos + Vector2(0, Level.T * 0.5 - half.y)
	home = position
	_configure(params)


func _configure(_params: Dictionary) -> void:
	pass


func _ready() -> void:
	collision_layer = 4
	collision_mask = Level.LAYER_WORLD | Level.LAYER_ONEWAY
	floor_snap_length = 4.0
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = half * 2
	cs.shape = rs
	add_child(cs)
	max_hp = maxi(1, int(round(max_hp * Game.diff("hp"))))
	hp = max_hp
	add_to_group("hurtable")
	add_to_group("enemy")


func speed_mult() -> float:
	return Game.diff("speed")


func _physics_process(delta: float) -> void:
	if st == DEAD:
		dead_t += delta
		queue_redraw()
		if dead_t > 0.5:
			queue_free()
		return
	var d := player.global_position - global_position
	if absf(d.x) > 820.0 or absf(d.y) > 520.0:
		return
	t += delta
	st_t += delta * speed_mult()
	flash -= delta
	hit_sq = maxf(0.0, hit_sq - delta * 6.0)
	_dmg_cd -= delta
	if st == STUN:
		velocity.x = 0.0
		if st_t >= 0.0:
			set_state(ALERT)
	else:
		_think(delta, d)
	if uses_gravity:
		velocity.y = minf(velocity.y + 1500.0 * delta, 700.0)
	velocity += kb
	move_and_slide()
	velocity -= kb
	kb = kb.move_toward(Vector2.ZERO, 1600.0 * delta)
	_touch_player()
	if global_position.y > level.size_px().y + 100:
		die(false)
	queue_redraw()


func _think(_delta: float, _d: Vector2) -> void:
	pass


func set_state(s: int) -> void:
	st = s
	st_t = 0.0


func hurt_rect() -> Rect2:
	return Rect2(global_position - half, half * 2)


func hit_rects() -> Array:
	return [hurt_rect()] if st != DEAD else []


func _touch_player() -> void:
	if not player.hurt_rect().intersects(hurt_rect().grow(-2)) or player.state == Player.S.DEAD:
		return
	if player.state == Player.S.SLAM:
		if take_hit(player.damage_value(4), Vector2(0, 1), "slam", global_position):
			player.on_hit_landed(true)
		player.pogo(false)
		return
	if player.state == Player.S.DASH and Game.has_ability("dash") and _dmg_cd <= 0.0:
		_dmg_cd = 0.25
		if take_hit(player.damage_value(2), Vector2(signf(player.dash_dir.x), 0), "dashbody", global_position):
			player.on_hit_landed(false)
		player.body_bounce(global_position.x)
		Audio.play("ricochet", -4)
		return
	if contact > 0:
		player.receive_attack(contact, global_position, false)


func can_see_player(d: Vector2) -> bool:
	if d.length() > detect:
		return false
	var steps := int(d.length() / 16.0)
	for i in range(1, steps):
		if level.is_solid_at(global_position + d * float(i) / steps):
			return false
	return true


func edge_ahead() -> bool:
	var probe := global_position + Vector2(facing * (half.x + 4), half.y + 6)
	var c := level.cell_at(probe)
	return not (level.is_solid_at(probe) or c == Level.ONEWAY) or c == Level.SPIKE


func wall_ahead() -> bool:
	return level.is_solid_at(global_position + Vector2(facing * (half.x + 3), 0)) or level.rect_has(Rect2(global_position + Vector2(facing * (half.x + 2), -half.y + 2), Vector2(2, half.y * 2 - 4)), Level.SPIKE)


func patrol(speed: float) -> void:
	if is_on_floor() and (edge_ahead() or wall_ahead()):
		facing = -facing
	velocity.x = facing * speed


func face_player(d: Vector2) -> void:
	if absf(d.x) > 4.0:
		facing = int(signf(d.x))


## Returns false when the hit was blocked (armour, shields).
func take_hit(dmg: int, dir: Vector2, kind: String, at: Vector2) -> bool:
	if st == DEAD:
		return false
	if _blocks(dir, kind):
		flash = 0.06
		world.fxa.burst(at, Color(1, 1, 0.8), 6, 200, 0.2, 2, 0)
		Audio.play("clang", -3)
		player.velocity.x = -signf(dir.x) * 180.0 if dir.x != 0.0 else player.velocity.x
		return false
	hp -= dmg
	flash = 0.12
	hit_sq = 1.0
	if not heavy:
		kb = Vector2(dir.x * 220.0, -120.0 if uses_gravity and dir.y <= 0 else dir.y * 120.0)
	else:
		kb = Vector2(dir.x * 60.0, 0)
	world.fx.burst(global_position, tint.lerp(Color.WHITE, 0.4), 8, 180, 0.35, 2.5, 300)
	world.fxa.burst(at, Palettes.ENERGY_HOT, 5, 160, 0.2, 2, 0)
	world.fx.text(global_position + Vector2(randf_range(-6, 6), -half.y - 8), str(dmg), Color(1, 0.95, 0.85), 13)
	Audio.play("hit", -2)
	if hp <= 0:
		die(true)
	else:
		_on_hurt(kind)
	return true


func _blocks(_dir: Vector2, _kind: String) -> bool:
	return false


func _on_hurt(_kind: String) -> void:
	pass


func stagger(sec: float) -> void:
	if st != DEAD:
		set_state(STUN)
		st_t = -sec
		kb = Vector2(-facing * 160.0, -60.0)


func die(loot := true) -> void:
	if st == DEAD:
		return
	st = DEAD
	dead_t = 0.0
	collision_layer = 0
	remove_from_group("hurtable")
	world.fx.burst(global_position, tint, 18, 240, 0.7, 3, 400)
	world.fxa.burst(global_position, Palettes.ENERGY, 10, 160, 0.6, 2, -40)
	Audio.play("enemy_die", -2)
	if loot:
		world.drop_loot(global_position, aether)
	_on_die()


func _on_die() -> void:
	pass


func _draw() -> void:
	if st == DEAD:
		modulate = Color(1, 1, 1, 1.0 - dead_t / 0.5)
	else:
		modulate = Color(2.2, 2.2, 2.2) if flash > 0.0 else Color.WHITE
	if uses_gravity and st != DEAD: # contact shadow
		var sh := PackedVector2Array()
		for i in 14:
			var a := TAU * i / 14.0
			sh.append(Vector2(cos(a) * half.x * 1.3, half.y + sin(a) * 3.5))
		draw_colored_polygon(sh, Color(0, 0, 0, 0.28))
	var sq := Vector2(1.0 + hit_sq * 0.22, 1.0 - hit_sq * 0.18)
	draw_set_transform(Vector2(0, half.y * (1.0 - sq.y)), 0, Vector2(facing, 1) * (Vector2(1.0 + dead_t, 1.0 - dead_t * 1.5) if st == DEAD else sq))
	_art()
	draw_set_transform(Vector2.ZERO)
	if st != DEAD and hp < max_hp: # health bar once hurt
		var bw := maxf(24.0, half.x * 2.0)
		var r := Rect2(-bw * 0.5, -half.y - 10.0, bw, 4)
		draw_rect(r.grow(1), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(r.position, Vector2(bw * clampf(float(hp) / max_hp, 0, 1), 4)), Color("ff6a6a"))


func _art() -> void:
	draw_rect(Rect2(-half, half * 2), tint)


## Exclamation telegraph drawn above an enemy that is winding up an attack.
func draw_telegraph(prog: float) -> void:
	var y := -half.y - 14.0
	var a := 0.5 + 0.5 * sin(t * 30.0)
	draw_set_transform(Vector2.ZERO)
	draw_colored_polygon(PackedVector2Array([Vector2(-3, y - 10), Vector2(3, y - 10), Vector2(1.5, y - 2), Vector2(-1.5, y - 2)]), Color(1, 0.85, 0.4, a))
	draw_circle(Vector2(0, y + 2), 2, Color(1, 0.85, 0.4, a))
	draw_arc(Vector2(0, y - 3), 9, -PI / 2, -PI / 2 + TAU * prog, 16, Color(1, 0.85, 0.4, 0.6), 2)
	draw_set_transform(Vector2.ZERO, 0, Vector2(facing, 1))
