class_name Background
extends Node2D
## Screen-space multi-layer parallax for each biome. Layer geometry is generated once from a
## seeded RNG and re-drawn with a translated transform, so per-frame cost stays tiny.

const WRAP := 1800.0
var style := "city"
var pal: Dictionary
var cam: Camera2D
var level_h := 1000.0
var t := 0.0
var layers: Array = [] # {factor, polys: [[PackedVector2Array, Color]], yoff}
var motes: Array = []
var stars: PackedVector2Array
var gears: Array = []
var flash := 0.0
var flash_t := 4.0
var menu_mode := false # drifts on its own for menus and cutscenes
var drift := 0.0
var painted: Array = [] # [{tex, f, vf, sky, drift}] painted layers from tools/paint, when the region has them

## Parallax factors for painted layers (must match the LAYERS table in tools/paint/<region>_bg.py).
const PAINTED := {
	"city": [["sky", 0.0, 0.0], ["clouds", 0.015, 0.01], ["mountains", 0.04, 0.02], ["islands", 0.10, 0.04],
		["skyline", 0.22, 0.07], ["near", 0.40, 0.12]],
	"depths": [["sky", 0.0, 0.0], ["far", 0.04, 0.02], ["mid", 0.12, 0.05], ["works", 0.24, 0.08], ["near", 0.42, 0.12]],
	"wilds": [["sky", 0.0, 0.0], ["far", 0.04, 0.02], ["mid", 0.12, 0.05], ["canopy", 0.24, 0.08], ["near", 0.42, 0.12]],
	"core": [["sky", 0.0, 0.0], ["far", 0.05, 0.02], ["mid", 0.14, 0.05], ["near", 0.4, 0.12]],
}


func setup(s: String, camera: Camera2D, lh: float) -> void:
	style = s
	pal = Palettes.SETS[s]
	cam = camera
	level_h = lh
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(s)
	layers.clear()
	painted.clear()
	for L in PAINTED.get(s, []):
		var path := "res://assets/art/%s/bg_%s.png" % [s, L[0]]
		if ResourceLoader.exists(path):
			painted.append({"tex": load(path), "f": L[1], "vf": L[2], "sky": L[0] == "sky", "drift": L[0] == "clouds"})
	match style:
		"city":
			layers.append(_mountains(rng, 0.06, 330, 120, pal.far.lerp(pal.sky[2], 0.45)))
			layers.append(_islands(rng, 0.14, 7, 200, 290, pal.far.lerp(pal.sky[2], 0.25), true))
			layers.append(_towers(rng, 0.26, 330, pal.mid))
			layers.append(_islands(rng, 0.42, 5, 280, 420, pal.near, false))
		"depths":
			layers.append(_skyline(rng, 0.08, 300, pal.far, 60, 200, true))
			layers.append(_skyline(rng, 0.2, 360, pal.mid, 40, 260, false))
			layers.append(_skyline(rng, 0.4, 430, pal.near, 30, 140, false))
			for i in 4:
				gears.append({"x": rng.randf() * WRAP, "y": rng.randf_range(120, 320), "r": rng.randf_range(60, 130), "s": rng.randf_range(-0.3, 0.3), "f": 0.12})
		"wilds":
			stars = PackedVector2Array()
			for i in 110:
				stars.append(Vector2(rng.randf() * WRAP, rng.randf() * 300))
			layers.append(_mountains(rng, 0.05, 320, 90, pal.far))
			layers.append(_trees(rng, 0.16, 340, pal.far.lerp(pal.mid, 0.6), 0.9))
			layers.append(_trees(rng, 0.32, 380, pal.mid, 1.2))
			layers.append(_trees(rng, 0.5, 440, pal.near, 1.5))
		"core":
			stars = PackedVector2Array()
			for i in 70:
				stars.append(Vector2(rng.randf() * WRAP, rng.randf() * 540))
			layers.append(_shards(rng, 0.08, 18, pal.far, 30, 80))
			layers.append(_shards(rng, 0.22, 14, pal.mid, 20, 60))
			layers.append(_islands(rng, 0.4, 5, 300, 440, pal.near, false))
	motes.clear()
	for i in 40:
		motes.append(Vector2(rng.randf() * 960, rng.randf() * 540))


func _process(delta: float) -> void:
	t += delta
	if menu_mode:
		drift += delta * 22.0
	if style == "core":
		flash_t -= delta
		if flash_t <= 0.0:
			flash_t = randf_range(3.0, 7.0)
			flash = 0.25 if Game.settings.reduce_flash else 1.0
		flash = maxf(0.0, flash - delta * 2.5)
	queue_redraw()


func _cam_pos() -> Vector2:
	if menu_mode or cam == null:
		return Vector2(drift, level_h * 0.5)
	return cam.get_screen_center_position()


func _draw() -> void:
	var vs := get_viewport_rect().size
	var cp := _cam_pos()
	if not painted.is_empty():
		_draw_painted(vs, cp)
		return
	var sky: Array = pal.sky
	# sky gradient in four bands
	var bands := sky.size() - 1
	for i in bands:
		var y0 := vs.y * i / bands
		var y1 := vs.y * (i + 1) / bands
		draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(vs.x, y0), Vector2(vs.x, y1), Vector2(0, y1)]),
			PackedColorArray([sky[i], sky[i], sky[i + 1], sky[i + 1]]))
	var vy := clampf((cp.y - level_h * 0.5) * 0.08, -60, 60)
	match style:
		"city":
			var sun := Vector2(vs.x * 0.72 - fposmod(cp.x * 0.02, 200) + 100, vs.y * 0.62 - vy * 0.3)
			for r in [180.0, 120.0, 70.0]:
				draw_circle(sun, r, Color(1.0, 0.85, 0.6, 0.08))
			draw_circle(sun, 38, Color(1.0, 0.93, 0.78, 0.9))
			_clouds(vs, cp, 0.04, Color(1, 0.92, 0.85, 0.22), 160)
		"wilds":
			for s in stars:
				var p := Vector2(fposmod(s.x - cp.x * 0.02, WRAP) * vs.x / 960.0, s.y)
				draw_circle(p, 1.0 + 0.5 * sin(t * 2.0 + s.x), Color(1, 1, 1, 0.5 + 0.3 * sin(t + s.y)))
			var moon := Vector2(vs.x * 0.25, 110 - vy * 0.2)
			for r in [130.0, 80.0]:
				draw_circle(moon, r, Color(0.7, 0.85, 1.0, 0.06))
			draw_circle(moon, 34, Color("e8f2ff"))
			draw_circle(moon + Vector2(10, -6), 30, Color(sky[1], 0.35))
		"core":
			for s in stars:
				var p := Vector2(fposmod(s.x - cp.x * 0.03, WRAP) * vs.x / 960.0, s.y)
				draw_circle(p, 1.2, Color(1, 0.8, 1, 0.4 + 0.3 * sin(t * 3.0 + s.x)))
			var hc := Vector2(vs.x * 0.5 - fposmod(cp.x * 0.03, 300) + 150, vs.y * 0.42 - vy * 0.3)
			for r in [210.0, 150.0]:
				draw_arc(hc, r + sin(t * 0.6) * 6.0, 0, TAU, 64, Color(1.0, 0.5, 0.95, 0.12), 6.0, true)
			draw_arc(hc, 100, t * 0.3, t * 0.3 + 4.2, 40, Color(1.0, 0.6, 1.0, 0.3), 4.0, true)
			draw_circle(hc, 30 + sin(t * 2.0) * 3.0, Color(1.0, 0.7, 1.0, 0.22))
		"depths":
			for g in gears:
				var gx := fposmod(g.x - cp.x * g.f, WRAP) - 200
				_gear(Vector2(gx * vs.x / 960.0, g.y - vy * 0.2), g.r, t * g.s, Color(pal.far.lightened(0.05), 1.0))
	for L in layers:
		var off := -fposmod(cp.x * L.factor, WRAP)
		for k in [0.0, WRAP, WRAP * 2.0]:
			if off + k > vs.x or off + k + WRAP < 0:
				continue
			draw_set_transform(Vector2(off + k, vs.y - 540.0 - vy * L.factor * 2.0 + L.yoff))
			for pc in L.polys:
				draw_colored_polygon(pc[0], pc[1])
		draw_set_transform(Vector2.ZERO)
	# fog and motes
	draw_rect(Rect2(0, vs.y * 0.55, vs.x, vs.y * 0.45), pal.fog)
	if style == "depths":
		draw_polygon(PackedVector2Array([Vector2(0, vs.y * 0.7), Vector2(vs.x, vs.y * 0.7), Vector2(vs.x, vs.y), Vector2(0, vs.y)]),
			PackedColorArray([Color(1, 0.4, 0.1, 0), Color(1, 0.4, 0.1, 0), Color(1, 0.35, 0.1, 0.25), Color(1, 0.35, 0.1, 0.25)]))
	var mc: Color = pal.mote
	for i in motes.size():
		var m: Vector2 = motes[i]
		var rise := 12.0 if style == "depths" else 4.0
		var p := Vector2(fposmod(m.x - cp.x * 0.6 + sin(t * 0.5 + i) * 20.0, vs.x + 40) - 20,
			fposmod(m.y - t * rise * (1 + i % 3) - cp.y * 0.3, vs.y + 40) - 20)
		draw_circle(p, 1.2 + (i % 3) * 0.6, Color(mc, mc.a * (0.4 + 0.6 * absf(sin(t * 0.8 + i)))))
	if flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, vs), Color(0.9, 0.75, 1.0, flash * 0.18))


## Painted layers are 1920x540 logical (two screens) and wrap in x. Climbing shifts far layers down a little.
func _draw_painted(vs: Vector2, cp: Vector2) -> void:
	var k := vs.y / 540.0
	var lw := 1920.0 * k
	var ref := level_h * 0.75
	for L in painted:
		var tex: Texture2D = L.tex
		if L.sky:
			draw_texture_rect(tex, Rect2(Vector2.ZERO, vs), false)
			continue
		var sx: float = cp.x * L.f + (t * 5.0 if L.drift else 0.0)
		var x := -fposmod(sx, 1920.0) * k
		var y := clampf((ref - cp.y) * L.vf, -6.0, 90.0) * k
		while x < vs.x:
			draw_texture_rect(tex, Rect2(x, y, lw, 540.0 * k), false)
			x += lw
	var mc: Color = pal.mote
	for i in motes.size():
		var m: Vector2 = motes[i]
		var p := Vector2(fposmod(m.x - cp.x * 0.6 + sin(t * 0.5 + i) * 20.0, vs.x + 40) - 20,
			fposmod(m.y - t * 4.0 * (1 + i % 3) - cp.y * 0.3, vs.y + 40) - 20)
		draw_circle(p, 1.0 + (i % 3) * 0.5, Color(mc, mc.a * 0.6 * (0.4 + 0.6 * absf(sin(t * 0.8 + i)))))


func _clouds(vs: Vector2, cp: Vector2, f: float, c: Color, y: float) -> void:
	for i in 6:
		var x := fposmod(i * 340.0 - cp.x * f - t * 6.0, vs.x + 400) - 200
		var yy := y + (i % 3) * 50.0
		for j in 4:
			draw_circle(Vector2(x + j * 34.0, yy + sin(j * 1.7) * 8.0), 30.0 - absf(j - 1.5) * 6.0, c)


func _gear(c: Vector2, r: float, a: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var teeth := int(r / 10.0) + 6
	for i in teeth * 2:
		var ang := a + PI * i / teeth
		var rr := r if i % 2 == 0 else r * 0.86
		pts.append(c + Vector2(cos(ang), sin(ang)) * rr)
		pts.append(c + Vector2(cos(ang + PI / teeth), sin(ang + PI / teeth)) * rr)
	draw_colored_polygon(pts, col)
	draw_circle(c, r * 0.45, col.darkened(0.25))
	draw_circle(c, r * 0.15, col.lightened(0.08))


func _mountains(rng: RandomNumberGenerator, f: float, base: float, amp: float, c: Color) -> Dictionary:
	var pts := PackedVector2Array([Vector2(0, 540)])
	var x := 0.0
	while x <= WRAP:
		var y := base - amp * (0.5 + 0.5 * sin(x * 0.004 + 1.3)) * rng.randf_range(0.6, 1.0)
		pts.append(Vector2(x, y))
		x += rng.randf_range(40, 110)
	pts.append(Vector2(WRAP, pts[1].y))
	pts.append(Vector2(WRAP, 540))
	return {"factor": f, "polys": [[pts, c]], "yoff": 0.0}


func _island(cx: float, cy: float, w: float, rng: RandomNumberGenerator) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var top := 8
	for i in top + 1:
		pts.append(Vector2(cx - w / 2 + w * i / top, cy - rng.randf_range(0, 6)))
	var depth := w * rng.randf_range(0.45, 0.8)
	pts.append(Vector2(cx + w * 0.35, cy + depth * 0.35))
	pts.append(Vector2(cx + w * 0.1, cy + depth * 0.7))
	pts.append(Vector2(cx, cy + depth))
	pts.append(Vector2(cx - w * 0.15, cy + depth * 0.6))
	pts.append(Vector2(cx - w * 0.38, cy + depth * 0.3))
	return pts


func _islands(rng: RandomNumberGenerator, f: float, n: int, y0: float, y1: float, c: Color, falls: bool) -> Dictionary:
	var polys := []
	for i in n:
		var cx := (i + rng.randf_range(0.2, 0.8)) * WRAP / n
		var cy := rng.randf_range(y0, y1)
		var w := rng.randf_range(90, 220) * (1.0 + f)
		polys.append([_island(cx, cy, w, rng), c])
		if rng.randf() < 0.6:
			for b in rng.randi_range(1, 3):
				var bx := cx + rng.randf_range(-w * 0.3, w * 0.3)
				var bw := rng.randf_range(14, 28)
				var bh := rng.randf_range(30, 80)
				polys.append([PackedVector2Array([Vector2(bx - bw / 2, cy), Vector2(bx - bw / 2, cy - bh), Vector2(bx, cy - bh - 14), Vector2(bx + bw / 2, cy - bh), Vector2(bx + bw / 2, cy)]), c])
		if falls and rng.randf() < 0.5:
			var fx := cx + rng.randf_range(-w * 0.2, w * 0.2)
			polys.append([PackedVector2Array([Vector2(fx - 3, cy + 4), Vector2(fx + 3, cy + 4), Vector2(fx + 5, 540), Vector2(fx - 5, 540)]), Color(0.85, 0.92, 1.0, 0.25)])
	return {"factor": f, "polys": polys, "yoff": 0.0}


func _towers(rng: RandomNumberGenerator, f: float, base: float, c: Color) -> Dictionary:
	var polys := []
	var x := 0.0
	while x < WRAP - 60:
		var w := rng.randf_range(26, 60)
		var hgt := rng.randf_range(80, 240)
		var tilt := rng.randf_range(-12, 12)
		var pts := PackedVector2Array([Vector2(x, 540), Vector2(x, base - hgt * 0.6), Vector2(x + tilt * 0.5, base - hgt),
			Vector2(x + w * 0.5 + tilt, base - hgt - rng.randf_range(10, 40)), Vector2(x + w + tilt * 0.5, base - hgt * rng.randf_range(0.7, 1.0)), Vector2(x + w, 540)])
		polys.append([pts, c])
		if rng.randf() < 0.5:
			polys.append([PackedVector2Array([Vector2(x + w * 0.3, base - hgt * 0.5), Vector2(x + w * 0.55, base - hgt * 0.5), Vector2(x + w * 0.55, base - hgt * 0.5 + 14), Vector2(x + w * 0.3, base - hgt * 0.5 + 14)]), Color(1.0, 0.8, 0.5, 0.35)])
		x += w + rng.randf_range(30, 140)
	polys.append([PackedVector2Array([Vector2(0, base), Vector2(WRAP, base), Vector2(WRAP, 540), Vector2(0, 540)]), c])
	return {"factor": f, "polys": polys, "yoff": 0.0}


func _skyline(rng: RandomNumberGenerator, f: float, base: float, c: Color, wmin: float, hmax: float, chimneys: bool) -> Dictionary:
	var polys := []
	var x := 0.0
	while x < WRAP:
		var w := rng.randf_range(wmin, wmin * 3)
		var hgt := rng.randf_range(40, hmax)
		polys.append([PackedVector2Array([Vector2(x, 540), Vector2(x, base - hgt), Vector2(x + w, base - hgt), Vector2(x + w, 540)]), c])
		if chimneys and rng.randf() < 0.4:
			polys.append([PackedVector2Array([Vector2(x + w * 0.3, base - hgt), Vector2(x + w * 0.3, base - hgt - 70), Vector2(x + w * 0.45, base - hgt - 70), Vector2(x + w * 0.45, base - hgt)]), c])
			polys.append([PackedVector2Array([Vector2(x + w * 0.28, base - hgt - 74), Vector2(x + w * 0.47, base - hgt - 74), Vector2(x + w * 0.47, base - hgt - 70), Vector2(x + w * 0.28, base - hgt - 70)]), Color(1, 0.6, 0.2, 0.5)])
		if rng.randf() < 0.3:
			var py := base - hgt * rng.randf_range(0.2, 0.8)
			polys.append([PackedVector2Array([Vector2(x - 20, py), Vector2(x + w + 40, py), Vector2(x + w + 40, py + 8), Vector2(x - 20, py + 8)]), c.lightened(0.06)])
		x += w + rng.randf_range(0, 50)
	return {"factor": f, "polys": polys, "yoff": 0.0}


func _trees(rng: RandomNumberGenerator, f: float, base: float, c: Color, s: float) -> Dictionary:
	var polys := []
	var x := 0.0
	while x < WRAP:
		var tw := rng.randf_range(10, 22) * s
		var th := rng.randf_range(160, 300) * s
		polys.append([PackedVector2Array([Vector2(x - tw, 540), Vector2(x - tw * 0.5, base - th), Vector2(x + tw * 0.5, base - th), Vector2(x + tw, 540)]), c])
		for k in 3:
			var cy := base - th - k * 26.0 * s + 20
			var cw := (80.0 - k * 18.0) * s * rng.randf_range(0.8, 1.2)
			var pts := PackedVector2Array()
			for a in 12:
				var ang := PI * a / 11.0
				pts.append(Vector2(x + cos(ang) * cw, cy - sin(ang) * cw * 0.55 + rng.randf_range(-4, 4)))
			polys.append([pts, c])
		x += rng.randf_range(90, 220) * s
	polys.append([PackedVector2Array([Vector2(0, base), Vector2(WRAP, base), Vector2(WRAP, 540), Vector2(0, 540)]), c])
	return {"factor": f, "polys": polys, "yoff": 0.0}


func _shards(rng: RandomNumberGenerator, f: float, n: int, c: Color, smin: float, smax: float) -> Dictionary:
	var polys := []
	for i in n:
		var cx := rng.randf() * WRAP
		var cy := rng.randf_range(60, 500)
		var s := rng.randf_range(smin, smax)
		var a := rng.randf() * TAU
		var pts := PackedVector2Array()
		for k in 4:
			var ang := a + k * PI / 2 + rng.randf_range(-0.3, 0.3)
			var rr := s * (1.6 if k % 2 == 0 else 0.6)
			pts.append(Vector2(cx, cy) + Vector2(cos(ang), sin(ang)) * rr)
		polys.append([pts, c])
	return {"factor": f, "polys": polys, "yoff": 0.0}
