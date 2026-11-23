class_name Npc
extends WorldObject
## A survivor Kael can talk to. Lines come from Story.NPCS.

var npc_id := ""
var look := 1


func _setup(_m: Dictionary) -> void:
	npc_id = params.get("npc", "")
	add_to_group("interactable")
	world.level.add_light(Vector2(0, -10), Color("ffd8a0"), 140, 0.4, self)


func _process(delta: float) -> void:
	t += delta
	look = 1 if world.player.global_position.x > global_position.x else -1
	queue_redraw()


func interact_prompt() -> String:
	return "Talk"


func interact() -> void:
	world.talk_npc(npc_id)


func _draw() -> void:
	var info: Dictionary = Story.NPCS.get(npc_id, {})
	var col: Color = info.get("color", Color("8a6a5a"))
	draw_set_transform(Vector2(0, 16), 0, Vector2(look, 1))
	var b := sin(t * 2.0) * 0.6
	draw_colored_polygon(PackedVector2Array([Vector2(-9, 0), Vector2(-7, -22 + b), Vector2(7, -22 + b), Vector2(9, 0)]), col)
	draw_circle(Vector2(1, -28 + b), 6.5, Color("e8c0a0") if npc_id != "tamsin" else Color("c89a7a"))
	draw_colored_polygon(PackedVector2Array([Vector2(-7, -27 + b), Vector2(-5, -35 + b), Vector2(5, -35 + b), Vector2(8, -29 + b), Vector2(2, -31 + b)]), col.darkened(0.3))
	draw_circle(Vector2(4, -28 + b), 1.2, Color("2a1a1a"))
	if info.has("staff"):
		draw_line(Vector2(9, -30), Vector2(10, 0), Color("6a4a30"), 2)
		draw_circle(Vector2(9, -32), 3, Color("ffd38a"))
	draw_set_transform(Vector2.ZERO)
