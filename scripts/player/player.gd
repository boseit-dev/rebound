class_name Player
extends CharacterBody2D
## Kael: movement, the Rebound Engine (energy, perfect rebounds, six abilities) and combat.
## All timing is in seconds and all motion in px/s, integrated in _physics_process at a fixed 60 Hz.

signal died
signal hp_changed
signal energy_changed
signal combo_changed(n: int)

enum S { NORMAL, DASH, SLAM, BOUNCE, HURT, DEAD, LOCKED }

const RUN := 230.0
const ACC_GROUND := 2200.0
const DEC_GROUND := 2800.0
const ACC_AIR := 1500.0
const DEC_AIR := 1000.0
const GRAV := 1500.0
const GRAV_FALL := 2100.0
const APEX_MULT := 0.55
const MAX_FALL := 640.0
const JUMP_V := 575.0
const JUMP_CUT := 0.45
const COYOTE := 0.1
const BUFFER := 0.12
const WALL_SLIDE := 110.0
const WALL_JUMP_X := 250.0
const WALL_JUMP_Y := 545.0
const WALL_LOCK := 0.13
const DASH_V := 560.0
const DASH_T := 0.15
const DASH_CD := 0.32
const BOUNCE_V := 720.0
const BOUNCE_T := 0.15
const PERFECT_WINDOW := 0.12
const PERFECT_MIN_IMPACT := 430.0
const PAD_V := 820.0
const SLAM_V := 950.0
const RECOVER_V := 470.0
const OVERCHARGE_T := 7.0
const CHARGE_T := 0.45
const HALF := Vector2(8, 14)

const ATK := {
	"light": {"len": 0.27, "on": 0.03, "off": 0.13, "dmg": 2, "size": Vector2(48, 30), "at": Vector2(26, -2), "kb": 200.0},
	"light3": {"len": 0.36, "on": 0.06, "off": 0.17, "dmg": 3, "size": Vector2(56, 38), "at": Vector2(28, -3), "kb": 340.0},
	"up": {"len": 0.28, "on": 0.03, "off": 0.14, "dmg": 2, "size": Vector2(40, 50), "at": Vector2(4, -34), "kb": 160.0},
	"down": {"len": 0.3, "on": 0.02, "off": 0.17, "dmg": 2, "size": Vector2(36, 48), "at": Vector2(0, 30), "kb": 160.0},
	"air": {"len": 0.27, "on": 0.03, "off": 0.15, "dmg": 2, "size": Vector2(52, 34), "at": Vector2(26, -2), "kb": 220.0},
	"charged": {"len": 0.42, "on": 0.04, "off": 0.2, "dmg": 5, "size": Vector2(88, 50), "at": Vector2(34, -4), "kb": 500.0},
	"dash": {"len": 0.24, "on": 0.0, "off": 0.17, "dmg": 3, "size": Vector2(58, 34), "at": Vector2(24, 0), "kb": 380.0},
}

var world # GameWorld
var level: Level
var state := S.NORMAL
var hp := 10
var hp_max := 10
var energy := 0.0
var facing := 1
var gdir := 1.0

var coyote_t := 0.0
var buffer_t := 0.0
var wall_coyote_t := 0.0
var wall_side := 0
var last_wall_side := 0
var wall_lock_t := 0.0
var sliding := false
var jumping := false
var air_dash_used := false
var recover_used := false
var dash_t := 0.0
var dash_cd := 0.0
var dash_dir := Vector2.RIGHT
var bounce_t := 0.0
var land_t := 0.0
var land_impact := 0.0
var slam_start_y := 0.0
var air_time := 0.0
var hurt_t := 0.0
var iframes := 0.0
var drop_t := 0.0
var overcharge_t := 0.0
var combo := 0
var combo_t := 0.0
var lock_t := 0.0
var hazard_lock := false

var atk_t := -1.0
var atk_kind := ""
var atk_hit := {}
var atk_queue := false
var atk_buf := 0.0
var combo_step := 0
var hold_t := 0.0
var charge_ready := false
var parry_t := -1.0
var parry_cd := 0.0
var parry_flash := 0.0

var safe_pos := Vector2.ZERO
var safe_t := 0.0
var squash := Vector2.ONE
var run_phase := 0.0
var was_on_floor := true
var pre_move_vel := Vector2.ZERO
var ghosts: Array = []
var ghost_t := 0.0
var t := 0.0
var art: PlayerArt
var light: GlowLight
var step_t := 0.0


func _ready() -> void:
	collision_layer = 2
	collision_mask = Level.LAYER_WORLD | Level.LAYER_ONEWAY
	floor_snap_length = 6.0
	floor_max_angle = deg_to_rad(50)
	safe_margin = 0.06
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = HALF * 2
	cs.shape = rs
	add_child(cs)
	var scarf := PlayerScarf.new()
	scarf.player = self
	add_child(scarf)
	art = PlayerArt.new()
	art.player = self
	add_child(art)
	light = level.add_light(Vector2(0, -6), Palettes.ENERGY, 150, 0.5, self)
	hp_max = int(Game.data.hp_max)
	hp = hp_max
	safe_pos = global_position
	add_to_group("player")


func max_energy() -> float:
	return Game.max_cells() * Game.CELL


func engine_on() -> bool:
	return Game.flag("engine")


func overcharged() -> bool:
	return overcharge_t > 0.0


func feet() -> Vector2:
	return global_position + Vector2(0, HALF.y * gdir)


func hurt_rect() -> Rect2:
	return Rect2(global_position - HALF, HALF * 2)


# ---------------------------------------------------------------- main loop

func _physics_process(delta: float) -> void:
	t += delta
	if state == S.DEAD:
		return
	var i := _read_input()
	_tick(delta)
	_gravity_field()
	var on_floor := is_on_floor()
	if on_floor:
		coyote_t = COYOTE
		air_dash_used = false
		recover_used = false
		air_time = 0.0
		if not was_on_floor:
			_land()
	else:
		coyote_t -= delta
		air_time += delta
	_detect_wall(on_floor)
	match state:
		S.NORMAL, S.BOUNCE:
			_st_move(delta, i)
		S.DASH:
			_st_dash(delta, i)
		S.SLAM:
			velocity = Vector2(0, SLAM_V * gdir)
		S.HURT:
			_st_hurt(delta)
		S.LOCKED:
			_st_locked(delta)
	_combat(delta, i)
	was_on_floor = on_floor
	pre_move_vel = velocity
	move_and_slide()
	_after_move(delta, i)


func _read_input() -> Dictionary:
	var i := {"x": 0.0, "up": false, "down": false, "jump": false, "jump_held": false, "dash": false,
		"attack": false, "attack_held": false, "attack_released": false, "parry": false, "rebound": false,
		"overcharge": false, "interact": false}
	if state == S.LOCKED or state == S.DEAD or (world and world.input_locked()):
		return i
	var ax := Input.get_axis("move_left", "move_right")
	i.x = 0.0 if absf(ax) < 0.3 else signf(ax)
	i.up = Input.is_action_pressed("up")
	i.down = Input.is_action_pressed("down")
	i.jump = Input.is_action_just_pressed("jump")
	i.jump_held = Input.is_action_pressed("jump")
	i.dash = Input.is_action_just_pressed("dash")
	i.attack = Input.is_action_just_pressed("attack")
	i.attack_held = Input.is_action_pressed("attack")
	i.attack_released = Input.is_action_just_released("attack")
	i.parry = Input.is_action_just_pressed("parry")
	i.rebound = Input.is_action_just_pressed("rebound")
	i.overcharge = Input.is_action_just_pressed("overcharge")
	i.interact = Input.is_action_just_pressed("interact")
	return i


func _tick(delta: float) -> void:
	buffer_t -= delta
	wall_coyote_t -= delta
	wall_lock_t -= delta
	dash_cd -= delta
	land_t -= delta
	iframes -= delta
	parry_flash -= delta
	lock_t -= delta
	if hazard_lock and lock_t <= 0.0:
		hazard_lock = false
		if state == S.LOCKED:
			state = S.NORMAL
	if drop_t > 0.0:
		drop_t -= delta
		if drop_t <= 0.0:
			collision_mask |= Level.LAYER_ONEWAY
	if combo_t > 0.0:
		combo_t -= delta
		if combo_t <= 0.0:
			combo = 0
			combo_changed.emit(0)
	if overcharge_t > 0.0:
		overcharge_t -= delta
		energy = max_energy() * maxf(0.0, overcharge_t / OVERCHARGE_T)
		energy_changed.emit()
		if overcharge_t <= 0.0:
			energy = 0.0
			Audio.play("overcharge_end")
	squash = squash.lerp(Vector2.ONE, minf(1.0, delta * 12.0))
	ghost_t -= delta
	if (state == S.DASH or state == S.BOUNCE or overcharged()) and ghost_t <= 0.0:
		ghost_t = 0.035
		ghosts.append({"p": global_position, "life": 0.22, "f": facing, "g": gdir})
	for gh in ghosts:
		gh.life -= delta
	while not ghosts.is_empty() and ghosts[0].life <= 0.0:
		ghosts.pop_front()
	if light:
		var er := energy / maxf(1.0, max_energy())
		light.energy = 0.35 + er * 0.55 + (0.4 if overcharged() else 0.0)
		light.color = Palettes.OVERCHARGE if overcharged() else Palettes.ENERGY


# ---------------------------------------------------------------- states

func _st_move(delta: float, i: Dictionary) -> void:
	var on_floor := is_on_floor()
	var speed := RUN * (1.2 if overcharged() else 1.0)
	var target: float = i.x * speed
	if atk_t >= 0.0 and on_floor:
		target *= 0.5
	var acc: float
	if on_floor:
		acc = ACC_GROUND if absf(target) > 1.0 else DEC_GROUND
	else:
		acc = ACC_AIR if absf(target) > 1.0 else DEC_AIR
	# keep surplus momentum from dashes and launches while the player holds the same way
	if signf(velocity.x) == signf(target) and absf(velocity.x) > absf(target):
		acc = 1400.0 if on_floor else 380.0
	if wall_lock_t > 0.0:
		acc *= 0.25
	velocity.x = move_toward(velocity.x, target, acc * delta)
	if i.x != 0.0 and atk_t < 0.0:
		facing = int(i.x)

	var vyl := velocity.y * gdir
	var g := GRAV
	if state == S.BOUNCE:
		bounce_t -= delta
		g *= 0.4
		if bounce_t <= 0.0:
			state = S.NORMAL
	elif vyl > 0.0:
		g = GRAV_FALL
	elif absf(vyl) < 70.0 and i.jump_held:
		g *= APEX_MULT
	sliding = not on_floor and wall_side != 0 and i.x == wall_side and vyl > 0.0
	vyl += g * delta
	if sliding:
		vyl = minf(vyl, WALL_SLIDE)
		if Level.hash2(int(t * 30), 1) > 0.7:
			world.fx.burst(global_position + Vector2(wall_side * HALF.x, 0), Color(1, 1, 1, 0.4), 1, 40, 0.3, 2, 100)
	vyl = minf(vyl, MAX_FALL)
	if jumping and not i.jump_held and vyl < 0.0:
		vyl *= JUMP_CUT
		jumping = false
	if vyl >= 0.0:
		jumping = false
	velocity.y = vyl * gdir

	if i.jump:
		buffer_t = BUFFER
	if buffer_t > 0.0:
		if on_floor and i.down and _on_oneway():
			buffer_t = 0.0
			drop_t = 0.25
			collision_mask &= ~Level.LAYER_ONEWAY
			position.y += 2
		elif on_floor and land_t > 0.0 and engine_on():
			_perfect_rebound()
		elif coyote_t > 0.0:
			_jump(JUMP_V)
		elif wall_coyote_t > 0.0:
			_wall_jump()
		elif i.jump and not recover_used and Game.has_ability("recover") and energy >= Game.CELL and air_time > 0.08:
			_recover()

	if i.dash and dash_cd <= 0.0 and (on_floor or not air_dash_used or overcharged()):
		_start_dash(i)
	elif i.rebound and Game.has_ability("bounce") and energy >= Game.CELL:
		_super_bounce(i)
	elif i.overcharge and Game.has_ability("overcharge") and not overcharged() and energy >= max_energy() - 1.0:
		_overcharge()
	elif i.attack and i.down and Game.has_ability("slam"):
		if not on_floor:
			_start_slam()
		elif energy >= Game.CELL:
			energy -= Game.CELL
			energy_changed.emit()
			_slam_impact(0.0)
	if i.interact and on_floor and world:
		world.try_interact()


func _st_dash(delta: float, i: Dictionary) -> void:
	dash_t -= delta
	if level.break_in_radius(global_position + dash_dir * 22.0 + Vector2(0, -8 * gdir), 14.0, world.fx) > 0:
		world.shake(0.25) # dashing through cracked stone
	velocity = dash_dir * DASH_V * (1.15 if overcharged() else 1.0)
	if i.jump and (is_on_floor() or coyote_t > 0.0) and dash_dir.y >= 0.0:
		state = S.NORMAL
		velocity.x = dash_dir.x * DASH_V * 0.85
		_jump(JUMP_V)
		return
	if dash_t <= 0.0:
		state = S.NORMAL
		velocity *= 0.55 if dash_dir.y < 0.0 else 0.75


func _st_hurt(delta: float) -> void:
	hurt_t -= delta
	velocity.y += GRAV * gdir * delta
	velocity.x = move_toward(velocity.x, 0, 600 * delta)
	if hurt_t <= 0.0:
		state = S.NORMAL


func _st_locked(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0, DEC_GROUND * delta)
	velocity.y = minf((velocity.y * gdir) + GRAV * delta, MAX_FALL) * gdir


# ---------------------------------------------------------------- movement actions

func _jump(v: float) -> void:
	velocity.y = -v * gdir
	jumping = true
	coyote_t = 0.0
	buffer_t = 0.0
	land_t = 0.0
	squash = Vector2(0.78, 1.25)
	world.fx.burst(feet(), Color(1, 1, 1, 0.5), 5, 70, 0.35, 2.5, 60, PI, -PI / 2 * gdir)
	Audio.play("jump", -6)


func _perfect_rebound() -> void:
	var v := clampf(JUMP_V + (land_impact - 400.0) * 0.55, JUMP_V, 760.0)
	_jump(v)
	var gain := 22.0 * (1.3 if Game.upgrade_level("coil") > 0 else 1.0)
	add_energy(gain)
	add_combo()
	world.fxa.ring(feet(), Palettes.ENERGY, 46, 0.35, 5)
	world.fxa.burst(feet(), Palettes.ENERGY, 12, 220, 0.4, 2.5, 200, PI, -PI / 2 * gdir)
	world.fx.text(global_position + Vector2(0, -34), "REBOUND", Palettes.ENERGY_HOT, 14)
	Audio.play("rebound", -2)


func _wall_jump() -> void:
	var away := -last_wall_side
	velocity.x = away * WALL_JUMP_X
	velocity.y = -WALL_JUMP_Y * gdir
	wall_lock_t = WALL_LOCK
	wall_coyote_t = 0.0
	buffer_t = 0.0
	facing = away
	jumping = true
	air_dash_used = false
	squash = Vector2(0.8, 1.2)
	world.fx.burst(global_position + Vector2(-away * HALF.x, 4), Color(1, 1, 1, 0.5), 6, 90, 0.3, 2.5, 80)
	Audio.play("walljump", -5)


func _recover() -> void:
	energy -= Game.CELL
	energy_changed.emit()
	recover_used = true
	buffer_t = 0.0
	velocity.y = -RECOVER_V * gdir
	velocity.x *= 0.6
	jumping = true
	squash = Vector2(0.75, 1.3)
	world.fxa.ring(global_position, Palettes.ENERGY, 34, 0.4, 4)
	world.fxa.burst(feet(), Palettes.ENERGY, 14, 200, 0.45, 2.5, 300, PI * 0.8, PI / 2 * gdir)
	Audio.play("recover")


func _start_dash(i: Dictionary) -> void:
	var dir := Vector2(facing, 0)
	if Game.has_ability("dash"):
		var v := Vector2(i.x, (-1.0 if i.up else (1.0 if i.down else 0.0)) * gdir)
		if v != Vector2.ZERO:
			if is_on_floor() and v.y * gdir > 0.0:
				v.y = 0.0
				if v.x == 0.0:
					v.x = facing
			dir = v.normalized()
	if dir.x != 0.0:
		facing = int(signf(dir.x))
	state = S.DASH
	dash_t = DASH_T
	dash_dir = dir
	if not is_on_floor():
		air_dash_used = true
	var cd := DASH_CD * (0.65 if Game.upgrade_level("coil") > 0 else 1.0)
	dash_cd = cd * (0.3 if overcharged() else 1.0)
	jumping = false
	squash = Vector2(1.3, 0.8)
	world.fx.burst(global_position, Color(1, 1, 1, 0.5), 6, 120, 0.3, 3, 0, 1.0, (-dir).angle())
	world.fxa.ring(global_position, Palettes.ENERGY, 30, 0.22, 4)
	for ln in 3: # speed lines trailing the dash
		var off := dir.orthogonal() * (ln - 1) * 9.0 + Vector2(0, -8)
		world.fxa.streak(global_position + off - dir * (70 + ln * 14), global_position + off + dir * 30, Color(Palettes.ENERGY, 0.6), 0.2, 3.0)
	Audio.play("dash", -3)


func _super_bounce(i: Dictionary) -> void:
	energy -= Game.CELL
	energy_changed.emit()
	var dir := Vector2(i.x, -1.0 if i.up else (1.0 if i.down else 0.0))
	if dir == Vector2.ZERO:
		dir = Vector2(0, -1)
	elif dir.y == 0.0:
		dir.y = -0.45
	dir = dir.normalized()
	dir.y *= gdir
	velocity = dir * BOUNCE_V
	state = S.BOUNCE
	bounce_t = BOUNCE_T
	air_dash_used = false
	recover_used = false
	jumping = false
	atk_t = -1.0
	squash = Vector2(0.7, 1.35)
	world.fxa.ring(global_position, Palettes.ENERGY, 70, 0.45, 6)
	world.fxa.burst(global_position, Palettes.ENERGY_HOT, 18, 280, 0.5, 3, 200, 1.4, (-dir).angle())
	world.shake(0.25)
	Audio.play("superbounce")


func _overcharge() -> void:
	overcharge_t = OVERCHARGE_T
	energy = max_energy()
	energy_changed.emit()
	world.fxa.ring(global_position, Palettes.OVERCHARGE, 120, 0.6, 8)
	world.fxa.burst(global_position, Palettes.OVERCHARGE, 30, 320, 0.7, 3, 0)
	world.shake(0.4)
	world.flash(Palettes.OVERCHARGE, 0.25)
	Game.hitstop(0.08)
	Audio.play("overcharge")


func _start_slam() -> void:
	state = S.SLAM
	slam_start_y = global_position.y
	atk_t = -1.0
	velocity = Vector2(0, SLAM_V * gdir)
	squash = Vector2(0.7, 1.3)
	world.fxa.ring(global_position, Palettes.ENERGY, 26, 0.25, 3)
	Audio.play("slam_start", -4)


func _slam_impact(height: float) -> void:
	var radius := 72.0 + minf(height, 320.0) * 0.28
	var dmg := 4 + Game.upgrade_level("edge")
	if overcharged():
		dmg *= 2
	world.player_shockwave(feet(), radius, dmg)
	add_energy(minf(40.0, 8.0 + height / 8.0))
	state = S.NORMAL
	velocity.y = -330.0 * gdir
	squash = Vector2(1.4, 0.7)
	world.fxa.ring(feet(), Palettes.ENERGY, radius, 0.4, 7)
	world.fx.burst(feet(), level.pal.rock, 16, 260, 0.7, 3.5, 900, PI, -PI / 2 * gdir)
	world.shake(0.35 + minf(height, 320.0) / 800.0)
	Game.hitstop(0.06)
	Audio.play("slam")


func _land() -> void:
	var impact := pre_move_vel.y * gdir
	if state == S.SLAM:
		_slam_impact(absf(global_position.y - slam_start_y))
		return
	if impact > 200.0:
		squash = Vector2(1.0 + impact / 1600.0, 1.0 - impact / 2200.0)
		world.fx.burst(feet(), Color(1, 1, 1, 0.45), int(impact / 90.0), impact * 0.2, 0.35, 2.5, 50, PI, -PI / 2 * gdir)
		Audio.play("land", -10 + impact / 120.0)
	if impact >= PERFECT_MIN_IMPACT:
		land_impact = impact
		# pressed jump just before touching down counts as a perfect rebound
		land_t = PERFECT_WINDOW if buffer_t < BUFFER - 0.075 else PERFECT_WINDOW + 0.01
		if buffer_t > 0.0 and buffer_t < BUFFER - 0.075:
			buffer_t = 0.0
	if state == S.DASH and dash_dir.y > 0.0:
		state = S.NORMAL


func _detect_wall(on_floor: bool) -> void:
	wall_side = 0
	if on_floor or state == S.SLAM:
		return
	if test_move(global_transform, Vector2(-3, 0)):
		wall_side = -1
	elif test_move(global_transform, Vector2(3, 0)):
		wall_side = 1
	if wall_side != 0:
		wall_coyote_t = 0.08
		last_wall_side = wall_side
		air_dash_used = false


func _on_oneway() -> bool:
	var f := feet() + Vector2(0, 4 * gdir)
	return level.cell_at(f) == Level.ONEWAY


func _gravity_field() -> void:
	var inside := level.rect_has(hurt_rect().grow(-4), Level.GRAVITY) != bool(world.gravity_flip)
	var want := -1.0 if inside else 1.0
	if want != gdir:
		gdir = want
		up_direction = Vector2(0, -gdir)
		velocity.y *= 0.4
		world.fxa.ring(global_position, Color(0.85, 0.6, 1.0), 40, 0.35, 4)
		Audio.play("gravity", -4)


# ---------------------------------------------------------------- after move

func _after_move(delta: float, i: Dictionary) -> void:
	if state == S.SLAM and is_on_floor():
		_slam_impact(absf(global_position.y - slam_start_y))
	if (state == S.DASH or state == S.BOUNCE) and get_slide_collision_count() > 0:
		for k in get_slide_collision_count():
			var col := get_slide_collision(k)
			var n := col.get_normal()
			var probe := col.get_position() - n * 4.0
			if level.cell_at(probe) == Level.RICOCHET and Game.has_ability("dash"):
				_ricochet(n)
				break
			elif state == S.DASH and absf(n.x) > 0.7 and absf(dash_dir.x) > 0.5:
				state = S.NORMAL
				velocity.x = 0.0
				break
	# bounce pads
	if is_on_floor() and gdir > 0.0 and state != S.DEAD:
		var f := feet() + Vector2(0, 4)
		if level.cell_at(f + Vector2(-6, 0)) == Level.BOUNCE or level.cell_at(f + Vector2(6, 0)) == Level.BOUNCE:
			_pad_launch(i)
	_hazards()
	# safe ground memory for hazard respawns
	if is_on_floor() and state == S.NORMAL:
		var f2 := feet() + Vector2(0, 6 * gdir)
		var ok := level.cell_at(f2 + Vector2(-HALF.x, 0)) == Level.SOLID and level.cell_at(f2 + Vector2(HALF.x, 0)) == Level.SOLID
		ok = ok and not level.rect_has(hurt_rect().grow(20), Level.SPIKE) and not level.rect_has(hurt_rect().grow(20), Level.LAVA)
		if ok:
			safe_t += delta
			if safe_t > 0.2:
				safe_pos = global_position
		else:
			safe_t = 0.0
	# footsteps
	if is_on_floor() and absf(velocity.x) > 60.0 and state == S.NORMAL:
		run_phase += delta * absf(velocity.x) / 18.0
		step_t -= delta
		if step_t <= 0.0:
			step_t = 0.27
			Audio.play("step", -16, 0.15)
	else:
		run_phase = lerpf(run_phase, roundf(run_phase / PI) * PI, minf(1.0, delta * 10.0))


func _ricochet(n: Vector2) -> void:
	dash_dir = dash_dir.bounce(n).normalized()
	if state == S.BOUNCE:
		velocity = velocity.bounce(n)
	else:
		velocity = dash_dir * DASH_V
		dash_t = DASH_T + 0.05
	air_dash_used = false
	recover_used = false
	dash_cd = 0.0
	if dash_dir.x != 0.0:
		facing = int(signf(dash_dir.x))
	add_energy(20.0)
	add_combo()
	world.fxa.ring(global_position, Color("bdfbff"), 40, 0.3, 5)
	world.fxa.burst(global_position, Color("bdfbff"), 10, 260, 0.35, 2.5, 0)
	Game.hitstop(0.035)
	Audio.play("ricochet")


func _pad_launch(i: Dictionary) -> void:
	velocity.y = -(PAD_V + (70.0 if i.jump_held else 0.0))
	state = S.NORMAL
	jumping = false
	air_dash_used = false
	recover_used = false
	squash = Vector2(0.7, 1.4)
	if engine_on():
		add_energy(12.0)
	world.fxa.ring(feet(), Palettes.ENERGY, 40, 0.3, 4)
	Audio.play("pad")


func _hazards() -> void:
	if state == S.DEAD or state == S.LOCKED:
		return
	var r := hurt_rect().grow(-3)
	var spike := level.rect_has(r, Level.SPIKE)
	var lava := level.rect_has(r, Level.LAVA)
	var sz := level.size_px()
	# out of the world = fallen past the floor of the map in the current gravity direction (above it is open sky)
	var out := global_position.y > sz.y + 80 if gdir > 0.0 else global_position.y < -200
	var pogo_ok := state == S.SLAM or (atk_kind == "down" and atk_t >= 0.0)
	if spike and pogo_ok and velocity.y * gdir > 0.0:
		var below := level.rect_has(Rect2(feet() + Vector2(-6, 0), Vector2(12, 10 * gdir)).abs(), Level.SPIKE)
		if below:
			pogo(true)
			return
	if spike or lava or out:
		_hazard_hit()


func _hazard_hit() -> void:
	if iframes <= 0.0:
		hp -= int(Game.diff("dmg"))
		hp_changed.emit()
		reset_combo()
		Audio.play("hurt")
		world.on_player_hurt(1.0)
	if hp <= 0:
		_die()
		return
	state = S.LOCKED
	lock_t = 0.35
	hazard_lock = true
	velocity = Vector2.ZERO
	world.hazard_respawn(self)


# ---------------------------------------------------------------- energy & combo

func add_energy(amount: float) -> void:
	if not engine_on() or overcharged():
		return
	var mult := Game.diff("gain") * (1.0 + minf(combo, 10) * 0.05)
	energy = minf(max_energy(), energy + amount * mult)
	energy_changed.emit()


func add_combo() -> void:
	combo += 1
	combo_t = 2.6
	combo_changed.emit(combo)
	if combo in [5, 10, 20]:
		world.fx.text(global_position + Vector2(0, -46), "%d CHAIN" % combo, Palettes.OVERCHARGE, 15)


func reset_combo() -> void:
	if combo > 0:
		combo = 0
		combo_t = 0.0
		combo_changed.emit(0)


# ---------------------------------------------------------------- combat

func _combat(delta: float, i: Dictionary) -> void:
	parry_cd -= delta
	if parry_t >= 0.0:
		parry_t += delta
		if parry_t > 0.3:
			parry_t = -1.0
	var can_act := state == S.NORMAL or state == S.BOUNCE or state == S.DASH
	if i.parry and Game.has_ability("parry") and parry_t < 0.0 and parry_cd <= 0.0 and can_act:
		parry_t = 0.0
		parry_cd = 0.4
		Audio.play("parry_swing", -6)
	if not can_act:
		atk_t = -1.0
		hold_t = 0.0
		charge_ready = false
		return
	# a press during an unqueueable swing is buffered briefly instead of dropped
	atk_buf = maxf(0.0, atk_buf - delta)
	var pressed: bool = i.attack or (atk_buf > 0.0 and atk_t < 0.0)
	if pressed and not (i.down and Game.has_ability("slam")):
		atk_buf = 0.18 if atk_t >= 0.0 and not (atk_kind == "light" and atk_t > 0.1 and combo_step < 3) else 0.0
		if state == S.DASH:
			_begin_attack("dash")
		elif atk_t >= 0.0 and atk_kind == "light" and atk_t > 0.1 and combo_step < 3:
			atk_queue = true
		elif atk_t < 0.0:
			if i.up:
				_begin_attack("up")
			elif i.down and not is_on_floor():
				_begin_attack("down")
			elif not is_on_floor():
				_begin_attack("air")
			else:
				combo_step = 1
				_begin_attack("light")
	if i.attack_held and atk_t < 0.0 or (i.attack_held and atk_t > 0.2):
		hold_t += delta
		if hold_t >= CHARGE_T and not charge_ready:
			charge_ready = true
			world.fxa.ring(global_position + Vector2(facing * 10, -4), Palettes.ENERGY_HOT, 22, 0.3, 3)
			Audio.play("charge", -4)
	elif not i.attack_held:
		if charge_ready and i.attack_released:
			_begin_attack("charged")
		hold_t = 0.0
		charge_ready = false
	if atk_t >= 0.0:
		atk_t += delta
		var a: Dictionary = ATK[atk_kind]
		if atk_t >= a.on and atk_t <= a.off:
			_attack_hits(a)
		if atk_t >= a.len:
			if atk_queue and atk_kind == "light" and combo_step < 3:
				combo_step += 1
				_begin_attack("light3" if combo_step == 3 else "light")
			else:
				atk_t = -1.0
				atk_kind = ""


func _begin_attack(kind: String) -> void:
	atk_kind = kind
	atk_t = 0.0
	atk_hit = {}
	atk_queue = false
	if kind == "light3" or kind == "light":
		pass
	else:
		combo_step = 0
	var a: Dictionary = ATK[kind]
	var c := global_position + _atk_offset(a)
	var col := Palettes.OVERCHARGE if overcharged() else Palettes.ENERGY_HOT
	var ang := 0.0 if facing > 0 else PI
	var arc := 2.3
	var rad: float = a.size.x * 0.55
	match kind:
		"up":
			ang = -PI / 2 * gdir
			rad = a.size.y * 0.5
		"down":
			ang = PI / 2 * gdir
			rad = a.size.y * 0.5
		"charged":
			arc = 2.8
		"dash":
			arc = 1.2
	world.fxa.slash(c - Vector2(cos(ang), sin(ang)) * rad * 0.5, ang, rad, Color(col, 0.85), arc, 0.16 if kind != "charged" else 0.24, 12 if kind == "charged" else 8)
	if kind in ["up", "down"]:
		squash = Vector2(0.88, 1.14)
	else:
		squash = Vector2(1.16, 0.9) # lean into the swing
	if kind == "charged":
		world.shake(0.2)
		Audio.play("charged_slash")
	else:
		Audio.play("swing", -5, 0.12, 1.0 + combo_step * 0.07)


func _atk_offset(a: Dictionary) -> Vector2:
	var at: Vector2 = a.at
	return Vector2(at.x * facing, at.y * gdir)


func attack_rect() -> Rect2:
	var a: Dictionary = ATK[atk_kind]
	var c := global_position + _atk_offset(a)
	return Rect2(c - a.size * 0.5, a.size)


func damage_value(base: int) -> int:
	var d := base + Game.upgrade_level("edge")
	if combo >= 10:
		d += 1
	if overcharged():
		d *= 2
	return d


func _attack_hits(a: Dictionary) -> void:
	var r := attack_rect()
	var dir := Vector2(facing, 0)
	if atk_kind == "up":
		dir = Vector2(0, -gdir)
	elif atk_kind == "down":
		dir = Vector2(0, gdir)
	var hits: int = world.player_attack(r, damage_value(a.dmg), dir, atk_kind, atk_hit, a.kb)
	# any swing breaks cracked stone it touches; the charged slash reaches further
	var broke := level.break_in_radius(r.get_center(), 40.0 if atk_kind == "charged" else maxf(r.size.x, r.size.y) * 0.45, world.fx)
	if broke > 0:
		world.shake(0.25)
		Game.hitstop(0.06)
	if hits > 0:
		on_hit_landed(atk_kind in ["charged", "light3"])
		if atk_kind == "down":
			pogo(false)
		elif is_on_floor():
			velocity.x -= facing * 70.0
		elif atk_kind != "up":
			velocity.y = minf(velocity.y * gdir, -60.0) * gdir


func on_hit_landed(heavy: bool) -> void:
	add_energy(9.0)
	add_combo()
	Game.hitstop(0.075 if heavy else 0.04)
	world.shake(0.18 if heavy else 0.08)


func pogo(spike: bool) -> void:
	velocity.y = -JUMP_V * 0.9 * gdir
	state = S.NORMAL
	air_dash_used = false
	recover_used = false
	jumping = false
	squash = Vector2(0.8, 1.25)
	if spike:
		add_energy(8.0)
		world.fxa.ring(feet(), Palettes.ENERGY, 28, 0.25, 3)
		Audio.play("clang", -4)


## Called by the world when a dash or slam body-checks an enemy.
func body_bounce(from_x: float) -> void:
	if state == S.SLAM:
		pogo(false)
		return
	var d := signf(global_position.x - from_x)
	if d == 0.0:
		d = -facing
	dash_dir = Vector2(d, -0.35).normalized()
	velocity = Vector2(d * 300.0, -360.0 * gdir)
	state = S.NORMAL
	air_dash_used = false
	dash_cd = 0.0


func parry_active() -> bool:
	return parry_t >= 0.0 and parry_t <= Game.diff("parry")


func parry_perfect() -> bool:
	return parry_t >= 0.0 and parry_t <= Game.diff("parry") * 0.5


## Called when a parryable attack or shot reaches Kael during the parry window.
func on_parried(at: Vector2) -> void:
	var perfect := parry_perfect()
	parry_t = -1.0
	parry_cd = 0.0
	parry_flash = 0.25
	iframes = maxf(iframes, 0.25)
	add_energy(50.0 if perfect else 32.0)
	add_combo()
	if perfect and Game.upgrade_level("mend") > 0 and hp < hp_max:
		hp = mini(hp_max, hp + 1)
		hp_changed.emit()
	world.fxa.ring(at, Palettes.PARRYABLE, 50 if perfect else 36, 0.35, 6)
	world.fxa.burst(at, Color.WHITE, 14, 300, 0.35, 2.5, 0)
	world.fx.text(global_position + Vector2(0, -40), "PERFECT" if perfect else "PARRY", Palettes.ENERGY_HOT if perfect else Color.WHITE, 15)
	Game.hitstop(0.12 if perfect else 0.07)
	world.shake(0.2)
	Audio.play("parry_perfect" if perfect else "parry")


## Melee and contact damage. Parryable attacks check the window first.
func receive_attack(units: int, from: Vector2, parryable := false) -> int:
	if parryable and parry_active():
		on_parried((global_position + from) * 0.5)
		return 2
	return 1 if hurt(units, from) else 0


func hurt(units: int, from: Vector2) -> bool:
	if iframes > 0.0 or state == S.DEAD or state == S.LOCKED or (world and world.cutscene_active()):
		return false
	var pts := int(units * Game.diff("dmg"))
	if overcharged():
		pts = maxi(1, pts / 2)
	hp -= pts
	hp_changed.emit()
	reset_combo()
	iframes = Game.diff("iframes")
	atk_t = -1.0
	charge_ready = false
	var d := signf(global_position.x - from.x)
	if d == 0.0:
		d = -facing
	velocity = Vector2(d * 260.0, -280.0 * gdir)
	state = S.HURT
	hurt_t = 0.2
	squash = Vector2(1.25, 0.8)
	world.fx.burst(global_position, Palettes.DANGER, 10, 200, 0.4, 3, 300)
	Audio.play("hurt")
	world.on_player_hurt(float(units))
	if hp <= 0:
		_die()
	return true


func heal(points: int) -> void:
	hp = mini(hp_max, hp + points)
	hp_changed.emit()


func _die() -> void:
	hp = 0
	state = S.DEAD
	velocity = Vector2.ZERO
	overcharge_t = 0.0
	art.visible = false
	world.fxa.burst(global_position, Palettes.ENERGY, 30, 260, 1.0, 3.5, -60)
	world.fx.burst(global_position, Palettes.SCARF, 12, 180, 0.9, 3, 200)
	world.shake(0.5)
	Audio.play("death")
	Game.data.deaths = int(Game.data.deaths) + 1
	await get_tree().create_timer(1.3).timeout
	died.emit()


func respawn_at(pos: Vector2) -> void:
	global_position = pos
	safe_pos = pos
	velocity = Vector2.ZERO
	gdir = 1.0
	up_direction = Vector2.UP
	state = S.NORMAL
	hp_max = int(Game.data.hp_max)
	hp = hp_max
	iframes = 1.0
	atk_t = -1.0
	art.visible = true
	reset_combo()
	hp_changed.emit()
	energy_changed.emit()
	world.fxa.ring(global_position, Palettes.ENERGY, 50, 0.6, 5)
	world.fxa.burst(global_position, Palettes.ENERGY, 20, 160, 0.8, 3, -80)


func lock(on: bool) -> void:
	if on:
		if state != S.DEAD:
			state = S.LOCKED
			atk_t = -1.0
			charge_ready = false
	elif state == S.LOCKED:
		state = S.NORMAL
