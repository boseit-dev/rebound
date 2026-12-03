class_name FracturedHeart
extends Boss
## THE FRACTURED HEART — what remains of the Heart of Gravity, still trying to hold everything up.
## Phase 1: break the four orbiting shards to drop its shield. Phase 2: gravity turns over and
## over; return its crystal rings. Phase 3: the shell cracks open and the arena starts to fall.

var shards: Array = [] # {a, hp, regrow}
var shield := true
var shield_t := 0.0
var beam := {} # {horizontal, pos, t}
var rain: Array = []
var next := 0
var home := Vector2.ZERO
var drift := 0.0
const SHARD_HP := 8


func _configure() -> void:
	boss_id = "heart"
	display_name = "The Fractured Heart"
	subtitle = "That Which Held the Sky"
	max_hp = 180
	phase_at = [0.66, 0.33]


func start() -> void:
	super.start()
	home = Vector2(arena.get_center().x, arena.position.y + arena.size.y * 0.38)
	position = home
	_make_shards()
	set_state("idle")


func _make_shards() -> void:
	shards.clear()
	for i in 4:
		shards.append({"a": i * TAU / 4.0, "hp": int(round(SHARD_HP * Game.diff("hp")))})
	shield = phase < 3


func shard_pos(s: Dictionary) -> Vector2:
	return global_position + Vector2(cos(s.a + t * 0.9), sin(s.a + t * 0.9) * 0.7) * 120.0


func _think(delta: float) -> void:
	drift += delta
	position = home + Vector2(sin(drift * 0.7) * 120.0, sin(drift * 1.3) * 26.0)
	if not shield and phase < 3:
		shield_t -= delta
		if shield_t <= 0.0:
			_make_shards()
			Audio.play("shield_up", -4)
	if not beam.is_empty():
		beam.t -= delta * tempo()
		if beam.t <= 0.0 and beam.t > -0.55:
			var r := _beam_rect()
			if player.hurt_rect().intersects(r):
				player.receive_attack(1, player.global_position - Vector2(0, 10), false)
			if not beam.has("snd"):
				beam["snd"] = true
				Audio.play("beam", -2)
				world.shake(0.25)
		elif beam.t <= -0.55:
			beam = {}
	for r in rain:
		r.t -= delta * tempo()
		if r.t <= 0.0 and not r.has("done"):
			r["done"] = true
			var fromy := arena.position.y + 10 if not world.gravity_flip else arena.end.y - 10
			shoot(Vector2(r.x, fromy), Vector2(0, 200 if not world.gravity_flip else -200), {"parryable": false, "grav": (900.0 if not world.gravity_flip else -900.0), "radius": 9.0, "color": Color("d8b0ff")})
	rain = rain.filter(func(r): return r.t > -1.0)
	match st:
		"intro_done", "idle":
			if st_t > (1.1 if phase == 1 else 0.8):
				var seq: Array
				match phase:
					1: seq = ["beam_h", "bolts", "beam_h", "bolts"]
					2: seq = ["flip", "ring", "beam_v", "bolts", "ring"]
					_: seq = ["rain", "ring", "beam_h", "flip", "beam_v", "ring"]
				set_state(seq[next % seq.size()])
				next += 1
		"beam_h", "beam_v":
			if st_t < 0.05 and beam.is_empty():
				beam = {"h": st == "beam_h", "pos": player.global_position.y if st == "beam_h" else player.global_position.x, "t": 1.05}
				Audio.play("charge_enemy", -2, 0.0, 0.6)
			if st_t > 2.0:
				set_state("idle")
		"bolts":
			if st_t >= 0.7 and st_t - delta * tempo() < 0.7:
				for s in shards:
					if s.hp > 0:
						var from := shard_pos(s)
						shoot(from, aim(from, 210.0), {"radius": 8.0})
				if shards.all(func(s): return s.hp <= 0):
					shoot(global_position, aim(global_position, 230.0), {"radius": 10.0})
				Audio.play("shoot", -4)
			if st_t > 1.6:
				set_state("idle")
		"ring":
			if st_t >= 0.8 and st_t - delta * tempo() < 0.8:
				var n := 8 if phase == 2 else 10
				for i in n:
					var a := TAU * i / n + t
					shoot(global_position, Vector2(cos(a), sin(a)) * 170.0, {"radius": 8.0, "life": 4.0})
				Audio.play("shoot", -2, 0.0, 0.7)
			if st_t > 1.8:
				set_state("idle")
		"flip":
			if st_t < 0.05:
				Audio.play("gravity_warn")
				world.echo_say("Gravity's turning — brace!", 1.2)
			if st_t >= 1.2 and st_t - delta * tempo() < 1.2:
				world.set_gravity_flip(not world.gravity_flip)
			if st_t > 1.8:
				set_state("idle")
		"rain":
			if st_t < 0.05 and rain.is_empty():
				for i in 6:
					rain.append({"x": clampf(player.global_position.x + randf_range(-300, 300), arena.position.x + 30, arena.end.x - 30), "t": 0.9 + i * 0.18})
			if st_t > 2.4:
				set_state("idle")


func _beam_rect() -> Rect2:
	if beam.is_empty():
		return Rect2()
	if beam.h:
		return Rect2(arena.position.x, beam.pos - 16, arena.size.x, 32)
	return Rect2(beam.pos - 16, arena.position.y, 32, arena.size.y)


func _on_phase(p: int) -> void:
	super._on_phase(p)
	if p == 3:
		shards.clear()
		shield = false
		world.echo_say("Its shell is breaking. This is it, Kael!", 2.4)
		world.on_heart_phase3()
	elif p == 2:
		_make_shards()


func take_hit(dmg: int, dir: Vector2, kind: String, at: Vector2) -> bool:
	if not active or dying:
		return false
	for s in shards:
		if s.hp > 0 and shard_pos(s).distance_to(at) < 30.0:
			s.hp -= dmg
			flash = 0.05
			world.fxa.burst(shard_pos(s), Color("e0c8ff"), 8, 200, 0.3, 2.5, 0)
			Audio.play("crystal", -2)
			if s.hp <= 0:
				world.fx.burst(shard_pos(s), Color("c8a8ff"), 16, 260, 0.6, 3, 300)
				Audio.play("shield_break")
				if shards.all(func(x): return x.hp <= 0):
					shield = false
					shield_t = 5.5
					world.echo_say("The shield's down!", 1.4)
			return true
	return super.take_hit(dmg, dir, kind, at)


func damage_mult(_at: Vector2, kind: String) -> float:
	if shield and kind != "dev":
		return 0.5 if kind == "reflect" else 0.0
	return 1.0 if phase < 3 else 0.9


func hit_rects() -> Array:
	var out := []
	for s in shards:
		if s.hp > 0:
			var p := shard_pos(s)
			out.append(Rect2(p - Vector2(14, 14), Vector2(28, 28)))
	out.append(Rect2(global_position - Vector2(46, 52), Vector2(92, 104)))
	return out


func contact_rects() -> Array:
	return [Rect2(global_position - Vector2(36, 42), Vector2(72, 84))]


func _draw() -> void:
	var crack := 1.0 - float(hp) / max_hp
	modulate = Color(1.8, 1.8, 1.8) if flash > 0.0 else Color(1, 1, 1, 1.0 - (die_t / 2.8 if dying else 0.0))
	var beat := 1.0 + 0.06 * sin(t * (3.0 + phase * 1.5))
	var core := Color("ff7af0")
	var shell := Color("6a5aa8")
	# halo
	_glow(Vector2.ZERO, 60 * beat, core, 0.9)
	# faceted crystal heart: triangles fanned from the core, each shaded by how it faces the light
	var pts := PackedVector2Array()
	for i in 28:
		var a := TAU * i / 28.0
		var hx := 16.0 * pow(sin(a), 3)
		var hy := -(13.0 * cos(a) - 5.0 * cos(2 * a) - 2.0 * cos(3 * a) - cos(4 * a))
		pts.append(Vector2(hx, hy + 2.0) * 2.9 * beat)
	var base_c := shell if shield else shell.lerp(core, 0.3)
	for i in pts.size():
		var p0 := pts[i]
		var p1 := pts[(i + 1) % pts.size()]
		var n := ((p0 + p1) * 0.5).normalized()
		var lit := 0.5 + 0.5 * n.dot(Vector2(0.6, -0.8))
		var fc := base_c.darkened(0.35).lerp(base_c.lightened(0.35), lit)
		draw_colored_polygon(PackedVector2Array([Vector2(0, 4), p0, p1]), fc)
	draw_polyline(pts + PackedVector2Array([pts[0]]), INK, 4.0, true)
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color("d8ccff"), 1.5, true)
	# glowing core seen through the crystal
	_glow(Vector2(0, 4), 26 * beat, core, 1.0)
	draw_circle(Vector2(0, 4), 16 * beat, core)
	draw_circle(Vector2(0, 4), 7, Color.WHITE)
	# fractures spread with damage and leak light
	for i in int(crack * 9):
		var a := i * 2.3 + 0.4
		var c0 := Vector2(cos(a), sin(a)) * 12 + Vector2(0, 4)
		var c1 := c0 + Vector2(cos(a + 0.35), sin(a + 0.35)) * 20
		var c2 := c1 + Vector2(cos(a - 0.2), sin(a - 0.2)) * 16
		draw_polyline(PackedVector2Array([c0, c1, c2]), Color(core, 0.5), 5.0)
		draw_polyline(PackedVector2Array([c0, c1, c2]), Color(1, 0.92, 1), 1.6)
	if shield: # hexagonal ward that shimmers
		var hx := PackedVector2Array()
		for i in 7:
			var a := TAU * i / 6.0 + t * 0.4
			hx.append(Vector2(cos(a), sin(a)) * 66.0)
		draw_polyline(hx, Color(0.8, 0.7, 1.0, 0.45 + 0.2 * sin(t * 4.0)), 3.0, true)
		for i in 6:
			draw_line(Vector2.ZERO.lerp(hx[i], 0.82), hx[i], Color(0.85, 0.75, 1.0, 0.25), 2.0)
	for sh in shards:
		if sh.hp <= 0:
			continue
		var p := shard_pos(sh) - global_position
		draw_line(Vector2.ZERO, p, Color(1, 0.7, 1, 0.25), 2)
		_glow(p, 14, core, 0.7)
		var sp := PackedVector2Array([p + Vector2(0, -18), p + Vector2(10, -2), p + Vector2(0, 18), p + Vector2(-10, -2)])
		draw_colored_polygon(sp, Color("8a74e8"))
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -18), p + Vector2(10, -2), p + Vector2(0, 18)]), Color("c8b8ff"))
		draw_polyline(sp + PackedVector2Array([sp[0]]), INK, 2.5, true)
		draw_circle(p + Vector2(0, -2), 3.5, Color.WHITE)
	if not beam.is_empty():
		var r := _beam_rect()
		if beam.t > 0.0:
			draw_warning_rect(r, 1.0 - beam.t / 1.05)
		else:
			var lr := Rect2(r.position - global_position, r.size)
			draw_rect(lr, Color(1.0, 0.6, 1.0, 0.55))
			draw_rect(lr.grow(-10), Color(1, 1, 1, 0.8))
	for r in rain:
		if not r.has("done"):
			var y := floor_y - 6 if not world.gravity_flip else arena.position.y
			draw_warning_rect(Rect2(r.x - 14, y, 28, 6), 1.0 - clampf(r.t, 0, 1))
