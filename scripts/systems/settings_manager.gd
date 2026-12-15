extends Node
## Autoload "Settings": persistent game settings + input action registration.

signal setting_changed(section: String, key: String, value: Variant)

const SAVE_PATH := "user://settings.cfg"
const DEFAULTS_PATH := "res://data/settings/defaults.json"

const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080),
	Vector2i(2560, 1440), Vector2i(3840, 2160),
]

var video := {
	"resolution": Vector2i(1920, 1080),
	"fullscreen": false,
	"vsync": true,
	"texture_quality": "high",
	"shadow_quality": "medium",
	"effect_quality": "high",
	"draw_distance": 250.0,
}
var audio := {"master": 0.9, "music": 0.7, "sfx": 0.9, "ambient": 0.7, "ui": 0.8}
var controls := {"mouse_sensitivity": 1.6, "mouse_inverted": false}
var gameplay := {"language": "ru", "show_hud": true, "default_bot_difficulty": "normal"}

const DEFAULT_ACTIONS := {
	"move_forward": KEY_W,
	"move_back": KEY_S,
	"move_left": KEY_A,
	"move_right": KEY_D,
	"jump": KEY_SPACE,
	"sprint": KEY_SHIFT,
	"crouch": KEY_CTRL,
	"interact": KEY_E,
	"scoreboard": KEY_TAB,
	"pause": KEY_ESCAPE,
}

var _action_binds := {}


func _ready() -> void:
	_load_defaults_file()
	_register_actions()
	load_settings()


func _load_defaults_file() -> void:
	if not FileAccess.file_exists(DEFAULTS_PATH):
		return
	var file := FileAccess.open(DEFAULTS_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		if parsed.has("video"):
			var v: Dictionary = parsed["video"]
			video["resolution"] = Vector2i(int(v.get("resolution", [1920, 1080])[0]), int(v.get("resolution", [1920, 1080])[1]))
		for section in ["audio", "controls", "gameplay"]:
			if parsed.has(section) and parsed[section] is Dictionary:
				for key in parsed[section]:
					if self.get(section) is Dictionary:
						(self.get(section) as Dictionary)[key] = parsed[section][key]


func _register_actions() -> void:
	for action in DEFAULT_ACTIONS:
		_ensure_action(action, DEFAULT_ACTIONS[action])
	_ensure_mouse_action("fire", MOUSE_BUTTON_LEFT)
	_ensure_mouse_action("aim", MOUSE_BUTTON_RIGHT)
	_ensure_wheel_action("weapon_next", MOUSE_BUTTON_WHEEL_UP)
	_ensure_wheel_action("weapon_prev", MOUSE_BUTTON_WHEEL_DOWN)
	for slot in 6:
		_ensure_action("weapon_%d" % (slot + 1), [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6][slot])


func _ensure_action(action: String, default_key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	if _action_binds.has(action):
		default_key = int(_action_binds[action]) as Key
	var has_key := false
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			has_key = true
	if not has_key:
		var ev := InputEventKey.new()
		ev.physical_keycode = default_key
		InputMap.action_add_event(action, ev)


func _ensure_mouse_action(action: String, button: MouseButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	if InputMap.action_get_events(action).is_empty():
		var ev := InputEventMouseButton.new()
		ev.button_index = button
		InputMap.action_add_event(action, ev)


func _ensure_wheel_action(action: String, button: MouseButton) -> void:
	_ensure_mouse_action(action, button)


func load_settings() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		apply_all()
		return
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		apply_all()
		return
	for key in video:
		video[key] = cfg.get_value("video", key, video[key])
	for key in audio:
		audio[key] = cfg.get_value("audio", key, audio[key])
	for key in controls:
		controls[key] = cfg.get_value("controls", key, controls[key])
	for key in gameplay:
		gameplay[key] = cfg.get_value("gameplay", key, gameplay[key])
	var binds: Dictionary = cfg.get_value("controls", "action_binds", {})
	for action in binds:
		_action_binds[action] = int(binds[action])
	L10n.set_language(str(gameplay["language"]))
	apply_all()


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for key in video:
		cfg.set_value("video", key, video[key])
	for key in audio:
		cfg.set_value("audio", key, audio[key])
	for key in controls:
		cfg.set_value("controls", key, controls[key])
	for key in gameplay:
		cfg.set_value("gameplay", key, gameplay[key])
	cfg.set_value("controls", "action_binds", _action_binds)
	cfg.save(SAVE_PATH)


func set_value(section: String, key: String, value: Variant) -> void:
	var store: Dictionary = get(section)
	store[key] = value
	if section == "gameplay" and key == "language":
		L10n.set_language(str(value))
	apply_key(key, value)
	setting_changed.emit(section, key, value)
	save_settings()


func apply_key(key: String, value: Variant) -> void:
	match key:
		"resolution":
			_apply_resolution()
		"fullscreen":
			_apply_fullscreen()
		"vsync":
			_apply_vsync()
		"master", "music", "sfx", "ambient", "ui":
			if GameAudio != null:
				GameAudio.apply_volumes()
		"mouse_sensitivity", "mouse_inverted":
			pass
		_:
			pass


func apply_all() -> void:
	_apply_resolution()
	_apply_fullscreen()
	_apply_vsync()
	L10n.set_language(str(gameplay["language"]))
	if GameAudio != null:
		GameAudio.apply_volumes()


func _apply_resolution() -> void:
	var res: Vector2i = video["resolution"]
	if not video["fullscreen"]:
		DisplayServer.window_set_size(res)
		DisplayServer.window_set_position(Vector2i(
			(DisplayServer.screen_get_size().x - res.x) / 2,
			(DisplayServer.screen_get_size().y - res.y) / 2))


func _apply_fullscreen() -> void:
	if video["fullscreen"]:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


func _apply_vsync() -> void:
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if video["vsync"] else DisplayServer.VSYNC_DISABLED)


func set_action_bind(action: String, physical_keycode: int) -> void:
	_action_binds[action] = physical_keycode
	InputMap.action_erase_events(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = physical_keycode as Key
	InputMap.action_add_event(action, ev)
	save_settings()
	setting_changed.emit("controls", "action_binds", _action_binds.duplicate())


func get_action_bind(action: String) -> int:
	if _action_binds.has(action):
		return int(_action_binds[action])
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			return int((event as InputEventKey).physical_keycode)
	return 0


func key_name(code: int) -> String:
	if code == 0:
		return "---"
	return OS.get_keycode_string(code as Key)
