class_name TileChunk
extends Node2D
## Draws a 16x16 block of tiles once (Godot caches the draw list). Each biome has its own
## surface, edge and inner treatments so terrain reads as handcrafted rather than boxes.

const T := Level.T
var level: Level
var origin: Vector2i


func _draw() -> void:
	var lv := level
	var p: Dictionary = lv.pal
	for y in range(origin.y, mini(origin.y + Level.CH, lv.h)):
		for x in range(origin.x, mini(origin.x + Level.CH, lv.w)):
			var t := lv.cell(x, y)
			if lv.painted and (t == Level.SOLID or t == Level.ONEWAY):
				continue # drawn by the painted terrain
			match t:
				Level.SOLID, Level.CRACKED:
					_solid(x, y, p, t == Level.CRACKED)
				Level.BOUNCE:
					if not lv.painted:
						_solid(x, y, p, false)
					_bounce(x, y, p)
				Level.RICOCHET:
					_ricochet(x, y, p)
				Level.ONEWAY:
					_oneway(x, y, p)
				Level.SPIKE:
					_spike(x, y, p)


func _exposed(x: int, y: int) -> bool:
	var c := level.cell(x, y)
	return not (c in Level.SOLIDISH)


func _solid(x: int, y: int, p: Dictionary, cracked: bool) -> void:
	var h := Level.hash2(x, y)
	var et := _exposed(x, y - 1)
	var eb := _exposed(x, y + 1)
	var el := _exposed(x - 1, y)
	var er := _exposed(x + 1, y)
	var depth := 0
	while depth < 5 and not _exposed(x, y - depth - 1):
		depth += 1
	var base: Color = p.rock.lerp(p.rock_dark, minf(1.0, depth / 4.0) * 0.85)
	base = base.lightened((h - 0.5) * 0.06)
	var o := Vector2(x * T, y * T)
	var c := 7.0
	var pts := PackedVector2Array()
	# chamfer corners where two sides are exposed
	pts.append(o + (Vector2(0, c) if et and el else Vector2.ZERO))
	if et and el:
		pts.append(o + Vector2(c, 0))
	pts.append(o + (Vector2(T - c, 0) if et and er else Vector2(T, 0)))
	if et and er:
		pts.append(o + Vector2(T, c))
	pts.append(o + (Vector2(T, T - c) if eb and er else Vector2(T, T)))
	if eb and er:
		pts.append(o + Vector2(T - c, T))
	pts.append(o + (Vector2(c, T) if eb and el else Vector2(0, T)))
	if eb and el:
		pts.append(o + Vector2(0, T - c))
	draw_colored_polygon(pts, base)
	_inner(x, y, o, p, base, depth, h)
	var edge: Color = p.edge
	if el:
		draw_line(o + Vector2(1, 4 if et else 0), o + Vector2(1, T - (4 if eb else 0)), base.darkened(0.35), 2)
	if er:
		draw_line(o + Vector2(T - 1, 4 if et else 0), o + Vector2(T - 1, T - (4 if eb else 0)), base.darkened(0.45), 2)
	if eb:
		draw_line(o + Vector2(4 if el else 0, T - 1), o + Vector2(T - (4 if er else 0), T - 1), base.darkened(0.5), 2)
		_underside(x, y, o, p, h)
	if et:
		draw_line(o + Vector2(5 if el else 0, 1), o + Vector2(T - (5 if er else 0), 1), edge, 2)
		_surface(x, y, o, p, h, el, er)
	if cracked:
		# breakable cue: paler block, deep cracks with a warm glow showing through
		draw_colored_polygon(pts, Color(p.edge.lerp(base, 0.35)))
		var glow := Color(1.0, 0.72, 0.35, 0.55)
		var cc := base.darkened(0.6)
		var a := PackedVector2Array([o + Vector2(6, 3), o + Vector2(14, 12), o + Vector2(10, 19), o + Vector2(19, 29)])
		var b := PackedVector2Array([o + Vector2(27, 5), o + Vector2(18, 14), o + Vector2(25, 23)])
		for ln in [a, b]:
			draw_polyline(ln, glow, 5)
			draw_polyline(ln, cc, 2)
		draw_rect(Rect2(o + Vector2(2, 2), Vector2(T - 4, T - 4)), Color(cc, 0.6), false, 2.0)


func _inner(x: int, y: int, o: Vector2, p: Dictionary, base: Color, depth: int, h: float) -> void:
	var line := Color(base.darkened(0.3), 0.55)
	match level.style:
		"city":
			# coursed masonry, offset every other row
			draw_line(o + Vector2(0, 16), o + Vector2(T, 16), line, 1)
			var off := 16 if y % 2 == 0 else 0
			draw_line(o + Vector2(off, 0), o + Vector2(off, 16), line, 1)
			draw_line(o + Vector2((off + 16) % 32, 16), o + Vector2((off + 16) % 32, 32), line, 1)
			if h > 0.8:
				draw_rect(Rect2(o + Vector2(4, 19), Vector2(9, 9)), Color(base.lightened(0.08), 0.6))
		"depths":
			draw_rect(Rect2(o + Vector2(2, 2), Vector2(T - 4, T - 4)), line, false, 1.0)
			if (x + y) % 3 == 0:
				for v in [Vector2(5, 5), Vector2(27, 5), Vector2(5, 27), Vector2(27, 27)]:
					draw_circle(o + v, 1.5, base.lightened(0.18))
			if depth >= 2 and h > 0.86:
				draw_rect(Rect2(o + Vector2(0, 12), Vector2(T, 8)), base.darkened(0.25))
				draw_line(o + Vector2(0, 12), o + Vector2(T, 12), base.lightened(0.12), 1)
		"wilds":
			for i in 2:
				var hp := Vector2(Level.hash2(x, y, i + 3) * 26 + 3, Level.hash2(x, y, i + 7) * 26 + 3)
				draw_circle(o + hp, 2.0 + Level.hash2(x, y, i) * 2.0, base.darkened(0.18) if i == 0 else base.lightened(0.1))
			if h > 0.75 and depth > 0:
				draw_arc(o + Vector2(16, 30), 12, PI, TAU, 8, Color(p.top, 0.25), 2)
		"core":
			draw_line(o + Vector2(0, h * 32), o + Vector2(32, 32 - h * 20), line, 1)
			if h > 0.7:
				draw_line(o + Vector2(h * 30, 0), o + Vector2(16, 32), Color(p.top_light, 0.18), 1)


func _surface(x: int, y: int, o: Vector2, p: Dictionary, h: float, el: bool, er: bool) -> void:
	var x0 := 4.0 if el else 0.0
	var x1 := T - (4.0 if er else 0.0)
	match level.style:
		"city":
			draw_rect(Rect2(o + Vector2(x0, 0), Vector2(x1 - x0, 5)), p.top)
			for i in 4:
				var bx := x0 + 3 + Level.hash2(x, y, i) * (x1 - x0 - 6)
				var bh := 3.0 + Level.hash2(x, y, i + 9) * 6.0
				draw_colored_polygon(PackedVector2Array([o + Vector2(bx - 2, 1), o + Vector2(bx + 1, -bh), o + Vector2(bx + 2, 1)]), p.top_light if i % 2 == 0 else p.top)
			if h > 0.86:
				draw_circle(o + Vector2(12 + h * 8, -5), 2.5, p.flower)
				draw_line(o + Vector2(12 + h * 8, -3), o + Vector2(12 + h * 8, 1), p.top, 1)
		"depths":
			draw_rect(Rect2(o + Vector2(x0, 0), Vector2(x1 - x0, 4)), p.top)
			draw_line(o + Vector2(x0, 0.5), o + Vector2(x1, 0.5), p.top_light, 1)
			if h > 0.9:
				for i in 4:
					draw_colored_polygon(PackedVector2Array([o + Vector2(i * 8, 4), o + Vector2(i * 8 + 4, 4), o + Vector2(i * 8 + 8, 9), o + Vector2(i * 8 + 4, 9)]), Color("e0b040") if i % 2 == 0 else Color("2a2020"))
		"wilds":
			draw_rect(Rect2(o + Vector2(x0, 0), Vector2(x1 - x0, 6)), p.top)
			for i in 3:
				draw_circle(o + Vector2(x0 + 4 + i * (x1 - x0 - 8) / 2.0, 1), 3.5, p.top)
			if h > 0.55 and h < 0.62:
				draw_circle(o + Vector2(16, 2), 1.6, p.accent)
			if h > 0.88:
				var mx := 10 + h * 10
				draw_line(o + Vector2(mx, 0), o + Vector2(mx, -7), Color("c8d8c8"), 2)
				draw_colored_polygon(PackedVector2Array([o + Vector2(mx - 6, -6), o + Vector2(mx, -11), o + Vector2(mx + 6, -6)]), p.flower)
				draw_circle(o + Vector2(mx, -7), 2, Color(p.flower, 0.9).lightened(0.4))
		"core":
			draw_rect(Rect2(o + Vector2(x0, 0), Vector2(x1 - x0, 3)), p.top)
			draw_line(o + Vector2(x0, 0), o + Vector2(x1, 0), p.top_light, 1)
			if h > 0.7:
				var sx := 6 + h * 18
				draw_colored_polygon(PackedVector2Array([o + Vector2(sx - 3, 1), o + Vector2(sx, -6 - h * 6), o + Vector2(sx + 3, 1)]), Color(p.top_light, 0.8))


func _underside(x: int, y: int, o: Vector2, p: Dictionary, h: float) -> void:
	match level.style:
		"city":
			if h > 0.55:
				var vx := 6 + h * 20
				var ln := 8 + Level.hash2(x, y, 5) * 22
				draw_line(o + Vector2(vx, T), o + Vector2(vx + 2, T + ln), p.top, 1.5)
				draw_circle(o + Vector2(vx + 2, T + ln), 2.2, p.top_light)
		"depths":
			if h > 0.7:
				draw_colored_polygon(PackedVector2Array([o + Vector2(10, T), o + Vector2(14, T + 7 + h * 6), o + Vector2(18, T)]), p.rock_dark)
		"wilds":
			if h > 0.45:
				var rx := 4 + h * 24
				var ln := 10 + Level.hash2(x, y, 6) * 26
				draw_polyline(PackedVector2Array([o + Vector2(rx, T), o + Vector2(rx - 3, T + ln * 0.5), o + Vector2(rx + 2, T + ln)]), Color(p.rock_dark.lightened(0.15)), 2)
				if h > 0.8:
					draw_circle(o + Vector2(rx + 2, T + ln), 2.5, p.accent)
		"core":
			if h > 0.6:
				draw_colored_polygon(PackedVector2Array([o + Vector2(8, T), o + Vector2(12, T + 10 + h * 8), o + Vector2(16, T)]), Color(p.top, 0.7))


func _bounce(x: int, y: int, p: Dictionary) -> void:
	var o := Vector2(x * T, y * T)
	var col := Palettes.ENERGY
	draw_colored_polygon(PackedVector2Array([o + Vector2(2, 2), o + Vector2(6, -6), o + Vector2(26, -6), o + Vector2(30, 2)]), col.darkened(0.35))
	draw_line(o + Vector2(6, -6), o + Vector2(26, -6), Palettes.ENERGY_HOT, 2)
	# up chevrons: shape cue independent of colour
	for i in 2:
		var cy := 18 - i * 8
		draw_polyline(PackedVector2Array([o + Vector2(10, cy + 4), o + Vector2(16, cy - 1), o + Vector2(22, cy + 4)]), Color(col, 0.9), 2)


func _ricochet(x: int, y: int, p: Dictionary) -> void:
	var o := Vector2(x * T, y * T)
	var base := Color("2b5d6e")
	draw_rect(Rect2(o, Vector2(T, T)), base)
	draw_rect(Rect2(o + Vector2(1, 1), Vector2(T - 2, T - 2)), Color("8ff6ff", 0.7), false, 2.0)
	var c := o + Vector2(16, 16)
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -9), c + Vector2(9, 0), c + Vector2(0, 9), c + Vector2(-9, 0)]), Color("bdfbff", 0.85))
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -4), c + Vector2(4, 0), c + Vector2(0, 4), c + Vector2(-4, 0)]), base)


func _oneway(x: int, y: int, p: Dictionary) -> void:
	var o := Vector2(x * T, y * T)
	var col: Color = p.oneway
	match level.style:
		"core":
			draw_rect(Rect2(o, Vector2(T, 8)), Color(p.top, 0.55))
			draw_line(o, o + Vector2(T, 0), p.top_light, 2)
		"depths":
			draw_rect(Rect2(o, Vector2(T, 9)), col)
			for i in 4:
				draw_rect(Rect2(o + Vector2(3 + i * 8, 3), Vector2(4, 3)), col.darkened(0.5))
			draw_line(o, o + Vector2(T, 0), col.lightened(0.3), 1)
		_:
			draw_rect(Rect2(o, Vector2(T, 9)), col)
			draw_line(o + Vector2(0, 1), o + Vector2(T, 1), col.lightened(0.3), 2)
			draw_line(o + Vector2(0, 8), o + Vector2(T, 8), col.darkened(0.4), 1)
			if level.cell(x - 1, y) != Level.ONEWAY:
				draw_line(o + Vector2(4, 9), o + Vector2(10, 22), col.darkened(0.2), 3)
			if level.cell(x + 1, y) != Level.ONEWAY:
				draw_line(o + Vector2(28, 9), o + Vector2(22, 22), col.darkened(0.2), 3)


func _spike(x: int, y: int, p: Dictionary) -> void:
	var o := Vector2(x * T, y * T)
	var col: Color = p.hazard
	var dir := Vector2.UP
	if level.is_solid_cell(x, y + 1):
		dir = Vector2.UP
	elif level.is_solid_cell(x, y - 1):
		dir = Vector2.DOWN
	elif level.is_solid_cell(x - 1, y):
		dir = Vector2.RIGHT
	elif level.is_solid_cell(x + 1, y):
		dir = Vector2.LEFT
	var c := o + Vector2(16, 16)
	var side := Vector2(-dir.y, dir.x)
	var basep := c - dir * 16
	for i in 3:
		var s := (i - 1) * 10.0
		var b0 := basep + side * (s - 5)
		var b1 := basep + side * (s + 5)
		var tip := basep + side * s + dir * 22
		draw_colored_polygon(PackedVector2Array([b0, tip, b1]), col.darkened(0.25))
		draw_line(b0, tip, col, 1.5)
	draw_line(basep + side * -16, basep + side * 16, col.darkened(0.6), 3)
