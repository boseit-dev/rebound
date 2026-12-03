class_name HollowStag
extends Boss
## THE HOLLOW STAG — the forest's oldest guardian, wrapped in the fragment's corruption.
## As it weakens the violet corruption burns away and its true white light returns.
## Charges (dodge over it), leaping root bursts, and drifting petal-lights to return.

var facing := -1
var vel := Vector2.ZERO
var on_ground := true
var charge_dir := 0
var spots: Array = [] # root eruption telegraphs {x, t}
var petals := 0
var petal_cd := 0.0
var next := 0
var stun := 0.0


func _configure() -> void:
	boss_id = "stag"
	display_name = "The Hollow Stag"
	subtitle = "Keeper of the Lost Wilds"
	max_hp = 130
	phase_at = [0.5]


func purity() -> float:
	return 1.0 - float(hp) / max_hp


func _think(delta: float) -> void:
	var dx := player.global_position.x - global_position.x
	stun = maxf(0.0, stun - delta)
	if not on_ground:
		vel.y += 1400.0 * delta
	position += vel * delta
	if position.y >= floor_y:
		position.y = floor_y
		if not on_ground:
			on_ground = true
			vel = Vector2.ZERO
			_landed()
	position.x = clampf(position.x, arena.position.x + 60, arena.end.x - 60)
	for s in spots:
		s.t -= delta * tempo()
		if s.t <= 0.0 and not s.has("done"):
			s["done"] = true
			world.fxa.burst(Vector2(s.x, floor_y), Color(0.85, 0.7, 1.0).lerp(Color.WHITE, purity()), 14, 300, 0.5, 3, 300, 0.6, -PI / 2)
			Audio.play("root", -4)
			if absf(player.global_position.x - s.x) < 26 and player.global_position.y > floor_y - 80:
				player.receive_attack(1, Vector2(s.x, floor_y), false)
	spots = spots.filter(func(s): return s.t > -0.4)
	match st:
		"intro_done", "idle":
			vel.x = 0.0
			if st_t > 0.2:
				facing = int(signf(dx)) if absf(dx) > 8 else facing
			if st_t > (1.0 if phase == 1 else 0.7) and stun <= 0.0:
				var seq := ["charge", "petals", "leap", "charge"] if phase == 1 else ["charge", "roots", "petals", "leap", "roots", "charge"]
				set_state(seq[next % seq.size()])
				next += 1
				Audio.play("telegraph", -4, 0.0, 1.3)
		"charge":
			if st_t < 0.75:
				facing = int(signf(dx)) if absf(dx) > 8 else facing
				charge_dir = facing
			elif st_t < 2.4:
				vel.x = charge_dir * 470.0 * tempo()
				if (charge_dir > 0 and position.x >= arena.end.x - 64) or (charge_dir < 0 and position.x <= arena.position.x + 64):
					vel.x = 0.0
					world.shake(0.3)
					Audio.play("heavy_hit", -4)
					set_state("recover")
			else:
				set_state("recover")
		"leap":
			if st_t >= 0.5 and on_ground and st_t - delta * tempo() < 0.5:
				on_ground = false
				vel = Vector2(clampf(dx * 1.1, -420, 420), -720)
				Audio.play("jump", -2, 0.05, 0.5)
			if st_t > 2.4:
				set_state("idle")
		"petals":
			if st_t > 0.6:
				petal_cd -= delta * tempo()
				if petals < (4 if phase == 1 else 7) and petal_cd <= 0.0:
					petal_cd = 0.32
					petals += 1
					var from := global_position + Vector2(facing * 30, -110) + Vector2(randf_range(-30, 30), randf_range(-20, 10))
					shoot(from, Vector2(randf_range(-60, 60), -90), {"homing": 1.4, "radius": 8.0, "life": 5.0, "color": Color("f4c8ff")})
					Audio.play("chime", -6, 0.2)
			if st_t > 3.4:
				petals = 0
				set_state("idle")
		"roots":
			if st_t < 0.1 and spots.is_empty():
				for i in 4:
					spots.append({"x": clampf(player.global_position.x + (i - 1.5) * 70.0, arena.position.x + 20, arena.end.x - 20), "t": 0.9 + i * 0.12})
			if st_t > 1.8:
				set_state("idle")
		"recover":
			vel.x = 0.0
			if st_t > 1.1:
				set_state("idle")


func _landed() -> void:
	world.shake(0.35)
	Audio.play("slam", -4)
	for d in [-1, 1]:
		wave(global_position.x + d * 30, d, {"speed": 300.0, "color": Color(0.8, 0.7, 1.0).lerp(Color.WHITE, purity())})


func _on_hit(kind: String, _at: Vector2) -> void:
	if kind == "reflect":
		stun = 2.6
		vel.x = 0.0
		set_state("recover")
		st_t = -1.5
		Audio.play("boss_stagger")


func _on_phase(p: int) -> void:
	super._on_phase(p)
	world.echo_say("It's remembering itself... keep going, gently.", 2.4)


func hit_rects() -> Array:
	var g := global_position
	return [Rect2(g + Vector2(-56, -86), Vector2(112, 56)), Rect2(g + Vector2(facing * 50 - 22, -130), Vector2(44, 50))]


func contact_rects() -> Array:
	if st == "recover" or stun > 0.0:
		return []
	return [Rect2(global_position + Vector2(-56, -86), Vector2(112, 86))]


func damage_mult(_at: Vector2, kind: String) -> float:
	if stun > 0.0 or st == "recover":
		return 1.6
	return 1.0 if kind != "reflect" else 1.2


func _draw() -> void:
	var pu := purity()
	if dying:
		pu = 1.0
	var body := Color("3a2a52").lerp(Color("e8e4f4"), pu)
	var glow := Color("b070ff").lerp(Color("ffffff"), pu)
	modulate = Color(1.8, 1.8, 1.8) if flash > 0.0 else Color(1, 1, 1, 1.0 - (die_t / 3.0 if dying else 0.0))
	draw_set_transform(Vector2.ZERO, 0, Vector2(facing, 1))
	var lowered := st == "charge" and st_t < 0.75
	var kneel := (st == "recover" or stun > 0.0 or dying)
	var stride := sin(t * (16.0 if st == "charge" and st_t > 0.75 else 3.0)) * (10.0 if st == "charge" else 2.0)
	var by := -70.0 + (14.0 if kneel else 0.0)
	# legs: jointed, back-bent hocks, glowing hooves (far pair darker, drawn first)
	for li in 4:
		var lx: float = [-26.0, 44.0, -40.0, 30.0][li]
		var far := li < 2
		var sw := stride if li % 2 == 0 else -stride
		var hip := Vector2(lx, by + 14)
		var knee := Vector2(lx + (8.0 if lx < 0 else -4.0) + sw * 0.3, by + 42 + (6.0 if kneel else 0.0))
		var hoof := Vector2(lx + sw * 0.5, -3)
		var lc := body.darkened(0.45 if far else 0.15)
		_limb(hip, knee, 9, lc)
		_limb(knee, hoof, 6, lc)
		draw_circle(hoof, 5, glow if not far else Color(glow, 0.5))
	# body: barrel with a lit back and a dark belly
	var pts := PackedVector2Array()
	for i in 18:
		var ang := PI * i / 17.0
		pts.append(Vector2(cos(ang) * -58.0, by + 6 - sin(ang) * 28.0))
	for i in 10:
		var ang := PI * i / 9.0
		pts.append(Vector2(cos(ang) * 58.0, by + 16 + sin(ang) * 10.0))
	_slab(pts, body)
	# corruption: glowing cracks across the flank that fade as it is purified
	var cr := Color(glow, 1.0 - pu * 0.7)
	draw_polyline(PackedVector2Array([Vector2(-34, by - 8), Vector2(-18, by + 2), Vector2(-24, by + 12), Vector2(-6, by + 18)]), cr, 2.5)
	draw_polyline(PackedVector2Array([Vector2(12, by - 14), Vector2(22, by - 2), Vector2(16, by + 10)]), cr, 2.5)
	_glow(Vector2(-10, by + 4), 22, glow, 0.6 * (1.0 - pu) + 0.2)
	# neck, ruff and head
	var hp0 := Vector2(46, by - 10)
	var head := Vector2(68, by - 50 + (34 if lowered else 0) + (16 if kneel else 0))
	_limb(hp0, head + Vector2(-6, 6), 20, body)
	_slab(PackedVector2Array([hp0 + Vector2(-14, -8), hp0 + Vector2(6, -16), hp0 + Vector2(10, 14), hp0 + Vector2(-10, 18)]), body.lightened(0.08))
	_slab(PackedVector2Array([head + Vector2(-12, -10), head + Vector2(6, -13), head + Vector2(26, -2), head + Vector2(24, 7), head + Vector2(-6, 11)]), body.lightened(0.12))
	draw_colored_polygon(PackedVector2Array([head + Vector2(-8, -12), head + Vector2(-16, -22), head + Vector2(-2, -13)]), body.darkened(0.1)) # ear
	_glow(head + Vector2(8, -3), 8, glow, 1.0)
	draw_circle(head + Vector2(8, -3), 3, Color.WHITE)
	# antlers: luminous branching crown that flares when it lowers to charge
	var ak := 1.0 if lowered else 0.7
	for side in [-1.0, 1.0]:
		var base := head + Vector2(-2, -10)
		var tip := base + Vector2(-22 + side * 12, -58 - (0.0 if not lowered else -28.0))
		var mid := base.lerp(tip, 0.5) + Vector2(side * 6, 0)
		var col := Color(glow, ak)
		draw_polyline(PackedVector2Array([base, mid, tip]), INK, 6.0)
		draw_polyline(PackedVector2Array([base, mid, tip]), col, 3.0)
		for k in 3:
			var p := base.lerp(tip, 0.3 + k * 0.25)
			var q := p + Vector2(side * 16 - 6, -14 + k * 2)
			draw_line(p, q, INK, 5.0)
			draw_line(p, q, col, 2.2)
			draw_circle(q, 2.2, Color.WHITE)
		_glow(tip, 10, glow, ak)
		draw_circle(tip, 3 + (sin(t * 8.0) * 1.5 if lowered else 0.0), Color.WHITE)
	# corruption wisps shrink with purity
	for i in int((1.0 - pu) * 8):
		var ang := t * 1.5 + i
		var wp := Vector2(cos(ang) * 50.0, by + sin(ang * 1.3) * 20.0)
		_glow(wp, 6, Color(0.55, 0.2, 0.85), 0.8)
		draw_circle(wp, 3, Color(0.75, 0.45, 1.0, 0.7))
	draw_set_transform(Vector2.ZERO)
	for s in spots:
		if not s.has("done"):
			draw_warning_rect(Rect2(s.x - 20, floor_y - 6, 40, 6), 1.0 - clampf(s.t, 0, 1))
