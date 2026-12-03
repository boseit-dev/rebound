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


var _help_direct := false # help opened straight from the game (first run): Esc returns to the game


func open(page := "") -> void:
	_help_direct = page == "help"
	get_tree().paused = true
	visible = true
	Audio.play("ui_open", -6)
	if page == "help":
		_help()
	else:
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
	_help_direct = false
	_clear()
	panel = UiKit.panel(360)
	box = VBoxContainer.new()
	UiKit.fit(panel, box)
	box.add_child(UiKit.title("Paused", 34))
	box.add_child(UiKit.ornament(300))
	var items := []
	items.append(UiKit.button("Resume", close))
	items.append(UiKit.button("How to play", _help))
	items.append(UiKit.button("Settings", _settings))
	items.append(UiKit.button("Journal", _journal))
	items.append(UiKit.button("Restart level", func():
		close()
		Game.data.checkpoint = ""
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


func _help() -> void:
	_clear()
	var k := func(a: String) -> String: return "[" + Game.key_name(a) + "]"
	var p := UiKit.panel(860)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 6)
	p.add_child(outer)
	outer.add_child(UiKit.title("How to play", 26))
	outer.add_child(UiKit.ornament(800))
	# the sections scroll (wheel, drag or arrow keys) so the page always fits the screen
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(820, 372)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(sc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	sc.add_child(v)
	var sections := [
		["GOAL", "Head right (east) through the Fallen City to the Sentinel's arena and defeat the Iron Sentinel. The quest line in the top-right corner always says what to do next."],
		["CONTROLS", "%s %s move    %s jump (hold = higher; jump into a wall to wall-jump)\n%s or left click: attack    %s + %s in the air: strike down and bounce off enemies and spikes\n%s dash    %s or right click: parry    %s Super Bounce    %s talk / use    Esc pause\nDash, parry and Super Bounce unlock as you play; their keys light up at the bottom of the screen." % [k.call("move_left"), k.call("move_right"), k.call("jump"), k.call("attack"), k.call("down"), k.call("attack"), k.call("dash"), k.call("parry"), k.call("rebound"), k.call("interact")]],
		["DODGE", "Spikes and lava.  Touching enemies.  Glowing shots (or parry them back at the shooter).  Red / orange flashing marks on the ground: an attack lands there next, so move away.  Falling off the world."],
		["FIND", "Beacons (glowing posts): heal you.  Violet memory shards in hidden corners.  Heart vessels: one more heart.  Cracked walls (pale, glowing cracks): hit or dash into them to open secret rooms.  Gold sparks from enemies and pots."],
		["HEARTS", "Each hit costs a heart. Lose them all and the whole level starts again from the beginning. Things you have already found stay found."],
	]
	for sct in sections:
		v.add_child(UiKit.label(sct[0], 14, UiKit.GOLD))
		var l := UiKit.label(sct[1], 14)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 800
		v.add_child(l)
	var back := UiKit.button("Got it", close, 18)
	outer.add_child(back)
	sub = UiKit.center(p)
	root.add_child(sub)
	back.grab_focus.call_deferred()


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
	UiKit.fit(p, v)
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
		if (panel and sub and sub.get_child(0) == panel) or _help_direct:
			close()
		else:
			_main()
