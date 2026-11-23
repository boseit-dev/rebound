class_name EchoBot
extends Node2D
## Echo, the little mechanical companion. Floats beside Kael, comments in speech bubbles.

var player: Player
var vel := Vector2.ZERO
var t := 0.0
var bubble := ""
var bubble_t := 0.0
var light: PointLight2D


func _ready() -> void:
	z_index = 20
	light = player.level.add_light(Vector2.ZERO, Palettes.ENERGY, 90, 0.45, self)
	global_position = player.global_position + Vector2(-20, -40)


func say(text: String, dur := 3.0) -> void:
	bubble = text
	bubble_t = dur
	Audio.play("echo_chirp", -8, 0.15)


func _process(delta: float) -> void:
	t += delta
	bubble_t -= delta
	visible = Game.flag("engine")
	var goal := player.global_position + Vector2(-player.facing * 24.0, -40.0 * player.gdir) + Vector2(sin(t * 1.7) * 4.0, sin(t * 2.3) * 5.0)
	var d := goal - global_position
	vel = vel.lerp(d * 7.0, minf(1.0, delta * 6.0))
	global_position += vel * delta
	if d.length() > 400.0:
		global_position = goal
	queue_redraw()


func _draw() -> void:
	var look := Vector2(player.facing * 1.6, 0)
	draw_circle(Vector2.ZERO, 9.0, Color(Palettes.ENERGY, 0.12))
	draw_colored_polygon(PackedVector2Array([Vector2(-7, -2), Vector2(-13, -6 + sin(t * 9.0) * 2.0), Vector2(-9, 2)]), Color("c8a060"))
	draw_colored_polygon(PackedVector2Array([Vector2(7, -2), Vector2(13, -6 + sin(t * 9.0 + 1.0) * 2.0), Vector2(9, 2)]), Color("c8a060"))
	draw_circle(Vector2.ZERO, 7.0, Color("d8b070"))
	draw_arc(Vector2.ZERO, 7.0, 0, TAU, 18, Color("8a6a3a"), 1.5)
	draw_circle(look, 3.6, Color("1a2030"))
	draw_circle(look, 2.2, Palettes.ENERGY)
	draw_circle(look + Vector2(0.6, -0.8), 0.7, Color.WHITE)
	draw_line(Vector2(0, -7), Vector2(0, -11), Color("8a6a3a"), 1.5)
	draw_circle(Vector2(0, -12), 1.6, Palettes.ENERGY_HOT)
	if bubble_t > 0.0 and bubble != "":
		var f: Font = Game.font_body
		var size := 13
		var maxw := 220.0
		var lines := _wrap(f, bubble, size, maxw)
		var w := 0.0
		for l in lines:
			w = maxf(w, f.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
		var h := lines.size() * 16.0 + 10.0
		var a := clampf(bubble_t * 3.0, 0, 1)
		var box := Rect2(Vector2(-w * 0.5 - 8, -24 - h), Vector2(w + 16, h))
		draw_rect(box, Color(0.06, 0.08, 0.14, 0.85 * a))
		draw_rect(box, Color(Palettes.ENERGY, 0.6 * a), false, 1.5)
		draw_colored_polygon(PackedVector2Array([Vector2(-5, -24), Vector2(5, -24), Vector2(0, -17)]), Color(0.06, 0.08, 0.14, 0.85 * a))
		for i in lines.size():
			draw_string(f, Vector2(-w * 0.5, -24 - h + 18 + i * 16), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0.9, 0.97, 1.0, a))


static func _wrap(f: Font, s: String, size: int, maxw: float) -> Array:
	var out := []
	var cur := ""
	for word in s.split(" "):
		var test := word if cur == "" else cur + " " + word
		if f.get_string_size(test, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > maxw and cur != "":
			out.append(cur)
			cur = word
		else:
			cur = test
	if cur != "":
		out.append(cur)
	return out
