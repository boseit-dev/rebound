class_name Checkpoint
extends WorldObject
## Echo Beacon: touching it saves, heals and sets the respawn point. Interact to rest and upgrade.

var active := false
var glow := 0.0
var light: PointLight2D


func _setup(_m: Dictionary) -> void:
	add_to_group("interactable")
	add_to_group("checkpoint")
	light = world.level.add_light(Vector2(0, -26), Palettes.ENERGY, 160, 0.25, self)
	active = Game.data.checkpoint == uid


func _process(delta: float) -> void:
	t += delta
	glow = move_toward(glow, 1.0 if active else 0.0, delta * 2.0)
	light.energy = 0.25 + glow * 0.75 + sin(t * 2.0) * 0.05
	if not active and near_player(30) and world.player.state != Player.S.DEAD:
		activate()
	queue_redraw()


func activate() -> void:
	for c in get_tree().get_nodes_in_group("checkpoint"):
		c.active = false
	active = true
	world.on_checkpoint(self)
	world.fxa.ring(global_position + Vector2(0, -26), Palettes.ENERGY, 60, 0.6, 5)
	world.fxa.burst(global_position + Vector2(0, -26), Palettes.ENERGY, 20, 200, 0.8, 3, -50)
	Audio.play("checkpoint")


func interact_prompt() -> String:
	return "Rest"


func interact() -> void:
	if not active:
		activate()
	world.open_rest(self)


func _draw() -> void:
	var stone := Color("5a5466")
	draw_colored_polygon(PackedVector2Array([Vector2(-14, 16), Vector2(-10, 4), Vector2(10, 4), Vector2(14, 16)]), stone)
	draw_rect(Rect2(-6, -10, 12, 14), stone.lightened(0.1))
	draw_line(Vector2(-10, 4), Vector2(10, 4), stone.lightened(0.3), 2)
	var y := -28.0 + sin(t * 2.0) * 3.0
	var c := Palettes.ENERGY.lerp(Color("6a7a8a"), 1.0 - glow)
	draw_circle(Vector2(0, y), 14 + glow * 4, Color(c, 0.12 * (0.3 + glow)))
	draw_colored_polygon(PackedVector2Array([Vector2(0, y - 11), Vector2(7, y), Vector2(0, y + 11), Vector2(-7, y)]), c)
	draw_colored_polygon(PackedVector2Array([Vector2(0, y - 5), Vector2(3, y), Vector2(0, y + 5), Vector2(-3, y)]), Color(1, 1, 1, 0.4 + glow * 0.5))
	for k in 3:
		var a := t * 1.2 + k * TAU / 3.0
		draw_circle(Vector2(cos(a) * 16.0, y + sin(a) * 5.0), 1.6, Color(c, 0.4 + glow * 0.6))
