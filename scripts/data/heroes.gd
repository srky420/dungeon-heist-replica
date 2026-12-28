class_name Heroes
## Playable heroes. Skins share a class; the class sets health, speed, weapon and special.
## A `cost` means it has to be bought in the store.

const LIST: Array[Dictionary] = [
	{"n": "Knight", "spr": "knight_m", "cls": "knight"},
	{"n": "Dame", "spr": "knight_f", "cls": "knight"},
	{"n": "Ranger", "spr": "elf_f", "cls": "elf"},
	{"n": "Scout", "spr": "elf_m", "cls": "elf"},
	{"n": "Dwarf", "spr": "dwarf_m", "cls": "dwarf"},
	{"n": "Berserker", "spr": "dwarf_f", "cls": "dwarf"},
	{"n": "Wizard", "spr": "wizzard_m", "cls": "wizard"},
	{"n": "Witch", "spr": "wizzard_f", "cls": "wizard"},
	{"n": "Lizard", "spr": "lizard_m", "cls": "lizard"},
	{"n": "Raptor", "spr": "lizard_f", "cls": "lizard"},
	{"n": "Cleric", "spr": "cleric", "cls": "cleric"},
	{"n": "Abbot", "spr": "cleric_big", "cls": "cleric"},
	{"n": "Bandit", "spr": "bandit", "cls": "bandit", "cost": 600},
	{"n": "Doctor", "spr": "doc", "cls": "doctor", "cost": 700},
	{"n": "Pumpkin", "spr": "pumpkin_dude", "cls": "pumpkin", "cost": 700},
	{"n": "Robin", "spr": "ranger", "cls": "elf", "cost": 300},
	{"n": "Warden", "spr": "elven_knight", "cls": "knight", "cost": 300},
	{"n": "Hermit", "spr": "hermit", "cls": "wizard", "cost": 300},
	{"n": "Bones", "spr": "skelet", "cls": "lizard", "cost": 400},
	{"n": "Fairy", "spr": "fairy", "cls": "cleric", "cost": 400},
]

## role and passive are what make a crew more than four fighters. The passives are implemented in game.gd and player.gd.
const CLASSES := {
	"knight": {"role": "TANK", "hp": 8, "spd": 86.0, "weapon": "regular_sword", "special": "Whirlwind", "cd": 7.0, "passive": "tank", "desc": "Monsters target you first."},
	"cleric": {"role": "HEALER", "hp": 7, "spd": 88.0, "weapon": "mace", "special": "Sanctuary", "cd": 11.0, "passive": "mercy", "desc": "Your hits heal friends."},
	"dwarf": {"role": "FIGHTER", "hp": 8, "spd": 84.0, "weapon": "axe", "special": "Ground Slam", "cd": 8.0, "passive": "fury", "desc": "Kills stack damage."},
	"elf": {"role": "ARCHER", "hp": 6, "spd": 95.0, "weapon": "bow", "special": "Volley", "cd": 7.0, "passive": "far", "desc": "Far shots hit harder."},
	"wizard": {"role": "MAGE", "hp": 6, "spd": 90.0, "weapon": "red_magic_staff", "special": "Frost Nova", "cd": 9.0, "passive": "chill", "desc": "Freezes. Friends shatter."},
	"lizard": {"role": "ROGUE", "hp": 6, "spd": 101.0, "weapon": "knife", "special": "Shadow Strike", "cd": 5.0, "passive": "ambush", "desc": "Hurts distracted foes."},
	"bandit": {"role": "THIEF", "hp": 6, "spd": 100.0, "weapon": "machete", "special": "Pickpocket", "cd": 6.0, "passive": "ambush", "desc": "Dashes and steals gold."},
	"doctor": {"role": "POISONER", "hp": 7, "spd": 88.0, "weapon": "cleaver", "special": "Plague Cloud", "cd": 8.0, "passive": "mercy", "desc": "Heals friends, poisons foes."},
	"pumpkin": {"role": "BOMBER", "hp": 8, "spd": 86.0, "weapon": "baton_with_spikes", "special": "Pumpkin Bombs", "cd": 8.0, "passive": "fury", "desc": "Loves explosions."},
}


static func by_sprite(s: String) -> Dictionary:
	return LIST[index_of(s)]


static func index_of(s: String) -> int:
	for i in LIST.size():
		if LIST[i].spr == s:
			return i
	return 0


## Indexes this crew member may pick.
static func available(p: Dictionary) -> Array:
	return range(LIST.size()).filter(func(i: int) -> bool: return not LIST[i].has("cost") or p.heroes.has(LIST[i].spr))
