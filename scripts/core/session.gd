extends Node
## Who is playing, and what carries over from floor to floor and heist to heist.

class Slot:
	var index := 0
	var device := "" ## kbm, kb2, pad0..pad7, bot (later: net)
	var peer_id := 1
	var hero := 0
	var ready := false
	var source: InputSource
	# --- this heist ---
	var hp := 6
	var max_hp := 6
	var gold := 0
	var weapons: Array = []
	var active := 0
	var relics := {}
	var potion := ""
	var alive := true
	var kills := 0
	var betrayals := 0
	var downs := 0
	var looted := 0
	var damage := 0.0
	# --- across heists ---
	var banked := 0
	var wins := 0

	func pad() -> int:
		return int(device.substr(3)) if device.begins_with("pad") else -1

	func color() -> Color:
		return Art.PCOL[index]

	func label() -> String:
		return ("BOT %d" if device == "bot" else "P%d") % (index + 1)

	func reset_run() -> void:
		var h: Dictionary = Heroes.LIST[hero]
		var k: Dictionary = Heroes.CLASSES[h.cls]
		max_hp = k.hp
		hp = max_hp
		gold = 0
		weapons = [Weapons.make(k.weapon, 0)]
		active = 0
		relics = {}
		potion = "red"
		alive = true
		kills = 0
		betrayals = 0
		downs = 0
		looted = 0
		damage = 0.0


var slots: Array = [null, null, null, null]
var betrayal_anytime := false
var floor_num := 1
var run_seed := 0
var result := {}

const FLOORS := 3

## Heist lengths. path = rooms from start to boss (0 = grows with the floor), side = extra rooms, boss = boss health multiplier.
const PLANS: Array[Dictionary] = [
	{"n": "VAULT ONLY", "d": "JUST THE LAST BOSS AND THE BETRAYAL. FOR TESTING.", "path": 2, "side": 1, "boss": 0.4, "start": 3},
	{"n": "SHORT", "d": "THREE SMALL FLOORS", "path": 3, "side": 2, "boss": 0.42, "start": 1},
	{"n": "FULL", "d": "THREE BIG FLOORS", "path": 0, "side": 0, "boss": 1.0, "start": 1},
]
var length: int:
	get: return clampi(int(Settings.data.length), 0, PLANS.size() - 1)


func plan() -> Dictionary:
	return PLANS[length]


func players() -> Array:
	return slots.filter(func(s: Variant) -> bool: return s != null)


func humans() -> Array:
	return players().filter(func(s: Slot) -> bool: return s.device != "bot")


func by_device(d: String) -> Slot:
	for s in slots:
		if s != null and s.device == d:
			return s
	return null


func join(device: String) -> Slot:
	for i in 4:
		if slots[i] == null:
			var s := Slot.new()
			s.index = i
			s.device = device
			s.hero = [0, 2, 4, 6][i]
			s.source = InputSource.create(device)
			s.ready = device == "bot"
			slots[i] = s
			return s
	return null


func leave(s: Slot) -> void:
	slots[s.index] = null


func start_heist(seed_value := 0) -> void:
	run_seed = seed_value if seed_value != 0 else randi()
	floor_num = plan().start
	result = {}
	for s: Slot in players():
		s.reset_run()
		if length == 0: # skipping two floors, so hand out what you'd have found there
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([run_seed, s.index])
			s.weapons.append(Weapons.roll(0.2, rng, 2))
			s.max_hp += 4
			s.hp = s.max_hp
			s.gold = 60
		s.source = InputSource.create(s.device)


func floor_seed() -> int:
	return hash([run_seed, floor_num])
