class_name PlayerArt
extends Node2D
## Procedural drawing of Kael. Drawn with feet at the origin; the node is scaled for facing,
## squash-and-stretch and inverted gravity, so every pose works upside down too.

var player: Player
var blink := 0.0

const SKIN := Color("f1c9a2")
const TUNIC := Color("2e4466")
const TUNIC_DARK := Color("1d2c47")
const CLOAK := Color("43577e")
const HOOD := Color("33476b")
const BOOT := Color("3a2a26")
const BELT := Color("b8864a")


func _process(delta: float) -> void:
	var p := player
	blink -= delta
	if blink < -3.2:
		blink = 0.12
	position = Vector2(0, Player.HALF.y * p.gdir)
	scale = Vector2(p.facing * p.squash.x, p.squash.y * p.gdir)
	var a := 1.0
	if p.iframes > 0.0 and p.state != Player.S.LOCKED:
		a = 0.35 if int(p.iframes * 16) % 2 == 0 else 1.0
	modulate = Color(1, 1, 1, a)
	if p.state == Player.S.HURT:
		modulate = Color(1.6, 0.7, 0.7, a)
	elif p.parry_flash > 0.0:
		modulate = Color(1.5, 1.4, 1.8, a)
	queue_redraw()


func _draw() -> void:
	var p := player
	var on_floor := p.is_on_floor()
	var vy := p.velocity.y * p.gdir
	var speed := absf(p.velocity.x)
	var ph := p.run_phase
	var breathe := sin(p.t * 2.6) * 0.8
	var lean := 0.0
	var hip := Vector2(0, -12)
	var foot_f := Vector2(3, 0)
	var foot_b := Vector2(-3, 0)
	var arm_angle := 0.6 # radians from straight down, positive = forward
	var crouch := 0.0
	match p.state:
		Player.S.DASH:
			lean = 0.45
			foot_f = Vector2(-4, -3)
			foot_b = Vector2(-10, -6)
			arm_angle = -0.9
			crouch = 3
		Player.S.SLAM:
			foot_f = Vector2(2, -6)
			foot_b = Vector2(-3, -5)
			arm_angle = 2.6
			crouch = 2
		Player.S.HURT:
			lean = -0.35
			arm_angle = -0.5
		_:
			if on_floor:
				if speed > 30.0:
					var s := sin(ph)
					foot_f = Vector2(s * 8.0, -maxf(0.0, cos(ph)) * 5.0)
					foot_b = Vector2(-s * 8.0, -maxf(0.0, -cos(ph)) * 5.0)
					lean = clampf(speed / 230.0, 0, 1) * 0.18
					hip.y += absf(sin(ph)) * -1.5
					arm_angle = 0.4 - sin(ph) * 0.7
				else:
					hip.y += breathe * 0.4
					arm_angle = 0.35 + breathe * 0.04
			elif p.sliding:
				foot_f = Vector2(5, -8)
				foot_b = Vector2(2, -2)
				lean = -0.15
				arm_angle = -1.9
			elif vy < 0.0:
				foot_f = Vector2(4, -6)
				foot_b = Vector2(-4, -2)
				arm_angle = -0.5
			else:
				foot_f = Vector2(5, -1)
				foot_b = Vector2(-5, -4)
				arm_angle = -1.2
	if p.atk_t >= 0.0:
		var k := p.atk_kind
		var prog := clampf(p.atk_t / float(Player.ATK[k].len), 0, 1)
		match k:
			"up":
				arm_angle = lerpf(1.2, -2.8, minf(1.0, prog * 3.0))
			"down":
				arm_angle = lerpf(-1.5, 0.3, minf(1.0, prog * 3.0))
			_:
				arm_angle = lerpf(-1.6, 1.4, minf(1.0, prog * 3.5))
	hip.y += crouch
	var torso_top := hip + Vector2(sin(lean) * 12.0, -12.0)
	var neck := torso_top + Vector2(0, -1)
	var head := neck + Vector2(1.5 + sin(lean) * 3.0, -6.5)

	# cloak (behind everything)
	var flow := clampf(p.velocity.x * p.facing / 230.0, -1, 1.5)
	var lift := clampf(-vy / 600.0, -1, 1)
	var cl := PackedVector2Array([neck + Vector2(-2, 0), neck + Vector2(3, 0),
		hip + Vector2(-1 - flow * 4.0, 2 - lift * 3.0), hip + Vector2(-9 - flow * 8.0, 4 - lift * 7.0 + sin(p.t * 6.0) * 1.5)])
	draw_colored_polygon(cl, CLOAK)

	# legs
	for f in [[foot_b, TUNIC_DARK], [foot_f, TUNIC]]:
		var fp: Vector2 = f[0]
		var knee := (hip + fp) * 0.5 + Vector2(2.5, -1.0)
		draw_polyline(PackedVector2Array([hip, knee, fp + Vector2(0, -1.5)]), f[1], 4.0)
		draw_line(fp + Vector2(-1, -1.5), fp + Vector2(3.5, -0.5), BOOT, 3.5)

	# back arm
	var shoulder := torso_top + Vector2(-0.5, 2)
	var back_hand := shoulder + Vector2(sin(0.3 - arm_angle * 0.4), cos(0.3 - arm_angle * 0.4)) * 9.0
	draw_line(shoulder, back_hand, TUNIC_DARK, 3.0)

	# torso
	var tp := PackedVector2Array([torso_top + Vector2(-4.5, 0), torso_top + Vector2(4.0, 0), hip + Vector2(5, 1), hip + Vector2(-5, 1)])
	draw_colored_polygon(tp, TUNIC)
	draw_line(hip + Vector2(-5, -1), hip + Vector2(5, -1), BELT, 2.0)

	# Rebound Engine: a ring on the chest that fills and pulses with stored energy
	var er := p.energy / maxf(1.0, p.max_energy())
	var ec := (torso_top + hip) * 0.5 + Vector2(1.5, -1)
	var glow := Palettes.OVERCHARGE if p.overcharged() else Palettes.ENERGY
	if p.engine_on():
		var pulse := 0.6 + 0.4 * sin(p.t * (4.0 + er * 6.0))
		draw_circle(ec, 4.6, Color("27324a"))
		draw_arc(ec, 3.6, -PI / 2, -PI / 2 + TAU * maxf(0.08, er), 18, Color(glow, 0.9), 1.8, true)
		draw_circle(ec, 1.6 + er * 0.8, Color(glow.lightened(0.5), 0.5 + 0.5 * pulse))
	else:
		draw_circle(ec, 3.0, Color("3a3f52"))

	# head and hood
	draw_circle(head, 6.2, SKIN)
	var hood := PackedVector2Array([head + Vector2(-7, 2), head + Vector2(-6.5, -4), head + Vector2(-1, -7.5),
		head + Vector2(5, -6.5), head + Vector2(7, -2.5), head + Vector2(3.5, -3.6), head + Vector2(-2, -2), head + Vector2(-3, 4)])
	draw_colored_polygon(hood, HOOD)
	draw_line(head + Vector2(-1, -7.2), head + Vector2(5, -6.2), HOOD.lightened(0.2), 1.0)
	if blink > 0.0 or p.state == Player.S.HURT:
		draw_line(head + Vector2(2.2, -0.6), head + Vector2(4.8, -0.6), Color("2a1c1c"), 1.2)
	else:
		draw_circle(head + Vector2(3.6, -0.8), 1.3, Color("1e1a26"))
		draw_circle(head + Vector2(4.0, -1.2), 0.45, Color.WHITE)
	draw_line(head + Vector2(5.2, 2.5), head + Vector2(3.6, 3.0), Color("c98a74"), 1.0)

	# front arm and the energy edge when attacking
	var hand := shoulder + Vector2(sin(arm_angle), cos(arm_angle)) * 10.0
	draw_line(shoulder, hand, TUNIC, 3.2)
	draw_circle(hand, 1.8, SKIN)
	if p.atk_t >= 0.0 or p.charge_ready or p.hold_t > 0.2:
		var bdir := (hand - shoulder).normalized()
		var blen := 16.0 if p.atk_kind != "charged" else 22.0
		draw_line(hand, hand + bdir * blen, Color(glow, 0.9), 2.5, true)
		draw_line(hand, hand + bdir * blen, Color(1, 1, 1, 0.8), 1.0, true)
	if p.charge_ready:
		draw_circle(hand, 4.0 + sin(p.t * 30.0) * 1.0, Color(Palettes.ENERGY_HOT, 0.6))
	if p.parry_t >= 0.0 and p.parry_active():
		draw_arc(torso_top + Vector2(6, 4), 14, -1.3, 1.3, 14, Color(Palettes.PARRYABLE, 0.85), 3.0, true)
	if p.overcharged():
		draw_arc(Vector2(0, -16), 22 + sin(p.t * 12.0) * 2.0, 0, TAU, 32, Color(Palettes.OVERCHARGE, 0.5), 2.0, true)
