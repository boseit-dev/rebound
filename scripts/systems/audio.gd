extends Node
## Music (cross-faded), ambience and pooled sound effects. Autoloaded as `Audio`.
## All audio is original, synthesised offline by tools/gen_audio.py.

const SFX_DIR := "res://assets/audio/sfx/"
const MUSIC_DIR := "res://assets/audio/music/"
const POOL := 14

var _sfx := {}
var _pool: Array[AudioStreamPlayer] = []
var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _amb: AudioStreamPlayer
var _current := ""
var _current_amb := ""
var _tween: Tween
var _amb_tween: Tween
var _last_play := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus)
			AudioServer.set_bus_send(idx, "Master")
	for f in _list(SFX_DIR):
		_sfx[f.get_basename()] = load(SFX_DIR + f)
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
	_music_a = _make_player("Music")
	_music_b = _make_player("Music")
	_amb = _make_player("SFX")
	apply_volumes()
	Game.settings_changed.connect(apply_volumes)


func _make_player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


## Lists importable files, working in exported builds where only .import remaps exist.
func _list(dir: String) -> Array:
	var out := []
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for f in d.get_files():
		var name := f.trim_suffix(".import").trim_suffix(".remap")
		if (name.ends_with(".wav") or name.ends_with(".ogg")) and not name in out:
			out.append(name)
	return out


func apply_volumes() -> void:
	var s := Game.settings
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, float(s.master))))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(maxf(0.0001, float(s.music))))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear_to_db(maxf(0.0001, float(s.sfx))))


## Plays a one-shot. Repeats of the same sound within 40 ms are dropped to avoid harsh stacking.
func play(name: String, volume_db := 0.0, pitch_var := 0.06, pitch := 1.0) -> void:
	if not _sfx.has(name):
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_play.get(name, -1000)) < 40:
		return
	_last_play[name] = now
	var p: AudioStreamPlayer = null
	for c in _pool:
		if not c.playing:
			p = c
			break
	if p == null:
		p = _pool[0]
		_pool.push_back(_pool.pop_front())
	p.stream = _sfx[name]
	p.volume_db = volume_db
	p.pitch_scale = pitch * (1.0 + randf_range(-pitch_var, pitch_var))
	p.play()


func music(name: String, fade := 1.5) -> void:
	if name == _current:
		return
	_current = name
	var path := MUSIC_DIR + name + ".ogg"
	var incoming := _music_b if _music_a.playing else _music_a
	var outgoing := _music_a if incoming == _music_b else _music_b
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel(true)
	_tween.tween_interval(0.01)
	if name != "" and ResourceLoader.exists(path):
		var st: AudioStream = load(path)
		if st is AudioStreamOggVorbis:
			st.loop = true
		incoming.stream = st
		incoming.volume_db = -40.0
		incoming.play()
		_tween.tween_property(incoming, "volume_db", -5.0, fade)  # headroom under SFX
	if outgoing.playing:
		_tween.tween_property(outgoing, "volume_db", -40.0, fade)
		_tween.chain().tween_callback(outgoing.stop)


func ambience(name: String, fade := 2.0) -> void:
	if name == _current_amb:
		return
	_current_amb = name
	if _amb_tween:
		_amb_tween.kill()
	_amb_tween = create_tween()
	var path := MUSIC_DIR + "amb_" + name + ".ogg"
	_amb_tween.tween_property(_amb, "volume_db", -40.0, fade * 0.5)
	if name != "" and ResourceLoader.exists(path):
		_amb_tween.tween_callback(func():
			var st: AudioStream = load(path)
			if st is AudioStreamOggVorbis:
				st.loop = true
			_amb.stream = st
			_amb.play())
		_amb_tween.tween_property(_amb, "volume_db", -9.0, fade)
	else:
		_amb_tween.tween_callback(_amb.stop)


func current_music() -> String:
	return _current
