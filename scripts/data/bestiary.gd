class_name Bestiary
## Enemy stats. ai: what it does, cost: share of a room's budget (and XP), dmg: in half hearts, wind: seconds of warning before it attacks.
## traits: guard (blocks from the front), thief (steals gold), spore (poison cloud on death).

const E := {
	# crypt
	"tiny_zombie": {"n": "Shambler", "hp": 20, "spd": 46, "dmg": 1, "cost": 1, "ai": "melee", "gold": 1, "blood": "7fa05a", "wind": 0.35},
	"skelet": {"n": "Skeleton", "hp": 34, "spd": 56, "dmg": 1, "cost": 2, "ai": "melee", "gold": 2, "blood": "e8e2d0", "wind": 0.4, "weapon": "rusty_sword"},
	"archer": {"n": "Bone Archer", "spr": "skelet", "hp": 26, "spd": 48, "dmg": 1, "cost": 3, "ai": "archer", "gold": 3, "blood": "e8e2d0", "wind": 0.6, "weapon": "bow"},
	"slug": {"n": "Slug", "hp": 44, "spd": 30, "dmg": 1, "cost": 3, "ai": "slime", "gold": 2, "blood": "5dbb46", "wind": 0.45, "split": "tiny_slug"},
	"tiny_slug": {"n": "Sluglet", "hp": 12, "spd": 48, "dmg": 1, "cost": 1, "ai": "slime", "gold": 0, "blood": "5dbb46", "wind": 0.35},
	# overgrowth
	"mushling": {"n": "Mushling", "hp": 18, "spd": 58, "dmg": 1, "cost": 1, "ai": "melee", "gold": 1, "blood": "da4e38", "wind": 0.35, "spore": true},
	"mushroom": {"n": "Sporecap", "hp": 38, "spd": 40, "dmg": 1, "cost": 3, "ai": "shooter", "gold": 3, "blood": "fff5e1", "wind": 0.55, "shots": 3, "shot": "c5e05a"},
	"big_mushroom": {"n": "Old Sporecap", "hp": 90, "spd": 34, "dmg": 2, "cost": 5, "ai": "leaper", "gold": 5, "blood": "fff5e1", "wind": 0.6, "spore": true},
	"bear": {"n": "Cave Bear", "hp": 110, "spd": 50, "dmg": 2, "cost": 5, "ai": "charger", "gold": 5, "blood": "8f4a3a", "wind": 0.65},
	# kennels
	"wolf": {"lift": 0.6, "n": "Dire Wolf", "hp": 28, "spd": 86, "dmg": 1, "cost": 2, "ai": "melee", "gold": 2, "blood": "8f4a3a", "wind": 0.4, "reach": 48.0, "lunge": 270.0, "lunge_t": 0.22},
	"gnoll": {"lift": 0.6, "n": "Gnoll", "hp": 46, "spd": 62, "dmg": 1, "cost": 2, "ai": "melee", "gold": 2, "blood": "8f4a3a", "wind": 0.4, "weapon": "spear", "reach": 32.0},
	"gnoll_shaman": {"lift": 0.6, "n": "Bone Caller", "hp": 44, "spd": 46, "dmg": 1, "cost": 4, "ai": "healer", "gold": 5, "blood": "8f4a3a", "wind": 0.8, "shots": 1, "shot": "7ddb63"},
	"gnoll_brute": {"lift": 0.6, "n": "Shieldback", "hp": 78, "spd": 46, "dmg": 2, "cost": 4, "ai": "melee", "gold": 4, "blood": "8f4a3a", "wind": 0.5, "weapon": "axe", "guard": true},
	# warrens
	"goblin": {"n": "Goblin", "hp": 24, "spd": 74, "dmg": 1, "cost": 2, "ai": "melee", "gold": 2, "blood": "4ba747", "wind": 0.28, "weapon": "knife"},
	"bomber": {"n": "Bomb Goblin", "spr": "goblin", "hp": 26, "spd": 52, "dmg": 2, "cost": 3, "ai": "bomber", "gold": 3, "blood": "4ba747", "wind": 0.45, "tint": "ffb05a"},
	"masked_orc": {"n": "Masked Orc", "hp": 48, "spd": 58, "dmg": 1, "cost": 3, "ai": "charger", "gold": 3, "blood": "b5313a", "wind": 0.6},
	"orc_warrior": {"n": "Orc Warrior", "hp": 72, "spd": 52, "dmg": 2, "cost": 4, "ai": "melee", "gold": 4, "blood": "b5313a", "wind": 0.45, "weapon": "waraxe"},
	"orc_shaman": {"n": "Orc Shaman", "hp": 46, "spd": 46, "dmg": 1, "cost": 4, "ai": "healer", "gold": 5, "blood": "b5313a", "wind": 0.7, "shots": 3, "shot": "7ddb63"},
	"troll": {"n": "Troll", "hp": 150, "spd": 40, "dmg": 2, "cost": 7, "ai": "leaper", "gold": 8, "blood": "4ba747", "wind": 0.7},
	# cold cellars
	"ice_zombie": {"n": "Frozen One", "hp": 52, "spd": 38, "dmg": 1, "cost": 3, "ai": "shooter", "gold": 3, "blood": "9fe3ea", "wind": 0.6, "shots": 1, "shot": "8fe6ff", "elem": "ice"},
	"frost_imp": {"n": "Frost Imp", "spr": "imp", "hp": 26, "spd": 68, "dmg": 1, "cost": 2, "ai": "shooter", "gold": 2, "blood": "9fe3ea", "wind": 0.45, "shots": 2, "shot": "8fe6ff", "elem": "ice", "tint": "7fd0ff"},
	"frost_bones": {"n": "Icebound", "spr": "skelet", "hp": 44, "spd": 50, "dmg": 1, "cost": 2, "ai": "melee", "gold": 2, "blood": "bfe9f2", "wind": 0.45, "weapon": "saw_sword", "tint": "9fd8ff", "elem": "ice"},
	# gilded halls
	"rogue": {"n": "Cutpurse", "spr": "bandit", "hp": 36, "spd": 78, "dmg": 1, "cost": 2, "ai": "melee", "gold": 5, "blood": "c8283a", "wind": 0.35, "thief": true, "reach": 34.0, "lunge": 240.0},
	"guard": {"n": "Vault Guard", "spr": "elven_knight", "hp": 76, "spd": 50, "dmg": 2, "cost": 4, "ai": "melee", "gold": 5, "blood": "c8283a", "wind": 0.45, "weapon": "knight_sword", "guard": true},
	"marksman": {"n": "Marksman", "spr": "ranger", "hp": 40, "spd": 56, "dmg": 1, "cost": 3, "ai": "archer", "gold": 4, "blood": "c8283a", "wind": 0.65, "weapon": "bow"},
	"priest": {"n": "Vault Priest", "spr": "cleric_thin", "hp": 48, "spd": 48, "dmg": 1, "cost": 4, "ai": "healer", "gold": 6, "blood": "c8283a", "wind": 0.8, "shots": 1, "shot": "ffe9a8"},
	"magus": {"n": "Magus", "spr": "hermit", "hp": 52, "spd": 44, "dmg": 1, "cost": 4, "ai": "shooter", "gold": 6, "blood": "6a5ad0", "wind": 0.6, "shots": 5, "shot": "b48cff"},
	# demon vault
	"imp": {"n": "Imp", "hp": 28, "spd": 70, "dmg": 1, "cost": 2, "ai": "shooter", "gold": 3, "blood": "da4e38", "wind": 0.4, "shots": 1, "shot": "ff8a3a"},
	"wogol": {"n": "Wogol", "hp": 58, "spd": 64, "dmg": 1, "cost": 4, "ai": "charger", "gold": 4, "blood": "da4e38", "wind": 0.5},
	"chort": {"n": "Chort", "hp": 78, "spd": 60, "dmg": 2, "cost": 5, "ai": "leaper", "gold": 5, "blood": "da4e38", "wind": 0.5},
	"necromancer": {"n": "Necromancer", "hp": 66, "spd": 40, "dmg": 1, "cost": 6, "ai": "summoner", "gold": 8, "blood": "8b3a62", "wind": 0.8, "summon": "skelet"},
	"mimic": {"n": "Mimic", "hp": 90, "spd": 72, "dmg": 2, "cost": 5, "ai": "melee", "gold": 14, "blood": "93431f", "wind": 0.4},
	# guardians
	"big_zombie": {"n": "THE GRAVEDIGGER", "t": "HE HAS A SPOT PICKED OUT FOR YOU", "hp": 900, "spd": 44, "dmg": 2, "cost": 25, "ai": "boss", "gold": 60, "blood": "7fa05a", "wind": 0.6, "add": "tiny_zombie", "shot": "a8e05a", "pats": ["slam", "charge", "summon", "ring"]},
	"ent": {"n": "OLD ROOTBEARD", "t": "THE FOREST WANTS ITS GOLD BACK", "hp": 950, "spd": 34, "dmg": 2, "cost": 25, "ai": "boss", "gold": 60, "blood": "6fae4a", "wind": 0.6, "add": "mushling", "shot": "8fdc5a", "size": 1.7, "pats": ["roots", "summon", "ring", "roots", "slam"]},
	"ogre": {"n": "WARLORD GRUK", "t": "PAY THE TOLL", "hp": 1250, "spd": 50, "dmg": 2, "cost": 32, "ai": "boss", "gold": 90, "blood": "b5313a", "wind": 0.55, "add": "goblin", "shot": "ffb03a", "pats": ["charge", "slam", "bombs", "charge", "summon"]},
	"gnoll_overseer": {"lift": 0.6, "n": "MOTHER OF WOLVES", "t": "DINNER WALKED IN", "hp": 1150, "spd": 62, "dmg": 2, "cost": 32, "ai": "boss", "gold": 90, "blood": "8f4a3a", "wind": 0.5, "add": "wolf", "shot": "ff9a6a", "size": 1.35, "pats": ["leap", "summon", "fan", "charge", "leap"]},
	"golem": {"n": "THE COLD STONE", "t": "IT HAS NOT MOVED IN A CENTURY", "hp": 1400, "spd": 34, "dmg": 2, "cost": 32, "ai": "boss", "gold": 90, "blood": "aa8d7a", "wind": 0.6, "add": "frost_bones", "shot": "8fe6ff", "size": 1.0, "pats": ["rockfall", "slam", "ring", "rockfall", "charge"]},
	"gold_knight": {"n": "SIR GOLDHEART", "t": "NOBODY LEAVES WITH THE KING'S GOLD", "hp": 1750, "spd": 54, "dmg": 2, "cost": 45, "ai": "boss", "gold": 170, "blood": "ffcf4a", "wind": 0.5, "add": "rogue", "shot": "ffd86a", "size": 1.3, "pats": ["charge", "spin", "fan", "slam", "summon", "spin"]},
	"big_demon": {"n": "THE DOORKEEPER", "t": "NOBODY LEAVES THE VAULT", "hp": 1800, "spd": 56, "dmg": 2, "cost": 45, "ai": "boss", "gold": 170, "blood": "da4e38", "wind": 0.5, "add": "imp", "shot": "ff6a3a", "size": 1.25, "pats": ["spiral", "charge", "slam", "ring", "leap", "summon", "bombs"]},
}

## front: get in your face. back: keep their distance. twist: change how you have to fight.
## stone: six colours, dark to light, that repaint the walls and floor. tier: how deep the place is.
const THEMES := {
	"crypt": {"n": "THE CRYPT", "tier": 1, "boss": "big_zombie", "front": ["tiny_zombie", "skelet"], "back": ["archer"], "twist": ["slug"], "amb": "9a96b8", "light": "ffc98a",
		"stone": ["222222", "333333", "483b3a", "775c55", "aa8d7a", "d3bfa9"], "growth": "2b2428", "growth_amount": 0.10, "deco": ["goo", "yellow", "torch"], "music": "explore"},
	"overgrowth": {"n": "THE OVERGROWTH", "tier": 1, "boss": "ent", "front": ["mushling", "mushling"], "back": ["mushroom"], "twist": ["bear", "big_mushroom"], "amb": "9cae9c", "light": "ffe9b0",
		"stone": ["20231f", "30372f", "43493d", "6b715a", "9c9f7c", "cdcba0"], "growth": "3d6b43", "growth_amount": 0.36, "deco": ["blue", "green", "torch"], "music": "stage_1"},
	"kennels": {"n": "THE KENNELS", "tier": 2, "boss": "gnoll_overseer", "front": ["wolf", "gnoll"], "back": ["gnoll_shaman"], "twist": ["gnoll_brute"], "amb": "b09c88", "light": "ffcf8a",
		"stone": ["241c1a", "3a2c26", "57402f", "8a6844", "bd9763", "e6cd9a"], "growth": "3a2a20", "growth_amount": 0.22, "deco": ["torch", "red", "yellow"], "music": "stage_2"},
	"warrens": {"n": "ORC WARRENS", "tier": 2, "boss": "ogre", "front": ["goblin", "orc_warrior"], "back": ["bomber", "orc_shaman"], "twist": ["masked_orc", "troll"], "amb": "a0ae9a", "light": "ffd59a", "pipes": true,
		"stone": ["1e2321", "2e3834", "41463d", "6c6f58", "a09a74", "d2c89c"], "growth": "4b6b34", "growth_amount": 0.14, "deco": ["torch", "goo", "green"], "music": "explore"},
	"cellars": {"n": "THE COLD CELLARS", "tier": 2, "boss": "golem", "front": ["frost_bones", "frost_bones"], "back": ["frost_imp", "ice_zombie"], "twist": ["slug", "ice_zombie"], "amb": "9ba8c4", "light": "e2ecf6", "pipes": true,
		"stone": ["1c202c", "2a3242", "3a4557", "64768c", "9ab0c0", "d6e6ec"], "growth": "7c95a8", "growth_amount": 0.24, "deco": ["blue", "blue", "torch"], "music": "stage_1"},
	"halls": {"n": "THE GILDED HALLS", "tier": 3, "boss": "gold_knight", "front": ["rogue", "guard"], "back": ["marksman", "magus"], "twist": ["priest"], "amb": "b8a48e", "light": "ffe2a0", "carpet": "red",
		"stone": ["261d22", "3b2d33", "57434a", "8c6d5c", "c9a266", "f6dc98"], "deco": ["torch", "yellow", "red_flag", "torch"], "music": "stage_2"},
	"vault": {"n": "THE DEMON VAULT", "tier": 3, "boss": "big_demon", "front": ["wogol", "chort"], "back": ["imp"], "twist": ["necromancer"], "amb": "b48a92", "light": "ffae7a", "carpet": "red",
		"stone": ["241419", "3a1f26", "4d2c30", "7f4a45", "b87a62", "e6b896"], "growth": "2a1016", "growth_amount": 0.18, "deco": ["red", "red", "torch"], "music": "explore"},
}


## Which places this heist visits: gentle first, a middle that varies, and always a vault at the end.
static func route(seed_value: int, floors: int) -> Array[String]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, "route"])
	var by_tier := {1: [], 2: [], 3: []}
	for k: String in THEMES:
		by_tier[THEMES[k].tier].append(k)
	for t: int in by_tier: # shuffle with our own generator so every machine agrees
		var a: Array = by_tier[t]
		for i in range(a.size() - 1, 0, -1):
			var j := rng.randi() % (i + 1)
			var x: String = a[i]
			a[i] = a[j]
			a[j] = x
	var out: Array[String] = []
	if floors > 1: out.append(by_tier[1].pop_back())
	if floors > 4: out.append(by_tier[1].pop_back())
	while out.size() < floors - 1: out.append(by_tier[2].pop_back())
	out.append(by_tier[3].pop_back())
	return out
