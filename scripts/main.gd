extends Node
## Scene router: title menu → opening cinematic → regions → ending → credits → completion.
## Every transition fades through black so no screen ever pops in.

var current: Node
var fade_layer: CanvasLayer
var fade: ColorRect
var busy := false


func _ready() -> void:
	get_tree().root.theme = UiKit.theme()
	fade_layer = CanvasLayer.new()
	fade_layer.layer = 100
	fade_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(fade_layer)
	fade = ColorRect.new()
	fade.color = Color(0.02, 0.02, 0.04, 1)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_layer.add_child(fade)
	if Game.settings.fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	var dev := _dev_start()
	if dev >= 0:
		load_region(dev)
	else:
		show_menu()


## Debug builds accept ?region=N (web) or --region=N (desktop) to jump straight into a region.
func _dev_start() -> int:
	if not Game.dev_mode:
		return -1
	var arg := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--region="):
			arg = a.substr(9)
	if OS.has_feature("web"):
		var q = JavaScriptBridge.eval("new URLSearchParams(location.search).get('region') || ''")
		if q is String and q != "":
			arg = q
		var z = JavaScriptBridge.eval("new URLSearchParams(location.search).get('zoom') || ''")
		if z is String and z != "":
			Game.cam_zoom = float(z)
	if arg == "":
		return -1
	Game.slot = 3
	Game.data = Game.default_save()
	var r := clampi(int(arg), 0, 3)
	Game.set_flag("engine")
	var grant: Array = [["bounce", "parry"], ["bounce", "parry", "dash", "slam"], ["bounce", "parry", "dash", "slam", "recover"], Game.ABILITY_ORDER][r]
	for a in grant:
		Game.unlock(a)
	if r >= 3:
		Game.unlock("overcharge")
	for i in r:
		Game.data.bosses.append(["sentinel", "titan", "stag"][i])
	return r


func _swap(n: Node) -> void:
	if current:
		current.queue_free()
	current = n
	add_child(n)


## Full-screen screens (menu, cutscenes, completion) sit directly under this Node, so keep them
## matched to the viewport: a page that starts in a hidden/zero-size tab otherwise keeps a stale rect.
func _process(_delta: float) -> void:
	var c := current as Control
	if c:
		var vs := get_viewport().get_visible_rect().size
		if c.size != vs or c.position != Vector2.ZERO:
			c.position = Vector2.ZERO
			c.size = vs


func _fade_to(alpha: float, dur := 0.45) -> void:
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(fade, "color:a", alpha, dur)
	await tw.finished


func show_menu() -> void:
	get_tree().paused = false
	await _fade_to(1.0, 0.3)
	var m := MainMenu.new()
	m.main = self
	_swap(m)
	Audio.music("menu")
	Audio.ambience("")
	await _fade_to(0.0, 0.6)


func start_new(slot: int, difficulty: int) -> void:
	Game.new_game(slot, difficulty)
	await play_cinematic("opening")
	load_region(0)


func continue_game(slot: int) -> void:
	if Game.load_game(slot):
		if Game.flag("escaped"):
			load_ending()
		else:
			load_region(int(Game.data.region))


func load_region(i: int) -> void:
	if busy:
		return
	busy = true
	get_tree().paused = false
	await _fade_to(1.0)
	var w := GameWorld.new()
	w.setup(i)
	w.request_region.connect(load_region)
	w.request_reload.connect(func(): load_region(int(Game.data.region)))
	w.request_menu.connect(show_menu)
	w.request_ending.connect(load_ending)
	_swap(w)
	busy = false
	await _fade_to(0.0, 0.7)


func play_cinematic(kind: String) -> void:
	await _fade_to(1.0)
	var c := Cutscene.new()
	c.kind = kind
	_swap(c)
	await _fade_to(0.0, 0.8)
	await c.finished
	await _fade_to(1.0, 0.8)


func load_ending() -> void:
	get_tree().paused = false
	await play_cinematic("choice")
	await play_cinematic("ending")
	Game.data.completed = true
	Game.save_game()
	await play_cinematic("credits")
	var s := CompletionScreen.new()
	s.main = self
	_swap(s)
	await _fade_to(0.0, 0.8)
