extends Node
## Sfx.play("hit") picks a random hit_1..3 and varies the pitch. Music crossfades between two synced layers.

var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _last := {}
var _explore := AudioStreamPlayer.new()
var _combat := AudioStreamPlayer.new()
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
	for pair in [[_explore, "explore"], [_combat, "combat"]]:
		var m: AudioStreamOggVorbis = load("res://assets/music/%s.ogg" % pair[1])
		m.loop = true
		pair[0].stream = m
		pair[0].volume_db = -60
		add_child(pair[0])
	_explore.play()
	_combat.play()


func _process(_d: float) -> void:
	_intensity = move_toward(_intensity, _want, 0.02)
	var vol: float = Settings.data.music
	_explore.volume_db = linear_to_db(maxf(vol * 0.55, 0.0001))
	_combat.volume_db = linear_to_db(maxf(vol * 0.6 * _intensity, 0.0001))


func music(intensity: float) -> void:
	_want = intensity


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
