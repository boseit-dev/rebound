extends Node
## Headless gameplay tests:  godot --headless --path . res://tests/run_tests.tscn
## Covers: save validation + corruption recovery, every region building and spawning,
## core movement (run, jump height, dash), enemy deaths, and boss phase transitions.
## Never touches the player's real save slots (uses slot 7 for files, slot 0 = no writes for worlds).

const TEST_SLOT := 7
var fails := 0
var passes := 0


func check(cond: bool, what: String) -> void:
	if cond:
		passes += 1
	else:
		fails += 1
		print("FAIL: ", what)


func _ready() -> void:
	await _test_saves()
	for i in Regions.COUNT:
		await _test_region(i)
	await _test_boss_intro()
	await _test_movement()
	print("tests: %d passed, %d failed" % [passes, fails])
	get_tree().quit(1 if fails > 0 else 0)


func _frames(n: int) -> void:
	for k in n:
		await get_tree().physics_frame


# ---------------------------------------------------------------- saves

func _test_saves() -> void:
	Game.delete_slot(TEST_SLOT)
	Game.new_game(TEST_SLOT, 2)
	Game.collect("t:1")
	Game.unlock("parry")
	Game.save_game()
	Game.data.aether = 55
	Game.save_game() # .bak now holds the previous save (aether 0)
	var d := Game.read_slot(TEST_SLOT)
	check(int(d.aether) == 55 and bool(d.abilities.parry) and int(d.difficulty) == 2, "save round-trip")
	# corrupt the main file: recovery must come from the backup, never an empty slot
	var f := FileAccess.open(Game.slot_path(TEST_SLOT), FileAccess.WRITE)
	f.store_string("{ this is not json")
	f.close()
	d = Game.read_slot(TEST_SLOT)
	check(not d.is_empty() and bool(d.abilities.parry) and "t:1" in d.collected, "corrupt save falls back to .bak")
	# garbage values are clamped/sanitised
	var s := Game.sanitize({"version": 1, "hp_max": -40, "cells": 999, "abilities": {"dash": "yes"}, "region": 99, "collected": "x", "flags": {"a": "yes", "b": true}, "upgrades": {"edge": [1]}})
	check(int(s.hp_max) >= Game.HEART and int(s.cells) <= 10 and int(s.region) <= 3 and s.collected is Array and not s.flags.has("a") and s.flags.b == true and int(s.upgrades.edge) == 0 and s.abilities.dash == false, "sanitize clamps garbage")
	Game.delete_slot(TEST_SLOT)
	if FileAccess.file_exists(Game.slot_path(TEST_SLOT) + ".corrupt"):
		DirAccess.remove_absolute(Game.slot_path(TEST_SLOT) + ".corrupt")
	check(Game.read_slot(TEST_SLOT).is_empty(), "delete slot")
	# restarting a checkpoint must never erase progress: load keeps collected items
	Game.new_game(TEST_SLOT, 1)
	Game.collect("keep:me")
	Game.save_game()
	check(Game.load_game(TEST_SLOT) and Game.is_collected("keep:me"), "reload keeps progress")
	Game.delete_slot(TEST_SLOT)


# ---------------------------------------------------------------- regions

func _fresh_data(region: int) -> void:
	Game.slot = 0
	Game.data = Game.default_save()
	Game.set_flag("engine")
	for id in Story.SCENES.keys():
		Game.set_flag("ev_" + id) # skip dialogue so physics keeps running
	for a in Game.ABILITY_ORDER:
		Game.unlock(a)
	for i in region:
		Game.data.bosses.append(["sentinel", "titan", "stag"][i])


func _make_world(region: int) -> GameWorld:
	_fresh_data(region)
	var w := GameWorld.new()
	w.setup(region)
	add_child(w)
	return w


func _test_region(i: int) -> void:
	var w := _make_world(i)
	await _frames(20)
	var r: Dictionary = Regions.get_region(i)
	check(w.level.w > 100 and w.level.h > 20, "region %d builds" % i)
	check(w.player != null and w.level.rect_has(Rect2(w.player.global_position, Vector2(1, 1)), Level.SOLID) == false, "region %d player spawns in open space" % i)
	check(w.boss != null, "region %d boss spawns (%s)" % [i, r.boss])
	check(w.enemies.get_child_count() >= 6, "region %d has enemies (%d)" % [i, w.enemies.get_child_count()])
	# enemies: every one dies to enough hits and reaches DEAD
	var all_e := w.enemies.get_children()
	for e in all_e:
		for k in 30:
			if e.st == Enemy.DEAD:
				break
			e.take_hit(3, Vector2.RIGHT, "slam", e.global_position)
			e.st_t = 0.0
	for e in all_e: # mites die on a fuse, which only ticks inside the activation range
		if is_instance_valid(e) and e.st != Enemy.DEAD:
			w.player.global_position = e.global_position + Vector2(0, -150)
			await _frames(40)
	var killed := 0
	for e in all_e:
		if not is_instance_valid(e) or e.st == Enemy.DEAD:
			killed += 1
	check(killed == all_e.size(), "region %d all enemies killable (%d/%d)" % [i, killed, all_e.size()])
	# boss: phases advance as HP drops and it ends in the dying state
	if w.boss:
		var b: Boss = w.boss
		b.start()
		var phases := [b.phase]
		var guard := 0
		while not b.dying and guard < 400:
			b.take_hit(maxi(1, b.max_hp / 20), Vector2.LEFT, "dev", b.global_position)
			if phases[-1] != b.phase:
				phases.append(b.phase)
			guard += 1
			if guard % 5 == 0:
				await _frames(1)
		check(b.dying, "region %d boss can be defeated" % i)
		check(phases.size() == b.phase_at.size() + 1, "region %d boss went through phases %s (expected %d)" % [i, str(phases), b.phase_at.size() + 1])
	w.queue_free()
	Engine.time_scale = 1.0
	get_tree().paused = false
	await _frames(2)


func _test_boss_intro() -> void:
	# entering the arena wakes the dormant Sentinel and starts the fight
	var w := _make_world(0)
	await _frames(20)
	check(w.boss.wake == 0.0 and not w.boss.active, "sentinel starts dormant")
	w.player.global_position = Vector2(w.arena.get_center().x - 60, w.arena.end.y - 30)
	await get_tree().create_timer(4.5).timeout
	check(w.boss.wake == 1.0 and w.boss.active, "arena intro wakes the sentinel (wake %.2f)" % w.boss.wake)
	w.queue_free()
	await _frames(2)
	# the map sides are walls: walking left off the city start must not drop out of the world
	w = _make_world(0)
	await _frames(20)
	var hp0: int = w.player.hp
	Input.action_press("move_left")
	await get_tree().create_timer(2.0).timeout
	Input.action_release("move_left")
	check(w.player.global_position.x > 0.0 and w.player.hp == hp0, "left map edge holds the player (x %.0f, hp %d)" % [w.player.global_position.x, w.player.hp])
	w.queue_free()
	await _frames(2)


# ---------------------------------------------------------------- movement

func _test_movement() -> void:
	var w := _make_world(0)
	await _frames(40)
	var p: Player = w.player
	check(p.is_on_floor(), "player lands on the floor")
	# run
	Input.action_press("move_right")
	await _frames(40)
	check(absf(p.velocity.x - Player.RUN) < 20.0, "run speed reaches RUN (%.0f)" % p.velocity.x)
	Input.action_release("move_right")
	await _frames(30)
	check(absf(p.velocity.x) < 5.0, "player stops when input released")
	# full jump: apex at least 3 tiles
	var y0 := p.global_position.y
	var top := y0
	Input.action_press("jump")
	for k in 50:
		await get_tree().physics_frame
		top = minf(top, p.global_position.y)
	Input.action_release("jump")
	await _frames(40)
	check(y0 - top >= 3 * Level.T, "full jump clears 3 tiles (%.0f px)" % (y0 - top))
	# short hop: tapping jump gives a lower arc (variable jump height)
	y0 = p.global_position.y
	var top2 := y0
	Input.action_press("jump")
	await _frames(3)
	Input.action_release("jump")
	for k in 40:
		await get_tree().physics_frame
		top2 = minf(top2, p.global_position.y)
	check(y0 - top2 < (y0 - top) * 0.75, "tap jump is lower than full jump (%.0f vs %.0f)" % [y0 - top2, y0 - top])
	await _frames(30)
	# dash covers ground fast
	var x0 := p.global_position.x
	Input.action_press("move_right")
	Input.action_press("dash")
	await _frames(2)
	Input.action_release("dash")
	await _frames(10)
	Input.action_release("move_right")
	check(p.global_position.x - x0 > 70.0, "dash moves at least 70 px in 12 frames (%.0f)" % (p.global_position.x - x0))
	w.queue_free()
	await _frames(2)
