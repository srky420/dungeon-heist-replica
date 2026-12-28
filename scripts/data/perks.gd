class_name Perks
## Permanent upgrades bought with perk points (one per level). Four paths, so a crew can cover different jobs.
## Points move freely in the lobby. max = ranks. cap = the path's big one, needs CAP_COST points in that path first.

const PATHS := {
	"guardian": {"n": "GUARDIAN", "d": "TAKE THE HITS", "c": Color("5fb0ff"), "perks": ["tough", "thick", "loud", "payback", "second"]},
	"mender": {"n": "MENDER", "d": "KEEP THEM ALIVE", "c": Color("7ee08a"), "perks": ["medic", "alchemist", "kit", "focus", "angel"]},
	"slayer": {"n": "SLAYER", "d": "END IT FAST", "c": Color("ff7a5c"), "perks": ["sharp", "quick", "keen", "execute", "blood"]},
	"trickster": {"n": "TRICKSTER", "d": "GOLD FIRST, FRIENDS LATER", "c": Color("ffcf4a"), "perks": ["swift", "nimble", "magpie", "backstab", "packrat"]},
}
const LIST := {
	"tough": {"n": "Tough", "d": "+1 heart per rank", "max": 3},
	"thick": {"n": "Thick Skin", "d": "10% to shrug off a hit", "max": 3},
	"loud": {"n": "Loudmouth", "d": "Monsters go for you first", "max": 1},
	"payback": {"n": "Payback", "d": "Hitting you hurts them", "max": 2},
	"second": {"n": "Second Wind", "d": "Cheat death once a heist", "max": 1, "cap": true},
	"medic": {"n": "Medic", "d": "Faster, healthier revives", "max": 2},
	"alchemist": {"n": "Alchemist", "d": "Your potions heal friends", "max": 2},
	"kit": {"n": "Field Kit", "d": "Fights end with a heal", "max": 2},
	"focus": {"n": "Focus", "d": "Special is 10% faster", "max": 3},
	"angel": {"n": "Guardian Angel", "d": "First fallen friend gets up", "max": 1, "cap": true},
	"sharp": {"n": "Sharp", "d": "+8% damage per rank", "max": 3},
	"quick": {"n": "Quick Hands", "d": "Attack 7% faster", "max": 3},
	"keen": {"n": "Keen Eye", "d": "+4% critical hits", "max": 3},
	"execute": {"n": "Finisher", "d": "+20% damage to weak foes", "max": 2},
	"blood": {"n": "Bloodlust", "d": "Kills make you fast", "max": 1, "cap": true},
	"swift": {"n": "Swift", "d": "Move 5% faster", "max": 3},
	"nimble": {"n": "Nimble", "d": "Dash recharges faster", "max": 3},
	"magpie": {"n": "Magpie", "d": "+10% gold, longer reach", "max": 3},
	"backstab": {"n": "Backstabber", "d": "+20% from behind. Or friends", "max": 2},
	"packrat": {"n": "Packrat", "d": "Start with a relic", "max": 1, "cap": true},
}
const CAP_COST := 5
const MAX_LEVEL := 40


static func path_of(id: String) -> String:
	for p: String in PATHS:
		if PATHS[p].perks.has(id):
			return p
	return ""


static func spent_in(ranks: Dictionary, path: String) -> int:
	var n := 0
	for id: String in PATHS[path].perks:
		if not LIST[id].has("cap"): n += int(ranks.get(id, 0))
	return n


## XP needed to go from `level` to the next one.
static func need(level: int) -> int:
	return 100 + 40 * (level - 1)


## [level, xp into this level, xp needed for the next]
static func progress(xp: int) -> Array:
	var l := 1
	while l < MAX_LEVEL and xp >= need(l):
		xp -= need(l)
		l += 1
	return [l, mini(xp, need(l)), need(l)]
