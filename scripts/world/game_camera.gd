class_name GameCamera
extends Camera2D
## Smooth follow with look-ahead, level limits, arena locks, cinematic focus and trauma shake.

var target: Node2D
var bounds := Rect2()
var lock_rect := Rect2() # boss arenas
var focus_point = null # Vector2 during cinematic pans
var trauma := 0.0
var look := Vector2.ZERO
var _pos := Vector2.ZERO
var follow_speed := 6.0
var kick_v := Vector2.ZERO # directional punch on hits; decays fast
var zoom_punch := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	position_smoothing_enabled = false
	ignore_rotation = true


func snap() -> void:
	if target:
		_pos = _clamp(target.global_position)
		global_position = _pos


func _process(delta: float) -> void:
	if get_tree().paused and focus_point == null:
		return
	var goal: Vector2
	if focus_point != null:
		goal = focus_point
	elif target:
		var p := target as Player
		var want := Vector2.ZERO
		if p:
			want.x = p.facing * 70.0 + clampf(p.velocity.x * 0.15, -40, 40)
			if p.velocity.y * p.gdir > 400.0:
				want.y = 70.0 * p.gdir
		look = look.lerp(want, minf(1.0, delta * 2.2))
		goal = target.global_position + look + Vector2(0, -40)
	else:
		return
	_pos = _pos.lerp(_clamp(goal), minf(1.0, delta * follow_speed))
	var off := Vector2.ZERO
	if trauma > 0.0:
		var amt := trauma * trauma * (0.35 if Game.settings.reduce_shake else 1.0)
		off = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 14.0 * amt
		trauma = maxf(0.0, trauma - delta * 1.8)
	off += kick_v
	kick_v = kick_v.lerp(Vector2.ZERO, minf(1.0, delta * 12.0))
	if zoom_punch > 0.0:
		zoom_punch = maxf(0.0, zoom_punch - delta * 0.2)
		zoom = Vector2.ONE * Game.cam_zoom * (1.0 + zoom_punch)
	global_position = _pos + off


func view_size() -> Vector2:
	return get_viewport_rect().size / zoom


func _clamp(p: Vector2) -> Vector2:
	var r := lock_rect if lock_rect.has_area() else bounds
	if not r.has_area():
		return p
	var half := view_size() * 0.5
	var out := p
	out.x = r.get_center().x if r.size.x < half.x * 2.0 else clampf(p.x, r.position.x + half.x, r.end.x - half.x)
	out.y = r.get_center().y if r.size.y < half.y * 2.0 else clampf(p.y, r.position.y + half.y, r.end.y - half.y)
	return out


func kick(dir: Vector2, px: float) -> void:
	if Game.settings.reduce_shake:
		px *= 0.35
	kick_v += dir.normalized() * px


func punch(amount: float) -> void:
	if not Game.settings.reduce_shake:
		zoom_punch = maxf(zoom_punch, amount)


func add_trauma(a: float) -> void:
	trauma = minf(1.0, trauma + a)
