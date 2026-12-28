extends Node
## Sfx.play("hit") picks a random hit_1..3 and varies the pitch. Sfx.track("boss") crossfades to another song.

var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _last := {}
const LOUD := {"explore": 0.55, "combat": 0.6, "stage_1": 0.42, "stage_2": 0.42, "boss": 0.45, "camp": 0.5}
var _tracks := {}
var _fade := {}
var _now := ""
var _soft := false
var _muffle := AudioEffectLowPassFilter.new()
var _intensity := 0.0
var _want := 0.0

const NAMES: Array[String] = ["bell", "boom", "bow", "chest", "clang_1", "clang_2", "clang_3", "coin_1", "coin_2", "coin_3", "coins", "coins_big",
	"dash", "equip", "equip2", "explosion", "fireball", "gate", "gate_open", "glass_1", "glass_2", "glass_3", "heavy_1", "heavy_2", "heavy_3",
	"hit_1", "hit_2", "hit_3", "kill_1", "kill_2", "kill_3", "latch", "magic", "potion", "relic", "revive", "roar", "rumble", "special",
	"step_1", "step_2", "step_3", "swing_1", "swing_2", "swing_3", "teleport", "tick", "ui_back", "ui_error", "ui_move", "ui_ok",
	"wood_1", "wood_2", "wood_3", "zap"]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in NAMES:
		var s: AudioStream = load("res://assets/sfx/%s.ogg" % n)
		var base := n.substr(0, n.length() - 2) if n[n.length() - 2] == "_" else n
		if not _streams.has(base):
			_streams[base] = []
		_streams[base].append(s)
	for i in 28:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	AudioServer.add_bus()
	AudioServer.set_bus_name(1, "Music")
	_muffle.cutoff_hz = 20000
	AudioServer.add_bus_effect(1, _muffle)
	for n: String in ["explore", "combat", "stage_1", "stage_2", "boss", "camp"]:
		var m: AudioStreamOggVorbis = load("res://assets/music/%s.ogg" % n)
		m.loop = true
		var p := AudioStreamPlayer.new()
		p.stream = m
		p.bus = "Music"
		p.volume_db = -80
		add_child(p)
		_tracks[n] = p
	track("camp")


func _process(_d: float) -> void:
	_intensity = move_toward(_intensity, _want, 0.02)
	_muffle.cutoff_hz = lerpf(1400.0, 20000.0, _intensity * _intensity) if _soft else 20000.0
	var vol: float = Settings.data.music
	for n: String in _tracks:
		var p: AudioStreamPlayer = _tracks[n]
		var on := 1.0 if n == _now or (n == "combat" and _now == "explore") else 0.0
		_fade[n] = move_toward(_fade.get(n, 0.0), on, 0.025)
		var v: float = _fade[n] * vol * LOUD[n]
		if n == "combat": v *= _intensity
		elif _soft and n != "explore": v *= lerpf(0.62, 1.0, _intensity)
		if on > 0.0 and not p.playing: p.play() # explore and combat start on the same frame, so they stay in step
		elif on == 0.0 and _fade[n] <= 0.0 and p.playing: p.stop()
		p.volume_db = linear_to_db(maxf(v, 0.0001))


## Quiet and muffled between fights, wide open during them.
func music(intensity: float) -> void:
	_want = intensity


## explore (with its own combat layer), stage_1, stage_2, boss or camp
func track(n: String, soft := false) -> void:
	_now = n
	_soft = soft


func play(n: String, vol := 1.0, pitch := 1.0, vary := 0.08) -> void:
	if not _streams.has(n):
		return
	var now := Time.get_ticks_msec()
	if now - int(_last.get(n, -100)) < 28: # stops stacked copies of one sound from clipping
		return
	_last[n] = now
	var arr: Array = _streams[n]
	for p in _pool:
		if not p.playing:
			p.stream = arr[randi() % arr.size()]
			p.pitch_scale = maxf(pitch * randf_range(1.0 - vary, 1.0 + vary), 0.05)
			p.volume_db = linear_to_db(maxf(vol * float(Settings.data.sfx), 0.0001))
			p.play()
			return
