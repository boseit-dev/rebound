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
	shadow_w = 0.0 # draws its own contact shadow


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


const INK := Color("17131c")


func _slab(pts: PackedVector2Array, col: Color) -> void:
	# carved plate: lit at the top, shadowed at the bottom, inked outline
	var y0 := INF
	var y1 := -INF
	for q in pts:
		y0 = minf(y0, q.y)
		y1 = maxf(y1, q.y)
	var cols := PackedColorArray()
	for q in pts:
		cols.append(col.lightened(0.16).lerp(col.darkened(0.35), (q.y - y0) / maxf(1.0, y1 - y0)))
	draw_polygon(pts, cols)
	draw_polyline(pts + PackedVector2Array([pts[0]]), INK, 3.0, true)


func _limb(a: Vector2, b: Vector2, w: float, col: Color) -> void:
	draw_line(a, b, INK, w + 5.0)
	draw_line(a, b, col, w)
	draw_line(a + Vector2(0, -w * 0.25), b + Vector2(0, -w * 0.25), col.lightened(0.18), w * 0.3)


func _ball(c: Vector2, r: float, col: Color) -> void:
	draw_circle(c, r + 2.5, INK)
	draw_circle(c, r, col.darkened(0.2))
	draw_circle(c + Vector2(r * 0.2, -r * 0.25), r * 0.7, col)
	draw_circle(c + Vector2(r * 0.35, -r * 0.4), r * 0.25, col.lightened(0.3))


func _glow(c: Vector2, r: float, col: Color, k: float) -> void:
	for i in 4:
		draw_circle(c, r * (1.0 + i * 0.6), Color(col, 0.16 * k / (i + 1)))


func _draw() -> void:
	var stone := Color("8a8278")
	var iron := Color("4e4a56")
	var moss: Color = level.pal.top
	var k := 30.0 if st == "kneel" else 0.0
	k += (1.0 - wake) * 48.0 # dormant: knelt down, moss-grown
	if dying:
		k = minf(60.0, die_t * 40.0)
	var sway := sin(walk_phase) * 4.0
	modulate = Color(2, 2, 2) if flash > 0.0 else Color.WHITE
	# contact shadow
	var sh_pts := PackedVector2Array()
	for i in 20:
		var ang := TAU * i / 20.0
		sh_pts.append(Vector2(cos(ang) * 96.0, sin(ang) * 9.0))
	draw_colored_polygon(sh_pts, Color(0, 0, 0, 0.32))
	draw_set_transform(Vector2.ZERO, 0, Vector2(facing, 1))
	# legs: iron pillars on stone feet
	for lx in [-34.0, 22.0]:
		var lift := maxf(0.0, sin(walk_phase + (0.0 if lx < 0 else PI))) * 6.0
		_limb(Vector2(lx + 6, -62 + k * 0.5 - lift), Vector2(lx + 6, -10 - lift), 22.0, iron)
		_slab(PackedVector2Array([Vector2(lx - 12, -16 - lift), Vector2(lx + 22, -16 - lift), Vector2(lx + 26, -lift), Vector2(lx - 14, -lift)]), stone.darkened(0.15))
		_ball(Vector2(lx + 6, -50 + k * 0.5 - lift), 10, stone)
	# torso
	var top := -150.0 + k + sway * 0.3
	var torso := PackedVector2Array([Vector2(-58, top), Vector2(58, top), Vector2(46, top + 96), Vector2(-46, top + 96)])
	_slab(torso, stone)
	for i in 3: # carved bands
		var yb := top + 24 + i * 24
		draw_line(Vector2(-50 + i * 2, yb), Vector2(50 - i * 2, yb), stone.darkened(0.45), 2.5)
		draw_line(Vector2(-50 + i * 2, yb + 2), Vector2(50 - i * 2, yb + 2), stone.lightened(0.12), 1.0)
	for i in 7: # rivets along the collar
		var rv := Vector2(-48 + i * 16, top + 8)
		draw_circle(rv, 3.2, INK)
		draw_circle(rv + Vector2(-0.6, -0.6), 2.2, stone.lightened(0.25))
	draw_polyline(PackedVector2Array([Vector2(-30, top + 30), Vector2(-24, top + 44), Vector2(-32, top + 58), Vector2(-26, top + 70)]), INK, 1.6) # old crack
	if phase >= 2 and not dying: # phase 2: the core's heat leaks through new cracks
		var heat := Color(1.0, 0.55, 0.25, 0.6 + 0.4 * sin(t * 9.0))
		for cr in [[Vector2(18, top + 6), Vector2(26, top + 30), Vector2(16, top + 48), Vector2(30, top + 76)], [Vector2(-8, top + 60), Vector2(-20, top + 80), Vector2(-12, top + 94)]]:
			var pl := PackedVector2Array(cr)
			draw_polyline(pl, Color(heat, heat.a * 0.35), 7.0)
			draw_polyline(pl, INK, 3.0)
			draw_polyline(pl, heat, 1.6)
	for i in 6: # moss on the shoulders, more while dormant
		var mx := -50.0 + i * 20.0
		draw_circle(Vector2(mx, top + 1), 6.0 + (1.0 - wake) * 3.0, moss.darkened(0.25))
		draw_circle(Vector2(mx - 1, top - 1), 4.5 + (1.0 - wake) * 2.0, moss)
		if i % 2 == 0:
			draw_line(Vector2(mx, top + 4), Vector2(mx + 1, top + 14 + (i % 3) * 5), moss.darkened(0.2), 2.0)
	# core
	var core := Vector2(0, -112 + k)
	var open := st == "kneel"
	var charging := st == "volley"
	var cc := Color("ffb070") if not open else Color("ff7060")
	cc = Color("3a3438").lerp(cc, wake)
	draw_circle(core, 24, INK)
	draw_circle(core, 21, iron.darkened(0.35))
	for i in 6:
		var ba := i * TAU / 6.0
		draw_circle(core + Vector2(cos(ba), sin(ba)) * 19.0, 2.4, iron.lightened(0.3))
	if open:
		_glow(core, 22, cc, 1.0 + sin(t * 10.0) * 0.3)
		draw_circle(core, 15, cc)
		draw_circle(core, 7, Color.WHITE)
	else:
		_glow(core, 14, cc, wake * (1.6 if charging else 0.7))
		draw_circle(core, 11 + (sin(t * 16.0) * 3.0 if charging else 0.0), Color(cc, 0.85 if charging else 0.5))
		for i in 4:
			var a2 := i * PI / 2 + PI / 4
			draw_line(core + Vector2(cos(a2), sin(a2)) * 6, core + Vector2(cos(a2), sin(a2)) * 21, INK, 7)
			draw_line(core + Vector2(cos(a2), sin(a2)) * 6, core + Vector2(cos(a2), sin(a2)) * 20, iron, 4)
	# head: crested helm with a glowing visor slit
	var hy := top - 36
	_slab(PackedVector2Array([Vector2(-25, hy + 36), Vector2(-28, hy + 8), Vector2(-6, hy - 8), Vector2(0, hy - 18), Vector2(6, hy - 8), Vector2(28, hy + 8), Vector2(25, hy + 36)]), iron)
	var eye := (Color("ffd070") if phase < 2 else Color("ff7a4a")) if not open else Color("6a5a50")
	eye = Color("2e2a2e").lerp(eye, clampf(wake * 1.6 - 0.3, 0.0, 1.0))
	draw_rect(Rect2(-4, hy + 13, 28, 7), INK)
	draw_rect(Rect2(-2, hy + 14, 24, 5), eye)
	if not open:
		_glow(Vector2(12, hy + 16), 8, eye, wake)
	# back arm
	_limb(Vector2(-50, top + 14), Vector2(-62, top + 80), 14.0, iron)
	_ball(Vector2(-62, top + 86), 13, stone)
	_ball(Vector2(-50, top + 12), 14, stone.darkened(0.1)) # pauldron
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
	_limb(sh, elbow, 16.0, iron)
	_limb(elbow, fist, 14.0, iron)
	var hot := st == "stomp" and st_t <= 0.9
	if hot:
		_glow(fist, 18, Color("ffcf8a"), clampf(st_t / 0.9, 0, 1) * 2.0)
	_ball(fist, 18, Color("ffcf8a") if hot else stone)
	_ball(sh, 15, stone.darkened(0.1)) # pauldron
	# vents breathe steam while it fights
	if active and not dying:
		for i in 3:
			var ph := fmod(t * 0.9 + i * 0.33, 1.0)
			draw_circle(Vector2(-40 - ph * 14, top - 6 - ph * 46), 5 + ph * 9, Color(0.85, 0.85, 0.9, 0.22 * (1.0 - ph)))
	draw_set_transform(Vector2.ZERO)
	for r in rocks:
		if not r.has("done"):
			draw_warning_rect(Rect2(r.x - 18, floor_y - 6, 36, 6), 1.0 - r.t / 1.9)
