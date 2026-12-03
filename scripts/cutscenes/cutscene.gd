class_name Cutscene
extends Control
## Painted-in-code cinematics: the opening, the final choice, both endings and the credits.
## Advance with Jump/Attack/Enter; hold Pause to skip.

signal finished

var kind := "opening"
var beats: Array = [] # {shot, text, who}
var idx := 0
var beat_t := 0.0
var t := 0.0
var skip_hold := 0.0
var done := false
var view: Control
var dialogue: DialogueBox
var choice_box: Control
var islands: Array = []
var rng := RandomNumberGenerator.new()
var layers: Array = [] # painted city layers [{tex, f}], back to front
var prev_shot := ""
var shot_t := 0.0 # time since the shot (not the beat) changed, for crossfades


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme()
	rng.seed = 7
	for i in 9:
		islands.append({"x": rng.randf(), "y": rng.randf_range(0.35, 0.8), "w": rng.randf_range(80, 200), "s": rng.randf_range(0.6, 1.4), "towers": rng.randi_range(1, 4)})
	for L in Background.PAINTED.city:
		var path := "res://assets/art/city/bg_%s.png" % L[0]
		if ResourceLoader.exists(path):
			layers.append({"tex": load(path), "f": L[1]})
	view = Control.new()
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.draw.connect(_draw_shot)
	add_child(view)
	match kind:
		"opening":
			beats = Story.OPENING.duplicate()
			Audio.music("opening", 1.0)
		"choice":
			beats = [{"shot": "cradle", "text": ""}]
			Audio.music("core_calm", 1.0)
			_run_choice.call_deferred()
		"ending":
			var e: String = Game.data.ending if Game.data.ending != "" else "rebound"
			var shots: Array = Story.ENDING_SHOTS[e]
			var lines: Array = Story.SCENES["ending_" + e]
			for i in lines.size():
				beats.append({"shot": shots[0] if i < lines.size() - 2 else shots[1], "text": lines[i].text, "who": lines[i].who})
			Audio.music("ending", 1.5)
		"credits":
			beats = [{"shot": "credits", "text": ""}]


func _run_choice() -> void:
	dialogue = DialogueBox.new()
	add_child(dialogue)
	await dialogue.play(Story.SCENES["choice"])
	choice_box = VBoxContainer.new()
	var p := UiKit.panel(560)
	var v := VBoxContainer.new()
	UiKit.fit(p, v)
	v.add_child(UiKit.title("What will the new heart be?", 26))
	v.add_child(UiKit.ornament(500))
	var a := UiKit.button("Restore the old Heart", func(): _choose("restore"), 20)
	v.add_child(a)
	v.add_child(UiKit.label("The islands rise and are held as they were. Echo stays with you.", 13, UiKit.DIM, HORIZONTAL_ALIGNMENT_CENTER))
	var b := UiKit.button("Let the Engine become the Heart", func(): _choose("rebound"), 20)
	v.add_child(b)
	v.add_child(UiKit.label("The world learns to fall and rise. Echo becomes its heart.", 13, UiKit.DIM, HORIZONTAL_ALIGNMENT_CENTER))
	var cc := UiKit.center(p)
	cc.offset_top = -40
	add_child(cc)
	choice_box = cc
	UiKit.chain_focus([a, b])


func _choose(e: String) -> void:
	Game.data.ending = e
	Game.save_game()
	choice_box.queue_free()
	_finish()


func _finish() -> void:
	if done:
		return
	done = true
	finished.emit()


func _process(delta: float) -> void:
	t += delta
	beat_t += delta
	shot_t += delta
	view.queue_redraw()
	if done or kind == "choice":
		return
	if Input.is_action_pressed("pause"):
		skip_hold += delta
		if skip_hold > 0.8:
			_finish()
			return
	else:
		skip_hold = 0.0
	var dur := 30.0 if kind == "credits" else 6.5
	var pressed := beat_t > 0.6 and (Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("attack") or Input.is_action_just_pressed("ui_accept"))
	if beat_t > dur or pressed:
		idx += 1
		beat_t = 0.0
		if idx >= beats.size():
			_finish()
		elif beats[idx].shot == "sundering":
			Audio.play("sundering")


func _draw_shot() -> void:
	var vs := view.size
	if idx >= beats.size():
		view.draw_rect(Rect2(Vector2.ZERO, vs), Color.BLACK)
		return
	var b: Dictionary = beats[idx]
	var shot: String = b.shot
	if shot != prev_shot:
		prev_shot = shot
		shot_t = 0.0
	var tint := Color.WHITE
	var drop := 0.0
	match shot:
		"sundering":
			tint = Color(0.85, 0.42, 0.45)
			drop = beat_t * beat_t * 9.0
		"falling":
			tint = Color(0.6, 0.3, 0.38)
			drop = 220.0 + beat_t * 70.0
		"kael", "restore_b":
			tint = Color(0.28, 0.32, 0.58)
		"heart":
			tint = Color(0.8, 0.72, 0.7)
		"restore_a":
			drop = 120.0 - beat_t * 24.0
		"rebound_a", "rebound_b", "credits":
			drop = sin(t * 0.8) * 10.0
	var painted := not layers.is_empty() and shot != "cradle"
	match shot:
		"golden", "heart", "restore_a", "restore_b":
			_sky(vs, [Color("1d2650"), Color("7a5a8c"), Color("f0a070"), Color("ffd8a0")] if shot != "restore_b" else [Color("070a1a"), Color("141c3a"), Color("26305a"), Color("3a3a6a")])
		"sundering", "falling":
			_sky(vs, [Color("05050c"), Color("1a0c20"), Color("401830"), Color("6a2a30")])
		"kael":
			_sky(vs, [Color("050812"), Color("101a34"), Color("1e2a4a"), Color("2a3050")])
		"cradle":
			_sky(vs, [Color("07040f"), Color("170c2c"), Color("341a5a"), Color("5b2a78")])
		"rebound_a", "rebound_b", "credits":
			_sky(vs, [Color("1a2a5a"), Color("4a6aa0"), Color("e8b080"), Color("ffe0b0")])
	if painted: # drawn over the flat gradient, which stays as the fallback
		_painted(vs, tint, drop)
	match shot:
		"golden":
			_heart_orb(Vector2(vs.x * 0.5, vs.y * 0.22), 46, 0.0, true)
			if not painted:
				_islands(vs, 0.0, true, true)
			for i in 30:
				var ph := fposmod(t * 0.08 + i * 0.033, 1.0)
				view.draw_circle(Vector2(fposmod(i * 97.0, vs.x), vs.y * (1.0 - ph)), 2.2, Color(1.0, 0.7, 0.35, 0.8 * sin(ph * PI)))
		"heart":
			var c := Vector2(vs.x * 0.5, vs.y * 0.42)
			for i in 7:
				var a := -PI * 0.1 - i * PI * 0.8 / 6.0 + PI
				view.draw_line(c, c + Vector2(cos(a), -sin(a) * -1.0) * vs.x, Color(0.9, 0.8, 0.6, 0.35), 3)
			_heart_orb(c, 110 + beat_t * 6.0, clampf((beat_t - 2.5) / 3.0, 0, 1), true)
		"sundering":
			var c := Vector2(vs.x * 0.5, vs.y * 0.35)
			var k := beat_t
			if k < 0.4:
				var a := (0.35 if Game.settings.reduce_flash else 1.0) * (1.0 - k / 0.4)
				view.draw_rect(Rect2(Vector2.ZERO, vs), Color(1, 0.95, 0.9, a))
			for i in 26:
				var ang := i * 2.4
				var d := k * (90.0 + (i % 5) * 40.0)
				var p := c + Vector2(cos(ang), sin(ang)) * d + Vector2(0, k * k * 20.0)
				var s := 10.0 - (i % 4) * 2.0
				view.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s), p + Vector2(s * 0.6, 0), p + Vector2(0, s), p + Vector2(-s * 0.6, 0)]), Color(1.0, 0.75, 0.5, maxf(0.0, 1.0 - k / 6.0)))
			if not painted:
				_islands(vs, k * 14.0, false, false)
		"falling":
			if not painted:
				_islands(vs, 60.0 + beat_t * 50.0, false, false)
			for i in 40:
				var x := fposmod(i * 61.0, vs.x)
				var y := fposmod(i * 37.0 + t * 400.0, vs.y)
				view.draw_line(Vector2(x, y), Vector2(x, y - 30), Color(1, 0.8, 0.7, 0.25), 1.5)
		"kael":
			view.draw_circle(Vector2(vs.x * 0.7, vs.y * 0.2), 3.0 * maxf(0.0, 1.0 - beat_t / 4.0), Color(1, 0.9, 0.7))
			view.draw_colored_polygon(PackedVector2Array([Vector2(0, vs.y * 0.72), Vector2(vs.x * 0.46, vs.y * 0.7), Vector2(vs.x * 0.52, vs.y * 0.78), Vector2(vs.x * 0.4, vs.y), Vector2(0, vs.y)]), Color("0e1220"))
			_kael(Vector2(vs.x * 0.4, vs.y * 0.705), 3.0)
		"cradle":
			var c := Vector2(vs.x * 0.5, vs.y * 0.4)
			view.draw_arc(c, 90, 0, TAU, 64, Color(1, 0.7, 1, 0.4), 4, true)
			for i in 4:
				var a := t * 0.4 + i * TAU / 4.0
				var p := c + Vector2(cos(a), sin(a) * 0.5) * 140.0
				view.draw_circle(p, 18, Color(1, 0.7, 1, 0.15))
				view.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -14), p + Vector2(8, 0), p + Vector2(0, 14), p + Vector2(-8, 0)]), Color("e8d0ff"))
			view.draw_colored_polygon(PackedVector2Array([Vector2(0, vs.y * 0.82), Vector2(vs.x, vs.y * 0.82), Vector2(vs.x, vs.y), Vector2(0, vs.y)]), Color("1a1030"))
			_kael(Vector2(vs.x * 0.5, vs.y * 0.82), 2.2)
		"restore_a":
			_heart_orb(Vector2(vs.x * 0.5, vs.y * 0.2), 54, 0.0, true)
			if not painted:
				_islands(vs, -beat_t * 20.0, true, true)
		"restore_b":
			_heart_orb(Vector2(vs.x * 0.5, vs.y * 0.24), 54, 0.0, true)
			var c := Vector2(vs.x * 0.5, vs.y * 0.24)
			view.draw_polyline(PackedVector2Array([c + Vector2(-8, -40), c + Vector2(4, -14), c + Vector2(-4, 6), c + Vector2(8, 30)]), Color(1, 1, 1, 0.5 + 0.4 * sin(t * 3.0)), 2)
			if not painted:
				_islands(vs, 0.0, true, true)
		"rebound_a", "rebound_b":
			var c := Vector2(vs.x * 0.5, vs.y * 0.3)
			var r := 160.0 + beat_t * 8.0
			view.draw_arc(c, r, 0, TAU, 96, Color(Palettes.ENERGY, 0.5), 5, true)
			view.draw_arc(c, r, t * 0.4, t * 0.4 + TAU * 0.3, 40, Color(Palettes.ENERGY_HOT, 0.9), 5, true)
			view.draw_circle(c, 14 + sin(t * 2.0) * 2.0, Color("d8b070"))
			view.draw_circle(c + Vector2(3, 0), 6, Palettes.ENERGY)
			if not painted:
				_islands(vs, sin(t * 0.8) * 16.0, true, false)
			if shot == "rebound_b":
				view.draw_colored_polygon(PackedVector2Array([Vector2(0, vs.y * 0.78), Vector2(vs.x * 0.36, vs.y * 0.76), Vector2(vs.x * 0.4, vs.y * 0.84), Vector2(vs.x * 0.3, vs.y), Vector2(0, vs.y)]), Color("2a2a3a"))
				_kael(Vector2(vs.x * 0.33, vs.y * 0.765), 2.5)
		"credits":
			if not painted:
				_islands(vs, sin(t * 0.5) * 10.0, true, false)
			var y := vs.y + 40 - beat_t * 34.0
			for c in Story.CREDITS:
				_caption(Vector2(vs.x * 0.5, y), c[0], 26, Game.font_title, Color("fff2dc"))
				if c[1] != "":
					_caption(Vector2(vs.x * 0.5, y + 28), c[1], 15, Game.font_body, Color(1, 0.92, 0.8, 0.85))
				y += 92
			if y < -40:
				_finish()
	_vignette(vs)
	# letterbox bars slide in at the start
	var bar := 38.0 * clampf(t * 1.5, 0, 1)
	view.draw_rect(Rect2(0, 0, vs.x, bar), Color.BLACK)
	view.draw_rect(Rect2(0, vs.y - bar, vs.x, bar), Color.BLACK)
	if shot_t < 0.6: # fade through black when the shot changes
		view.draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 1.0 - shot_t / 0.6))
	var text: String = b.get("text", "")
	if text != "":
		var a := clampf(beat_t * 1.5, 0, 1)
		view.draw_polygon(PackedVector2Array([Vector2(0, vs.y - 170), Vector2(vs.x, vs.y - 170), Vector2(vs.x, vs.y), Vector2(0, vs.y)]),
			PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.8 * a), Color(0, 0, 0, 0.8 * a)]))
		var who: String = b.get("who", "")
		var f: Font = Game.font_italic if who == "" else Game.font_body
		var lines := EchoBot._wrap(f, text, 21, minf(760.0, vs.x - 60))
		var y0 := vs.y - 64 - (lines.size() - 1) * 14
		if who != "":
			_caption(Vector2(vs.x * 0.5, y0 - 30), Story.SPEAKERS[who].name, 16, Game.font_title, Color(Story.SPEAKERS[who].color, a))
		var left := int(beat_t * 55.0) # typewriter: characters shown so far
		for i in lines.size():
			var ln: String = lines[i]
			var full_w := f.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
			var shown := ln.substr(0, clampi(left, 0, ln.length()))
			left -= ln.length() + 1
			if shown != "": # anchored to the full line's left edge so text doesn't slide while typing
				var lp := Vector2(vs.x * 0.5 - full_w * 0.5, y0 + i * 28)
				view.draw_string_outline(f, lp, shown, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, 6, Color(0, 0, 0, a * 0.5))
				view.draw_string(f, lp, shown, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color(1, 0.96, 0.9, a))
	if kind != "choice":
		view.draw_string(Game.font_body, Vector2(16, vs.y - 12), "%s next   ·   hold %s to skip" % [Game.key_name("jump"), Game.key_name("pause")], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.35))
	if skip_hold > 0.0:
		view.draw_arc(Vector2(vs.x - 30, vs.y - 30), 12, -PI / 2, -PI / 2 + TAU * skip_hold / 0.8, 20, Color(1, 1, 1, 0.8), 3)


func _caption(p: Vector2, s: String, size: int, f: Font, c: Color) -> void:
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	view.draw_string_outline(f, p - Vector2(w * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(0, 0, 0, c.a * 0.5))
	view.draw_string(f, p - Vector2(w * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)


func _painted(vs: Vector2, tint: Color, drop: float) -> void:
	# the level's painted layers, drifting slowly sideways; nearer layers drop further when the world falls
	for i in layers.size():
		var tex: Texture2D = layers[i].tex
		var f: float = layers[i].f
		var sc := vs.y / tex.get_height() * 1.08
		var w := tex.get_width() * sc
		var h := tex.get_height() * sc
		var y := -vs.y * 0.04 + drop * f * 2.5
		if f == 0.0:
			view.draw_texture_rect(tex, Rect2(0, -vs.y * 0.04, vs.x, h), false, tint)
			continue
		var x := -fposmod(t * 70.0 * f, w)
		while x < vs.x:
			view.draw_texture_rect(tex, Rect2(x, y, w, h), false, tint)
			x += w


func _vignette(vs: Vector2) -> void:
	var dk := Color(0, 0, 0, 0.55)
	var cl := Color(0, 0, 0, 0)
	var e := vs.x * 0.22
	view.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(e, 0), Vector2(e, vs.y), Vector2(0, vs.y)]), PackedColorArray([dk, cl, cl, dk]))
	view.draw_polygon(PackedVector2Array([Vector2(vs.x - e, 0), Vector2(vs.x, 0), Vector2(vs.x, vs.y), Vector2(vs.x - e, vs.y)]), PackedColorArray([cl, dk, dk, cl]))


func _sky(vs: Vector2, cols: Array) -> void:
	for i in 3:
		var y0 := vs.y * i / 3.0
		var y1 := vs.y * (i + 1) / 3.0
		view.draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(vs.x, y0), Vector2(vs.x, y1), Vector2(0, y1)]), PackedColorArray([cols[i], cols[i], cols[i + 1], cols[i + 1]]))


func _heart_orb(c: Vector2, r: float, crack: float, lit: bool) -> void:
	for k in [2.4, 1.7, 1.25]:
		view.draw_circle(c, r * k, Color(1.0, 0.8, 0.5, 0.06 if lit else 0.02))
	view.draw_circle(c, r, Color("ffd890") if lit else Color("6a5a70"))
	view.draw_circle(c, r * 0.6, Color("fff4dc"))
	view.draw_arc(c, r * 1.15, t * 0.3, t * 0.3 + 5.0, 48, Color(1, 0.9, 0.7, 0.6), 3, true)
	if crack > 0.0:
		var pts := PackedVector2Array([c + Vector2(-r * 0.1, -r), c + Vector2(r * 0.15, -r * 0.4), c + Vector2(-r * 0.12, r * 0.1), c + Vector2(r * 0.2, r * 0.6)])
		var n := 1 + int(crack * 3.0)
		view.draw_polyline(pts.slice(0, n + 1), Color(0.3, 0.1, 0.2, 0.9), 3)


func _islands(vs: Vector2, drop: float, lit: bool, towers: bool) -> void:
	for i in islands.size():
		var d: Dictionary = islands[i]
		var x: float = d.x * vs.x
		var y: float = d.y * vs.y + drop * d.s
		var w: float = d.w
		var col := Color("3a3550") if not lit else Color("4a4060")
		var pts := PackedVector2Array([Vector2(x - w / 2, y), Vector2(x + w / 2, y), Vector2(x + w * 0.3, y + w * 0.3), Vector2(x, y + w * 0.6), Vector2(x - w * 0.3, y + w * 0.3)])
		view.draw_colored_polygon(pts, col)
		view.draw_line(Vector2(x - w / 2, y), Vector2(x + w / 2, y), Color("6a9a5a") if lit else Color("3a4a3a"), 3)
		if towers:
			for k: int in int(d.towers):
				var tx := x - w * 0.35 + k * w * 0.22
				var th := 30.0 + (k * 17 % 40)
				view.draw_rect(Rect2(tx, y - th, 14, th), col.lightened(0.08))
				view.draw_rect(Rect2(tx + 4, y - th + 8, 6, 6), Color(1, 0.8, 0.5, 0.8))


func _kael(feet: Vector2, s: float) -> void:
	# hooded, cloaked silhouette with a warm rim light, blowing scarf and the Engine's glow
	var c := Color("0a0c16")
	var P := func(pts: Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for q in pts:
			out.append(feet + q * s)
		return out
	var sway := sin(t * 1.6) * 1.2
	for lx in [-3.5, 1.5]:
		view.draw_rect(Rect2(feet + Vector2(lx, -9) * s, Vector2(2.6, 9) * s), c)
	var cloak: PackedVector2Array = P.call([Vector2(-8 - sway, -5), Vector2(-6, -20), Vector2(-3, -25), Vector2(4, -25), Vector2(6.5, -19), Vector2(9 - sway, -4), Vector2(4, -7), Vector2(0, -5.5), Vector2(-4, -7)])
	var hood: PackedVector2Array = P.call([Vector2(-6, -26), Vector2(-5, -32), Vector2(-1, -36), Vector2(4, -35), Vector2(6, -30), Vector2(5, -25), Vector2(-3, -24)])
	for poly in [cloak, hood]:
		view.draw_colored_polygon(poly, c)
		view.draw_polyline(poly + PackedVector2Array([poly[0]]), Color(1, 0.78, 0.6, 0.22), 1.2 * s * 0.5, true)
	var sc := PackedVector2Array()
	for i in 9:
		sc.append(feet + Vector2(-2 - i * 4.0, -24 + sin(t * 3.0 + i * 0.7) * (1.0 + i * 0.3) - i * 0.6) * s)
	view.draw_polyline(sc, Palettes.SCARF, 2.4 * s, true)
	var core := feet + Vector2(1.5, -17) * s
	for k in 3:
		view.draw_circle(core, (3.0 + k * 3.0) * s, Color(Palettes.ENERGY, 0.18 / (k + 1)))
	view.draw_circle(core, 1.8 * s, Palettes.ENERGY)
