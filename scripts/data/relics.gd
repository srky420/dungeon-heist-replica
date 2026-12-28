class_name Relics
## Passive items. They stack, and they last for the whole heist.

const LIST := {
	"boots": {"n": "Swift Boots", "d": "+12% move speed", "r": 1},
	"heart": {"n": "Iron Heart", "d": "+1 max heart", "r": 1},
	"fang": {"n": "Vampire Fang", "d": "Kills can heal you", "r": 2},
	"magnet": {"n": "Greedy Magnet", "d": "+25% gold, long reach", "r": 1},
	"skull": {"n": "Berserker Skull", "d": "More damage at low health", "r": 2},
	"feather": {"n": "Phoenix Feather", "d": "Dash recharges faster", "r": 1},
	"clover": {"n": "Lucky Clover", "d": "+10% crit, better loot", "r": 2},
	"thorns": {"n": "Thorn Crown", "d": "Attackers get hurt back", "r": 1},
	"ring_fire": {"n": "Ember Ring", "d": "Hits set things on fire", "r": 2},
	"ring_ice": {"n": "Frost Ring", "d": "Hits chill and slow", "r": 2},
	"storm": {"n": "Storm Charm", "d": "Every 5th hit zaps the crowd", "r": 3},
	"dagger": {"n": "Glass Dagger", "d": "+40% damage, -1 heart", "r": 3},
	"bombs": {"n": "Corpse Powder", "d": "Your kills can explode", "r": 3},
	"shield": {"n": "Guardian Shield", "d": "Blocks one hit per room", "r": 2},
}


static func roll(rng: RandomNumberGenerator) -> String:
	var keys: Array = LIST.keys()
	while true:
		var k: String = keys[rng.randi() % keys.size()]
		if rng.randf() < 1.0 / float(LIST[k].r):
			return k
	return "boots"


const POTIONS := {
	"red": {"n": "Health Potion", "d": "Heals 2 hearts", "spr": "flask_big_red", "c": Color("ff5a4a")},
	"yellow": {"n": "Rage Potion", "d": "Double damage for 8s", "spr": "flask_big_yellow", "c": Color("ffcf4a")},
	"blue": {"n": "Haste Potion", "d": "Speed and fast specials", "spr": "flask_big_blue", "c": Color("5cb8ff")},
	"green": {"n": "Stone Potion", "d": "Shrug off hits for 6s", "spr": "flask_big_green", "c": Color("7ddb63")},
}
