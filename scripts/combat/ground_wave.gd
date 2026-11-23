class_name GroundWave
extends Node2D
## A shockwave that runs along the floor. Jump over it, or perfect-rebound over it for energy.

var world
var dir := 1
var speed := 300.0
var height := 28.0
var dmg := 1
var life := 3.0
var color := Color(1.0, 0.75, 0.4)
var t := 0.0
var _hit := false


static func spawn(w, floor_pos: Vector2, d: int, opts: Dictionary = {}) -> GroundWave:
	var g := GroundWave.new()
	g.world = w
	g.position = floor_pos
	g.dir = d
	for k in opts.keys():
		g.set(k, opts[k])
	w.add_projectile(g)
	return g


func _physics_process(delta: float) -> void:
	t += delta
	life -= delta
	position.x += dir * speed * delta
	var lv: Level = world.level
	var ahead := global_position + Vector2(dir * 10, -8)
	if life <= 0.0 or lv.is_solid_at(ahead) or not (lv.is_solid_at(global_position + Vector2(dir * 10, 6)) or lv.cell_at(global_position + Vector2(dir * 10, 6)) == Level.ONEWAY):
		world.fx.burst(global_position + Vector2(0, -6), color, 6, 120, 0.3, 3, 300)
		queue_free()
		return
	var r := Rect2(global_position + Vector2(-12, -height), Vector2(24, height))
	if not _hit and world.player.hurt_rect().intersects(r):
		if world.player.receive_attack(dmg, global_position - Vector2(dir * 20, 0), false) == 1:
			_hit = true
	if int(t * 30) % 2 == 0:
		world.fx.burst(global_position + Vector2(0, -2), Color(color, 0.7), 1, 60, 0.4, 3, 200, 1.2, -PI / 2)
	queue_redraw()


func _draw() -> void:
	var h := height * (0.85 + 0.15 * sin(t * 40.0))
	var pts := PackedVector2Array([Vector2(-16 * dir, 0), Vector2(-4 * dir, -h * 0.6), Vector2(4 * dir, -h), Vector2(14 * dir, 0)])
	draw_colored_polygon(pts, Color(color, 0.75))
	draw_polyline(PackedVector2Array([Vector2(-4 * dir, -h * 0.6), Vector2(4 * dir, -h), Vector2(14 * dir, 0)]), Color(1, 1, 1, 0.8), 2)
