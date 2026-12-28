class_name Bestiary
## Enemy stats. ai: what it does, cost: how much of a room's budget it eats, dmg: in half hearts.

const E := {
	"tiny_zombie": {"n": "Shambler", "hp": 20, "spd": 46, "dmg": 1, "cost": 1, "ai": "melee", "gold": 1, "blood": "7fa05a", "wind": 0.35},
	"goblin": {"n": "Goblin", "hp": 24, "spd": 74, "dmg": 1, "cost": 2, "ai": "melee", "gold": 2, "blood": "4ba747", "wind": 0.28, "weapon": "knife"},
	"bomber": {"n": "Bomb Goblin", "spr": "goblin", "hp": 26, "spd": 52, "dmg": 2, "cost": 3, "ai": "bomber", "gold": 3, "blood": "4ba747", "wind": 0.45, "tint": "ffb05a"},
	"skelet": {"n": "Skeleton", "hp": 34, "spd": 56, "dmg": 1, "cost": 2, "ai": "melee", "gold": 2, "blood": "e8e2d0", "wind": 0.4, "weapon": "rusty_sword"},
	"archer": {"n": "Bone Archer", "spr": "skelet", "hp": 26, "spd": 48, "dmg": 1, "cost": 3, "ai": "archer", "gold": 3, "blood": "e8e2d0", "wind": 0.6, "weapon": "bow"},
	"slug": {"n": "Slug", "hp": 44, "spd": 30, "dmg": 1, "cost": 3, "ai": "slime", "gold": 2, "blood": "5dbb46", "wind": 0.45, "split": "tiny_slug"},
	"tiny_slug": {"n": "Sluglet", "hp": 12, "spd": 48, "dmg": 1, "cost": 1, "ai": "slime", "gold": 0, "blood": "5dbb46", "wind": 0.35},
	"masked_orc": {"n": "Masked Orc", "hp": 48, "spd": 58, "dmg": 1, "cost": 3, "ai": "charger", "gold": 3, "blood": "b5313a", "wind": 0.6},
	"orc_warrior": {"n": "Orc Warrior", "hp": 72, "spd": 52, "dmg": 2, "cost": 4, "ai": "melee", "gold": 4, "blood": "b5313a", "wind": 0.45, "weapon": "waraxe"},
	"orc_shaman": {"n": "Orc Shaman", "hp": 46, "spd": 46, "dmg": 1, "cost": 4, "ai": "shooter", "gold": 5, "blood": "b5313a", "wind": 0.5, "shots": 3, "shot": "7ddb63"},
	"ice_zombie": {"n": "Frozen One", "hp": 52, "spd": 38, "dmg": 1, "cost": 3, "ai": "shooter", "gold": 3, "blood": "9fe3ea", "wind": 0.6, "shots": 1, "shot": "8fe6ff", "elem": "ice"},
	"imp": {"n": "Imp", "hp": 28, "spd": 70, "dmg": 1, "cost": 2, "ai": "shooter", "gold": 3, "blood": "da4e38", "wind": 0.4, "shots": 1, "shot": "ff8a3a"},
	"wogol": {"n": "Wogol", "hp": 58, "spd": 64, "dmg": 1, "cost": 4, "ai": "charger", "gold": 4, "blood": "da4e38", "wind": 0.45},
	"chort": {"n": "Chort", "hp": 78, "spd": 60, "dmg": 2, "cost": 5, "ai": "leaper", "gold": 5, "blood": "da4e38", "wind": 0.5},
	"necromancer": {"n": "Necromancer", "hp": 66, "spd": 40, "dmg": 1, "cost": 6, "ai": "summoner", "gold": 8, "blood": "8b3a62", "wind": 0.8, "summon": "skelet"},
	"mimic": {"n": "Mimic", "hp": 90, "spd": 72, "dmg": 2, "cost": 5, "ai": "melee", "gold": 14, "blood": "93431f", "wind": 0.35},
	"big_zombie": {"n": "THE GRAVEDIGGER", "hp": 900, "spd": 44, "dmg": 2, "cost": 99, "ai": "boss", "gold": 60, "blood": "7fa05a", "wind": 0.6, "big": true, "add": "tiny_zombie", "pats": ["slam", "charge", "summon", "ring"]},
	"ogre": {"n": "WARLORD GRUK", "hp": 1700, "spd": 52, "dmg": 2, "cost": 99, "ai": "boss", "gold": 90, "blood": "b5313a", "wind": 0.55, "big": true, "add": "goblin", "pats": ["charge", "slam", "bombs", "charge", "summon"]},
	"big_demon": {"n": "THE DOORKEEPER", "hp": 2600, "spd": 58, "dmg": 2, "cost": 99, "ai": "boss", "gold": 160, "blood": "da4e38", "wind": 0.5, "big": true, "add": "imp", "pats": ["spiral", "charge", "slam", "ring", "leap", "summon", "bombs"]},
}

const FLOORS: Array[Dictionary] = [
	{}, 
	{"n": "THE CRYPT", "pool": ["tiny_zombie", "tiny_zombie", "goblin", "skelet", "slug", "archer"], "boss": "big_zombie", "amb": "9a96b8", "light": "ffc98a"},
	{"n": "ORC WARRENS", "pool": ["goblin", "bomber", "masked_orc", "orc_warrior", "orc_shaman", "archer", "ice_zombie"], "boss": "ogre", "amb": "96aaa0", "light": "ffd59a"},
	{"n": "THE DEMON VAULT", "pool": ["imp", "imp", "wogol", "chort", "necromancer", "skelet", "bomber"], "boss": "big_demon", "amb": "ac8892", "light": "ffae7a"},
]
