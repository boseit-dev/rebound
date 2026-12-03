class_name MainMenu
extends Control
## Title screen over a drifting Fallen City sky, with save-slot and difficulty selection.

var main
var bg: Background
var holder: Control
var t := 0.0
var title_draw: Control


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme()
	var bl := CanvasLayer.new()
	bl.layer = -10
	add_child(bl)
	bg = Background.new()
	bg.menu_mode = true
	bg.setup("city", null, 600)
	bl.add_child(bg)
	title_draw = Control.new()
	title_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	title_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_draw.draw.connect(_draw_title)
	add_child(title_draw)
	holder = Control.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(holder)
	_root()


func _process(delta: float) -> void:
	t += delta
	title_draw.queue_redraw()


func _draw_title() -> void:
	var vs := title_draw.size
	var c := Vector2(vs.x * 0.5, vs.y * 0.23)
	var f: Font = Game.font_title
	var s := "REBOUND"
	var size := 82
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	title_draw.draw_arc(c + Vector2(0, -24), 62 + sin(t * 1.5) * 3.0, 0, TAU, 64, Color(Palettes.ENERGY, 0.25), 3, true)
	title_draw.draw_arc(c + Vector2(0, -24), 62 + sin(t * 1.5) * 3.0, t * 0.8, t * 0.8 + 1.4, 24, Color(Palettes.ENERGY_HOT, 0.8), 3, true)
	title_draw.draw_string_outline(f, c + Vector2(-w * 0.5, 4), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 10, Color(0.05, 0.05, 0.12, 0.6))
	title_draw.draw_string(f, c + Vector2(-w * 0.5, 4), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color("fff2dc"))
	var tag := "Every impact is an opportunity to rise again."
	var tw := Game.font_italic.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	title_draw.draw_string(Game.font_italic, c + Vector2(-tw * 0.5, 38), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(1, 0.9, 0.75, 0.85))
	title_draw.draw_string(Game.font_body, Vector2(16, vs.y - 14), "v1.0  ·  a game by Aarush  ·  made with Godot 4.7", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.35))


func _show(c: Control) -> void:
	UiKit.clear(holder)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.offset_top = 150
	cc.add_child(c)
	holder.add_child(cc)


func _root() -> void:
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(300, 0)
	var items := []
	var latest := Game.latest_slot()
	if latest > 0:
		items.append(UiKit.button("Continue", func(): main.continue_game(latest), 24))
	else:
		items.append(UiKit.button("Play", func(): _difficulty(maxi(1, Game.first_free_slot())), 24))
	items.append(UiKit.button("New Game", func(): _slots("new"), 20))
	if latest > 0:
		items.append(UiKit.button("Load Game", func(): _slots("load"), 20))
	items.append(UiKit.button("Settings", _settings, 20))
	items.append(UiKit.button("Credits", _credits, 20))
	if not OS.has_feature("web"):
		items.append(UiKit.button("Quit", func(): get_tree().quit(), 20))
	for b in items:
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(b)
	_show(v)
	UiKit.chain_focus(items)


func _slots(mode: String) -> void:
	var p := UiKit.panel(520)
	var v := VBoxContainer.new()
	UiKit.fit(p, v)
	v.add_child(UiKit.title("Choose a journey" if mode == "new" else "Load a journey", 28))
	v.add_child(UiKit.ornament(460))
	var items := []
	for i in range(1, Game.SLOT_COUNT + 1):
		var d := Game.read_slot(i)
		var txt := "Journey %d — empty" % i
		if not d.is_empty():
			txt = "Journey %d — %s · %s · %s%s" % [i, Story.REGION_CARDS[int(d.region)][0], Game.DIFF_NAMES[int(d.difficulty)], Game.format_time(float(d.playtime)), "  ✓" if d.completed else ""]
		var slot := i
		var b := UiKit.button(txt, func():
			if mode == "load":
				if not d.is_empty():
					main.continue_game(slot)
			elif d.is_empty():
				_difficulty(slot)
			else:
				_confirm_overwrite(slot), 17)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if mode == "load" and d.is_empty():
			b.disabled = true
		v.add_child(b)
		items.append(b)
	var back := UiKit.button("Back", _root, 17)
	v.add_child(back)
	items.append(back)
	_show(p)
	UiKit.chain_focus(items)


func _confirm_overwrite(slot: int) -> void:
	var p := UiKit.panel(440)
	var v := VBoxContainer.new()
	UiKit.fit(p, v)
	v.add_child(UiKit.title("Overwrite Journey %d?" % slot, 24))
	v.add_child(UiKit.label("The saved progress in this slot will be erased.", 15, UiKit.DIM, HORIZONTAL_ALIGNMENT_CENTER))
	var no := UiKit.button("Keep it", func(): _slots("new"), 18)
	var yes := UiKit.button("Overwrite", func():
		Game.delete_slot(slot)
		_difficulty(slot), 18)
	v.add_child(no)
	v.add_child(yes)
	_show(p)
	UiKit.chain_focus([no, yes])


func _difficulty(slot: int) -> void:
	var p := UiKit.panel(520)
	var v := VBoxContainer.new()
	UiKit.fit(p, v)
	v.add_child(UiKit.title("Difficulty", 28))
	v.add_child(UiKit.ornament(460))
	var items := []
	for i in 3:
		var d := i
		var b := UiKit.button(Game.DIFF_NAMES[i], func(): main.start_new(slot, d), 21)
		v.add_child(b)
		v.add_child(UiKit.label(Game.DIFF_BLURB[i], 13, UiKit.DIM, HORIZONTAL_ALIGNMENT_CENTER))
		items.append(b)
	v.add_child(UiKit.label("You can change this any time in Settings.", 12, UiKit.DIM, HORIZONTAL_ALIGNMENT_CENTER))
	var back := UiKit.button("Back", _root, 17)
	v.add_child(back)
	items.append(back)
	_show(p)
	UiKit.chain_focus(items)
	items[1].call_deferred("grab_focus")


func _settings() -> void:
	var s := SettingsPanel.new()
	s.closed.connect(_root)
	_show(s)


func _credits() -> void:
	var p := UiKit.panel(620)
	var v := VBoxContainer.new()
	UiKit.fit(p, v)
	v.add_child(UiKit.title("Credits", 28))
	v.add_child(UiKit.ornament(560))
	for c in Story.CREDITS:
		v.add_child(UiKit.label(c[0], 16, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
		if c[1] != "":
			v.add_child(UiKit.label(c[1], 13, UiKit.DIM, HORIZONTAL_ALIGNMENT_CENTER))
	var back := UiKit.button("Back", _root, 17)
	v.add_child(back)
	_show(p)
	UiKit.chain_focus([back])


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and holder.get_child_count() > 0:
		var inner := holder.get_child(0).get_child(0) if holder.get_child(0).get_child_count() > 0 else null
		if inner is SettingsPanel:
			return
		_root()
