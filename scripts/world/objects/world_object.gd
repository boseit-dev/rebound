class_name WorldObject
extends Node2D
## Base for placed objects. `uid` is stable per region + map position, used for persistence.

var world
var params: Dictionary = {}
var uid := ""
var t := 0.0


func setup(w, m: Dictionary) -> void:
	world = w
	params = m.params
	position = m.pos
	uid = "%s:%s:%d:%d" % [w.level.rid, m.ch, m.cell.x, m.cell.y]
	_setup(m)


func _setup(_m: Dictionary) -> void:
	pass


func player() -> Player:
	return world.player


func near_player(r: float) -> bool:
	return world.player.global_position.distance_to(global_position) < r


## Interactables override these; the HUD shows the prompt when Kael is close.
func interact_prompt() -> String:
	return ""


func interact() -> void:
	pass
