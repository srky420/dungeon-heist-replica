extends Node
## Permanent progress, in user://save.json. Eight crew members, each with their own gold, level, perks and unlocks.
## A controller or keyboard remembers which crew member it used last.

const PATH := "user://save.json"
const NAMES: Array[String] = ["ACE", "BLAZE", "CROW", "DUKE", "ECHO", "FOX", "GHOST", "HEX"]

var data := {}
var enabled := true ## tests switch this off


func _ready() -> void:
	data = {"version": 1, "trust": 0, "heists": 0, "devices": {}, "profiles": []}
	if FileAccess.file_exists(PATH):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if d is Dictionary:
			data.merge(_ints(d), true)
		else: # keep a damaged file instead of silently overwriting it
			DirAccess.copy_absolute(PATH, PATH + ".broken")
	for i in NAMES.size():
		if data.profiles.size() <= i:
			data.profiles.append({})
		data.profiles[i].merge(blank(i))


func blank(i: int) -> Dictionary:
	return {"name": NAMES[i], "gold": 0, "xp": 0, "perks": {}, "weapons": [], "weapon": "", "heroes": [], "hero": ["knight_m", "elf_f", "dwarf_m", "wizzard_m",
		"cleric", "lizard_m", "elf_m", "knight_f"][i], "supplies": {}, "heists": 0, "escapes": 0, "kills": 0, "betrayals": 0}


func _ints(v: Variant) -> Variant: # JSON turns every number into a float
	if v is float and v == floorf(v): return int(v)
	if v is Dictionary:
		for k: Variant in v: v[k] = _ints(v[k])
	elif v is Array:
		for i in v.size(): v[i] = _ints(v[i])
	return v


func write() -> void:
	if not enabled:
		return
	var f := FileAccess.open(PATH + ".tmp", FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	DirAccess.rename_absolute(PATH + ".tmp", PATH) # a crash mid-write can't eat the save


func profile(i: int) -> Dictionary:
	return data.profiles[i]


func level(p: Dictionary) -> int:
	return Perks.progress(p.xp)[0]


func points(p: Dictionary) -> int:
	var spent := 0
	for k: String in p.perks: spent += int(p.perks[k])
	return level(p) - 1 - spent


func add_perk(p: Dictionary, id: String) -> String:
	var k: Dictionary = Perks.LIST[id]
	if int(p.perks.get(id, 0)) >= k.max: return "MAXED OUT"
	if points(p) <= 0: return "NO POINTS. LEVEL UP!"
	if k.has("cap") and Perks.spent_in(p.perks, Perks.path_of(id)) < Perks.CAP_COST: return "%d POINTS IN THIS PATH FIRST" % Perks.CAP_COST
	p.perks[id] = int(p.perks.get(id, 0)) + 1
	write()
	return ""


func drop_perk(p: Dictionary, id: String) -> bool:
	if int(p.perks.get(id, 0)) <= 0: return false
	p.perks[id] -= 1
	if p.perks[id] == 0: p.perks.erase(id)
	var path := Perks.path_of(id) # the big perk can't stand without its path
	if Perks.spent_in(p.perks, path) < Perks.CAP_COST:
		p.perks.erase(Perks.PATHS[path].perks[-1])
	write()
	return true
