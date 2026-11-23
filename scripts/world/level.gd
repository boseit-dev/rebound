class_name Level
extends Node2D
## Builds a playable region from an ASCII map: tile grid, merged collision, drawn chunks,
## animated hazard strips, and a list of object markers for GameWorld to spawn.

enum { EMPTY, SOLID, ONEWAY, SPIKE, BOUNCE, RICOCHET, CRACKED, CRUMBLE, LAVA, GATE, GRAVITY }
const T := 32
const CH := 16
const LAYER_WORLD := 1
const LAYER_ONEWAY := 8

const TILE_CHARS := {"#": SOLID, "=": ONEWAY, "^": SPIKE, "B": BOUNCE, "R": RICOCHET, "%": CRACKED,
	"~": CRUMBLE, "L": LAVA, "|": GATE, "G": GRAVITY}
const SOLIDISH := [SOLID, BOUNCE, RICOCHET, CRACKED, GATE]

var w := 0
var h := 0
var grid := PackedByteArray()
var region: Dictionary
var rid := ""
var pal: Dictionary
var style := ""
var markers: Array = [] # {ch, cell: Vector2i, pos: Vector2, params: Dictionary, index}
var chunks := {}
var painted := false # static terrain comes from tools/paint/terrain.py images
var _cracked_shapes := {}
var _static: StaticBody2D
var _oneway: StaticBody2D
var _cracked: StaticBody2D
var light_tex: Texture2D


func build(reg: Dictionary) -> void:
	region = reg
	rid = reg.id
	pal = Palettes.SETS[reg.style]
	style = reg.style
	light_tex = make_light_texture()
	var rows: Array = reg.map
	h = rows.size()
	for r in rows:
		w = maxi(w, String(r).length())
	grid.resize(w * h)
	grid.fill(EMPTY)
	var counts := {}
	var params: Dictionary = reg.get("params", {})
	for y in h:
		var row: String = rows[y]
		for x in row.length():
			var ch := row[x]
			if TILE_CHARS.has(ch):
				var t: int = TILE_CHARS[ch]
				if t == CRACKED and Game.is_collected(crack_id(x, y)):
					t = EMPTY
				grid[y * w + x] = t
			elif ch != "." and ch != " ":
				var i: int = counts.get(ch, 0)
				counts[ch] = i + 1
				var plist: Array = params.get(ch, [])
				var p: Dictionary = plist[i] if i < plist.size() else {}
				markers.append({"ch": ch, "cell": Vector2i(x, y), "pos": Vector2(x * T + T * 0.5, y * T + T * 0.5),
					"params": p, "index": i})
	_build_collision()
	_build_chunks()
	_build_strips()


func crack_id(x: int, y: int) -> String:
	return "brk:%s:%d:%d" % [rid, x, y]


func size_px() -> Vector2:
	return Vector2(w * T, h * T)


func cell(x: int, y: int) -> int:
	if x < 0 or x >= w:
		return SOLID
	if y < 0 or y >= h:
		return EMPTY
	return grid[y * w + x]


func cell_at(p: Vector2) -> int:
	return cell(floori(p.x / T), floori(p.y / T))


func is_solid_cell(x: int, y: int) -> bool:
	return cell(x, y) in SOLIDISH


func is_solid_at(p: Vector2) -> bool:
	return is_solid_cell(floori(p.x / T), floori(p.y / T))


func set_cell(x: int, y: int, t: int) -> void:
	if x >= 0 and x < w and y >= 0 and y < h:
		grid[y * w + x] = t
		for dy in [-1, 0, 1]:
			for dx in [-1, 0, 1]:
				var k := Vector2i(floori(float(x + dx) / CH), floori(float(y + dy) / CH))
				if chunks.has(k):
					chunks[k].queue_redraw()


## Returns the first tile type found inside a rect (used for hazards and fields).
func rect_has(r: Rect2, t: int) -> bool:
	var x0 := floori(r.position.x / T)
	var x1 := floori(r.end.x / T)
	var y0 := floori(r.position.y / T)
	var y1 := floori(r.end.y / T)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if cell(x, y) == t:
				return true
	return false


## Breaks cracked stone within a radius. Returns how many tiles broke.
func break_in_radius(center: Vector2, radius: float, fx: FX = null) -> int:
	var n := 0
	var c := Vector2i(floori(center.x / T), floori(center.y / T))
	var rr := int(ceil(radius / T)) + 1
	for y in range(c.y - rr, c.y + rr + 1):
		for x in range(c.x - rr, c.x + rr + 1):
			if cell(x, y) != CRACKED:
				continue
			var mid := Vector2(x * T + T * 0.5, y * T + T * 0.5)
			if mid.distance_to(center) > radius + T * 0.5:
				continue
			set_cell(x, y, EMPTY)
			var k := Vector2i(x, y)
			if _cracked_shapes.has(k):
				_cracked_shapes[k].queue_free()
				_cracked_shapes.erase(k)
			Game.collect(crack_id(x, y))
			if fx:
				fx.burst(mid, pal.rock, 10, 220, 0.7, 4, 700)
			n += 1
	if n > 0:
		Audio.play("crumble")
	return n


# ---------------------------------------------------------------- collision

func _build_collision() -> void:
	_static = _make_body(LAYER_WORLD)
	_oneway = _make_body(LAYER_ONEWAY)
	_cracked = _make_body(LAYER_WORLD)
	for r in _merge_rects([SOLID, BOUNCE, RICOCHET]):
		_add_shape(_static, r)
	# map sides: cell() already treats x outside the map as solid, so give it matching collision
	for x in [-T, w * T]:
		_add_shape(_static, Rect2(x, -200 * T, T, (h + 200) * T)) # tall enough that no launch clears them
	# one-way ledges: thin shapes on the top of each run
	for y in h:
		var x := 0
		while x < w:
			if grid[y * w + x] == ONEWAY:
				var x0 := x
				while x < w and grid[y * w + x] == ONEWAY:
					x += 1
				var cs := _add_shape(_oneway, Rect2(x0 * T, y * T, (x - x0) * T, 12))
				cs.one_way_collision = true
				cs.one_way_collision_margin = 6.0
			else:
				x += 1
	for y in h:
		for x in w:
			if grid[y * w + x] == CRACKED:
				_cracked_shapes[Vector2i(x, y)] = _add_shape(_cracked, Rect2(x * T, y * T, T, T))


func _make_body(layer: int) -> StaticBody2D:
	var b := StaticBody2D.new()
	b.collision_layer = layer
	b.collision_mask = 0
	add_child(b)
	return b


func _add_shape(body: StaticBody2D, r: Rect2) -> CollisionShape2D:
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = r.size
	cs.shape = rs
	cs.position = r.get_center()
	body.add_child(cs)
	return cs


## Greedy merge: horizontal runs per row, then stack identical runs vertically.
func _merge_rects(types: Array) -> Array:
	var open := {} # "x0:x1" -> Rect2 being grown
	var out := []
	for y in h + 1:
		var runs := {}
		if y < h:
			var x := 0
			while x < w:
				if grid[y * w + x] in types:
					var x0 := x
					while x < w and grid[y * w + x] in types:
						x += 1
					runs["%d:%d" % [x0, x]] = Vector2i(x0, x)
				else:
					x += 1
		for key in open.keys():
			if runs.has(key):
				var r: Rect2 = open[key]
				r.size.y += T
				open[key] = r
				runs.erase(key)
			else:
				out.append(open[key])
				open.erase(key)
		for key in runs.keys():
			var v: Vector2i = runs[key]
			open[key] = Rect2(v.x * T, y * T, (v.y - v.x) * T, T)
	return out


# ---------------------------------------------------------------- visuals

func _build_chunks() -> void:
	_load_painted()
	_load_props()
	for cy in range(0, ceili(float(h) / CH)):
		for cx in range(0, ceili(float(w) / CH)):
			var tc := TileChunk.new()
			tc.level = self
			tc.origin = Vector2i(cx * CH, cy * CH)
			add_child(tc)
			chunks[Vector2i(cx, cy)] = tc


## Painted terrain chunks (48 px per tile) plus flat fills for buried rock. Falls back to code-drawn tiles.
func _load_painted() -> void:
	var dir := "res://assets/art/%s/terrain/" % rid
	if not FileAccess.file_exists(dir + "terrain.json"):
		return
	var info = JSON.parse_string(FileAccess.get_file_as_string(dir + "terrain.json"))
	if not (info is Dictionary):
		return
	painted = true
	var k := float(T) / float(info.px)
	var span := float(info.chunk) * T
	for c in info.paint:
		var path := dir + "t_%d_%d.png" % [int(c[0]), int(c[1])]
		if not ResourceLoader.exists(path):
			continue
		var sp := Sprite2D.new()
		sp.texture = load(path)
		sp.centered = false
		sp.scale = Vector2(k, k)
		sp.position = Vector2(c[0], c[1]) * span
		sp.z_index = -1
		add_child(sp)
	for c in info.deep:
		var r := Rect2(Vector2(c[0], c[1]) * span, Vector2(span, span))
		var poly := Polygon2D.new()
		poly.color = Color(info.deep_color)
		poly.polygon = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		poly.z_index = -1
		add_child(poly)


## Painted set dressing from tools/paint/<region>_props.py: bottom-centred sprites, foreground ones with parallax.
func _load_props() -> void:
	var dir := "res://assets/art/%s/props/" % rid
	if not FileAccess.file_exists(dir + "props.json"):
		return
	var info = JSON.parse_string(FileAccess.get_file_as_string(dir + "props.json"))
	if not (info is Dictionary):
		return
	var k := float(T) / float(info.px)
	for pr in info.props:
		var path: String = dir + str(pr.n) + ".png"
		if not ResourceLoader.exists(path):
			continue
		var sp: Sprite2D = FgSprite.new() if float(pr.p) != 1.0 else Sprite2D.new()
		sp.texture = load(path)
		sp.scale = Vector2(k, k)
		sp.offset = Vector2(0, -sp.texture.get_height() * 0.5)
		sp.flip_h = bool(pr.f)
		sp.position = Vector2(pr.x, pr.y)
		sp.z_index = int(pr.z)
		if sp is FgSprite:
			sp.base = sp.position
			sp.factor = float(pr.p)
		add_child(sp)


func _build_strips() -> void:
	for t in [LAVA, GRAVITY]:
		for y in h:
			var x := 0
			while x < w:
				if grid[y * w + x] == t and cell(x, y - 1) != t:
					var x0 := x
					while x < w and grid[y * w + x] == t and cell(x, y - 1) != t:
						x += 1
					var depth := 1
					while cell(x0, y + depth) == t:
						depth += 1
					var s := HazardStrip.new()
					s.kind = t
					s.level = self
					s.rect = Rect2(x0 * T, y * T, (x - x0) * T, depth * T)
					add_child(s)
				else:
					x += 1


static func make_light_texture() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.35, Color(1, 1, 1, 0.45))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.width = 256
	gt.height = 256
	return gt


func add_light(pos: Vector2, color: Color, scale_px := 220.0, energy := 0.9, parent: Node = null) -> GlowLight:
	var l := GlowLight.new()
	l.texture = light_tex
	l.scale = Vector2.ONE * scale_px / 128.0
	l.color = color
	l.energy = energy
	l.position = pos
	(parent if parent else self).add_child(l)
	return l


static func hash2(x: int, y: int, s := 0) -> float:
	var n := (x * 374761393 + y * 668265263 + s * 2147483647) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	return float(n & 0xffff) / 65535.0
