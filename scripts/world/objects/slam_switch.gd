class_name SlamSwitch
extends WorldObject
## Pressure plate pressed by an Impact Slam shockwave (or any hit if params.hit). Opens the nearest gate.

var pressed := false


func _setup(_m: Dictionary) -> void:
	add_to_group("switch")
	pressed = Game.is_collected(uid)
	position.y += 10


func try_press(by_attack: bool) -> void:
	if pressed or (by_attack and not params.get("hit", false)):
		return
	pressed = true
	Game.collect(uid)
	Audio.play("switch")
	world.fxa.ring(global_position, Color("ffd38a"), 40, 0.4, 4)
	var best: Gate = null
	for g in get_tree().get_nodes_in_group("gate"):
		if g.open_t < 0.0 and (best == null or g.rect.get_center().distance_to(global_position) < best.rect.get_center().distance_to(global_position)):
			best = g
	if best:
		world.reveal_point(best.rect.get_center())
		best.open()
	queue_redraw()


func interact_prompt() -> String:
	return ""


func _draw() -> void:
	draw_rect(Rect2(-14, 2, 28, 4), Color("4a4448"))
	var h := 2.0 if pressed else 6.0
	draw_rect(Rect2(-11, 2 - h, 22, h), Color("e0a050") if not pressed else Color("7a6a50"))
	if not pressed:
		draw_polyline(PackedVector2Array([Vector2(-5, -14), Vector2(0, -9), Vector2(5, -14)]), Color(1, 0.85, 0.5, 0.8), 2)
