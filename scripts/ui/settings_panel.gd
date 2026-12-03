class_name SettingsPanel
extends PanelContainer
## Audio, accessibility, difficulty and key rebinding. Used by the main and pause menus.

signal closed

var body: VBoxContainer
var waiting_action := ""
var waiting_btn: Button
var in_game := false
var page := "main"


func _ready() -> void:
	theme = UiKit.theme()
	custom_minimum_size = Vector2(520, 0)
	process_mode = Node.PROCESS_MODE_ALWAYS
	body = VBoxContainer.new()
	UiKit.fit(self, body)
	_build()


func _build() -> void:
	UiKit.clear(body)
	var focusables := []
	if page == "main":
		body.add_child(UiKit.title("Settings", 30))
		body.add_child(UiKit.ornament(460))
		for k in [["master", "Master volume"], ["music", "Music"], ["sfx", "Sound effects"]]:
			var row := HBoxContainer.new()
			var l := UiKit.label(k[1], 17)
			l.custom_minimum_size = Vector2(170, 0)
			row.add_child(l)
			var s := HSlider.new()
			s.min_value = 0
			s.max_value = 1
			s.step = 0.05
			s.value = float(Game.settings[k[0]])
			s.custom_minimum_size = Vector2(260, 24)
			s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var key: String = k[0]
			s.value_changed.connect(func(v):
				Game.settings[key] = v
				Game.save_settings()
				Audio.play("ui_move", -8))
			row.add_child(s)
			body.add_child(row)
			focusables.append(s)
		if Game.slot > 0:
			var db := UiKit.button("", func(): pass, 18)
			db.pressed.connect(func():
				Game.data.difficulty = (int(Game.data.difficulty) + 1) % 3
				db.text = "Difficulty: %s" % Game.DIFF_NAMES[int(Game.data.difficulty)]
				Game.save_game())
			db.text = "Difficulty: %s" % Game.DIFF_NAMES[int(Game.data.difficulty)]
			body.add_child(db)
			focusables.append(db)
		for k in [["reduce_shake", "Reduced camera shake"], ["reduce_flash", "Reduced flashing"], ["show_timer", "Show play time"], ["fullscreen", "Fullscreen"]]:
			var key: String = k[0]
			var label: String = k[1]
			var b := UiKit.button("", func(): pass, 18)
			b.text = "%s: %s" % [label, "On" if Game.settings[key] else "Off"]
			b.pressed.connect(func():
				Game.set_setting(key, not bool(Game.settings[key]))
				b.text = "%s: %s" % [label, "On" if Game.settings[key] else "Off"])
			body.add_child(b)
			focusables.append(b)
		var cb := UiKit.button("Controls…", func():
			page = "controls"
			_build(), 18)
		body.add_child(cb)
		focusables.append(cb)
		var back := UiKit.button("Back", func(): closed.emit(), 18)
		body.add_child(back)
		focusables.append(back)
	else:
		body.add_child(UiKit.title("Controls", 30))
		body.add_child(UiKit.ornament(460))
		var grid := GridContainer.new()
		grid.columns = 2
		body.add_child(grid)
		for a in Game.REBINDABLE:
			var al := UiKit.label(Game.ACTIONS[a].label, 16, UiKit.DIM)
			al.autowrap_mode = TextServer.AUTOWRAP_OFF  # wrapping labels collapse to one letter in a grid
			al.custom_minimum_size.x = 200
			grid.add_child(al)
			var action: String = a
			var b := UiKit.button(Game.key_name(a), func(): pass, 16)
			b.pressed.connect(func():
				waiting_action = action
				waiting_btn = b
				b.text = "Press a key…")
			grid.add_child(b)
			focusables.append(b)
		body.add_child(UiKit.label("Mouse: left = attack, right = parry.  Gamepad supported.  Slam = %s + %s in the air." % [Game.key_name("down"), Game.key_name("attack")], 13, UiKit.DIM))
		var rb := UiKit.button("Reset to defaults", func():
			Game.reset_binds()
			_build(), 17)
		body.add_child(rb)
		focusables.append(rb)
		var back := UiKit.button("Back", func():
			page = "main"
			_build(), 17)
		body.add_child(back)
		focusables.append(back)
	UiKit.chain_focus(focusables)
	body.get_parent().set_deferred("scroll_vertical", 0)  # each page opens at its top


func _input(event: InputEvent) -> void:
	if waiting_action == "" or not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		if event.physical_keycode != KEY_ESCAPE:
			Game.rebind(waiting_action, event.physical_keycode)
		waiting_action = ""
		_build.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and waiting_action == "" and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if page == "controls":
			page = "main"
			_build()
		else:
			closed.emit()
