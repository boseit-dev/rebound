extends Node
## Global state: settings, save slots, difficulty, input bindings and hit-stop.
## Autoloaded as `Game`. Gameplay scripts read from here; they never write files directly.

signal settings_changed
signal progress_changed

const SAVE_VERSION := 1
const SLOT_COUNT := 3
const HEART := 2 # health points per heart (allows half-heart damage on Story)
const CELL := 100.0 # energy per Rebound cell

const DIFF_NAMES := ["Story", "Normal", "Challenge"]
const DIFF_BLURB := [
	"Relaxed combat, wider timing windows, gentler damage.",
	"The intended experience.",
	"Harder hits, tighter windows, tougher foes. Physics unchanged.",
]
# dmg: health points per damage unit; hp: enemy health multiplier; parry: window (s);
# gain: energy gain multiplier; iframes: invulnerability after a hit; speed: enemy attack tempo.
const DIFF := [
	{"dmg": 1, "hp": 0.7, "parry": 0.24, "gain": 1.35, "iframes": 1.5, "speed": 0.85},
	{"dmg": 2, "hp": 1.0, "parry": 0.16, "gain": 1.0, "iframes": 1.1, "speed": 1.0},
	{"dmg": 3, "hp": 1.3, "parry": 0.115, "gain": 0.85, "iframes": 0.9, "speed": 1.15},
]

const REGIONS := ["city", "depths", "wilds", "core"]

const ABILITY_ORDER := ["bounce", "parry", "dash", "slam", "recover", "overcharge"]
const ABILITIES := {
	"bounce": {"name": "Super Bounce", "action": "rebound",
		"desc": "Spend one Rebound cell to launch yourself. Hold a direction to aim it. Usable in mid-air."},
	"parry": {"name": "Projectile Return", "action": "parry",
		"desc": "Parry just before a glowing attack lands to send it back. Perfect timing refunds more energy."},
	"dash": {"name": "Rebound Dash", "action": "dash",
		"desc": "Dash in eight directions. Ricochet off resonant stone and foes to refresh it."},
	"slam": {"name": "Impact Slam", "action": "attack",
		"desc": "Hold Down and attack in mid-air to plunge. The higher the fall, the bigger the shockwave."},
	"recover": {"name": "Air Recovery", "action": "jump",
		"desc": "Jump again in mid-air to spend a cell and catch yourself. Once per fall."},
	"overcharge": {"name": "Overcharge", "action": "overcharge",
		"desc": "With every cell full, unleash the Engine: faster, stronger, tireless dashes for a few seconds."},
}

const UPGRADES := {
	"edge": {"name": "Tempered Edge", "desc": "+1 damage on every strike.", "costs": [30, 70]},
	"coil": {"name": "Swift Coil", "desc": "Dash recovers 35% faster and rebounds give more energy.", "costs": [35]},
	"reservoir": {"name": "Deep Reservoir", "desc": "+1 Rebound cell.", "costs": [50]},
	"mend": {"name": "Mender's Thread", "desc": "Perfect parries restore half a heart.", "costs": [40]},
}

# action -> label, default keys (physical), mouse buttons, joypad buttons
const ACTIONS := {
	"move_left": {"label": "Move left", "keys": [KEY_A, KEY_LEFT], "mouse": [], "joy": [JOY_BUTTON_DPAD_LEFT]},
	"move_right": {"label": "Move right", "keys": [KEY_D, KEY_RIGHT], "mouse": [], "joy": [JOY_BUTTON_DPAD_RIGHT]},
	"up": {"label": "Aim up", "keys": [KEY_W, KEY_UP], "mouse": [], "joy": [JOY_BUTTON_DPAD_UP]},
	"down": {"label": "Aim down / Slam", "keys": [KEY_S, KEY_DOWN], "mouse": [], "joy": [JOY_BUTTON_DPAD_DOWN]},
	"jump": {"label": "Jump", "keys": [KEY_SPACE, KEY_W, KEY_UP], "mouse": [], "joy": [JOY_BUTTON_A]},
	"dash": {"label": "Dash", "keys": [KEY_SHIFT], "mouse": [], "joy": [JOY_BUTTON_B]},
	"attack": {"label": "Attack", "keys": [KEY_J], "mouse": [MOUSE_BUTTON_LEFT], "joy": [JOY_BUTTON_X]},
	"parry": {"label": "Parry", "keys": [KEY_K], "mouse": [MOUSE_BUTTON_RIGHT], "joy": [JOY_BUTTON_RIGHT_SHOULDER]},
	"rebound": {"label": "Super Bounce", "keys": [KEY_L], "mouse": [], "joy": [JOY_BUTTON_Y]},
	"overcharge": {"label": "Overcharge", "keys": [KEY_F], "mouse": [], "joy": [JOY_BUTTON_LEFT_SHOULDER]},
	"interact": {"label": "Interact", "keys": [KEY_E], "mouse": [], "joy": [JOY_BUTTON_BACK]},
	"pause": {"label": "Pause", "keys": [KEY_ESCAPE, KEY_P], "mouse": [], "joy": [JOY_BUTTON_START]},
}
const REBINDABLE := ["move_left", "move_right", "up", "down", "jump", "dash", "attack", "parry", "rebound", "overcharge", "interact"]

var settings: Dictionary = {}
var data: Dictionary = {} # live save of the current slot
var slot := 0 # 1..SLOT_COUNT; 0 = none
var dev_mode := false
var cam_zoom := 1.5
var _hitstop_on := false
var ui_theme: Theme

var font_title: FontFile
var font_body: FontFile
var font_bold: FontFile
var font_italic: FontFile


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	dev_mode = OS.is_debug_build()
	font_title = load("res://assets/fonts/Fraunces-SemiBold.woff2")
	font_body = load("res://assets/fonts/Nunito-SemiBold.woff2")
	font_bold = load("res://assets/fonts/Nunito-ExtraBold.woff2")
	font_italic = load("res://assets/fonts/Fraunces-Italic.woff2")
	load_settings()
	apply_binds()
	data = default_save()


# ---------------------------------------------------------------- settings

func default_settings() -> Dictionary:
	return {"master": 0.8, "music": 0.65, "sfx": 0.8, "reduce_shake": false, "reduce_flash": false,
		"fullscreen": false, "show_timer": false, "binds": {}}


func load_settings() -> void:
	settings = default_settings()
	var d := _read_json("user://settings.json")
	for k in settings.keys():
		if d.has(k) and typeof(d[k]) == typeof(settings[k]):
			settings[k] = d[k]
	for k in ["master", "music", "sfx"]:
		settings[k] = clampf(float(settings[k]), 0.0, 1.0)
	var clean := {}
	for a in settings.binds.keys():
		if a in REBINDABLE and (typeof(settings.binds[a]) == TYPE_FLOAT or typeof(settings.binds[a]) == TYPE_INT):
			clean[a] = int(settings.binds[a])
	settings.binds = clean


func save_settings() -> void:
	_write_json("user://settings.json", settings)
	settings_changed.emit()


func set_setting(key: String, value) -> void:
	settings[key] = value
	if key == "fullscreen":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if value else DisplayServer.WINDOW_MODE_WINDOWED)
	save_settings()


func apply_binds() -> void:
	for action in ACTIONS.keys():
		var def: Dictionary = ACTIONS[action]
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.35)
		InputMap.action_erase_events(action)
		var keys: Array = def.keys.duplicate()
		if settings.binds.has(action):
			keys[0] = int(settings.binds[action])
		for k in keys:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
		for m in def.mouse:
			var mb := InputEventMouseButton.new()
			mb.button_index = m
			InputMap.action_add_event(action, mb)
		for j in def.joy:
			var jb := InputEventJoypadButton.new()
			jb.button_index = j
			InputMap.action_add_event(action, jb)
	for pair in [["move_left", -1.0], ["move_right", 1.0]]:
		var jm := InputEventJoypadMotion.new()
		jm.axis = JOY_AXIS_LEFT_X
		jm.axis_value = pair[1]
		InputMap.action_add_event(pair[0], jm)
	for pair in [["up", -1.0], ["down", 1.0]]:
		var jm := InputEventJoypadMotion.new()
		jm.axis = JOY_AXIS_LEFT_Y
		jm.axis_value = pair[1]
		InputMap.action_add_event(pair[0], jm)


func rebind(action: String, physical_keycode: int) -> void:
	settings.binds[action] = physical_keycode
	apply_binds()
	save_settings()


func reset_binds() -> void:
	settings.binds = {}
	apply_binds()
	save_settings()


func key_name(action: String) -> String:
	var keys: Array = ACTIONS[action].keys
	var k: int = int(settings.binds.get(action, keys[0]))
	return OS.get_keycode_string(k)


# ---------------------------------------------------------------- difficulty

func diff(key: String) -> float:
	var i := clampi(int(data.get("difficulty", 1)), 0, 2)
	return float(DIFF[i][key])


# ---------------------------------------------------------------- save data

func default_save() -> Dictionary:
	var ab := {}
	for a in ABILITY_ORDER:
		ab[a] = false
	return {
		"version": SAVE_VERSION, "region": 0, "checkpoint": "", "hp_max": 5 * HEART, "cells": 3,
		"abilities": ab, "upgrades": {"edge": 0, "coil": 0, "reservoir": 0, "mend": 0},
		"aether": 0, "collected": [], "bosses": [], "flags": {}, "playtime": 0.0, "deaths": 0,
		"difficulty": 1, "ending": "", "completed": false, "updated": 0,
	}


func sanitize(d: Dictionary) -> Dictionary:
	var out := default_save()
	for k in out.keys():
		if not d.has(k):
			continue
		var want := typeof(out[k])
		var got := typeof(d[k])
		if want == got or (want == TYPE_INT and got == TYPE_FLOAT) or (want == TYPE_FLOAT and got == TYPE_INT):
			out[k] = d[k]
	out.region = clampi(int(out.region), 0, REGIONS.size() - 1)
	out.hp_max = clampi(int(out.hp_max), 3 * HEART, 10 * HEART)
	out.cells = clampi(int(out.cells), 3, 6)
	out.difficulty = clampi(int(out.difficulty), 0, 2)
	out.aether = maxi(0, int(out.aether))
	out.deaths = maxi(0, int(out.deaths))
	out.playtime = maxf(0.0, float(out.playtime))
	var ab := {}
	for a in ABILITY_ORDER:
		var v = out.abilities.get(a, false)
		ab[a] = typeof(v) == TYPE_BOOL and v  # only real booleans; bool("yes") would crash
	out.abilities = ab
	var up := {}
	for u in UPGRADES.keys():
		var v = out.upgrades.get(u, 0)
		up[u] = clampi(int(v) if typeof(v) in [TYPE_INT, TYPE_FLOAT] else 0, 0, UPGRADES[u].costs.size())
	out.upgrades = up
	var col := []
	for c in out.collected:
		if typeof(c) == TYPE_STRING:
			col.append(c)
	out.collected = col
	var bo := []
	for b in out.bosses:
		if typeof(b) == TYPE_STRING:
			bo.append(b)
	out.bosses = bo
	var fl := {}
	for k in out.flags.keys():
		if typeof(out.flags[k]) == TYPE_BOOL:
			fl[str(k)] = out.flags[k]
	out.flags = fl
	return out


func slot_path(i: int) -> String:
	return "user://save_%d.json" % i


## Reads a slot; falls back to its .bak copy when the main file is missing or corrupt.
func read_slot(i: int) -> Dictionary:
	var path := slot_path(i)
	var d := _read_json(path)
	if d.is_empty() and FileAccess.file_exists(path):
		push_warning("Save %d is corrupt; trying backup" % i)
		DirAccess.rename_absolute(path, path + ".corrupt")
	if d.is_empty() or int(d.get("version", -1)) != SAVE_VERSION:
		d = _read_json(path + ".bak")
	if d.is_empty():
		return {}
	return sanitize(d)


func slot_exists(i: int) -> bool:
	return not read_slot(i).is_empty()


func latest_slot() -> int:
	var best := 0
	var best_t := -1
	for i in range(1, SLOT_COUNT + 1):
		var d := read_slot(i)
		if not d.is_empty() and int(d.updated) > best_t:
			best_t = int(d.updated)
			best = i
	return best


func first_free_slot() -> int:
	for i in range(1, SLOT_COUNT + 1):
		if not slot_exists(i):
			return i
	return 0


func new_game(i: int, difficulty: int) -> void:
	slot = i
	data = default_save()
	data.difficulty = difficulty
	save_game()


func load_game(i: int) -> bool:
	var d := read_slot(i)
	if d.is_empty():
		return false
	slot = i
	data = d
	progress_changed.emit()
	return true


func save_game() -> void:
	if slot <= 0:
		return
	data.updated = int(Time.get_unix_time_from_system())
	_write_json(slot_path(slot), data)


func delete_slot(i: int) -> void:
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(slot_path(i) + suffix):
			DirAccess.remove_absolute(slot_path(i) + suffix)


# ---------------------------------------------------------------- progress helpers

func has_ability(id: String) -> bool:
	return bool(data.abilities.get(id, false))


func unlock(id: String) -> void:
	data.abilities[id] = true
	progress_changed.emit()


func is_collected(id: String) -> bool:
	return id in data.collected


func collect(id: String) -> void:
	if not is_collected(id):
		data.collected.append(id)
		progress_changed.emit()


func flag(id: String) -> bool:
	var v = data.flags.get(id, false)
	return typeof(v) == TYPE_BOOL and v


func set_flag(id: String, v := true) -> void:
	data.flags[id] = v


func boss_done(id: String) -> bool:
	return id in data.bosses


func max_cells() -> int:
	return int(data.cells) + int(data.upgrades.reservoir)


func upgrade_level(id: String) -> int:
	return int(data.upgrades.get(id, 0))


func upgrade_cost(id: String) -> int:
	var lv := upgrade_level(id)
	var costs: Array = UPGRADES[id].costs
	return -1 if lv >= costs.size() else int(costs[lv])


func buy_upgrade(id: String) -> bool:
	var c := upgrade_cost(id)
	if c < 0 or int(data.aether) < c:
		return false
	data.aether = int(data.aether) - c
	data.upgrades[id] = upgrade_level(id) + 1
	progress_changed.emit()
	return true


func format_time(t: float) -> String:
	var s := int(t)
	return "%d:%02d:%02d" % [s / 3600, (s / 60) % 60, s % 60]


# ---------------------------------------------------------------- feel

## Freezes gameplay for a few real-time milliseconds to sell an impact.
func hitstop(sec: float) -> void:
	if sec <= 0.0 or _hitstop_on:
		return
	_hitstop_on = true
	Engine.time_scale = 0.03
	await get_tree().create_timer(sec, true, false, true).timeout
	Engine.time_scale = 1.0
	_hitstop_on = false


# ---------------------------------------------------------------- files

func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	return parsed if parsed is Dictionary else {}


## Writes via a temp file and keeps the previous version as .bak, so a crash mid-write never loses progress.
func _write_json(path: String, d: Dictionary) -> void:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("Cannot write %s" % tmp)
		return
	f.store_string(JSON.stringify(d))
	f.close()
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(path + ".bak"):
			DirAccess.remove_absolute(path + ".bak")
		DirAccess.rename_absolute(path, path + ".bak")
	DirAccess.rename_absolute(tmp, path)
