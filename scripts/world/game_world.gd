class_name GameWorld
extends Node2D
## One playable region: builds the level, spawns everything from its markers, and is the
## hub other systems talk to (combat queries, story events, bosses, checkpoints, UI).

signal request_region(index: int)
signal request_reload
signal request_menu
signal request_ending

var ENEMY_TYPES := {"a": Crawler, "s": Scout, "u": Guardian, "t": Caster, "h": Charger, "d": Warden, "x": Mite, "k": Knight}
var BOSS_TYPES := {"sentinel": IronSentinel, "titan": ForgeTitan, "stag": HollowStag, "heart": FracturedHeart}

var region_index := 0
var region: Dictionary
var level: Level
var player: Player
var echo: EchoBot
var camera: GameCamera
var fx: FX
var fxa: FX
var bg: Background
var hud: Hud
var dialogue: DialogueBox
var pause_menu: PauseMenu
var rest_menu: RestMenu
var objects: Node2D
var enemies: Node2D
var shots: Node2D
var boss: Boss
var boss_marker := {}
var arena := Rect2()
var arena_walls: StaticBody2D
var chase: ChaseWall
var gravity_flip := false
var interactable: WorldObject
var _locks := 0
var _cinematic := false
var _flash_rect: ColorRect
var _boss_started := false


func setup(index: int) -> void:
	region_index = index
	region = Regions.get_region(index)


func _ready() -> void:
	Engine.time_scale = 1.0
	var bl := CanvasLayer.new()
	bl.layer = -10
	add_child(bl)
	bg = Background.new()
	bl.add_child(bg)
	var cm := CanvasModulate.new()
	add_child(cm)
	level = Level.new()
	level.build(region)
	add_child(level)
	cm.color = level.pal.modulate
	objects = Node2D.new()
	add_child(objects)
	enemies = Node2D.new()
	add_child(enemies)
	player = Player.new()
	player.world = self
	player.level = level
	player.position = _spawn_point()
	add_child(player)
	shots = Node2D.new()
	add_child(shots)
	echo = EchoBot.new()
	echo.player = player
	add_child(echo)
	fx = FX.new(false)
	fxa = FX.new(true)
	add_child(fx)
	add_child(fxa)
	camera = GameCamera.new()
	camera.target = player
	camera.bounds = Rect2(Vector2.ZERO, level.size_px())
	camera.zoom = Vector2.ONE * Game.cam_zoom
	add_child(camera)
	camera.make_current()
	camera.snap()
	bg.setup(level.style, camera, level.size_px().y)
	_spawn_markers()
	# UI
	hud = Hud.new()
	hud.world = self
	add_child(hud)
	dialogue = DialogueBox.new()
	add_child(dialogue)
	pause_menu = PauseMenu.new()
	pause_menu.world = self
	add_child(pause_menu)
	rest_menu = RestMenu.new()
	rest_menu.world = self
	add_child(rest_menu)
	var fl := CanvasLayer.new()
	fl.layer = 15
	add_child(fl)
	_flash_rect = ColorRect.new()
	_flash_rect.color = Color(1, 1, 1, 0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fl.add_child(_flash_rect)
	player.died.connect(_on_player_died)
	Audio.music(region.music)
	Audio.ambience(region.style)
	Game.data.region = region_index
	_arrive.call_deferred()


func _arrive() -> void:
	if _restarted:
		_restarted = false
		hud.banner("Out of hearts", "The level starts again from the beginning. What you found is kept.")
		return
	hud.region_card(Story.REGION_CARDS[region_index][0], Story.REGION_CARDS[region_index][1])
	var ev: String = region.get("arrive_event", "")
	if ev != "" and not Game.flag("ev_" + ev):
		Game.set_flag("ev_" + ev)
		await get_tree().create_timer(1.2).timeout
		await story_event(ev)
	if Game.flag("ev_wake") or region_index > 0: # opening already played (old save / later region)
		_show_help_once()
	if Game.boss_done("heart") and region_index == 3 and not Game.flag("escaped") and chase:
		await get_tree().create_timer(1.0).timeout
		_start_escape()


func _spawn_point() -> Vector2:
	var cp: String = Game.data.checkpoint
	for m in level.markers:
		if m.ch == "C" and cp == "%s:C:%d:%d" % [level.rid, m.cell.x, m.cell.y]:
			return m.pos + Vector2(20, 2)
	for m in level.markers:
		if m.ch == "P":
			return m.pos + Vector2(0, 2)
	return Vector2(64, 64)


func _spawn_markers() -> void:
	var gate_cells := []
	var crumble_runs := {}
	for y in level.h:
		for x in level.w:
			if level.cell(x, y) == Level.GATE:
				gate_cells.append(Vector2i(x, y))
	# gates: vertical runs
	var used := {}
	for c in gate_cells:
		if used.has(c):
			continue
		var run := [c]
		used[c] = true
		var n: Vector2i = c + Vector2i(0, 1)
		while level.cell(n.x, n.y) == Level.GATE:
			run.append(n)
			used[n] = true
			n += Vector2i(0, 1)
		var g := Gate.new()
		g.setup(self, run)
		objects.add_child(g)
	# crumbling ledges: horizontal runs
	for y in level.h:
		var x := 0
		while x < level.w:
			if level.cell(x, y) == Level.CRUMBLE:
				var x0 := x
				while x < level.w and level.cell(x, y) == Level.CRUMBLE:
					x += 1
				var cr := Crumble.new()
				cr.setup(self, Rect2(x0 * Level.T, y * Level.T, (x - x0) * Level.T, Level.T))
				objects.add_child(cr)
			else:
				x += 1
	var lbr := {}
	for m in level.markers:
		var ch: String = m.ch
		if ENEMY_TYPES.has(ch):
			var e: Enemy = ENEMY_TYPES[ch].new()
			e.setup(self, m.pos, m.params)
			enemies.add_child(e)
			continue
		var o: Node = null
		match ch:
			"C": o = Checkpoint.new()
			"*", "o", "$", "H", "U": o = Pickup.new()
			"A": o = Shrine.new()
			"E": o = ExitGate.new()
			"n": o = Npc.new()
			"g": o = GearHazard.new()
			"c": o = Crusher.new()
			"!": o = SlamSwitch.new()
			"T": o = StoryTrigger.new()
			"l", "W", "Y": o = Decor.new()
			"Z":
				chase = ChaseWall.new()
				o = chase
			"m":
				var mv := Mover.new()
				mv.setup(self, m)
				objects.add_child(mv)
			"[", "]", "K":
				lbr[ch] = m
		if o:
			o.setup(self, m)
			objects.add_child(o)
	if lbr.has("K") and lbr.has("[") and lbr.has("]"):
		boss_marker = lbr
		var lx: float = lbr["["].cell.x * Level.T
		var rx: float = (lbr["]"].cell.x + 1) * Level.T
		var fy: float = (lbr["K"].cell.y + 1) * Level.T
		var top := fy - float(lbr["K"].params.get("h", 15)) * Level.T
		arena = Rect2(lx, top, rx - lx, fy - top)
		var bid: String = lbr["K"].params.get("boss", "")
		if BOSS_TYPES.has(bid) and not Game.boss_done(bid):
			boss = BOSS_TYPES[bid].new()
			boss.setup(self, lbr["K"].pos, arena)
			boss.defeated.connect(_on_boss_defeated)
			add_child(boss)


# ---------------------------------------------------------------- loop

var _tip_t := 0.0
static var _restarted := false # set on death so the fresh level can say why it started over


func _process(delta: float) -> void:
	if not get_tree().paused:
		Game.data.playtime = float(Game.data.playtime) + delta
		_tip_t -= delta
		if _tip_t <= 0.0:
			_tip_t = 0.3
			_first_time_tips()
	_update_interactable()
	if boss and not _boss_started and arena.has_area():
		var px := player.global_position.x
		if px > arena.position.x + 56 and px < arena.end.x - 20 and player.global_position.y > arena.position.y:
			_boss_started = true
			_start_boss()
	if _flash_rect.color.a > 0.0:
		_flash_rect.color.a = maxf(0.0, _flash_rect.color.a - delta * 2.5)


func _tip(id: String, title: String, body: String) -> bool:
	# each tip shows once per save, the first time the player meets the thing it explains
	if Game.flag("tip_" + id):
		return false
	Game.set_flag("tip_" + id)
	hud.banner(title, body)
	return true


func _first_time_tips() -> void:
	if _cinematic or _locks > 0 or player.state == Player.S.DEAD:
		return
	var near := Rect2(player.global_position - Vector2(170, 90), Vector2(340, 160))
	var atk := Game.key_name("attack")
	if level.rect_has(near, Level.SPIKE) and _tip("spike", "Spikes", "They cost a heart. Jump over, or press %s + %s in the air to bounce off them." % [Game.key_name("down"), atk]):
		return
	if level.rect_has(near.grow(-40), Level.CRACKED) and _tip("cracked", "Cracked wall", "Hit it with %s or dash into it to break it open. There is a secret behind." % atk):
		return
	for e in enemies.get_children():
		if e is Enemy and e.st != Enemy.DEAD and e.global_position.distance_to(player.global_position) < 280.0:
			if _tip("enemy", "Enemy", "Press %s to attack. Touching it costs a heart; red marks show where it will strike." % atk):
				return
			break
	if player.hp <= Game.HEART and player.hp > 0 and _tip("lowhp", "Last heart!", "Lose it and the level restarts. A glowing beacon will heal you."):
		return


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not get_tree().paused and _locks == 0:
		pause_menu.open()
		get_viewport().set_input_as_handled()
	if Game.dev_mode and event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_F1, KEY_F2, KEY_F3, KEY_F4:
				_dev_jump(event.physical_keycode - KEY_F1)
			KEY_F5:
				for a in Game.ABILITY_ORDER:
					Game.unlock(a)
				Game.set_flag("engine")
				player.energy = player.max_energy()
				player.energy_changed.emit()
			KEY_F6:
				if boss:
					boss.take_hit(boss.max_hp / 4, Vector2.ZERO, "dev", boss.global_position)
			KEY_F7:
				player.global_position = arena.position + Vector2(40, arena.size.y - 40) if arena.has_area() else player.global_position


func _dev_jump(i: int) -> void:
	Game.data.checkpoint = ""
	request_region.emit(i)


func _update_interactable() -> void:
	var best: WorldObject = null
	var bd := 52.0
	for o in get_tree().get_nodes_in_group("interactable"):
		var d: float = o.global_position.distance_to(player.global_position)
		if d < bd and o.interact_prompt() != "":
			bd = d
			best = o
	interactable = best


func try_interact() -> void:
	if interactable and _locks == 0:
		interactable.interact()


func input_locked() -> bool:
	return _locks > 0


func cutscene_active() -> bool:
	return _cinematic


func lock_input(on: bool) -> void:
	_locks = maxi(0, _locks + (1 if on else -1))
	player.lock(_locks > 0)


# ---------------------------------------------------------------- feedback

func shake(a: float) -> void:
	camera.add_trauma(a)


func flash(c: Color, a: float) -> void:
	if Game.settings.reduce_flash:
		a *= 0.25
	_flash_rect.color = Color(c, a)


func on_player_hurt(units: float) -> void:
	shake(0.35 + units * 0.1)
	flash(Palettes.DANGER, 0.25)
	Game.hitstop(0.09)


func add_projectile(p: Node) -> void:
	shots.add_child(p)


# ---------------------------------------------------------------- combat queries

func player_attack(rect: Rect2, dmg: int, dir: Vector2, kind: String, hitset: Dictionary, _kb: float) -> int:
	var hits := 0
	for h in get_tree().get_nodes_in_group("hurtable"):
		var id := h.get_instance_id()
		if hitset.has(id):
			continue
		for r in h.hit_rects():
			if rect.intersects(r):
				hitset[id] = true
				var at := rect.intersection(r).get_center()
				if h.take_hit(dmg, dir, kind, at):
					hits += 1
					var heavy := kind in ["light3", "charged", "dash"]
					if heavy and "kb" in h and not h.get("heavy"):
						h.kb *= 1.8 # finishers throw enemies further
					camera.kick(dir if dir != Vector2.ZERO else Vector2(player.facing, 0), 7.0 if heavy else 3.5)
					if h is Enemy and h.st == Enemy.DEAD:
						_kill_pop(at, dir)
					# impact: white sparks thrown along the swing, and a quick ring
					fxa.burst(at, Color(1, 0.95, 0.85), 9, 300, 0.22, 2.5, 0, 1.6, dir.angle() if dir != Vector2.ZERO else 0.0)
					fxa.ring(at, Palettes.ENERGY_HOT, 24, 0.18, 4)
				break
	for s in get_tree().get_nodes_in_group("switch"):
		if rect.grow(6).has_point(s.global_position):
			s.try_press(true)
	return hits


func _kill_pop(at: Vector2, dir: Vector2) -> void:
	Game.hitstop(0.1)
	camera.punch(0.035)
	shake(0.22)
	fxa.ring(at, Color(1, 1, 1), 46, 0.25, 5)
	fxa.burst(at, Palettes.ENERGY_HOT, 14, 380, 0.35, 3, 0, 1.2, dir.angle() if dir != Vector2.ZERO else 0.0)


func player_shockwave(pos: Vector2, radius: float, dmg: int) -> void:
	for h in get_tree().get_nodes_in_group("hurtable"):
		for r in h.hit_rects():
			var c := Vector2(clampf(pos.x, r.position.x, r.end.x), clampf(pos.y, r.position.y, r.end.y))
			if c.distance_to(pos) <= radius:
				var dir := Vector2(signf(c.x - pos.x), -0.3)
				if h.take_hit(dmg, dir, "shock", c):
					player.add_combo()
				break
	if boss:
		boss.on_shockwave(pos, radius)
	level.break_in_radius(pos, radius * 0.8, fx)
	for s in get_tree().get_nodes_in_group("switch"):
		if s.global_position.distance_to(pos) < radius + 16:
			s.try_press(false)


func explosion(pos: Vector2, radius: float, player_units: int, enemy_dmg: int) -> void:
	fxa.ring(pos, Color(1.0, 0.7, 0.3), radius, 0.4, 8)
	fxa.burst(pos, Color(1.0, 0.75, 0.35), 24, 300, 0.6, 3.5, 200)
	fx.burst(pos, Color(0.3, 0.25, 0.25, 0.8), 12, 120, 1.0, 6, -40)
	shake(0.4)
	Audio.play("explode")
	if player.hurt_rect().get_center().distance_to(pos) < radius:
		player.receive_attack(player_units, pos, false)
	for h in get_tree().get_nodes_in_group("enemy"):
		if h.global_position.distance_to(pos) < radius and h.global_position.distance_to(pos) > 1.0:
			h.take_hit(enemy_dmg, (h.global_position - pos).normalized(), "shock", h.global_position)
	level.break_in_radius(pos, radius * 0.8, fx)


func drop_loot(pos: Vector2, n: int) -> void:
	for i in n:
		_drop("aether", pos)
	var chance := 0.25 if Game.diff("dmg") < 2 else 0.12
	if player.hp < player.hp_max and randf() < chance:
		_drop("heal", pos)


func _drop(kind: String, pos: Vector2) -> void:
	var p := Pickup.new()
	p.world = self
	p.kind = kind
	p.dropped = true
	p.amount = 1
	p.position = pos
	p.vel = Vector2(randf_range(-140, 140), randf_range(-320, -160))
	objects.add_child.call_deferred(p)


func hazard_respawn(p: Player) -> void:
	fxa.burst(p.global_position, Palettes.ENERGY, 12, 160, 0.5, 3, -40)
	var tw := create_tween()
	tw.tween_interval(0.28)
	tw.tween_callback(func():
		p.global_position = p.safe_pos
		p.velocity = Vector2.ZERO
		p.iframes = maxf(p.iframes, 0.8)
		fxa.ring(p.global_position, Palettes.ENERGY, 40, 0.4, 4))


# ---------------------------------------------------------------- progress

func on_checkpoint(cp: Checkpoint) -> void:
	Game.data.checkpoint = cp.uid
	Game.data.region = region_index
	player.heal(player.hp_max)
	Game.save_game()
	hud.toast("Echo Beacon lit — progress saved")


func open_rest(cp: Checkpoint) -> void:
	player.heal(player.hp_max)
	Game.save_game()
	rest_menu.open()


func grant_ability(id: String, at: Vector2) -> void:
	Game.unlock(id)
	fxa.ring(at, Color("ffe0a0"), 90, 0.8, 6)
	fxa.burst(at, Color("ffe0a0"), 30, 260, 1.0, 3, -60)
	shake(0.3)
	Audio.play("ability")
	lock_input(true)
	await hud.ability_card(id)
	lock_input(false)
	var scene := id + "_shrine"
	if Story.SCENES.has(scene):
		await say(scene)
	Game.save_game()


func notify(title: String, body: String) -> void:
	hud.banner(title, body)


func show_lore(key: String) -> void:
	if Story.LORE.has(key):
		await say_lines([{"who": "", "text": Story.LORE[key], "title": "Memory Shard"}])


func echo_say(text: String, dur := 3.0) -> void:
	if echo.visible:
		echo.say(Story.fmt(text), dur)


func talk_npc(id: String) -> void:
	var meet := id + "_meet"
	if Story.SCENES.has(meet) and not Game.flag("ev_" + meet):
		Game.set_flag("ev_" + meet)
		await say(meet)
		return
	var sets: Array = Story.NPC_LINES.get(id, [])
	if sets.is_empty():
		return
	var k := "talk_" + id
	var i := int(Game.data.flags.get(k, 0))
	Game.data.flags[k] = i + 1
	await say_lines(sets[i % sets.size()])


func say(scene: String) -> void:
	if Story.SCENES.has(scene):
		await say_lines(Story.SCENES[scene])


func say_lines(lines: Array) -> void:
	_locks += 1
	player.lock(true)
	get_tree().paused = true
	await dialogue.play(lines)
	get_tree().paused = false
	_locks -= 1
	player.lock(_locks > 0)


func reveal_point(pos: Vector2) -> void:
	lock_input(true)
	_cinematic = true
	camera.focus_point = pos
	await get_tree().create_timer(1.3).timeout
	camera.focus_point = null
	_cinematic = false
	lock_input(false)


func set_gravity_flip(on: bool) -> void:
	gravity_flip = on
	flash(Color(0.8, 0.6, 1.0), 0.3)
	shake(0.3)
	Audio.play("gravity")


func on_heart_phase3() -> void:
	shake(0.8)
	gravity_flip = false
	Audio.music("boss_heart_final", 0.5)


## Story events fired by triggers. Most just play a dialogue scene; a few change the world.
func story_event(id: String) -> void:
	match id:
		"engine":
			Game.set_flag("engine")
			Game.unlock("bounce")
			player.energy = Game.CELL
			player.energy_changed.emit()
			fxa.ring(player.global_position, Palettes.ENERGY, 120, 1.0, 8)
			fxa.burst(player.global_position, Palettes.ENERGY, 40, 300, 1.2, 3, -40)
			flash(Palettes.ENERGY, 0.5)
			shake(0.4)
			Audio.play("ability")
			await say("engine")
			lock_input(true)
			await hud.ability_card("bounce")
			lock_input(false)
			Game.save_game()
		_:
			if id.begins_with("echo:"):
				echo_say(id.substr(5), 3.5)
			elif Story.SCENES.has(id):
				await say(id)
				if id == "wake": # after Kael wakes: the goal, controls and dangers, once
					_show_help_once()


func _show_help_once() -> void:
	if Game.flag("seen_help"):
		return
	Game.set_flag("seen_help")
	Game.save_game()
	await get_tree().create_timer(0.5).timeout
	pause_menu.open("help")


# ---------------------------------------------------------------- bosses

func _start_boss() -> void:
	_cinematic = true
	lock_input(true)
	camera.lock_rect = arena
	arena_walls = StaticBody2D.new()
	arena_walls.collision_layer = Level.LAYER_WORLD
	for x in [arena.position.x - 16, arena.end.x + 16]:
		var cs := CollisionShape2D.new()
		var rs := RectangleShape2D.new()
		rs.size = Vector2(32, arena.size.y + 400)
		cs.shape = rs
		cs.position = Vector2(x, arena.get_center().y - 200)
		arena_walls.add_child(cs)
	add_child(arena_walls)
	Audio.music("")
	camera.focus_point = boss.global_position + Vector2(0, -140)
	# waking beat: the dormant guardian's eye kindles, then it rises shedding dust
	await get_tree().create_timer(0.7).timeout
	var tw := create_tween()
	tw.tween_property(boss, "wake", 0.35, 0.5)
	tw.tween_interval(0.25)
	tw.tween_property(boss, "wake", 1.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(0.75).timeout
	Audio.play("boss_roar")
	shake(0.5)
	var bp := boss.global_position
	fx.burst(bp + Vector2(0, -8), Color(0.62, 0.56, 0.5, 0.8), 26, 220, 0.9, 5, 260, PI, -PI / 2)
	fx.burst(bp + Vector2(0, -110), Color(0.55, 0.62, 0.35, 0.9), 14, 140, 1.1, 3, 420)
	fxa.ring(bp + Vector2(0, -112), Color(1.0, 0.75, 0.4, 0.9), 90, 0.5, 5)
	await get_tree().create_timer(1.0).timeout
	hud.boss_title(boss.display_name, boss.subtitle)
	await get_tree().create_timer(1.6).timeout
	camera.focus_point = null
	_cinematic = false
	lock_input(false)
	var intro := boss.boss_id + "_intro"
	if not Game.flag("ev_" + intro):
		Game.set_flag("ev_" + intro)
		await say(intro)
	Audio.music(region.boss_music)
	boss.start()
	hud.show_boss(boss)


func on_boss_dying(_b: Boss) -> void:
	Audio.music("", 2.0)
	shake(0.9)
	flash(Color.WHITE, 0.6)
	Game.hitstop(0.25)
	player.iframes = 4.0
	for s in shots.get_children():
		s.queue_free()


func _on_boss_defeated() -> void:
	var id := boss.boss_id
	Game.data.bosses.append(id)
	hud.hide_boss()
	gravity_flip = false
	camera.lock_rect = Rect2()
	if arena_walls:
		arena_walls.queue_free()
	var at := boss.global_position + Vector2(0, -60)
	boss.queue_free()
	boss = null
	fxa.ring(at, Color.WHITE, 140, 1.2, 8)
	Audio.play("fragment")
	Audio.music(region.music, 3.0)
	await get_tree().create_timer(1.0).timeout
	await say(id + "_down")
	var reward: String = region.get("boss_reward", "")
	if reward != "":
		await grant_ability(reward, player.global_position)
	notify("Heart Fragment", "%d of 4 recovered" % Game.data.bosses.size())
	Game.save_game()
	if id == "heart":
		_start_escape()


func _start_escape() -> void:
	if chase == null or chase.active:
		return
	if not Game.flag("ev_escape"):
		Game.set_flag("ev_escape")
		await say("escape")
	Audio.music("escape")
	chase.start()


# ---------------------------------------------------------------- transitions

func goto_region(i: int) -> void:
	if i >= Game.REGIONS.size():
		Game.set_flag("escaped")
		Game.save_game()
		request_ending.emit()
		return
	Game.data.region = i
	Game.data.checkpoint = ""
	Game.save_game()
	request_region.emit(i)


func _on_player_died() -> void:
	gravity_flip = false
	Game.data.checkpoint = "" # out of hearts: the whole level starts over (found items stay found)
	_restarted = true
	request_reload.emit()


func quit_to_menu() -> void:
	get_tree().paused = false
	request_menu.emit()
