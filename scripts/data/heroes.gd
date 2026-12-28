class_name Heroes
## Playable heroes. Skins share a class; the class sets health, speed, weapon and special.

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
]

const CLASSES := {
	"knight": {"hp": 8, "spd": 88.0, "weapon": "regular_sword", "special": "Whirlwind", "cd": 7.0, "desc": "Sword. Sturdy."},
	"elf": {"hp": 6, "spd": 96.0, "weapon": "bow", "special": "Volley", "cd": 7.0, "desc": "Bow. Hold to charge."},
	"dwarf": {"hp": 8, "spd": 82.0, "weapon": "axe", "special": "Ground Slam", "cd": 8.0, "desc": "Axe. Hits hard."},
	"wizard": {"hp": 6, "spd": 90.0, "weapon": "red_magic_staff", "special": "Frost Nova", "cd": 9.0, "desc": "Fire staff. Fragile."},
	"lizard": {"hp": 6, "spd": 102.0, "weapon": "knife", "special": "Shadow Strike", "cd": 5.0, "desc": "Knife. Very fast."},
}
