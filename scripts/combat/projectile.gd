class_name Projectile
extends Node2D
## Enemy and reflected shots. Parryable shots are pink with a white core and an outer ring,
## so they read by shape as well as colour. A reflected shot homes back toward its source.

var world
var vel := Vector2.ZERO
var radius := 7.0
var dmg := 1
var reflect_dmg := 6
var parryable := true
var team := "enemy"
var life := 5.0
var grav := 0.0
var color := Palettes.PARRYABLE
var source: Node2D
var homing := 0.0
var pierce_walls := false
var t := 0.0


static func spawn(w, pos: Vector2, v: Vector2, opts: Dictionary = {}) -> Projectile:
	var p := Projectile.new()
	p.world = w
	p.position = pos
	p.vel = v
	for k in opts.keys():
		p.set(k, opts[k])
	if not p.parryable and not opts.has("color"):
		p.color = Color("ff7a3a")
	w.add_projectile(p)
	return p


func _ready() -> void:
	z_index = 30


func _physics_process(delta: float) -> void:
	t += delta
	life -= delta
	if life <= 0.0:
		_pop()
		return
	var target: Node2D = null
	if team == "enemy" and homing > 0.0:
		target = world.player
	elif team == "player" and is_instance_valid(source):
		target = source
	if target:
		var want := (target.global_position - global_position).normalized() * vel.length()
		var turn := homing if team == "enemy" else 6.0
		vel = vel.lerp(want, minf(1.0, turn * delta))
	vel.y += grav * delta
	position += vel * delta
	if not pierce_walls and world.level.is_solid_at(global_position):
		_pop()
		return
	if team == "enemy":
		var pr: Rect2 = world.player.hurt_rect()
		if _overlaps(pr.grow(2)):
			var res: int = world.player.receive_attack(dmg, global_position, parryable)
			if res == 2:
				_reflect()
			elif res == 1:
				_pop()
	else:
		for h in world.get_tree().get_nodes_in_group("hurtable"):
			for r in h.hit_rects():
				if _overlaps(r):
					h.take_hit(reflect_dmg, vel.normalized(), "reflect", global_position)
					_pop()
					return
	queue_redraw()


func _overlaps(r: Rect2) -> bool:
	var c := Vector2(clampf(global_position.x, r.position.x, r.end.x), clampf(global_position.y, r.position.y, r.end.y))
	return c.distance_to(global_position) <= radius


func _reflect() -> void:
	team = "player"
	homing = 0.0
	life = 3.0
	grav = 0.0
	var spd := maxf(vel.length() * 1.5, 380.0)
	if is_instance_valid(source):
		vel = (source.global_position - global_position).normalized() * spd
	else:
		vel = -vel.normalized() * spd
	color = Palettes.ENERGY_HOT


func _pop() -> void:
	world.fxa.burst(global_position, color, 8, 140, 0.3, 2.5, 0)
	queue_free()


func _draw() -> void:
	var pulse := 1.0 + 0.15 * sin(t * 20.0)
	draw_circle(Vector2.ZERO, radius * 1.9 * pulse, Color(color, 0.18))
	draw_circle(Vector2.ZERO, radius, color)
	draw_circle(Vector2.ZERO, radius * 0.45, Color(1, 1, 1, 0.95))
	if parryable or team == "player":
		draw_arc(Vector2.ZERO, radius + 4.0, t * 6.0, t * 6.0 + PI * 1.4, 12, Color(1, 1, 1, 0.7), 1.5, true)
	var tail := -vel.normalized() * radius * 2.5
	draw_line(Vector2.ZERO, tail, Color(color, 0.5), radius * 0.9, true)
