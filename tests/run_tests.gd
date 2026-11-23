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
	await _test_edges()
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
	Game.set_flag("seen_help")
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


# ---------------------------------------------------------------- edge cases (try to break the player)

func _stand(w: GameWorld, tx: int) -> Vector2:
	# top-most floor in column tx that has air above it
	var lv: Level = w.level
	for ty in range(1, lv.h):
		if lv.cell(tx, ty) == Level.SOLID and lv.cell(tx, ty - 1) == Level.EMPTY:
			return Vector2(tx * Level.T + Level.T * 0.5, ty * Level.T - Player.HALF.y - 1)
	return Vector2.ZERO


func _embedded(w: GameWorld) -> bool:
	return w.level.rect_has(w.player.hurt_rect().grow(-3), Level.SOLID)


func _tap(action: String) -> void:
	Input.action_press(action)
	await _frames(2)
	Input.action_release(action)
	await _frames(2)


func _test_edges() -> void:
	var w := _make_world(0)
	await _frames(20)
	var p := w.player
	var lv := w.level
	var hp0 := p.hp
	# 0. first-time tip: walking up to an enemy explains how to fight it, once
	var foe: Node2D = w.enemies.get_child(0)
	p.global_position = foe.global_position + Vector2(-150, -10)
	await get_tree().create_timer(0.7).timeout
	check(Game.flag("tip_enemy"), "tips: meeting an enemy shows the attack tip")
	p.hp = p.hp_max
	hp0 = p.hp
	# 1. right map edge holds
	p.global_position = _stand(w, lv.w - 3)
	Input.action_press("move_right")
	await get_tree().create_timer(1.2).timeout
	Input.action_release("move_right")
	check(p.global_position.x < lv.w * Level.T and p.hp == hp0, "edge: right map edge holds (x %.0f / %d, hp %d)" % [p.global_position.x, lv.w * Level.T, p.hp])
	# 2. wall-jumping up the invisible left wall never escapes the map or hurts
	p.global_position = _stand(w, 1)
	await _frames(5)
	Input.action_press("move_left")
	for k in 25:
		await _tap("jump")
		await _frames(6)
	Input.action_release("move_left")
	await get_tree().create_timer(1.5).timeout
	check(p.global_position.x > 0.0 and p.hp == hp0, "edge: jumping against the left wall stays in the map unhurt (x %.0f y %.0f hp %d)" % [p.global_position.x, p.global_position.y, p.hp])
	# 3. Super Bounce straight up off the highest ground: may leave the top of the screen, never hurts
	p.global_position = _stand(w, 4)
	await _frames(5)
	for k in 3:
		p.energy = p.max_energy()
		p._super_bounce({"x": 0.0, "up": true, "down": false})
		await get_tree().create_timer(1.5).timeout
	check(p.hp == hp0 and not _embedded(w), "edge: repeated Super Bounce upward is safe (y %.0f hp %d)" % [p.global_position.y, p.hp])
	# 3b. flying high above the map (big launch) is not "out of bounds" while gravity points down
	p.iframes = 0.0
	p.global_position = Vector2(_stand(w, 40).x, -400)
	p.velocity = Vector2.ZERO
	await get_tree().create_timer(1.2).timeout
	check(p.hp == hp0, "edge: being above the top of the map does not hurt (hp %d/%d)" % [p.hp, hp0])
	# 4. tunnelling stress: huge launches and dashes from random open cells never embed Kael in rock
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var stuck := []
	for k in 120:
		var tx := rng.randi_range(2, lv.w - 3)
		var ty := rng.randi_range(2, lv.h - 3)
		if lv.cell(tx, ty) != Level.EMPTY or lv.cell(tx, ty - 1) != Level.EMPTY:
			continue
		p.global_position = Vector2(tx * Level.T + 16, ty * Level.T + 16)
		p.state = Player.S.NORMAL
		var dir := Vector2.from_angle(rng.randf() * TAU)
		if k % 2 == 0:
			p.velocity = dir * 2600.0
			p.state = Player.S.BOUNCE
			p.bounce_t = Player.BOUNCE_T
		else:
			p.dash_cd = 0.0
			p._start_dash({"x": signf(dir.x), "up": dir.y < -0.4, "down": dir.y > 0.4})
		await _frames(6)
		if _embedded(w):
			stuck.append(Vector2i(tx, ty))
	check(stuck.is_empty(), "edge: no launch or dash embeds Kael in rock (stuck from %s)" % str(stuck.slice(0, 5)))
	# 5. falling out of the bottom costs health and respawns on safe, solid ground
	p.global_position = _stand(w, 4)
	p.velocity = Vector2.ZERO
	p.state = Player.S.NORMAL
	await get_tree().create_timer(0.6).timeout
	p.hp = p.hp_max
	p.iframes = 0.0
	p.global_position = Vector2(p.global_position.x, lv.h * Level.T + 200)
	await get_tree().create_timer(0.8).timeout
	var below := p.global_position + Vector2(0, Player.HALF.y + 6)
	check(p.hp < p.hp_max and p.global_position.y < lv.h * Level.T and lv.cell_at(below) == Level.SOLID and not _embedded(w),
		"edge: falling out respawns on solid ground (y %.0f, hp %d/%d)" % [p.global_position.y, p.hp, p.hp_max])
	# 6. losing every heart restarts the whole level, not a beacon
	Game.data.checkpoint = "city:cp_test"
	var reloads := [0]
	w.request_reload.connect(func(): reloads[0] += 1)
	p.hp = 1
	p.iframes = 0.0
	p.hurt(5, p.global_position + Vector2(20, 0))
	await get_tree().create_timer(2.0).timeout
	check(reloads[0] == 1 and Game.data.checkpoint == "", "edge: out of hearts restarts the level from the start (reloads %d, checkpoint '%s')" % [reloads[0], Game.data.checkpoint])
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
	# cracked stone breaks to a plain swing and to a dash (not only the charged slash)
	var lv: Level = w.level
	var cracks := []
	for ty in lv.h:
		for tx in range(1, lv.w):
			if lv.cell(tx, ty) == Level.CRACKED and lv.cell(tx - 1, ty) == Level.EMPTY:
				if cracks.is_empty() or Vector2(cracks[0]).distance_to(Vector2(tx, ty)) > 4:
					cracks.append(Vector2i(tx, ty))
	check(cracks.size() >= 2, "city has cracked walls to test (%d)" % cracks.size())
	if cracks.size() >= 2:
		var c0: Vector2i = cracks[0]
		p.global_position = Vector2(c0.x * Level.T - 14, c0.y * Level.T + Level.T * 0.5)
		p.velocity = Vector2.ZERO
		p.facing = 1
		p._begin_attack("light")
		await _frames(12)
		check(lv.cell(c0.x, c0.y) != Level.CRACKED, "a plain swing breaks cracked stone")
		var c1: Vector2i = cracks[1]
		p.global_position = Vector2(c1.x * Level.T - 40, c1.y * Level.T + Level.T * 0.5)
		p.velocity = Vector2.ZERO
		p._start_dash({"x": 1.0, "up": false, "down": false})
		await _frames(10)
		check(lv.cell(c1.x, c1.y) != Level.CRACKED, "dashing into cracked stone breaks it")
	w.queue_free()
	await _frames(2)
