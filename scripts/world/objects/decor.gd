class_name Decor
extends WorldObject
## Non-interactive set dressing: lamps (l), waterfalls (W) and big landmarks (Y).

var kind := "lamp"
var length := 0.0
var art: Texture2D = null


func _setup(m: Dictionary) -> void:
	var lv: Level = world.level
	match m.ch:
		"l":
			kind = "lamp"
			var col := Color("ffcf8a") if lv.style != "wilds" else Color("8af4ff")
			if lv.style == "core":
				col = Color("ff9af0")
			lv.add_light(Vector2.ZERO, col, 230, 0.8, self)
			var ap := "res://assets/art/%s/props/lamp.png" % lv.rid
			if ResourceLoader.exists(ap):
				art = load(ap)
		"W":
			kind = "fall"
			var y: int = m.cell.y
			while y < lv.h and not lv.is_solid_cell(m.cell.x, y):
				y += 1
			length = (y - m.cell.y) * Level.T + 16
			z_index = -2
		"Y":
			kind = params.get("kind", "statue")
			z_index = -3
			# flat code-drawn landmarks clash with painted backdrops, which already carry the scenery
			if kind in ["tree", "pylon"] and ResourceLoader.exists("res://assets/art/%s/bg_sky.png" % lv.rid):
				queue_free.call_deferred()


func _process(delta: float) -> void:
	t += delta
	if kind == "fall" or kind == "lamp":
		queue_redraw()


func _draw() -> void:
	var lv: Level = world.level
	match kind:
		"lamp":
			if art:  # painted lamp, 48 px per tile, base on the floor line
				var sz := art.get_size() * (float(Level.T) / 48.0)
				draw_texture_rect(art, Rect2(-sz.x * 0.5, 16 - sz.y, sz.x, sz.y), false)
				draw_circle(Vector2(0, 16 - sz.y * 0.77), 9 + sin(t * 9.0) * 0.6, Color(1, 0.85, 0.55, 0.18))
				return
			match lv.style:
				"wilds":
					draw_line(Vector2(0, 16), Vector2(0, -2), Color("5a6a5a"), 2)
					draw_circle(Vector2(0, -6), 6 + sin(t * 2.0), Color("8af4ff"))
					draw_circle(Vector2(0, -6), 3, Color.WHITE)
				"core":
					draw_colored_polygon(PackedVector2Array([Vector2(0, -14), Vector2(6, -4), Vector2(0, 6), Vector2(-6, -4)]), Color("ff9af0"))
				_:
					draw_line(Vector2(0, 16), Vector2(0, -10), Color("3a3030"), 3)
					draw_rect(Rect2(-6, -20, 12, 12), Color("3a3030"))
					draw_rect(Rect2(-4, -18, 8, 8), Color("ffd890").lightened(0.1 * sin(t * 9.0)))
		"fall":
			var w := 26.0
			draw_rect(Rect2(-w * 0.5, -16, w, length), Color(0.75, 0.88, 1.0, 0.35))
			for i in 5:
				var x := -w * 0.5 + 3 + i * 5.0
				var off := fposmod(t * 160.0 + i * 37.0, 40.0)
				var y := -16.0 + off
				while y < length - 16:
					draw_line(Vector2(x, y), Vector2(x, y + 14), Color(1, 1, 1, 0.35), 1.5)
					y += 40.0
			for i in 4:
				var ph := fposmod(t * 1.5 + i * 0.25, 1.0)
				draw_circle(Vector2((i - 1.5) * 9, length - 16 - ph * 10), 5 * (1.0 - ph) + 2, Color(1, 1, 1, 0.4 * (1.0 - ph)))
		"tower":
			var c: Color = lv.pal.rock.darkened(0.45)
			draw_colored_polygon(PackedVector2Array([Vector2(-50, 16), Vector2(-44, -260), Vector2(-20, -300), Vector2(10, -280), Vector2(30, -320), Vector2(46, -240), Vector2(52, 16)]), c)
			for i in 4:
				draw_rect(Rect2(-20 + (i % 2) * 22, -230 + i * 50, 12, 20), Color(1, 0.8, 0.5, 0.25))
		"statue":
			var c: Color = lv.pal.rock.darkened(0.35)
			draw_rect(Rect2(-30, -20, 60, 36), c)
			draw_colored_polygon(PackedVector2Array([Vector2(-18, -20), Vector2(-14, -130), Vector2(0, -150), Vector2(14, -130), Vector2(18, -20)]), c.lightened(0.05))
			draw_circle(Vector2(0, -160), 16, c.lightened(0.05))
			draw_line(Vector2(14, -120), Vector2(46, -170), c.lightened(0.05), 8)
		"gear":
			# slow-turning foundry gear: inked teeth, spoke holes, hub, hot rim light from the furnaces below
			var c := Color("2e262c")
			var o := Vector2(0, -100)
			var pts := PackedVector2Array()
			for i in 56:
				var a := t * 0.2 + PI * i / 28.0
				pts.append(o + Vector2(cos(a), sin(a)) * (120.0 if (i % 4) in [1, 2] else 104.0))
			draw_polyline(pts + PackedVector2Array([pts[0]]), Color("0e0a0c"), 6.0, true)
			draw_colored_polygon(pts, c)
			draw_arc(o, 108, 0.15 * PI, 0.85 * PI, 32, Color(1.0, 0.55, 0.25, 0.55), 6.0, true)
			draw_circle(o, 84, c.lightened(0.06))
			for k in 6:
				var a := t * 0.2 + TAU * k / 6.0
				draw_circle(o + Vector2(cos(a), sin(a)) * 52.0, 17, Color("140e11"))
			draw_circle(o, 24, Color("5a4c52"))
			draw_circle(o, 9, Color("140e11"))
			queue_redraw()
		"tree":
			var c: Color = lv.pal.rock_dark.lightened(0.05)
			draw_colored_polygon(PackedVector2Array([Vector2(-40, 16), Vector2(-24, -200), Vector2(-60, -280), Vector2(0, -250), Vector2(60, -300), Vector2(26, -200), Vector2(44, 16)]), c)
			for i in 6:
				draw_circle(Vector2(-80 + i * 32, -300 - (i % 3) * 30), 50, Color(lv.pal.top, 0.35))
			for i in 8:
				draw_circle(Vector2(-70 + i * 20, -240 - (i % 2) * 40), 2.5, Color(lv.pal.accent, 0.7))
		"pylon":
			draw_colored_polygon(PackedVector2Array([Vector2(-20, 16), Vector2(-8, -220), Vector2(8, -220), Vector2(20, 16)]), Color("2a2044"))
			draw_circle(Vector2(0, -240), 18, Color(1.0, 0.6, 1.0, 0.6))
