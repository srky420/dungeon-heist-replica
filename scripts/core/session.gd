extends Node
## Who is playing, and what carries over from floor to floor. Permanent progress lives in Save.

class Slot:
	var index := 0
	var device := "" ## kbm, kb2, pad0..pad7, bot (later: net)
	var peer_id := 1
	var profile := -1 ## crew member in Save, or -1 for bots
	var name := ""
	var hero := 0
	var ready := false
	var source: InputSource
	# --- loadout, fixed when the heist starts ---
	var level := 1
	var perks := {}
	var start_weapon := ""
	var supplies := {}
	# --- this heist ---
	var hp := 6
	var max_hp := 6
	var gold := 0
	var weapons: Array = []
	var active := 0
	var relics := {}
	var potion := ""
	var alive := true
	var second_wind := 0 ## times they can cheat death
	var kills := 0
	var betrayals := 0
	var downs := 0
	var looted := 0
	var damage := 0.0
	var pact := 0 ## selfish deals taken
	var kind := 0 ## generous deals taken
	var payout := 0
	var wins := 0

	func pad() -> int:
		return int(device.substr(3)) if device.begins_with("pad") else -1

	func color() -> Color:
		return Art.PCOL[index]

	func label() -> String:
		return ("B%d" if device == "bot" else "P%d") % (index + 1)

	func perk(id: String) -> int:
		return perks.get(id, 0)

	func save() -> Dictionary:
		return Save.profile(profile) if profile >= 0 else {}

	## Everything another machine needs to know about this player's build. The lobby will send this when online arrives.
	func loadout() -> Dictionary:
		return {"name": name, "hero": hero, "level": level, "perks": perks, "weapon": start_weapon, "supplies": supplies}

	func apply_loadout(d: Dictionary) -> void:
		name = d.name
		hero = d.hero
		level = d.level
		perks = d.perks
		start_weapon = d.weapon
		supplies = d.supplies

	## Copy the crew member's choices in. Supplies are used up here.
	func equip() -> void:
		if profile < 0:
			return
		var p := save()
		name = p.name
		level = Save.level(p)
		perks = p.perks.duplicate()
		start_weapon = p.weapon
		supplies = p.supplies.duplicate()
		p.supplies = {}

	func reset_run(rng: RandomNumberGenerator) -> void:
		var h: Dictionary = Heroes.LIST[hero]
		var k: Dictionary = Heroes.CLASSES[h.cls]
		max_hp = k.hp + 2 * perk("tough") + (4 if supplies.has("plate") else 0)
		hp = max_hp
		gold = 0
		weapons = [Weapons.make(start_weapon if start_weapon != "" else k.weapon, 1 if supplies.has("steel") else 0)]
		active = 0
		relics = {}
		for i in perk("packrat") + (1 if supplies.has("charm") else 0):
			var r := Relics.roll(rng)
			relics[r] = relics.get(r, 0) + 1
			if r == "heart": max_hp += 2
			elif r == "dagger": max_hp = maxi(max_hp - 2, 2)
		hp = max_hp
		potion = "red"
		alive = true
		second_wind = perk("second")
		kills = 0
		betrayals = 0
		downs = 0
		looted = 0
		damage = 0.0
		pact = 0
		kind = 0
		payout = 0


## Heist lengths. floors: how many, fights: rooms before the camp, side: optional rooms, boss: boss health, pay: share of gold banked.
const PLANS: Array[Dictionary] = [
	{"n": "VAULT ONLY", "d": "LAST BOSS AND BETRAYAL. PAYS HALF.", "floors": 1, "fights": 0, "side": 1, "boss": 0.4, "pay": 0.5},
	{"n": "SHORT", "d": "3 LEVELS, 3 BOSSES", "floors": 3, "fights": 2, "side": 2, "boss": 0.55, "pay": 1.0},
	{"n": "LONG", "d": "5 LEVELS, 5 BOSSES", "floors": 5, "fights": 2, "side": 3, "boss": 0.7, "pay": 1.0},
]

var slots: Array = [null, null, null, null]
var betrayal_anytime := false
var floor_num := 1
var run_seed := 0
var run_xp := 0
var crew := {} ## buffs shared by everyone, from generous deals: id -> stacks
var curse := 0 ## selfish deals that made the next level tougher
var route: Array[String] = [] ## theme id for every floor
var result := {}
var length: int:
	get: return clampi(int(Settings.data.length), 0, PLANS.size() - 1)


func plan() -> Dictionary:
	return PLANS[length]


func floors() -> int:
	return plan().floors


func is_last_floor() -> bool:
	return floor_num >= floors()


## Vault Only skips ahead, so its single floor plays at the strength of floor 3.
func danger() -> int:
	return 3 if length == 0 else floor_num


func theme() -> Dictionary:
	return Bestiary.THEMES[route[clampi(floor_num - 1, 0, route.size() - 1)]]


func players() -> Array:
	return slots.filter(func(s: Variant) -> bool: return s != null)


func humans() -> Array:
	return players().filter(func(s: Slot) -> bool: return s.device != "bot")


func by_device(d: String) -> Slot:
	for s in slots:
		if s != null and s.device == d:
			return s
	return null


func profile_taken(i: int) -> bool:
	return players().any(func(s: Slot) -> bool: return s.profile == i)


func join(device: String) -> Slot:
	for i in 4:
		if slots[i] == null:
			var s := Slot.new()
			s.index = i
			s.device = device
			s.source = InputSource.create(device)
			slots[i] = s
			if device == "bot":
				s.ready = true
				s.name = "BOT %d" % (i + 1)
				s.hero = _missing_role()
			else:
				var want: int = Save.data.devices.get(device, 0)
				if profile_taken(want):
					want = 0
					while profile_taken(want): want += 1
				use_profile(s, want)
			return s
	return null


func use_profile(s: Slot, i: int) -> void:
	s.profile = i
	var p := s.save()
	s.name = p.name
	s.hero = Heroes.index_of(p.hero)
	Save.data.devices[s.device] = i


func leave(s: Slot) -> void:
	slots[s.index] = null


func start_heist(seed_value := 0) -> void:
	run_seed = seed_value if seed_value != 0 else randi()
	floor_num = 1
	run_xp = 0
	crew = {}
	curse = 0
	result = {}
	route = Bestiary.route(run_seed, floors())
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run_seed, "gear"])
	var top := 1
	for s: Slot in humans():
		s.equip()
		top = maxi(top, s.level)
	for s: Slot in players():
		if s.device == "bot": # bots keep up with the crew, roughly
			s.level = maxi(1, top - 1)
			s.perks = {}
			s.start_weapon = ""
			s.supplies = {}
			for i in int((top - 1) * 0.6):
				var id: String = ["tough", "sharp", "quick", "swift"][rng.randi() % 4]
				s.perks[id] = mini(s.perks.get(id, 0) + 1, 3)
		s.reset_run(rng)
		s.source = InputSource.create(s.device)
		if length == 0: # skipped the early floors, so hand out what you'd have found there
			s.weapons.append(Weapons.roll(0.2, rng, 2))
			s.max_hp += 4
			s.hp = s.max_hp
			s.gold = 60
	Save.write()


func floor_seed() -> int:
	return hash([run_seed, floor_num])


# --- experience: shared by the whole crew, alive or not -------------------------------

## Level this player would be if the heist ended now.
func live_level(s: Slot) -> int:
	return Perks.progress(int(s.save().xp) + run_xp)[0] if s.profile >= 0 else s.level


## Returns the players who just reached a new level.
func add_xp(n: int) -> Array:
	var before := humans().map(live_level)
	run_xp += n
	var ups := []
	var h := humans()
	for i in h.size():
		if live_level(h[i]) > before[i]:
			ups.append(h[i])
	return ups


## End of a heist: pay everyone and save. outcome is escaped, wipe, buried or quit.
func settle(outcome: String, winners: Array, floor_reached: int) -> void:
	var team := players()
	var pot := 0
	for i: int in winners:
		pot += slots[i].gold
	var clean: bool = outcome == "escaped" and team.size() > 1 and winners.size() == team.size()
	var bonus := 0.0
	var trust_before: int = Save.data.trust
	if clean:
		bonus = trust_bonus()
		Save.data.trust = mini(trust_before + 1, 5)
	elif team.any(func(s: Slot) -> bool: return s.betrayals > 0):
		Save.data.trust = 0
	var paid := roundi(pot * (1.0 + bonus) * float(plan().pay))
	for s: Slot in team:
		var got := 0
		if s.index in winners:
			got = paid / winners.size()
			s.wins += 1
		elif outcome == "escaped":
			if s.supplies.has("cover"): got = roundi(s.looted * 0.35 * float(plan().pay))
		elif outcome != "quit":
			got = roundi(s.looted * (0.35 if s.supplies.has("cover") else 0.2) * float(plan().pay)) # scraps, so a failed heist isn't nothing
		s.payout = got
		if s.profile >= 0:
			var p := s.save()
			p.gold += got
			p.xp += run_xp
			p.kills += s.kills
			p.betrayals += s.betrayals
			p.heists += 1
			if s.index in winners: p.escapes += 1
	Save.data.heists += 1
	Save.write()
	result = {"outcome": outcome, "winners": winners, "pot": pot, "paid": paid, "bonus": bonus, "clean": clean, "xp": run_xp, "floor": floor_reached,
		"trust_before": trust_before, "trust": Save.data.trust}


## Splitting honestly builds trust, and trust pays. One betrayal burns all of it.
func trust_bonus() -> float:
	return 0.15 + 0.07 * int(Save.data.trust)


## Bots fill the jobs nobody has taken yet.
func _missing_role() -> int:
	var have := players().map(func(s: Slot) -> String: return Heroes.LIST[s.hero].cls)
	for want: String in ["knight", "cleric", "elf", "dwarf", "wizard", "lizard"]:
		if not have.has(want):
			var opts := range(12).filter(func(i: int) -> bool: return Heroes.LIST[i].cls == want)
			return opts[randi() % opts.size()]
	return randi() % 12
