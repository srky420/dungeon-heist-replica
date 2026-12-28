class_name Weapons
## Weapon table and random weapon roller.
## kind: swing / thrust (melee), bow (charge), staff (magic bolt), throw (boomerang axe).
## cd = seconds between attacks, rng = reach in pixels, arc = degrees, kb = knockback.

const RARITY: Array[String] = ["Common", "Uncommon", "Rare", "Epic", "Legendary"]
const RCOL: Array[Color] = [Color("d5cfc0"), Color("7ddb63"), Color("5cb8ff"), Color("d17bff"), Color("ffb02e")]
const RMULT: Array[float] = [1.0, 1.2, 1.45, 1.75, 2.2]

const BASE := {
	"rusty_sword": {"n": "Rusty Sword", "k": "swing", "dmg": 11, "cd": 0.36, "rng": 27, "arc": 120, "kb": 130, "min": 0},
	"regular_sword": {"n": "Sword", "k": "swing", "dmg": 14, "cd": 0.36, "rng": 28, "arc": 125, "kb": 140, "min": 0},
	"knife": {"n": "Knife", "k": "swing", "dmg": 9, "cd": 0.19, "rng": 21, "arc": 100, "kb": 70, "min": 0, "crit": 0.15},
	"machete": {"n": "Machete", "k": "swing", "dmg": 13, "cd": 0.29, "rng": 27, "arc": 115, "kb": 110, "min": 0},
	"cleaver": {"n": "Cleaver", "k": "swing", "dmg": 19, "cd": 0.42, "rng": 25, "arc": 110, "kb": 150, "min": 0, "crit": 0.1},
	"axe": {"n": "Axe", "k": "swing", "dmg": 20, "cd": 0.48, "rng": 28, "arc": 140, "kb": 190, "min": 0},
	"baton_with_spikes": {"n": "Spiked Club", "k": "swing", "dmg": 17, "cd": 0.44, "rng": 27, "arc": 130, "kb": 210, "min": 0},
	"hammer": {"n": "Hammer", "k": "swing", "dmg": 22, "cd": 0.55, "rng": 28, "arc": 120, "kb": 260, "min": 0, "stun": 0.35},
	"spear": {"n": "Spear", "k": "thrust", "dmg": 17, "cd": 0.38, "rng": 42, "arc": 34, "kb": 150, "min": 0},
	"throwing_axe": {"n": "Throwing Axe", "k": "throw", "dmg": 15, "cd": 0.55, "rng": 120, "arc": 0, "kb": 140, "min": 1},
	"bow": {"n": "Hunting Bow", "k": "bow", "dmg": 18, "cd": 0.22, "rng": 260, "arc": 0, "kb": 130, "min": 0},
	"red_magic_staff": {"n": "Fire Staff", "k": "staff", "dmg": 15, "cd": 0.42, "rng": 200, "arc": 0, "kb": 90, "min": 0, "elem": "fire", "boom": 20.0},
	"green_magic_staff": {"n": "Seeker Staff", "k": "staff", "dmg": 11, "cd": 0.30, "rng": 220, "arc": 0, "kb": 60, "min": 1, "elem": "poison", "homing": 5.0},
	"mace": {"n": "Mace", "k": "swing", "dmg": 20, "cd": 0.44, "rng": 28, "arc": 125, "kb": 230, "min": 1, "stun": 0.25},
	"duel_sword": {"n": "Rapier", "k": "thrust", "dmg": 15, "cd": 0.26, "rng": 38, "arc": 30, "kb": 90, "min": 1, "crit": 0.2},
	"katana": {"n": "Katana", "k": "swing", "dmg": 16, "cd": 0.27, "rng": 33, "arc": 130, "kb": 100, "min": 1, "crit": 0.12},
	"knight_sword": {"n": "Knight Sword", "k": "swing", "dmg": 20, "cd": 0.38, "rng": 33, "arc": 130, "kb": 170, "min": 1},
	"saw_sword": {"n": "Saw Sword", "k": "swing", "dmg": 18, "cd": 0.35, "rng": 30, "arc": 125, "kb": 120, "min": 1, "elem": "poison"},
	"waraxe": {"n": "War Axe", "k": "swing", "dmg": 25, "cd": 0.50, "rng": 30, "arc": 150, "kb": 220, "min": 1},
	"golden_sword": {"n": "Midas Blade", "k": "swing", "dmg": 18, "cd": 0.34, "rng": 29, "arc": 125, "kb": 130, "min": 2, "greed": 2},
	"red_gem_sword": {"n": "Ember Sword", "k": "swing", "dmg": 19, "cd": 0.35, "rng": 29, "arc": 130, "kb": 140, "min": 2, "elem": "fire"},
	"double_axe": {"n": "Double Axe", "k": "swing", "dmg": 32, "cd": 0.58, "rng": 32, "arc": 170, "kb": 260, "min": 2},
	"big_hammer": {"n": "Skullcrusher", "k": "swing", "dmg": 40, "cd": 0.75, "rng": 38, "arc": 150, "kb": 340, "min": 2, "stun": 0.6},
	"lavish_sword": {"n": "Royal Greatsword", "k": "swing", "dmg": 28, "cd": 0.42, "rng": 36, "arc": 150, "kb": 200, "min": 3, "leech": 0.08},
	"anime_sword": {"n": "Dragonslayer", "k": "swing", "dmg": 38, "cd": 0.55, "rng": 40, "arc": 180, "kb": 280, "min": 3, "crit": 0.1},
}
## Empty hands. Same fields as a real weapon, so nothing has to check for null.
const NONE := {"id": "", "name": "Nothing", "rarity": 0, "kind": "none", "dmg": 0.0, "cd": 0.3, "rng": 24.0, "arc": 0.0, "kb": 0.0,
	"crit": 0.0, "stun": 0.0, "elem": "", "leech": 0.0, "greed": 0, "boom": 0.0, "homing": 0.0, "size": 1.0}
const PREFIX := {"fire": "Burning", "ice": "Frozen", "poison": "Venomous", "crit": "Keen", "leech": "Vampiric", "fast": "Swift", "big": "Colossal"}


static func make(id: String, rarity := 0, affixes: Array = []) -> Dictionary:
	var b: Dictionary = BASE[id]
	var w := {"id": id, "name": b.n, "rarity": rarity, "kind": b.k, "dmg": float(b.dmg) * RMULT[rarity], "cd": float(b.cd), "rng": float(b.rng),
		"arc": float(b.arc), "kb": float(b.kb), "crit": 0.05 + float(b.get("crit", 0.0)), "stun": b.get("stun", 0.0), "elem": b.get("elem", ""),
		"leech": b.get("leech", 0.0), "greed": b.get("greed", 0), "boom": b.get("boom", 0.0), "homing": b.get("homing", 0.0), "size": 1.0}
	for a: String in affixes:
		match a:
			"fire", "ice", "poison": w.elem = a
			"crit": w.crit += 0.15
			"leech": w.leech += 0.07
			"fast": w.cd *= 0.78
			"big":
				w.size = 1.25
				w.rng *= 1.2
				w.dmg *= 1.1
	if not affixes.is_empty():
		w.name = PREFIX[affixes[0]] + " " + w.name
	return w


static func roll_rarity(luck: float, rng: RandomNumberGenerator) -> int:
	var r := rng.randf() * maxf(1.0 - luck, 0.12)
	if r < 0.025: return 4
	if r < 0.09: return 3
	if r < 0.25: return 2
	if r < 0.55: return 1
	return 0


static func roll(luck: float, rng: RandomNumberGenerator, min_rarity := 0) -> Dictionary:
	var rar := maxi(roll_rarity(luck, rng), min_rarity)
	var pool: Array = BASE.keys().filter(func(k: String) -> bool: return BASE[k].min <= rar and BASE[k].min >= rar - 2)
	var aff: Array = PREFIX.keys()
	var picked := []
	for i in [0, 0, 1, 1, 2][rar]:
		var a: String = aff[rng.randi() % aff.size()]
		aff.erase(a)
		picked.append(a)
	return make(pool[rng.randi() % pool.size()], rar, picked)


static func describe(w: Dictionary) -> String:
	var parts := ["%d DMG" % roundi(w.dmg), "%.1f/S" % (1.0 / w.cd)]
	if w.elem != "": parts.append({"fire": "BURN", "ice": "CHILL", "poison": "POISON"}[w.elem])
	if w.crit >= 0.1: parts.append("%d%% CRIT" % roundi(w.crit * 100))
	if w.leech > 0: parts.append("LEECH")
	if w.stun > 0: parts.append("STUN")
	if w.greed > 0: parts.append("+GOLD")
	return "  ".join(parts)
