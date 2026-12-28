class_name InputSource
extends RefCounted
## Turns a device into InputFrames. NetSource at the bottom is where online players will plug in.


static func create(device: String) -> InputSource:
	if device == "bot":
		return BotSource.new()
	if device == "kb2":
		return KeysSource.new()
	if device == "net":
		return NetSource.new()
	if device.begins_with("pad"):
		var s := PadSource.new()
		s.id = int(device.substr(3))
		return s
	return MouseSource.new()


func sample(_p: Player) -> InputFrame:
	return InputFrame.new()


## Button names for on-screen prompts.
static func prompt(device: String, action: String) -> String:
	var set_name := "pad" if device.begins_with("pad") else device
	var m := {
		"kbm": {"interact": "E", "attack": "LMB", "special": "RMB", "dash": "SPACE", "potion": "Q", "swap": "F", "drop": "G", "cancel": "ESC", "ok": "E", "less": "A"},
		"kb2": {"interact": "ENTER", "attack": ".", "special": "/", "dash": ",", "potion": ";", "swap": "'", "drop": "L", "cancel": "BKSP", "ok": "ENTER", "less": "LEFT"},
		"pad": {"interact": "Y", "attack": "X", "special": "B", "dash": "A", "potion": "LB", "swap": "RB", "drop": "R3", "cancel": "B", "ok": "A", "less": "LEFT"},
	}
	return m.get(set_name, m["kbm"])[action]


static func key(k: Key) -> bool:
	return Input.is_physical_key_pressed(k)


class MouseSource extends InputSource:
	func sample(p: Player) -> InputFrame:
		var f := InputFrame.new()
		f.move = Vector2(float(key(KEY_D)) - float(key(KEY_A)), float(key(KEY_S)) - float(key(KEY_W))).limit_length()
		f.aim = (p.get_global_mouse_position() - p.center()).normalized()
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): f.buttons |= InputFrame.ATTACK
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT): f.buttons |= InputFrame.SPECIAL
		if key(KEY_SPACE) or key(KEY_SHIFT): f.buttons |= InputFrame.DASH
		if key(KEY_E): f.buttons |= InputFrame.INTERACT
		if key(KEY_Q): f.buttons |= InputFrame.POTION
		if key(KEY_F) or key(KEY_TAB): f.buttons |= InputFrame.SWAP
		if key(KEY_G): f.buttons |= InputFrame.DROP
		if key(KEY_ESCAPE): f.buttons |= InputFrame.CANCEL
		return f


class KeysSource extends InputSource:
	func sample(_p: Player) -> InputFrame:
		var f := InputFrame.new()
		f.move = Vector2(float(key(KEY_RIGHT)) - float(key(KEY_LEFT)), float(key(KEY_DOWN)) - float(key(KEY_UP))).limit_length()
		if key(KEY_PERIOD): f.buttons |= InputFrame.ATTACK
		if key(KEY_COMMA): f.buttons |= InputFrame.DASH
		if key(KEY_SLASH): f.buttons |= InputFrame.SPECIAL
		if key(KEY_ENTER): f.buttons |= InputFrame.INTERACT
		if key(KEY_SEMICOLON): f.buttons |= InputFrame.POTION
		if key(KEY_APOSTROPHE): f.buttons |= InputFrame.SWAP
		if key(KEY_L): f.buttons |= InputFrame.DROP
		if key(KEY_BACKSPACE): f.buttons |= InputFrame.CANCEL
		return f


class PadSource extends InputSource:
	var id := 0

	func sample(_p: Player) -> InputFrame:
		var f := InputFrame.new()
		var m := Vector2(Input.get_joy_axis(id, JOY_AXIS_LEFT_X), Input.get_joy_axis(id, JOY_AXIS_LEFT_Y))
		f.move = Vector2.ZERO if m.length() < 0.22 else m.limit_length()
		var d := Vector2(float(btn(JOY_BUTTON_DPAD_RIGHT)) - float(btn(JOY_BUTTON_DPAD_LEFT)), float(btn(JOY_BUTTON_DPAD_DOWN)) - float(btn(JOY_BUTTON_DPAD_UP)))
		if d != Vector2.ZERO: f.move = d.normalized()
		var a := Vector2(Input.get_joy_axis(id, JOY_AXIS_RIGHT_X), Input.get_joy_axis(id, JOY_AXIS_RIGHT_Y))
		f.aim = Vector2.ZERO if a.length() < 0.35 else a.normalized()
		if btn(JOY_BUTTON_X) or Input.get_joy_axis(id, JOY_AXIS_TRIGGER_RIGHT) > 0.4: f.buttons |= InputFrame.ATTACK
		if btn(JOY_BUTTON_A): f.buttons |= InputFrame.DASH
		if btn(JOY_BUTTON_B) or Input.get_joy_axis(id, JOY_AXIS_TRIGGER_LEFT) > 0.4: f.buttons |= InputFrame.SPECIAL
		if btn(JOY_BUTTON_B): f.buttons |= InputFrame.CANCEL
		if btn(JOY_BUTTON_Y): f.buttons |= InputFrame.INTERACT
		if btn(JOY_BUTTON_LEFT_SHOULDER): f.buttons |= InputFrame.POTION
		if btn(JOY_BUTTON_RIGHT_SHOULDER): f.buttons |= InputFrame.SWAP
		if btn(JOY_BUTTON_RIGHT_STICK): f.buttons |= InputFrame.DROP
		return f

	func btn(b: JoyButton) -> bool:
		return Input.is_joy_button_pressed(id, b)


class NetSource extends InputSource:
	## PLACEHOLDER for online play. The host will put the newest frame from this player's machine in `latest`.
	var latest := InputFrame.new()

	func receive(packet: PackedByteArray) -> void:
		latest = InputFrame.unpack(packet)

	func sample(_p: Player) -> InputFrame:
		return latest
