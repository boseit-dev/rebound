class_name CompletionScreen
extends Control
## Shown after the credits: a summary of the journey.

var main


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme()
	var bg := ColorRect.new()
	bg.color = Color("0a0d1a")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var p := UiKit.panel(560)
	var v := VBoxContainer.new()
	UiKit.fit(p, v)
	v.add_child(UiKit.title("Journey Complete", 36))
	v.add_child(UiKit.ornament(500))
	var e := "The Rebound Heart" if Game.data.ending == "rebound" else "The Restored Heart"
	v.add_child(UiKit.label("Ending: " + e, 18, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	var col := Game.data.collected as Array
	var shards := col.filter(func(c): return ":$:" in String(c)).size()
	var hearts := col.filter(func(c): return ":H:" in String(c)).size()
	var coils := col.filter(func(c): return ":U:" in String(c)).size()
	var secrets := col.filter(func(c): return String(c).begins_with("brk:")).size()
	var lines := [
		"Difficulty: %s" % Game.DIFF_NAMES[int(Game.data.difficulty)],
		"Time: %s" % Game.format_time(float(Game.data.playtime)),
		"Falls survived: %d" % int(Game.data.deaths),
		"Memory Shards: %d / %d" % [shards, Story.LORE.size()],
		"Heart Vessels: %d / %d   ·   Engine Coils: %d / %d" % [hearts, Regions.total("H"), coils, Regions.total("U")],
		"Hidden walls broken: %d" % secrets,
	]
	for l in lines:
		v.add_child(UiKit.label(l, 16, UiKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UiKit.label("When the world knocks you down, you rise stronger.", 15, UiKit.DIM, HORIZONTAL_ALIGNMENT_CENTER))
	var b := UiKit.button("Return to title", func(): main.show_menu(), 20)
	v.add_child(b)
	add_child(UiKit.center(p))
	UiKit.chain_focus([b])
	Audio.music("menu", 2.0)
