class_name Pickup
extends WorldObject
## Collectibles: aether (currency), heal orbs, energy orbs (respawn), memory shards (lore),
## heart vessels (+1 heart) and engine coils (+1 Rebound cell).

var kind := "aether" # aether, heal, energy, shard, heart, coil
var vel := Vector2.ZERO
var respawn := 0.0
var amount := 1
var dropped := false
var base_y := 0.0


func _setup(m: Dictionary) -> void:
	match m.ch:
		"*": kind = "aether"; amount = 5
		"o": kind = "energy"
		"$": kind = "shard"
		"H": kind = "heart"
		"U": kind = "coil"
	if kind in ["shard", "heart", "coil", "aether"] and Game.is_collected(uid):
		queue_free()
	base_y = position.y
	if kind in ["shard", "heart", "coil"]:
		world.level.add_light(Vector2.ZERO, _color(), 120, 0.6, self)


func _color() -> Color:
	match kind:
		"aether": return Color("ffd98a")
		"heal": return Color("ff8a8a")
		"energy": return Palettes.ENERGY
		"shard": return Color("c8b0ff")
		"heart": return Color("ff6a7a")
		"coil": return Palettes.ENERGY_HOT
	return Color.WHITE


func _physics_process(delta: float) -> void:
	t += delta
	if respawn > 0.0:
		respawn -= delta
		visible = respawn <= 0.0
		return
	var p := player()
	var d := p.global_position - global_position
	if dropped:
		vel.y += 600.0 * delta
		vel *= 1.0 - delta * 1.5
		if world.level.is_solid_at(global_position + Vector2(0, 6)) and vel.y > 0:
			vel.y = -vel.y * 0.4
		if t > 0.4 and d.length() < 110.0:
			vel = vel.lerp(d.normalized() * 420.0, minf(1.0, delta * 8.0))
		position += vel * delta
	else:
		position.y = base_y + sin(t * 2.5) * 3.0
	if d.length() < (20.0 if not dropped else 16.0) and p.state != Player.S.DEAD:
		_collect()
	if dropped and t > 14.0:
		queue_free()
	queue_redraw()


func _collect() -> void:
	var p := player()
	var c := _color()
	world.fxa.burst(global_position, c, 10, 140, 0.4, 2.5, -40)
	match kind:
		"aether":
			Game.data.aether = int(Game.data.aether) + amount
			Audio.play("aether", -10, 0.2)
			if not dropped:
				Game.collect(uid)
		"heal":
			p.heal(Game.HEART)
			Audio.play("heal", -4)
		"energy":
			if not p.engine_on():
				return
			p.add_energy(Game.CELL)
			Audio.play("energy_orb", -4)
			respawn = 4.0
			visible = false
			return
		"shard":
			Game.collect(uid)
			Audio.play("shard")
			world.show_lore(params.get("lore", ""))
		"heart":
			Game.collect(uid)
			Game.data.hp_max = mini(int(Game.data.hp_max) + Game.HEART, 10 * Game.HEART)
			p.hp_max = int(Game.data.hp_max)
			p.heal(p.hp_max)
			Audio.play("upgrade")
			world.notify("Heart Vessel", "Your maximum health has grown.")
		"coil":
			Game.collect(uid)
			Game.data.cells = mini(int(Game.data.cells) + 1, 5)
			Audio.play("upgrade")
			world.notify("Engine Coil", "The Rebound Engine can hold another cell.")
			p.energy_changed.emit()
	Game.progress_changed.emit()
	queue_free()


func _draw() -> void:
	if not visible:
		return
	var c := _color()
	var s := 1.0 + 0.1 * sin(t * 6.0)
	match kind:
		"aether":
			draw_circle(Vector2.ZERO, 5 * s, Color(c, 0.3))
			draw_colored_polygon(PackedVector2Array([Vector2(0, -4), Vector2(3, 0), Vector2(0, 4), Vector2(-3, 0)]), c)
		"heal":
			draw_circle(Vector2.ZERO, 7 * s, Color(c, 0.3))
			draw_circle(Vector2.ZERO, 4, c)
		"energy":
			draw_circle(Vector2.ZERO, 12 * s, Color(c, 0.18))
			draw_arc(Vector2.ZERO, 8, t * 3.0, t * 3.0 + 4.5, 14, c, 2, true)
			draw_circle(Vector2.ZERO, 4, Color(1, 1, 1, 0.9))
		"shard":
			draw_circle(Vector2.ZERO, 14 * s, Color(c, 0.15))
			draw_colored_polygon(PackedVector2Array([Vector2(0, -11), Vector2(6, -2), Vector2(2, 10), Vector2(-5, 2)]), c)
			draw_line(Vector2(0, -11), Vector2(2, 10), Color(1, 1, 1, 0.6), 1)
		"heart":
			draw_circle(Vector2.ZERO, 16 * s, Color(c, 0.15))
			draw_circle(Vector2(-4, -2), 5, c)
			draw_circle(Vector2(4, -2), 5, c)
			draw_colored_polygon(PackedVector2Array([Vector2(-9, 0), Vector2(9, 0), Vector2(0, 10)]), c)
			draw_circle(Vector2(-4, -4), 1.5, Color(1, 1, 1, 0.8))
		"coil":
			draw_circle(Vector2.ZERO, 16 * s, Color(Palettes.ENERGY, 0.15))
			draw_arc(Vector2.ZERO, 9, 0, TAU, 20, Palettes.ENERGY, 3, true)
			draw_arc(Vector2.ZERO, 5, t * 4.0, t * 4.0 + PI, 10, Color.WHITE, 2, true)
