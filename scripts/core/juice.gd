extends Node
## Game feel in one place: hit-stop, slow motion, screen shake, zoom punch, screen effects and rumble.
##
## Shake never adds up. Four people hitting a boss at once shake the screen exactly as much as one person does,
## because each event only raises the shake to its own level instead of piling on top.

const MAX_SHAKE := 5.0 ## pixels, at full trauma

var trauma := 0.0
var kick := Vector2.ZERO
var zoom_punch := 0.0
var split := 0.0
var hurt := 0.0
var impact := 0.0
var gray := 0.0
var gray_to := 0.0
var shock_pos := Vector2.ZERO
var shock_r := 9.0
var shock_s := 0.0
var _freeze := 0.0
var _slow := 0.0
var _slow_scale := 1.0
var _cool := 0.0
var _t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.001)
	real = minf(real, 0.1)
	_t += real
	if get_tree().paused:
		Engine.time_scale = 1.0
		return
	_cool -= real
	if _freeze > 0.0:
		_freeze -= real
		Engine.time_scale = 0.03
	elif _slow > 0.0:
		_slow -= real
		Engine.time_scale = lerpf(_slow_scale, 1.0, clampf(1.0 - _slow / 0.25, 0, 1))
	else:
		Engine.time_scale = 1.0
	trauma = maxf(trauma - real * 2.2, 0.0)
	kick = kick.lerp(Vector2.ZERO, minf(real * 16.0, 1.0))
	zoom_punch = lerpf(zoom_punch, 0.0, minf(real * 7.0, 1.0))
	split = maxf(split - real * 3.0, 0.0)
	hurt = maxf(hurt - real * 1.6, 0.0)
	impact = maxf(impact - real, 0.0)
	gray = move_toward(gray, gray_to, real * 1.5)
	shock_r += real * 1.5
	shock_s = maxf(shock_s - real * 2.2, 0.0)


func reset() -> void:
	trauma = 0.0
	_freeze = 0.0
	_slow = 0.0
	gray = 0.0
	gray_to = 0.0
	impact = 0.0
	hurt = 0.0
	Engine.time_scale = 1.0


## Freeze everything for a few frames. Small hits share a long cooldown so a busy fight keeps flowing.
func stop(seconds: float, force := false) -> void:
	if not Net.allows_time_effects():
		return
	if force or _cool <= 0.0:
		_freeze = maxf(_freeze, seconds)
		_cool = seconds + 0.35


func slowmo(seconds: float, scale := 0.3) -> void:
	if Net.allows_time_effects():
		_slow = maxf(_slow, seconds)
		_slow_scale = scale


func shake(amount: float, dir := Vector2.ZERO) -> void:
	if amount < 0.15: # everyday hits don't move the camera at all
		return
	trauma = maxf(trauma, minf(amount, 1.0))
	if dir != Vector2.ZERO and kick.length() < 1.0:
		kick = (dir * amount * 5.0).limit_length(3.0)


func shake_offset() -> Vector2:
	var s: float = trauma * trauma * MAX_SHAKE * float(Settings.data.shake)
	return Vector2(sin(_t * 47.0) + sin(_t * 31.0 + 1.0), sin(_t * 43.0 + 2.0) + sin(_t * 29.0)) * 0.5 * s + kick * float(Settings.data.shake)


func shockwave(world_pos: Vector2, strength := 1.0) -> void:
	if shock_s > 0.3: # one ripple at a time
		return
	shock_pos = world_pos
	shock_r = 0.0
	shock_s = strength * 0.6 * float(Settings.data.shake)


func impact_frame(seconds := 0.07) -> void:
	if Settings.data.flashes:
		impact = seconds


func rumble(device: int, weak: float, strong: float, secs: float) -> void:
	if device >= 0 and Settings.data.rumble:
		Input.start_joy_vibration(device, weak, strong, secs)
