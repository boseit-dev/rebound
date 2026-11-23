class_name Boss
extends Node2D
## Shared boss plumbing: health and phases, weak-point multipliers, contact damage,
## body-checks from dashes and slams, telegraph helpers and the defeat sequence.

signal defeated
signal phase_changed(p: int)

var world
var player: Player
var level: Level
var boss_id := ""
var display_name := ""
var subtitle := ""
var hp := 100
var max_hp := 100
var phase := 1
var phase_at: Array = [] # hp ratios that start the next phase, e.g. [0.5]
var arena: Rect2
var floor_y := 0.0
var active := false
var dying := false
var die_t := 0.0
var t := 0.0
var flash := 0.0
var st := "idle"
var st_t := 0.0
var _touch_cd := 0.0
var _shadow: Node2D
var wake := 0.0 # 0 dormant, 1 awake; tweened up by the arena intro
var shadow_w := 90.0 # half-width of the ground shadow; 0 = the boss draws its own


func setup(w, pos: Vector2, arena_rect: Rect2) -> void:
	world = w
	player = w.player
	level = w.level
	arena = arena_rect
	floor_y = arena.end.y
	position = Vector2(pos.x, floor_y)
	_configure()
	max_hp = int(round(max_hp * Game.diff("hp")))
	hp = max_hp
	add_to_group("hurtable")
	z_index = 5
	if shadow_w > 0.0: # soft ground shadow on the arena floor, shrinking as the boss rises off it
		var shn := Node2D.new()
		shn.show_behind_parent = true
		shn.draw.connect(func():
			var lift := clampf((floor_y - global_position.y) / 300.0, 0.0, 0.8)
			var pts := PackedVector2Array()
			for i in 20:
				var a := TAU * i / 20.0
				pts.append(Vector2(cos(a) * shadow_w * (1.0 - lift), floor_y - global_position.y + sin(a) * 9.0))
			shn.draw_colored_polygon(pts, Color(0, 0, 0, 0.3 * (1.0 - lift))))
		add_child(shn)
		_shadow = shn


func _configure() -> void:
	pass


func start() -> void:
	active = true
	wake = 1.0
	set_state("intro_done")


func set_state(s: String) -> void:
	st = s
	st_t = 0.0


func tempo() -> float:
	return Game.diff("speed") * (1.0 + (phase - 1) * 0.12)


func _physics_process(delta: float) -> void:
	t += delta
	if _shadow:
		_shadow.queue_redraw()
	flash -= delta
	_touch_cd -= delta
	if dying:
		die_t += delta
		_dying(delta)
		if die_t > 2.6 and is_in_group("hurtable"):
			remove_from_group("hurtable")
			defeated.emit()
		queue_redraw()
		return
	if active:
		st_t += delta * tempo()
		_think(delta)
		_contact()
	queue_redraw()


func _think(_delta: float) -> void:
	pass


func _dying(_delta: float) -> void:
	if int(die_t * 12) % 3 == 0:
		var r := hit_rects()
		if not r.is_empty():
			var rr: Rect2 = r[0]
			var p := rr.position + Vector2(randf() * rr.size.x, randf() * rr.size.y)
			world.fxa.burst(p, Palettes.ENERGY_HOT, 8, 200, 0.5, 3, 0)
			Audio.play("hit", -8, 0.3)


func hit_rects() -> Array:
	return []


func contact_rects() -> Array:
	return hit_rects()


## Damage multiplier for a hit landing at `at` (0 = blocked).
func damage_mult(_at: Vector2, _kind: String) -> float:
	return 1.0


func take_hit(dmg: int, dir: Vector2, kind: String, at: Vector2) -> bool:
	if not active or dying:
		return false
	var m := damage_mult(at, kind)
	if m <= 0.0:
		world.fxa.burst(at, Color(1, 1, 0.8), 6, 200, 0.2, 2, 0)
		Audio.play("clang", -4)
		return false
	var d := maxi(1, int(round(dmg * m)))
	hp -= d
	flash = 0.1
	world.fx.text(at + Vector2(randf_range(-10, 10), -20), str(d), Color(1, 0.95, 0.8) if m <= 1.0 else Palettes.OVERCHARGE, 14 if m <= 1.0 else 18)
	world.fxa.burst(at, Palettes.ENERGY_HOT, 6, 200, 0.25, 2.5, 0)
	Audio.play("boss_hit", -3)
	_on_hit(kind, at)
	while phase - 1 < phase_at.size() and float(hp) / max_hp <= float(phase_at[phase - 1]):
		phase += 1
		phase_changed.emit(phase)
		_on_phase(phase)
	if hp <= 0:
		hp = 0
		dying = true
		die_t = 0.0
		active = false
		world.on_boss_dying(self)
	return true


func _on_hit(_kind: String, _at: Vector2) -> void:
	pass


func _on_phase(_p: int) -> void:
	world.shake(0.5)
	world.flash(Color(1, 1, 1), 0.2)
	Audio.play("boss_roar")


func _contact() -> void:
	var pr := player.hurt_rect()
	for r in contact_rects():
		if not pr.intersects(r):
			continue
		if player.state == Player.S.SLAM:
			if take_hit(player.damage_value(4), Vector2(0, 1), "slam", player.feet()):
				player.on_hit_landed(true)
			player.pogo(false)
			return
		if player.state == Player.S.DASH and Game.has_ability("dash") and _touch_cd <= 0.0:
			_touch_cd = 0.3
			if take_hit(player.damage_value(2), Vector2(signf(player.dash_dir.x), 0), "dashbody", player.global_position):
				player.on_hit_landed(false)
			player.body_bounce(r.get_center().x)
			return
		player.receive_attack(1, r.get_center(), false)
		return


## Called by the world for every player Impact Slam shockwave.
func on_shockwave(_pos: Vector2, _radius: float) -> void:
	pass


func shoot(from: Vector2, vel: Vector2, opts: Dictionary = {}) -> Projectile:
	if not opts.has("source"):
		opts["source"] = self
	return Projectile.spawn(world, from, vel, opts)


func wave(x: float, dir: int, opts: Dictionary = {}) -> void:
	GroundWave.spawn(world, Vector2(x, floor_y), dir, opts)


func aim(from: Vector2, speed: float, spread := 0.0) -> Vector2:
	return (player.global_position - from).normalized().rotated(spread) * speed


## A flashing warning line on the floor or across the arena, drawn in local space.
func draw_warning_rect(r: Rect2, prog: float) -> void:
	var a := 0.25 + 0.35 * absf(sin(t * 18.0))
	var lr := Rect2(r.position - global_position, r.size)
	draw_rect(lr, Color(1.0, 0.35, 0.25, a * 0.4))
	draw_rect(lr, Color(1.0, 0.8, 0.5, a), false, 2.0)
	draw_line(lr.position + Vector2(0, lr.size.y), lr.position + Vector2(lr.size.x * prog, lr.size.y), Color(1, 0.9, 0.6, 0.9), 3)


# ---------------------------------------------------------------- shared boss drawing kit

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
