class_name Hud
extends CanvasLayer
## In-game HUD drawn directly: hearts, Rebound cells, ability glyphs, chain meter, aether,
## interaction prompts, boss bar, title cards, banners and the modal ability card.

signal card_closed

var world
var draw_node: Control
var t := 0.0
var card_title := ""
var card_sub := ""
var card_t := -1.0
var boss_ref: Boss
var boss_vis := 0.0
var boss_trail := 0.0 # lagging "damage taken" segment of the boss bar
var boss_card := ["", ""]
var boss_card_t := -1.0
var toast_text := ""
var toast_t := 0.0
var banner_title := ""
var banner_body := ""
var banner_t := 0.0
var ability_id := ""
var ability_t := -1.0
var shown_hp := -1.0 # snaps to real HP on the first frame
var combo_show := 0.0


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	draw_node = Control.new()
	draw_node.set_anchors_preset(Control.PRESET_FULL_RECT)
	draw_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	draw_node.draw.connect(_draw_hud)
	add_child(draw_node)


func _process(delta: float) -> void:
	t += delta
	card_t = card_t - delta if card_t > 0.0 else card_t
	boss_card_t = boss_card_t - delta if boss_card_t > 0.0 else boss_card_t
	toast_t -= delta
	banner_t -= delta
	boss_vis = move_toward(boss_vis, 1.0 if is_instance_valid(boss_ref) else 0.0, delta * 2.0)
	boss_trail = move_toward(boss_trail, float(boss_ref.hp) / boss_ref.max_hp if is_instance_valid(boss_ref) else 0.0, delta * 0.25)
	var p: Player = world.player
	shown_hp = float(p.hp) if shown_hp < 0.0 else move_toward(shown_hp, p.hp, delta * 12.0)
	combo_show = move_toward(combo_show, 1.0 if p.combo >= 2 else 0.0, delta * 5.0)
	if ability_t >= 0.0:
		ability_t += delta
		if ability_t > 0.6 and (Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("attack") or Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("ui_accept")):
			ability_t = -1.0
			get_tree().paused = false
			Audio.play("ui_select", -6)
			card_closed.emit()
	draw_node.queue_redraw()


func region_card(a: String, b: String) -> void:
	card_title = a
	card_sub = b
	card_t = 4.5


func boss_title(a: String, b: String) -> void:
	boss_card = [a, b]
	boss_card_t = 3.0


func show_boss(b: Boss) -> void:
	boss_ref = b


func hide_boss() -> void:
	boss_ref = null


func toast(s: String) -> void:
	toast_text = s
	toast_t = 3.0


func banner(a: String, b: String) -> void:
	banner_title = a
	banner_body = b
	banner_t = 4.0


func ability_card(id: String) -> void:
	ability_id = id
	ability_t = 0.0
	get_tree().paused = true
	await card_closed


# ---------------------------------------------------------------- drawing

func _text(pos: Vector2, s: String, size: int, col: Color, font: Font = null, align := HORIZONTAL_ALIGNMENT_LEFT, _width := -1.0, outline := true) -> void:
	var f := font if font else Game.font_body
	var p := pos
	if align != HORIZONTAL_ALIGNMENT_LEFT:
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		p.x -= w * (0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else 1.0)
	if outline:
		draw_node.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0, 0, 0, col.a * 0.55))
	draw_node.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _wrap(s: String, size: int, max_w: float) -> Array:
	var out := []
	var cur := ""
	for word in s.split(" ", false):
		var trial := word if cur == "" else cur + " " + word
		if cur != "" and Game.font_body.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > max_w:
			out.append(cur)
			cur = word
		else:
			cur = trial
	if cur != "":
		out.append(cur)
	return out


func _draw_hud() -> void:
	var vs := draw_node.size
	var p: Player = world.player
	var n := draw_node
	# hearts
	var hearts := int(ceil(p.hp_max / float(Game.HEART)))
	# backing plate (design bible: slate panel with a thin gold edge)
	var pw := maxf(hearts * 36.0, Game.max_cells() * 30.0 if p.engine_on() else 0.0) + 28.0
	var plate_h := 124.0 if p.engine_on() else 56.0
	var plate := PackedVector2Array([Vector2(10, 10), Vector2(pw, 10), Vector2(pw + 16, 26), Vector2(pw + 16, plate_h), Vector2(26, plate_h), Vector2(10, plate_h - 16)])
	n.draw_colored_polygon(plate, Color(0.08, 0.09, 0.15, 0.55))
	n.draw_polyline(plate + PackedVector2Array([plate[0]]), Color(UiKit.GOLD, 0.45), 1.5, true)
	for i in hearts:
		var c := Vector2(34 + i * 36, 34)
		var fill := clampf((shown_hp - i * Game.HEART) / Game.HEART, 0, 1)
		_heart(c, 1.5, Color(0.1, 0.06, 0.08, 0.7), true)
		if fill > 0.0:
			_heart(c, 1.5, Color("ff6a6a") if fill >= 1.0 else Color("ff9a8a"), false, fill)
		_heart(c, 1.5, Color(1, 0.9, 0.85, 0.7), true, 1.0, true)
	# rebound cells
	if p.engine_on():
		var cells := Game.max_cells()
		var e := p.energy
		var oc := p.overcharged()
		for i in cells:
			var c := Vector2(34 + i * 30, 72)
			var f := clampf((e - i * Game.CELL) / Game.CELL, 0, 1)
			var pts := _hex(c, 12)
			n.draw_colored_polygon(pts, Color(0.05, 0.1, 0.16, 0.8))
			if f > 0.0:
				var col := Palettes.OVERCHARGE if oc else Palettes.ENERGY
				var inner := _hex(c, 12.0 * (0.35 + 0.65 * f))
				n.draw_colored_polygon(inner, Color(col, 0.5 + 0.5 * f))
				if f >= 1.0:
					n.draw_circle(c, 15 + sin(t * 4.0 + i) * 1.5, Color(col, 0.12))
					n.draw_colored_polygon(_hex(c, 4), Color(1, 1, 1, 0.85))
			n.draw_polyline(pts + PackedVector2Array([pts[0]]), Color(Palettes.ENERGY, 0.75), 1.5, true)
		# ability glyphs
		var x := 22.0
		for id in Game.ABILITY_ORDER:
			if not Game.has_ability(id):
				continue
			var ready := true
			if id in ["bounce", "recover"]:
				ready = e >= Game.CELL
			elif id == "overcharge":
				ready = e >= p.max_energy() - 1.0 or oc
			var gc := Vector2(x + 12, 104)
			n.draw_circle(gc, 12, Color(0.05, 0.08, 0.12, 0.75))
			n.draw_arc(gc, 12, 0, TAU, 20, Color(UiKit.GOLD, 0.8 if ready else 0.25), 1.5, true)
			_glyph(id, gc, Color(1, 1, 1, 0.95) if ready else Color(1, 1, 1, 0.3), 1.2)
			x += 30.0
	# aether + objective
	var ae := str(int(Game.data.aether))
	n.draw_colored_polygon(PackedVector2Array([Vector2(vs.x - 30, 20), Vector2(vs.x - 24, 28), Vector2(vs.x - 30, 36), Vector2(vs.x - 36, 28)]), Color("ffd98a"))
	_text(Vector2(vs.x - 44, 34), ae, 18, Color("ffe8c0"), Game.font_bold, HORIZONTAL_ALIGNMENT_RIGHT, 0)
	var obj: String = world.region.get("objective", "")
	if Game.boss_done(world.region.get("boss", "")):
		obj = world.region.get("objective_after", "Find the way onward.")
	if obj != "":
		# quest plate: readable on any background, gold tick marks it as the current goal
		var ow := Game.font_body.get_string_size(obj, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var orr := Rect2(vs.x - ow - 40, 44, ow + 28, 22)
		n.draw_rect(orr, Color(0.05, 0.06, 0.1, 0.62))
		n.draw_rect(Rect2(orr.position, Vector2(3, orr.size.y)), UiKit.GOLD)
		n.draw_colored_polygon(PackedVector2Array([orr.position + Vector2(12, 7), orr.position + Vector2(16, 11), orr.position + Vector2(12, 15), orr.position + Vector2(8, 11)]), Color(UiKit.GOLD, 0.9))
		_text(Vector2(vs.x - 20, 60), obj, 13, Color(1, 0.97, 0.9, 0.92), Game.font_body, HORIZONTAL_ALIGNMENT_RIGHT, 0, false)
	if Game.settings.show_timer:
		_text(Vector2(vs.x - 20, 78), Game.format_time(float(Game.data.playtime)), 13, Color(1, 1, 1, 0.55), Game.font_body, HORIZONTAL_ALIGNMENT_RIGHT, 0)
	# chain meter
	if combo_show > 0.01:
		var a := combo_show
		var cx := vs.x - 30
		_text(Vector2(cx, 120), "×%d" % maxi(p.combo, 2), 30, Color(Palettes.OVERCHARGE, a), Game.font_title, HORIZONTAL_ALIGNMENT_RIGHT, 0)
		_text(Vector2(cx, 138), "CHAIN", 12, Color(1, 1, 1, 0.7 * a), Game.font_bold, HORIZONTAL_ALIGNMENT_RIGHT, 0)
		n.draw_rect(Rect2(cx - 70, 146, 70 * clampf(p.combo_t / 2.6, 0, 1), 3), Color(Palettes.OVERCHARGE, 0.8 * a))
		if p.combo >= 5:
			_text(Vector2(cx, 164), "+%d%% energy%s" % [mini(p.combo, 10) * 5, "  +1 dmg" if p.combo >= 10 else ""], 11, Color(1, 1, 1, 0.55 * a), Game.font_body, HORIZONTAL_ALIGNMENT_RIGHT, 0)
	# interaction prompt
	var it = world.interactable
	if it and not world.input_locked():
		var sp: Vector2 = draw_node.get_viewport().get_canvas_transform() * (it.global_position + Vector2(0, -56))
		var label := "%s  %s" % [Game.key_name("interact"), it.interact_prompt()]
		var w := Game.font_bold.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var r := Rect2(sp - Vector2(w * 0.5 + 10, 16), Vector2(w + 20, 24))
		n.draw_rect(r, Color(0.04, 0.05, 0.09, 0.85))
		n.draw_rect(r, Color(UiKit.GOLD, 0.6), false, 1)
		_text(sp + Vector2(-w * 0.5, 1), label, 14, Color("fff2d0"), Game.font_bold, HORIZONTAL_ALIGNMENT_LEFT, -1, false)
	# boss bar
	if boss_vis > 0.01:
		var b := boss_ref
		var bw := minf(350.0, vs.x - 80) # top centre, between the hearts and the quest line: arena floors sit at the screen bottom
		var bx := (vs.x - bw) * 0.5
		var by := 40.0
		var a := boss_vis
		var ratio := 0.0
		var nm := ""
		var phases := []
		if is_instance_valid(b):
			ratio = float(b.hp) / b.max_hp
			nm = b.display_name
			phases = b.phase_at
		# name flanked by gold rules
		var nw := Game.font_title.get_string_size(nm.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		_text(Vector2(vs.x * 0.5, by - 12), nm.to_upper(), 17, Color(UiKit.GOLD, a), Game.font_title, HORIZONTAL_ALIGNMENT_CENTER, 0)
		for sd in [-1.0, 1.0]:
			var x0: float = vs.x * 0.5 + sd * (nw * 0.5 + 12)
			n.draw_line(Vector2(x0, by - 18), Vector2(x0 + sd * 90, by - 18), Color(UiKit.GOLD, 0.5 * a), 1.5)
		# framed bar: damage first flashes white, then a pale trail drains after the real value
		boss_trail = ratio if boss_trail < ratio else boss_trail
		n.draw_rect(Rect2(bx - 4, by - 4, bw + 8, 18), Color(0.03, 0.03, 0.06, 0.8 * a))
		n.draw_rect(Rect2(bx, by, bw * boss_trail, 10), Color(1, 0.92, 0.8, 0.75 * a))
		n.draw_rect(Rect2(bx, by, bw * ratio, 10), Color(0.78, 0.2, 0.2, a))
		n.draw_rect(Rect2(bx, by, bw * ratio, 4), Color(1, 0.5, 0.42, a))
		n.draw_rect(Rect2(bx - 4, by - 4, bw + 8, 18), Color(UiKit.GOLD, 0.7 * a), false, 1.5)
		for ex in [bx - 4, bx + bw + 4]:
			n.draw_colored_polygon(PackedVector2Array([Vector2(ex, by - 3), Vector2(ex + 7, by + 5), Vector2(ex, by + 13), Vector2(ex - 7, by + 5)]), Color(UiKit.GOLD, a))
		for ph in phases:
			var px: float = bx + bw * float(ph)
			n.draw_line(Vector2(px, by), Vector2(px, by + 10), Color(0, 0, 0, 0.6 * a), 2)
			n.draw_colored_polygon(PackedVector2Array([Vector2(px, by - 9), Vector2(px + 4, by - 5), Vector2(px, by - 1), Vector2(px - 4, by - 5)]), Color(UiKit.GOLD, a))
	# region card
	if card_t > 0.0:
		var a := clampf(minf(card_t, 4.5 - card_t) * 1.5, 0, 1)
		_text(Vector2(vs.x * 0.5, vs.y * 0.3), card_title, 44, Color(1, 0.96, 0.88, a), Game.font_title, HORIZONTAL_ALIGNMENT_CENTER, 0)
		_text(Vector2(vs.x * 0.5, vs.y * 0.3 + 30), card_sub, 17, Color(UiKit.GOLD, a * 0.9), Game.font_italic, HORIZONTAL_ALIGNMENT_CENTER, 0)
		var lw := 200.0 * a
		n.draw_line(Vector2(vs.x * 0.5 - lw, vs.y * 0.3 + 44), Vector2(vs.x * 0.5 + lw, vs.y * 0.3 + 44), Color(UiKit.GOLD, a * 0.6), 1)
	if boss_card_t > 0.0:
		var a := clampf(minf(boss_card_t, 3.0 - boss_card_t) * 2.0, 0, 1)
		n.draw_rect(Rect2(0, vs.y * 0.62, vs.x, 86), Color(0, 0, 0, 0.45 * a))
		_text(Vector2(vs.x * 0.5, vs.y * 0.62 + 46), boss_card[0].to_upper(), 40, Color(1, 0.92, 0.85, a), Game.font_title, HORIZONTAL_ALIGNMENT_CENTER, 0)
		_text(Vector2(vs.x * 0.5, vs.y * 0.62 + 72), boss_card[1], 16, Color(UiKit.GOLD, a), Game.font_italic, HORIZONTAL_ALIGNMENT_CENTER, 0)
	if toast_t > 0.0:
		var a := clampf(toast_t * 2.0, 0, 1)
		_text(Vector2(24, vs.y - 24), toast_text, 14, Color(Palettes.ENERGY_HOT, a), Game.font_body)
	if banner_t > 0.0:
		var a := clampf(minf(banner_t, 4.0 - banner_t) * 3.0, 0, 1)
		# box grows to fit the wrapped body text
		var lines := _wrap(banner_body, 14, 560.0)
		var bw := Game.font_title.get_string_size(banner_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		for ln in lines:
			bw = maxf(bw, Game.font_body.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x)
		bw += 48.0
		var r := Rect2(vs.x * 0.5 - bw * 0.5, 120, bw, 44 + lines.size() * 19)
		n.draw_rect(r, Color(0.04, 0.05, 0.09, 0.85 * a))
		n.draw_rect(r, Color(UiKit.GOLD, 0.6 * a), false, 1)
		_text(Vector2(vs.x * 0.5, 146), banner_title, 22, Color(UiKit.GOLD, a), Game.font_title, HORIZONTAL_ALIGNMENT_CENTER, 0)
		for li in lines.size():
			_text(Vector2(vs.x * 0.5, 170 + li * 19), lines[li], 14, Color(1, 1, 1, 0.85 * a), Game.font_body, HORIZONTAL_ALIGNMENT_CENTER, 0)
	if ability_t >= 0.0:
		_ability_card(vs)
	_key_strip(vs)


func _ability_card(vs: Vector2) -> void:
	var n := draw_node
	var a := clampf(ability_t * 3.0, 0, 1)
	var info: Dictionary = Game.ABILITIES[ability_id]
	n.draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.55 * a))
	var c := vs * 0.5
	n.draw_circle(c + Vector2(0, -70), 46 + sin(t * 3.0) * 3.0, Color(Palettes.ENERGY, 0.12 * a))
	n.draw_arc(c + Vector2(0, -70), 34, 0, TAU, 40, Color(UiKit.GOLD, a), 2, true)
	_glyph(ability_id, c + Vector2(0, -70), Color(1, 1, 1, a), 2.6)
	_text(c + Vector2(0, -2), "NEW ABILITY", 13, Color(Palettes.ENERGY, a), Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, 0)
	_text(c + Vector2(0, 34), info.name, 36, Color(1, 0.96, 0.88, a), Game.font_title, HORIZONTAL_ALIGNMENT_CENTER, 0)
	var lines := EchoBot._wrap(Game.font_body, Story.fmt(info.desc), 17, 520)
	for i in lines.size():
		_text(c + Vector2(0, 66 + i * 22), lines[i], 17, Color(1, 1, 1, 0.85 * a), Game.font_body, HORIZONTAL_ALIGNMENT_CENTER, 0)
	var key := "Key: " + Game.key_name(info.action)
	if ability_id == "slam":
		key = "Keys: %s + %s (in mid-air)" % [Game.key_name("down"), Game.key_name("attack")]
	elif ability_id == "recover":
		key = "Key: %s (in mid-air, out of jumps)" % Game.key_name("jump")
	_text(c + Vector2(0, 72 + lines.size() * 22 + 12), key, 15, Color(UiKit.GOLD, a), Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, 0)
	if ability_t > 0.6:
		_text(c + Vector2(0, vs.y * 0.5 - 30), "Press %s to continue" % Game.key_name("jump"), 13, Color(1, 1, 1, 0.5 + 0.3 * sin(t * 4.0)), Game.font_body, HORIZONTAL_ALIGNMENT_CENTER, 0)


func _key_strip(vs: Vector2) -> void:
	# always-on reminder of the controls; ability keys appear once that ability is unlocked
	var parts := [["%s/%s" % [Game.key_name("move_left"), Game.key_name("move_right")], "move"], [Game.key_name("jump"), "jump"], [Game.key_name("attack"), "attack"]]
	for pair in [["dash", "dash"], ["parry", "parry"], ["bounce", "rebound"]]:
		if Game.has_ability(pair[0]):
			parts.append([Game.key_name(pair[1]), Game.ABILITIES[pair[0]].name.to_lower() if pair[0] == "bounce" else pair[0]])
	parts.append([Game.key_name("interact"), "use"])
	parts.append(["Esc", "help"])
	# keycap chips, laid out right to left; during a boss fight the bar owns the bottom edge,
	# so the strip moves under the quest line
	var f := Game.font_body
	var y := (88.0 if not Game.settings.show_timer else 104.0) if boss_ref else vs.y - 12.0
	var x := vs.x - 14.0
	parts.reverse()
	for pr in parts:
		var lw := f.get_string_size(pr[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		x -= lw
		_text(Vector2(x, y), pr[1], 11, Color(1, 1, 1, 0.6), f, HORIZONTAL_ALIGNMENT_LEFT, -1, true)
		var kw := maxf(16.0, Game.font_bold.get_string_size(pr[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 8)
		x -= kw + 4
		var kr := Rect2(x, y - 12, kw, 16)
		draw_node.draw_rect(kr, Color(0.05, 0.06, 0.1, 0.7))
		draw_node.draw_rect(kr, Color(UiKit.GOLD, 0.55), false, 1)
		_text(Vector2(kr.get_center().x, y), pr[0], 11, Color(1, 0.95, 0.82, 0.95), Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, 0, false)
		x -= 14.0


func _hex(c: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 6:
		var a := PI / 6 + i * PI / 3
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	return pts


func _heart(c: Vector2, s: float, col: Color, base: bool, fill := 1.0, outline := false) -> void:
	var pts := PackedVector2Array()
	for i in 30:
		var a := TAU * i / 30.0
		var x := 16.0 * pow(sin(a), 3)
		var y := -(13.0 * cos(a) - 5.0 * cos(2 * a) - 2.0 * cos(3 * a) - cos(4 * a))
		pts.append(c + Vector2(x, y) * 0.62 * s)
	if outline:
		draw_node.draw_polyline(pts + PackedVector2Array([pts[0]]), col, 1.2, true)
		return
	if fill >= 1.0 or base:
		draw_node.draw_colored_polygon(pts, col)
	else:
		var clipped := Geometry2D.clip_polygons(pts, PackedVector2Array([c + Vector2(-20 + 40 * fill, -20), c + Vector2(30, -20), c + Vector2(30, 20), c + Vector2(-20 + 40 * fill, 20)]))
		for poly in clipped:
			draw_node.draw_colored_polygon(poly, col)


## Small shape glyphs so each ability is recognisable without relying on colour.
func _glyph(id: String, c: Vector2, col: Color, s := 1.0) -> void:
	var n := draw_node
	match id:
		"bounce":
			n.draw_polyline(PackedVector2Array([c + Vector2(-5, 3) * s, c + Vector2(0, -3) * s, c + Vector2(5, 3) * s]), col, 2 * s)
			n.draw_polyline(PackedVector2Array([c + Vector2(-5, 7) * s, c + Vector2(0, 1) * s, c + Vector2(5, 7) * s]), Color(col, col.a * 0.6), 1.5 * s)
		"parry":
			n.draw_arc(c + Vector2(-2, 0) * s, 6 * s, -1.2, 1.2, 10, col, 2 * s)
			n.draw_circle(c + Vector2(-4, 0) * s, 1.8 * s, col)
		"dash":
			n.draw_line(c + Vector2(-6, 0) * s, c + Vector2(5, 0) * s, col, 2 * s)
			n.draw_polyline(PackedVector2Array([c + Vector2(1, -4) * s, c + Vector2(6, 0) * s, c + Vector2(1, 4) * s]), col, 2 * s)
		"slam":
			n.draw_line(c + Vector2(0, -6) * s, c + Vector2(0, 3) * s, col, 2 * s)
			n.draw_line(c + Vector2(-6, 6) * s, c + Vector2(6, 6) * s, col, 2 * s)
		"recover":
			n.draw_arc(c, 5 * s, PI, TAU, 10, col, 2 * s)
			n.draw_line(c, c + Vector2(0, -6) * s, col, 1.5 * s)
		"overcharge":
			n.draw_polyline(PackedVector2Array([c + Vector2(1, -7) * s, c + Vector2(-3, 1) * s, c + Vector2(2, 1) * s, c + Vector2(-1, 7) * s]), col, 2 * s)
