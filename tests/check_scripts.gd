extends Node
## Parses every script in the project: godot --headless --path . -s tests/check_scripts.gd


func _ready() -> void:
	var bad := 0
	var files := []
	_walk("res://scripts", files)
	_walk("res://tests", files)
	for f in files:
		var s = load(f)
		if s == null or not (s is GDScript) or not s.can_instantiate() and not f.ends_with("check_scripts.gd"):
			if not (s is GDScript and (s as GDScript).get_instance_base_type() != ""):
				print("FAIL ", f)
				bad += 1
	print("checked %d scripts, %d failed" % [files.size(), bad])
	get_tree().quit(1 if bad > 0 else 0)


func _walk(dir: String, out: Array) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir + "/" + f)
	for sub in d.get_directories():
		_walk(dir + "/" + sub, out)
