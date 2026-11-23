class_name DialogueBox
extends CanvasLayer
## Typewriter dialogue with speaker names and small drawn portraits. Runs while the tree is
## paused. Jump/Attack/Interact/Enter advances; holding Pause skips the whole scene.

signal finished

const CPS := 52.0
var lines: Array = []
var idx := 0
var shown := 0.0
var active := false
var view: Control
var t := 0.0
var skip_hold := 0.0
var guard := 0.0


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	view = Control.new()
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.draw.connect(_draw_box)
	add_child(view)
	visible = false


func play(l: Array) -> void:
	lines = l
	idx = 0
	shown = 0.0
	active = true
	visible = true
	skip_hold = 0.0
	guard = 0.2
	await finished


func _current() -> String:
	return Story.fmt(String(lines[idx].text))


func _process(delta: float) -> void:
	if not active:
		return
	t += delta
	var full := _current()
	shown = minf(shown + delta * CPS, full.length())
	if Input.is_action_pressed("pause"):
		skip_hold += delta
		if skip_hold > 0.8:
			_end()
			return
	else:
		skip_hold = 0.0
	guard -= delta
	if guard <= 0.0 and (Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("attack") or Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("ui_accept")):
		if shown < full.length():
			shown = full.length()
		else:
			idx += 1
			Audio.play("ui_move", -10)
			if idx >= lines.size():
				_end()
				return
			shown = 0.0
	if int(shown) % 3 == 1 and shown < full.length():
		Audio.play("blip", -20, 0.1, 1.2 if lines[idx].who == "echo" else 0.9)
	view.queue_redraw()


func _end() -> void:
	active = false
	visible = false
	finished.emit()


func _draw_box() -> void:
	if not active or idx >= lines.size():
		return
	var vs := view.size
	var line: Dictionary = lines[idx]
	var who: String = line.get("who", "")
	var spk: Dictionary = Story.SPEAKERS.get(who, Story.SPEAKERS[""])
	var w := minf(760.0, vs.x - 40)
	var r := Rect2((vs.x - w) * 0.5, vs.y - 168, w, 140)
	view.draw_rect(r, Color(0.04, 0.05, 0.09, 0.9))
	view.draw_rect(r, Color(UiKit.GOLD, 0.45), false, 1)
	for cx in [r.position.x, r.end.x]:
		view.draw_colored_polygon(PackedVector2Array([Vector2(cx, r.position.y - 5), Vector2(cx + 5, r.position.y), Vector2(cx, r.position.y + 5), Vector2(cx - 5, r.position.y)]), UiKit.GOLD)
	var tx := r.position.x + 24
	if who != "":
		_portrait(who, r.position + Vector2(54, 70), spk.color)
		tx = r.position.x + 108
	var title: String = line.get("title", spk.name)
	if title != "":
		view.draw_string(Game.font_title, Vector2(tx, r.position.y + 32), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, spk.color if who != "" else UiKit.GOLD)
	var font: Font = Game.font_body if who != "" else Game.font_italic
	var txt := _current().substr(0, int(shown))
	var wrapped := EchoBot._wrap(font, txt, 17, r.end.x - tx - 24)
	for i in wrapped.size():
		view.draw_string(font, Vector2(tx, r.position.y + 60 + i * 23), wrapped[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.94, 0.91, 0.85))
	if shown >= _current().length():
		var a := 0.5 + 0.5 * sin(t * 5.0)
		var p := r.end - Vector2(22, 18)
		view.draw_colored_polygon(PackedVector2Array([p + Vector2(-6, -4), p + Vector2(6, -4), p + Vector2(0, 3)]), Color(UiKit.GOLD, a))
	view.draw_string(Game.font_body, Vector2(r.position.x, r.end.y + 18), "Hold %s to skip" % Game.key_name("pause"), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.35))


func _portrait(who: String, c: Vector2, col: Color) -> void:
	view.draw_circle(c, 36, Color(col, 0.12))
	view.draw_arc(c, 36, 0, TAU, 40, Color(col, 0.7), 1.5, true)
	match who:
		"echo":
			view.draw_circle(c, 18, Color("d8b070"))
			view.draw_circle(c + Vector2(3, 0), 9, Color("1a2030"))
			view.draw_circle(c + Vector2(3, 0), 6, Palettes.ENERGY)
			view.draw_circle(c + Vector2(5, -2), 2, Color.WHITE)
			view.draw_line(c + Vector2(0, -18), c + Vector2(0, -27), Color("8a6a3a"), 2)
			view.draw_circle(c + Vector2(0, -28), 3, Palettes.ENERGY_HOT)
		"orrin":
			view.draw_circle(c, 20, Color(0.8, 0.7, 1.0, 0.4))
			view.draw_circle(c + Vector2(0, -4), 12, Color(0.9, 0.85, 1.0, 0.6))
			view.draw_rect(Rect2(c + Vector2(-9, -6), Vector2(18, 4)), Color(1, 1, 1, 0.7))
		_:
			var skin := Color("f1c9a2") if who != "tamsin" else Color("c89a7a")
			view.draw_colored_polygon(PackedVector2Array([c + Vector2(-26, 34), c + Vector2(-18, 14), c + Vector2(18, 14), c + Vector2(26, 34)]), Color("2e4466") if who == "kael" else col.darkened(0.4))
			view.draw_circle(c + Vector2(0, -4), 16, skin)
			var hood := Color("33476b") if who == "kael" else col.darkened(0.25)
			view.draw_colored_polygon(PackedVector2Array([c + Vector2(-19, 4), c + Vector2(-18, -14), c + Vector2(-4, -24), c + Vector2(14, -20), c + Vector2(19, -8), c + Vector2(8, -12), c + Vector2(-8, -8), c + Vector2(-10, 10)]), hood)
			view.draw_circle(c + Vector2(6, -4), 2.2, Color("1e1a26"))
			if who == "kael":
				view.draw_line(c + Vector2(-16, 14), c + Vector2(16, 12), Palettes.SCARF, 6)
