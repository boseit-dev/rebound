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
	# legs
	for lx in [-40.0, -26.0, 30.0, 44.0]:
		var s := stride if int(lx) % 2 == 0 else -stride
		draw_line(Vector2(lx, by + 20), Vector2(lx + s * 0.5, -2), body.darkened(0.3), 6)
		draw_line(Vector2(lx + s * 0.5, -2), Vector2(lx + s * 0.5 + 4, 0), glow, 4)
	# body
	var pts := PackedVector2Array()
	for i in 16:
		var a := PI * i / 15.0
		pts.append(Vector2(cos(a) * -56.0, by + 6 - sin(a) * 26.0))
	pts.append(Vector2(56, by + 20))
	pts.append(Vector2(-56, by + 20))
	draw_colored_polygon(pts, body)
	draw_arc(Vector2(0, by + 6), 50, PI + 0.4, TAU - 0.4, 14, Color(glow, 0.5), 2)
	# neck and head
	var hp0 := Vector2(46, by - 12)
	var head := Vector2(66, by - 50 + (34 if lowered else 0) + (16 if kneel else 0))
	draw_line(hp0, head, body, 18)
	draw_colored_polygon(PackedVector2Array([head + Vector2(-10, -10), head + Vector2(22, 0), head + Vector2(18, 8), head + Vector2(-8, 10)]), body.lightened(0.1))
	draw_circle(head + Vector2(8, -2), 3, glow)
	# antlers: luminous branches
	for side in [-1.0, 1.0]:
		var base := head + Vector2(-2, -8)
		var tip := base + Vector2(-20 + side * 10, -54 - (0.0 if not lowered else -30.0))
		var col := Color(glow, 0.9 if lowered else 0.7)
		draw_line(base, tip, col, 3)
		for k in 3:
			var p := base.lerp(tip, 0.3 + k * 0.25)
			draw_line(p, p + Vector2(side * 14 - 6, -12), col, 2)
		draw_circle(tip, 3 + (sin(t * 8.0) * 1.5 if lowered else 0.0), Color.WHITE)
	# corruption wisps shrink with purity
	for i in int((1.0 - pu) * 8):
		var a := t * 1.5 + i
		draw_circle(Vector2(cos(a) * 46.0, by + sin(a * 1.3) * 18.0), 4, Color(0.5, 0.2, 0.8, 0.5))
	draw_set_transform(Vector2.ZERO)
	for s in spots:
		if not s.has("done"):
			draw_warning_rect(Rect2(s.x - 20, floor_y - 6, 40, 6), 1.0 - clampf(s.t, 0, 1))
