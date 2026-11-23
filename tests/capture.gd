extends "res://tests/run_tests.gd"
## Renders a boss fight to a PNG for visual checks (needs a real window, not --headless).
##   open -g -n -a ~/Applications/Godot.app --args --path <repo> res://tests/capture.tscn -- <region> <out.png> [phase] [secs]


func _ready() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	get_window().position = Vector2i(30000, 30000) # keep it off the user's screen
	var a := OS.get_cmdline_user_args()
	var region := int(a[0])
	var out: String = a[1]
	var w := _make_world(region)
	await _frames(20)
	w.player.global_position = Vector2(w.arena.get_center().x - 160, w.arena.end.y - 30)
	w.player.iframes = 999.0 # stay alive for the shot
	await get_tree().create_timer(float(a[3]) if a.size() > 3 else 6.0).timeout
	if a.size() > 2 and int(a[2]) > 1 and w.boss:
		w.boss.hp = int(w.boss.max_hp * (0.4 if int(a[2]) == 2 else 0.15))
		await get_tree().create_timer(3.0).timeout
	if a.size() > 4: # wide shot: zoom out to see the whole boss
		w.camera.zoom = Vector2.ONE * float(a[4])
		w.camera.focus_point = w.arena.get_center()
		await get_tree().create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
	get_tree().quit()
