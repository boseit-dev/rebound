class_name RestMenu
extends CanvasLayer
## Resting at an Echo Beacon: spend aether on Rebound Engine upgrades.

var world
var root: Control
var sub: Control


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UiKit.theme()
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.65)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	visible = false


func open() -> void:
	get_tree().paused = true
	visible = true
	Audio.play("ui_open", -6)
	_build()


func close() -> void:
	visible = false
	get_tree().paused = false
	Game.save_game()


func _build() -> void:
	if sub:
		sub.queue_free()
	var p := UiKit.panel(560)
	var v := VBoxContainer.new()
	UiKit.fit(p, v)
	v.add_child(UiKit.title("Echo Beacon", 30))
	v.add_child(UiKit.label("Health restored. Progress saved.", 14, Palettes.ENERGY_HOT, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UiKit.ornament(500))
	v.add_child(UiKit.label("Aether: %d" % int(Game.data.aether), 18, Color("ffe8c0"), HORIZONTAL_ALIGNMENT_CENTER))
	var items := []
	for id in Game.UPGRADES.keys():
		var u: Dictionary = Game.UPGRADES[id]
		var lvl := Game.upgrade_level(id)
		var cost := Game.upgrade_cost(id)
		var row := HBoxContainer.new()
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var lvtxt := " (%d/%d)" % [lvl, u.costs.size()] if u.costs.size() > 1 else ""
		info.add_child(UiKit.label(u.name + lvtxt, 18, UiKit.GOLD))
		info.add_child(UiKit.label(u.desc, 14, UiKit.DIM))
		row.add_child(info)
		var uid: String = id
		var b := UiKit.button("Owned" if cost < 0 else "Buy — %d" % cost, func():
			if Game.buy_upgrade(uid):
				Audio.play("upgrade")
				world.player.energy_changed.emit()
				_build()
			else:
				Audio.play("ui_deny", -4), 17)
		b.disabled = cost < 0 or int(Game.data.aether) < cost
		b.focus_mode = Control.FOCUS_ALL
		row.add_child(b)
		v.add_child(row)
		items.append(b)
	var leave := UiKit.button("Leave", close, 18)
	v.add_child(leave)
	items.append(leave)
	sub = UiKit.center(p)
	root.add_child(sub)
	UiKit.chain_focus(items)


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		close()
