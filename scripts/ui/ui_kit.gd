class_name UiKit
## Shared UI theme and widget helpers: dark glass panels with thin brass lines and diamond
## focus markers, set in Fraunces (titles) and Nunito (body).

const GOLD := Color("e8c890")
const TEXT := Color("e6ddcc")
const DIM := Color("9a927f")
const PANEL := Color(0.04, 0.05, 0.09, 0.9)


static func theme() -> Theme:
	if Game.ui_theme:
		return Game.ui_theme
	var th := Theme.new()
	th.default_font = Game.font_body
	th.default_font_size = 18
	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = 14
	empty.content_margin_right = 14
	empty.content_margin_top = 6
	empty.content_margin_bottom = 6
	var hov := StyleBoxFlat.new()
	hov.bg_color = Color(GOLD, 0.12)
	hov.border_color = Color(GOLD, 0.8)
	hov.border_width_bottom = 2
	hov.corner_radius_top_left = 3
	hov.corner_radius_top_right = 3
	hov.content_margin_left = 14
	hov.content_margin_right = 14
	hov.content_margin_top = 6
	hov.content_margin_bottom = 6
	for st in ["normal", "disabled"]:
		th.set_stylebox(st, "Button", empty)
	for st in ["hover", "focus", "pressed", "hover_pressed"]:
		th.set_stylebox(st, "Button", hov)
	th.set_color("font_color", "Button", TEXT)
	th.set_color("font_hover_color", "Button", Color("fff4d8"))
	th.set_color("font_focus_color", "Button", Color("fff4d8"))
	th.set_color("font_pressed_color", "Button", GOLD)
	th.set_color("font_disabled_color", "Button", Color(DIM, 0.6))
	th.set_color("font_color", "Label", TEXT)
	var panel := StyleBoxFlat.new()
	panel.bg_color = PANEL
	panel.border_color = Color(GOLD, 0.45)
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(6)
	panel.set_content_margin_all(22)
	panel.shadow_color = Color(0, 0, 0, 0.4)
	panel.shadow_size = 12
	th.set_stylebox("panel", "PanelContainer", panel)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.12)
	track.set_corner_radius_all(3)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	th.set_stylebox("slider", "HSlider", track)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(GOLD, 0.7)
	fill.set_corner_radius_all(3)
	th.set_stylebox("grabber_area", "HSlider", fill)
	th.set_stylebox("grabber_area_highlight", "HSlider", fill)
	var sl_focus := StyleBoxFlat.new()
	sl_focus.draw_center = false
	sl_focus.border_color = Color(GOLD, 0.8)
	sl_focus.set_border_width_all(1)
	sl_focus.set_corner_radius_all(4)
	th.set_stylebox("focus", "HSlider", sl_focus)
	th.set_constant("separation", "VBoxContainer", 6)
	Game.ui_theme = th
	return th


static func title(text: String, size := 40, color := GOLD) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", Game.font_title)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


static func label(text: String, size := 17, color := TEXT, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func button(text: String, cb: Callable, size := 20) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(func():
		Audio.play("ui_select", -6)
		cb.call())
	b.focus_entered.connect(func(): Audio.play("ui_move", -12, 0.05))
	b.mouse_entered.connect(func(): b.grab_focus())
	return b


static func panel(min_w := 420.0) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(min_w, 0)
	return p


static func center(c: Control) -> CenterContainer:
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.add_child(c)
	return cc


static func ornament(width := 260.0) -> Control:
	var o := OrnamentLine.new()
	o.custom_minimum_size = Vector2(width, 14)
	return o


static func clear(n: Node) -> void:
	for c in n.get_children():
		c.queue_free()


## Wires up/down focus through a list of controls and focuses the first.
static func chain_focus(list: Array) -> void:
	var ctrls := list.filter(func(c): return c is Control and c.focus_mode != Control.FOCUS_NONE)
	for i in ctrls.size():
		var c: Control = ctrls[i]
		c.focus_neighbor_top = c.get_path_to(ctrls[(i - 1 + ctrls.size()) % ctrls.size()])
		c.focus_neighbor_bottom = c.get_path_to(ctrls[(i + 1) % ctrls.size()])
	if not ctrls.is_empty():
		ctrls[0].call_deferred("grab_focus")


## Puts `content` in `p` inside a scroller that grows to the content's height but never past the
## bottom of the screen, so a long page (credits, controls, upgrades) scrolls instead of spilling off.
static func fit(p: Container, content: Control) -> void:
	var s := FitScroll.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(content)
	p.add_child(s)


class FitScroll extends ScrollContainer:
	func _ready() -> void:
		horizontal_scroll_mode = SCROLL_MODE_DISABLED
		follow_focus = true
		process_mode = Node.PROCESS_MODE_ALWAYS
		for i in 2:  # open at the top even if a button lower down grabbed focus
			await get_tree().process_frame
		scroll_vertical = 0

	func _process(_d: float) -> void:
		if get_child_count() == 0 or not is_visible_in_tree():
			return
		var panel := get_parent() as Control
		var top := 0.0
		var n := panel.get_parent()
		while n is Control and not n is CenterContainer:
			n = n.get_parent()
		if n is Control:
			top = (n as Control).global_position.y
		var chrome := panel.get_combined_minimum_size().y - custom_minimum_size.y  # panel padding
		var room := get_viewport_rect().size.y - top - chrome - 16.0
		var want := maxf(80.0, minf((get_child(0) as Control).get_combined_minimum_size().y, room))
		if absf(custom_minimum_size.y - want) > 0.5:
			custom_minimum_size.y = want
