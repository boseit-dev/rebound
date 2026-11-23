class_name StoryTrigger
extends WorldObject
## Invisible column that fires a story/tutorial event once. params: event, h (tiles tall, upward).

var event := ""
var rect: Rect2
var fired := false


func _setup(m: Dictionary) -> void:
	event = params.get("event", "")
	var hh := float(params.get("h", 6)) * Level.T
	rect = Rect2(m.pos.x - 16, m.pos.y + 16 - hh, 32, hh)
	fired = params.get("once", true) and Game.flag("ev_" + event)


func _physics_process(_delta: float) -> void:
	if fired:
		return
	if rect.intersects(player().hurt_rect()):
		fired = true
		if params.get("once", true):
			Game.set_flag("ev_" + event)
		world.story_event(event)
