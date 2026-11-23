class_name PauseMenu
extends CanvasLayer
## Pause: resume, settings/controls, journal (abilities, collectibles, lore), restart from
## the last beacon, return to the title.

var world
var root: Control
var box: VBoxContainer
var panel: PanelContainer
var sub: Control


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UiKit.theme()
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.05, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	visible = false


func open() -> void:
	get_tree().paused = true
	visible = true
	Audio.play("ui_open", -6)
	_main()


func close() -> void:
	visible = false
	get_tree().paused = false
	if sub:
		sub.queue_free()
		sub = null
	Game.save_settings()


func _clear() -> void:
	if sub:
		sub.queue_free()
	sub = null


func _main() -> void:
	_clear()
	panel = UiKit.panel(360)
	box = VBoxContainer.new()
	panel.add_child(box)
	box.add_child(UiKit.title("Paused", 34))
	box.add_child(UiKit.ornament(300))
	var items := []
	items.append(UiKit.button("Resume", close))
	items.append(UiKit.button("Settings", _settings))
	items.append(UiKit.button("Journal", _journal))
	items.append(UiKit.button("Restart from beacon", func():
		close()
		world.request_reload.emit()))
	items.append(UiKit.button("Return to title", func():
		Game.save_game()
		close()
		world.quit_to_menu()))
	for b in items:
		box.add_child(b)
	box.add_child(UiKit.label("%s  ·  %s  ·  %s" % [Story.REGION_CARDS[world.region_index][0], Game.DIFF_NAMES[int(Game.data.difficulty)], Game.format_time(float(Game.data.playtime))], 13, UiKit.DIM, HORIZONTAL_ALIGNMENT_CENTER))
	sub = UiKit.center(panel)
	root.add_child(sub)
	UiKit.chain_focus(items)


func _settings() -> void:
	_clear()
	var s := SettingsPanel.new()
	s.in_game = true
	s.closed.connect(_main)
	sub = UiKit.center(s)
	root.add_child(sub)


func _journal() -> void:
	_clear()
	var p := UiKit.panel(620)
	var v := VBoxContainer.new()
	p.add_child(v)
	v.add_child(UiKit.title("Journal", 30))
	v.add_child(UiKit.ornament(560))
	var ab := []
	for id in Game.ABILITY_ORDER:
		ab.append(Game.ABILITIES[id].name if Game.has_ability(id) else "???")
	v.add_child(UiKit.label("Abilities:  " + ",  ".join(ab), 15))
	var col := Game.data.collected as Array
	var counts := {"shard": 0, "heart": 0, "coil": 0}
	for c in col:
		var parts := String(c).split(":")
		if parts.size() >= 2:
			match parts[1]:
				"$": counts.shard += 1
				"H": counts.heart += 1
				"U": counts.coil += 1
	v.add_child(UiKit.label("Memory Shards %d / %d     Heart Vessels %d / %d     Engine Coils %d / %d     Fragments %d / 4" % [
		counts.shard, Story.LORE.size(), counts.heart, Regions.total("H"), counts.coil, Regions.total("U"), Game.data.bosses.size()], 15, UiKit.GOLD))
	v.add_child(UiKit.label("Aether %d     Deaths %d     Time %s" % [int(Game.data.aether), int(Game.data.deaths), Game.format_time(float(Game.data.playtime))], 14, UiKit.DIM))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(580, 220)
	var lv := VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(lv)
	v.add_child(scroll)
	var any := false
	for r in Regions.COUNT:
		var reg := Regions.get_region(r)
		var p_list: Array = reg.params.get("$", [])
		for i in p_list.size():
			var key: String = p_list[i].get("lore", "")
			var cell := Regions.marker_cell(r, "$", i)
			if Game.is_collected("%s:$:%d:%d" % [reg.id, cell.x, cell.y]) and Story.LORE.has(key):
				lv.add_child(UiKit.label("“" + Story.LORE[key] + "”", 14))
				any = true
	if not any:
		lv.add_child(UiKit.label("No memory shards found yet. They glow violet in hidden corners.", 14, UiKit.DIM))
	var back := UiKit.button("Back", _main, 18)
	v.add_child(back)
	sub = UiKit.center(p)
	root.add_child(sub)
	UiKit.chain_focus([back])


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if sub and sub.get_child(0) is SettingsPanel:
			return
		if panel and sub and sub.get_child(0) == panel:
			close()
		else:
			_main()
