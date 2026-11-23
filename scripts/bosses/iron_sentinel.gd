class_name IronSentinel
extends Boss
## THE IRON SENTINEL — Warden of the First Gate.
## Armoured everywhere but the core. Jump its ground shockwaves; return its core volleys to
## force it to kneel, then strike the exposed core. Phase 2 adds rubble and doubled waves.

var facing := -1
var volley_left := 0
var volley_cd := 0.0
var rocks: Array = [] # {x, t}
var next := 0
var walk_phase := 0.0
const CORE := Vector2(0, -112)


func _configure() -> void:
	boss_id = "sentinel"
	display_name = "The Iron Sentinel"
	subtitle = "Warden of the First Gate"
	max_hp = 90
	phase_at = [0.5]


func _think(delta: float) -> void:
	var dx := player.global_position.x - global_position.x
	match st:
		"intro_done", "walk":
			if st_t > 0.2:
				facing = int(signf(dx)) if absf(dx) > 10 else facing
			var lim_l := arena.position.x + 90
			var lim_r := arena.end.x - 90
			if absf(dx) > 120:
				position.x = clampf(position.x + facing * 45.0 * tempo() * delta, lim_l, lim_r)
				walk_phase += delta * 4.0
			if st_t > 1.5:
				var seq := ["stomp", "volley", "stomp", "volley"] if phase == 1 else ["stomp", "debris", "volley", "stomp", "volley"]
				set_state(seq[next % seq.size()])
				next += 1
				Audio.play("telegraph", -2, 0.0, 0.6)
		"stomp":
			if st_t > 0.9 and st_t - delta * tempo() <= 0.9:
				_slam()
			if phase == 2 and st_t > 1.35 and st_t - delta * tempo() <= 1.35:
				_slam()
			if st_t > (2.0 if phase == 2 else 1.8):
				set_state("walk")
		"volley":
			if st_t > 0.9 and volley_left == 0 and volley_cd == 0.0:
				volley_left = 3 if phase == 1 else 5
				volley_cd = 0.0001
			if volley_left > 0:
				volley_cd -= delta * tempo()
				if volley_cd <= 0.0:
					volley_cd = 0.28
					volley_left -= 1
					var from := global_position + CORE + Vector2(facing * 14, 0)
					shoot(from, aim(from, 230.0, randf_range(-0.12, 0.12)), {"radius": 9.0})
					Audio.play("shoot", -4, 0.05, 0.8)
			elif st_t > 2.2:
				volley_cd = 0.0
				set_state("walk")
		"debris":
			if st_t > 0.3 and rocks.is_empty() and st_t < 0.5:
				for i in 5:
					rocks.append({"x": clampf(player.global_position.x + randf_range(-260, 260), arena.position.x + 40, arena.end.x - 40), "t": 0.9 + i * 0.25})
				Audio.play("boss_roar", -6)
				world.shake(0.3)
			for r in rocks:
				r.t -= delta * tempo()
				if r.t <= 0.0 and not r.has("done"):
					r["done"] = true
					shoot(Vector2(r.x, arena.position.y + 20), Vector2(0, 120), {"parryable": false, "grav": 900.0, "radius": 12.0, "color": Color("a89880"), "pierce_walls": false, "life": 3.0})
			if st_t > 2.6:
				rocks.clear()
				set_state("walk")
		"kneel":
			if st_t > 3.6:
				set_state("walk")
				Audio.play("boss_roar", -4)


func _slam() -> void:
	var fx := global_position.x + facing * 86.0
	wave(fx, 1, {"speed": 290.0 * tempo()})
	wave(fx, -1, {"speed": 290.0 * tempo()})
	world.shake(0.45)
	world.fx.burst(Vector2(fx, floor_y), level.pal.rock, 16, 260, 0.7, 4, 900, PI, -PI / 2)
	Audio.play("slam")
	var r := Rect2(fx - 40, floor_y - 40, 80, 40)
	if player.hurt_rect().intersects(r):
		player.receive_attack(1, Vector2(fx, floor_y), false)


func _on_hit(kind: String, _at: Vector2) -> void:
	if kind == "reflect" and st != "kneel":
		set_state("kneel")
		volley_left = 0
		world.shake(0.5)
		Audio.play("boss_stagger")
		world.echo_say("The core is open — strike it!", 2.0)


func hit_rects() -> Array:
	var g := global_position
	var bob := 30.0 if st == "kneel" else 0.0
	return [Rect2(g + Vector2(-52, -150 + bob), Vector2(104, 92)), Rect2(g + Vector2(-24, -186 + bob), Vector2(48, 36)),
		Rect2(g + Vector2(-42, -60), Vector2(30, 60)), Rect2(g + Vector2(12, -60), Vector2(30, 60))]


func damage_mult(at: Vector2, kind: String) -> float:
	var core := global_position + CORE + Vector2(0, 30.0 if st == "kneel" else 0.0)
	var near_core := at.distance_to(core) < 34.0
	if st == "kneel":
		return 2.2 if near_core else 1.0
	if kind == "reflect":
		return 1.0
	return 0.6 if near_core else 0.35


func _draw() -> void:
	var stone := Color("7c766e")
	var iron := Color("56525a")
	var moss: Color = level.pal.top
	var k := 30.0 if st == "kneel" else 0.0
	k += (1.0 - wake) * 48.0 # dormant: knelt down, moss-grown
	if dying:
		k = minf(60.0, die_t * 40.0)
	var sway := sin(walk_phase) * 4.0
	modulate = Color(2, 2, 2) if flash > 0.0 else Color.WHITE
	draw_set_transform(Vector2.ZERO, 0, Vector2(facing, 1))
	# legs
	for lx in [-34.0, 22.0]:
		var lift := maxf(0.0, sin(walk_phase + (0.0 if lx < 0 else PI))) * 6.0
		draw_rect(Rect2(lx - 6, -64 + k * 0.5 - lift, 24, 64 - k * 0.5), iron)
		draw_rect(Rect2(lx - 10, -12 - lift, 32, 12), stone.darkened(0.2))
		draw_circle(Vector2(lx + 6, -50 + k * 0.5 - lift), 9, stone)
	# torso
	var top := -150.0 + k + sway * 0.3
	draw_colored_polygon(PackedVector2Array([Vector2(-56, top), Vector2(56, top), Vector2(44, top + 94), Vector2(-44, top + 94)]), stone)
	draw_line(Vector2(-56, top), Vector2(56, top), stone.lightened(0.25), 3)
	for i in 3:
		draw_line(Vector2(-44, top + 22 + i * 24), Vector2(44, top + 22 + i * 24), stone.darkened(0.25), 2)
	for i in 6:
		draw_circle(Vector2(-48 + i * 18, top + 2), 5, moss)
	# core
	var core := Vector2(0, -112 + k)
	var open := st == "kneel"
	var charging := st == "volley"
	var cc := Color("ffb070") if not open else Color("ff7060")
	cc = Color("3a3438").lerp(cc, wake)
	draw_circle(core, 20, iron.darkened(0.3))
	if open:
		draw_circle(core, 18 + sin(t * 10.0) * 2.0, Color(cc, 0.5))
		draw_circle(core, 12, cc)
		draw_circle(core, 6, Color.WHITE)
	else:
		draw_circle(core, 11 + (sin(t * 16.0) * 3.0 if charging else 0.0), Color(cc, 0.8 if charging else 0.4))
		for i in 4:
			var a := i * PI / 2 + PI / 4
			draw_line(core + Vector2(cos(a), sin(a)) * 6, core + Vector2(cos(a), sin(a)) * 20, iron, 5)
	# head
	var hy := top - 36
	draw_colored_polygon(PackedVector2Array([Vector2(-24, hy + 36), Vector2(-26, hy + 8), Vector2(0, hy - 6), Vector2(26, hy + 8), Vector2(24, hy + 36)]), iron)
	var eye := Color("ffd070") if not open else Color("6a5a50")
	eye = Color("2e2a2e").lerp(eye, clampf(wake * 1.6 - 0.3, 0.0, 1.0))
	draw_rect(Rect2(-2, hy + 14, 24, 5), eye)
	# back arm
	draw_line(Vector2(-50, top + 14), Vector2(-62, top + 80), iron, 14)
	draw_circle(Vector2(-62, top + 86), 13, stone)
	# striking arm
	var raise := 0.0
	if st == "stomp":
		raise = clampf(st_t / 0.9, 0, 1)
		if st_t > 0.9:
			raise = -0.6 if st_t < 1.25 or phase == 1 else (clampf(1.0 - (st_t - 1.25) / 0.1, -0.6, 1))
	var sh := Vector2(52, top + 14)
	var ang := lerpf(1.2, -1.4, raise)
	var elbow := sh + Vector2(cos(ang), sin(ang)) * 46
	var fist := elbow + Vector2(cos(ang + 0.5), sin(ang + 0.5)) * 46
	if raise < 0.0:
		fist = Vector2(86, -18)
		elbow = (sh + fist) * 0.5 + Vector2(10, -10)
	draw_line(sh, elbow, iron, 16)
	draw_line(elbow, fist, iron, 14)
	draw_circle(fist, 18, stone if st != "stomp" or st_t > 0.9 else Color("ffcf8a"))
	draw_set_transform(Vector2.ZERO)
	for r in rocks:
		if not r.has("done"):
			draw_warning_rect(Rect2(r.x - 18, floor_y - 6, 36, 6), 1.0 - r.t / 1.9)
