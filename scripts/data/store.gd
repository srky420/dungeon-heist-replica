class_name Store
## What banked gold buys. Weapons and heroes are yours for good. Supplies are used up by the next heist.

const SUPPLIES := {
	"plate": {"n": "Armor Plate", "d": "+2 hearts next heist", "cost": 70, "icon": "icon_shield"},
	"steel": {"n": "Fine Steel", "d": "Better starting weapon", "cost": 90, "icon": "icon_dagger"},
	"cover": {"n": "Insurance", "d": "Die at the door, keep 35%", "cost": 100, "icon": "loot_blue"},
	"charm": {"n": "Lucky Charm", "d": "Start with a relic", "cost": 120, "icon": "icon_clover"},
}
const WEAPONS := {
	"machete": 120, "cleaver": 140, "spear": 160, "hammer": 200, "throwing_axe": 280, "mace": 300, "duel_sword": 320, "katana": 440,
	"green_magic_staff": 440, "knight_sword": 480, "saw_sword": 520, "waraxe": 600, "red_gem_sword": 900, "golden_sword": 1000,
	"double_axe": 1300, "big_hammer": 1500, "lavish_sword": 2200, "anime_sword": 2800,
}


## Everything on the shelf, in order: [kind, id]
static func shelf() -> Array:
	var out := []
	for k: String in SUPPLIES: out.append(["supply", k])
	for h in Heroes.LIST:
		if h.has("cost"): out.append(["hero", h.spr])
	for k: String in WEAPONS: out.append(["weapon", k])
	return out


static func info(item: Array) -> Dictionary:
	match item[0]:
		"supply": return SUPPLIES[item[1]]
		"hero":
			var h := Heroes.by_sprite(item[1])
			return {"n": h.n, "d": "%s. %s" % [Heroes.CLASSES[h.cls].role, Heroes.CLASSES[h.cls].desc], "cost": h.cost, "icon": ""}
		_:
			var w := Weapons.make(item[1], 0)
			return {"n": w.name, "d": Weapons.describe(w), "cost": WEAPONS[item[1]], "icon": "weapon_" + item[1]}


static func owned(p: Dictionary, item: Array) -> bool:
	match item[0]:
		"supply": return p.supplies.has(item[1])
		"hero": return p.heroes.has(item[1])
		_: return p.weapons.has(item[1])


## "" when it worked, otherwise why not.
static func buy(p: Dictionary, item: Array) -> String:
	if owned(p, item):
		return "ALREADY PACKED" if item[0] == "supply" else "ALREADY YOURS"
	var cost: int = info(item).cost
	if p.gold < cost:
		return "NEED %d MORE" % (cost - p.gold)
	p.gold -= cost
	match item[0]:
		"supply": p.supplies[item[1]] = 1
		"hero":
			p.heroes.append(item[1])
			p.hero = item[1]
		_:
			p.weapons.append(item[1])
			p.weapon = item[1]
	Save.write()
	return ""
