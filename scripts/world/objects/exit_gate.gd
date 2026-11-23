class_name ExitGate
extends WorldObject
## Archway to the next region. Sealed until the region's guardian has fallen.

var target := 1
var need := ""


func _setup(_m: Dictionary) -> void:
	target = int(params.get("to", 1))
	need = params.get("needs", "")
	add_to_group("interactable")
	world.level.add_light(Vector2(0, -40), Color("ffe8c0"), 240, 0.5, self)


func is_open() -> bool:
	return need == "" or Game.boss_done(need) or Game.flag(need)


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func interact_prompt() -> String:
	return "Travel onward" if is_open() else "Sealed"


func interact() -> void:
	if is_open():
		world.goto_region(target)
	else:
		world.echo_say("It's sealed by the guardian's will. We have to face it first.")


func _draw() -> void:
	var stone := Color("706878")
	draw_rect(Rect2(-34, -76, 12, 92), stone)
	draw_rect(Rect2(22, -76, 12, 92), stone)
	draw_arc(Vector2(0, -76), 28, PI, TAU, 20, stone, 12)
	var a := 0.55 + 0.2 * sin(t * 2.0)
	if is_open():
		draw_colored_polygon(PackedVector2Array([Vector2(-22, 16), Vector2(-22, -76), Vector2(0, -98), Vector2(22, -76), Vector2(22, 16)]), Color(1.0, 0.92, 0.75, a * 0.5))
		for k in 5:
			var ph := fposmod(t * 0.4 + k * 0.2, 1.0)
			draw_circle(Vector2(sin(k * 2.1) * 12.0, 10 - ph * 90.0), 2, Color(1, 1, 1, 1.0 - ph))
	else:
		draw_colored_polygon(PackedVector2Array([Vector2(-22, 16), Vector2(-22, -76), Vector2(0, -98), Vector2(22, -76), Vector2(22, 16)]), Color(0.3, 0.25, 0.4, 0.6))
		draw_line(Vector2(-18, -60), Vector2(18, 0), Color(0.8, 0.4, 1.0, 0.5), 2)
		draw_line(Vector2(18, -60), Vector2(-18, 0), Color(0.8, 0.4, 1.0, 0.5), 2)
