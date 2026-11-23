class_name ForgeTitan
extends Boss
## THE FORGE TITAN — the machine that hammered the anchors.
## Phase 1: dodge the hammer and molten arcs, punish the overheated furnace.
## Phase 2: the forge floods with metal; return slag cores to crack it open.
## Phase 3: slam the two coolant valves to shock the furnace open.

var target_x := 0.0
var lava_h := 0.0
var lava_goal := 0.0
var core_open := 0.0
var cycle := 0
var valves: Array = [] # {x, cd}
var blobs := 0
var blob_cd := 0.0


func _configure() -> void:
	boss_id = "titan"
	display_name = "The Forge Titan"
	subtitle = "Hammer of the Anchors"
	max_hp = 140
	phase_at = [0.66, 0.33]


func start() -> void:
	super.start()
	valves = [{"x": arena.position.x + 5 * Level.T, "cd": 0.0}, {"x": arena.position.x + 15 * Level.T, "cd": 0.0}]
	set_state("rest")


func _body_x() -> float:
	return global_position.x


func _think(delta: float) -> void:
	core_open = maxf(0.0, core_open - delta)
	lava_h = move_toward(lava_h, lava_goal, delta * 40.0)
	for v in valves:
		v.cd = maxf(0.0, v.cd - delta)
	_lava_check()
	match st:
		"intro_done", "rest":
			if st_t > (1.0 if phase < 3 else 0.7):
				cycle += 1
				var pick := "hammer"
				if phase == 1:
					pick = ["hammer", "molten", "hammer", "overheat"][cycle % 4]
				elif phase == 2:
					pick = ["hammer", "slag", "flood", "molten", "slag"][cycle % 5]
				else:
					pick = ["hammer", "slag", "hammer", "molten"][cycle % 4]
				set_state(pick)
				target_x = clampf(player.global_position.x, arena.position.x + 40, global_position.x - 150)
				Audio.play("telegraph", -2, 0.0, 0.5)
		"hammer":
			if st_t < 0.9:
				target_x = lerpf(target_x, clampf(player.global_position.x, arena.position.x + 40, global_position.x - 150), delta * 1.5)
			if st_t >= 0.9 and st_t - delta * tempo() < 0.9:
				world.shake(0.55)
				Audio.play("slam")
				world.fx.burst(Vector2(target_x, floor_y - lava_h), Color("ffb060"), 20, 300, 0.7, 4, 900, PI, -PI / 2)
				if player.hurt_rect().intersects(_hammer_rect()):
					player.receive_attack(2, Vector2(target_x, floor_y), false)
				if phase >= 2 and lava_h < 10:
					wave(target_x, -1, {"speed": 320.0, "color": Color("ffb060")})
					wave(target_x, 1, {"speed": 320.0, "color": Color("ffb060")})
			if st_t > 2.3:
				set_state("rest")
		"molten":
			if st_t > 0.6:
				blob_cd -= delta * tempo()
				if blobs < 3 + phase and blob_cd <= 0.0:
					blob_cd = 0.3
					blobs += 1
					var from := global_position + Vector2(-60, -330)
					var dx := player.global_position.x - from.x + randf_range(-90, 90)
					shoot(from, Vector2(dx / 1.3, -380), {"parryable": false, "grav": 520.0, "radius": 10.0, "color": Color("ff8a30"), "life": 4.0})
					Audio.play("shoot", -6, 0.1, 0.6)
			if st_t > 2.8:
				blobs = 0
				set_state("rest")
		"slag":
			if st_t >= 1.0 and st_t - delta * tempo() < 1.0:
				var from := global_position + Vector2(-80, -200)
				shoot(from, aim(from, 190.0), {"radius": 16.0, "reflect_dmg": 8, "color": Color("ffb0e0")})
				Audio.play("shoot", -2, 0.05, 0.5)
			if st_t > 2.2:
				set_state("rest")
		"flood":
			if st_t < 0.1:
				lava_goal = 2.2 * Level.T
				Audio.play("boss_roar", -4)
				world.echo_say("The floor! Get up high!", 1.6)
			if st_t > 6.0:
				lava_goal = 0.0
				set_state("rest")
		"overheat":
			if st_t < 0.1:
				core_open = 2.6
				Audio.play("steam")
			if st_t > 2.6:
				set_state("rest")


func _lava_check() -> void:
	if lava_h < 4.0:
		return
	var r := Rect2(arena.position.x, floor_y - lava_h + 6, global_position.x - 120 - arena.position.x, lava_h)
	if player.hurt_rect().intersects(r) and player.state != Player.S.DEAD:
		if player.receive_attack(1, Vector2(player.global_position.x, floor_y), false) == 1:
			player.velocity.y = -650.0


func on_shockwave(pos: Vector2, radius: float) -> void:
	if phase < 3:
		return
	for v in valves:
		if v.cd <= 0.0 and absf(pos.x - v.x) < radius + 20 and absf(pos.y - floor_y) < 60:
			v.cd = 6.0
			core_open = 4.0
			world.shake(0.4)
			world.fxa.burst(Vector2(v.x, floor_y - 10), Color(0.8, 0.95, 1.0), 20, 260, 0.8, 4, -200)
			Audio.play("steam")
			Audio.play("boss_stagger")
			world.echo_say("Coolant's hitting the furnace — it's open!", 2.0)
			set_state("rest")


func _on_hit(kind: String, _at: Vector2) -> void:
	if kind == "reflect" and core_open <= 0.0:
		core_open = 3.2
		Audio.play("boss_stagger")
		world.shake(0.4)
		set_state("rest")


func _on_phase(p: int) -> void:
	super._on_phase(p)
	lava_goal = 0.0
	if p == 3:
		world.echo_say("Those valves by the floor — slam them!", 2.4)


func _hammer_rect() -> Rect2:
	return Rect2(target_x - 46, floor_y - 64 - lava_h, 92, 64)


func _core_rect() -> Rect2:
	return Rect2(global_position + Vector2(-110, -250), Vector2(80, 90))


func hit_rects() -> Array:
	var out := [_core_rect(), Rect2(global_position + Vector2(-120, -400), Vector2(240, 400))]
	if st == "hammer" and st_t > 0.9 and st_t < 2.0:
		out.push_front(_hammer_rect())
	return out


func contact_rects() -> Array:
	return [Rect2(global_position + Vector2(-100, -400), Vector2(220, 400))]


func damage_mult(at: Vector2, kind: String) -> float:
	if core_open > 0.0 and _core_rect().grow(10).has_point(at):
		return 2.0
	if st == "hammer" and _hammer_rect().grow(8).has_point(at):
		return 1.0
	if kind == "reflect":
		return 1.0
	return 0.2


func _draw() -> void:
	modulate = Color(1.8, 1.8, 1.8) if flash > 0.0 else Color.WHITE
	var iron := Color("4a4248")
	var plate := Color("6e6266")
	var hot := Color("ff9a40")
	var sink := minf(1.0, die_t / 2.5) * 80.0 if dying else 0.0
	draw_set_transform(Vector2(0, sink))
	# body
	draw_colored_polygon(PackedVector2Array([Vector2(-130, 0), Vector2(-110, -300), Vector2(-60, -400), Vector2(110, -420), Vector2(140, 0)]), iron)
	for i in 6:
		draw_line(Vector2(-120 + i * 6, -60 - i * 50), Vector2(130, -60 - i * 50), plate, 3)
	# chimneys
	for cx in [-40.0, 30.0, 90.0]:
		draw_rect(Rect2(cx, -470, 26, 70), iron.darkened(0.2))
		if int(t * 6.0 + cx) % 3 == 0:
			world.fx.burst(global_position + Vector2(cx + 13, -470), Color(0.3, 0.3, 0.3, 0.5), 1, 40, 1.4, 6, -60)
	# head / eyes
	draw_rect(Rect2(-90, -380, 120, 50), plate)
	var eye := hot if st != "overheat" else Color.WHITE
	draw_rect(Rect2(-80, -362, 36, 10), eye)
	draw_rect(Rect2(-30, -362, 36, 10), eye)
	# furnace core
	var cr := Rect2(-110, -250, 80, 90)
	draw_rect(cr, iron.darkened(0.4))
	if core_open > 0.0:
		draw_rect(cr.grow(-6), Color(1.0, 0.75 + 0.2 * sin(t * 14.0), 0.4))
		draw_circle(cr.get_center(), 22, Color.WHITE)
	else:
		for i in 5:
			draw_line(cr.position + Vector2(8, 12 + i * 16), cr.position + Vector2(72, 12 + i * 16), hot.darkened(0.3) if st != "overheat" else hot, 5)
	# hammer arm
	var sh := Vector2(-90, -300)
	var tx := target_x - global_position.x
	var hy := -260.0
	if st == "hammer":
		var k := clampf(st_t / 0.9, 0.0, 1.0)
		hy = -260.0 + (k * k) * (260.0 - 64.0 - lava_h) if st_t < 2.0 else lerpf(-64.0 - lava_h, -260.0, clampf((st_t - 2.0) / 0.3, 0, 1))
		if st_t < 0.9:
			draw_warning_rect(Rect2(target_x - 46, floor_y - lava_h - 8, 92, 8), k)
	else:
		tx = -170.0
	var head := Vector2(tx, hy)
	draw_line(sh, (sh + head) * 0.5 + Vector2(0, -60), iron, 26)
	draw_line((sh + head) * 0.5 + Vector2(0, -60), head + Vector2(0, -20), iron, 22)
	draw_rect(Rect2(head + Vector2(-46, 0), Vector2(92, 64)), plate)
	draw_rect(Rect2(head + Vector2(-46, 52), Vector2(92, 12)), hot if st == "hammer" else plate.lightened(0.2))
	draw_set_transform(Vector2.ZERO)
	# valves (phase 3)
	if phase >= 3:
		for v in valves:
			var vp := Vector2(v.x, floor_y) - global_position
			draw_rect(Rect2(vp + Vector2(-16, -14), Vector2(32, 14)), Color("6a7a8a") if v.cd <= 0.0 else Color("3a4048"))
			draw_circle(vp + Vector2(0, -20), 8, Color("a0d8ff") if v.cd <= 0.0 else Color("4a5058"))
			if v.cd <= 0.0:
				draw_polyline(PackedVector2Array([vp + Vector2(-6, -44), vp + Vector2(0, -36), vp + Vector2(6, -44)]), Color(0.7, 0.9, 1.0, 0.6 + 0.4 * sin(t * 6.0)), 2)
	# molten flood
	if lava_h > 1.0:
		var lx := arena.position.x - global_position.x
		var wpx := (global_position.x - 120) - arena.position.x
		var top := floor_y - lava_h - global_position.y + 6
		var pts := PackedVector2Array()
		for i in int(wpx / 12) + 1:
			pts.append(Vector2(lx + i * 12, top + sin(i * 0.6 + t * 3.0) * 3.0))
		var body := pts.duplicate()
		body.append(Vector2(lx + wpx, top + lava_h + 10))
		body.append(Vector2(lx, top + lava_h + 10))
		draw_colored_polygon(body, Color("d0400f"))
		draw_polyline(pts, Color("ffd36a"), 3)
