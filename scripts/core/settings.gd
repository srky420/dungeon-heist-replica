extends Node
## Player-facing options, saved to user://settings.cfg.

const PATH := "user://settings.cfg"
var data := {"shake": 1.0, "flashes": true, "sfx": 0.8, "music": 0.5, "rumble": true, "fullscreen": false, "length": 1, "pace": 1}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		for k in data:
			data[k] = cfg.get_value("options", k, data[k])
	if data.fullscreen:
		apply_fullscreen()


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k.pressed and not k.echo and k.keycode == KEY_F11:
		put("fullscreen", not data.fullscreen)
		apply_fullscreen()


func apply_fullscreen() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if data.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


func put(key: String, value: Variant) -> void:
	data[key] = value
	var cfg := ConfigFile.new()
	for k in data:
		cfg.set_value("options", k, data[k])
	cfg.save(PATH)
