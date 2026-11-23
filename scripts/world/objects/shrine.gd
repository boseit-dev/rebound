class_name Shrine
extends WorldObject
## Ability shrine: grants one Rebound Engine ability when Kael interacts with it.

var ability := ""


func _setup(_m: Dictionary) -> void:
	ability = params.get("ability", "")
	add_to_group("interactable")
	world.level.add_light(Vector2(0, -30), Color("ffe0a0"), 200, 0.6, self)


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func taken() -> bool:
	return Game.has_ability(ability)


func interact_prompt() -> String:
	return "" if taken() else "Attune"


func interact() -> void:
	if taken():
		return
	world.grant_ability(ability, global_position + Vector2(0, -30))


func _draw() -> void:
	var stone := Color("6a6276")
	draw_colored_polygon(PackedVector2Array([Vector2(-22, 16), Vector2(-16, -40), Vector2(0, -54), Vector2(16, -40), Vector2(22, 16)]), stone)
	draw_colored_polygon(PackedVector2Array([Vector2(-12, 16), Vector2(-9, -30), Vector2(0, -40), Vector2(9, -30), Vector2(12, 16)]), stone.darkened(0.4))
	var y := -18.0 + sin(t * 1.8) * 3.0
	if taken():
		draw_circle(Vector2(0, y), 4, Color(0.6, 0.6, 0.7, 0.4))
	else:
		draw_circle(Vector2(0, y), 16 + sin(t * 3.0) * 2.0, Color(1.0, 0.88, 0.6, 0.15))
		draw_arc(Vector2(0, y), 9, t * 2.0, t * 2.0 + 4.8, 16, Color("ffe0a0"), 2.5, true)
		draw_circle(Vector2(0, y), 4, Color.WHITE)
