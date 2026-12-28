class_name Pace
## How fast combat feels. Pick one in the pause menu, or tune the numbers here.
## foe: enemy speed, wind: length of enemy wind-ups, rest: gap between enemy attacks, shot: enemy projectile speed,
## hero: hero speed, atk: time between hero attacks (damage goes up to match), crowd: how many enemies may attack at once.

const PRESETS: Array[Dictionary] = [
	{"n": "RELAXED", "foe": 0.70, "wind": 1.60, "rest": 1.55, "shot": 0.66, "hero": 0.88, "atk": 1.22, "crowd": 0.5},
	{"n": "NORMAL", "foe": 0.82, "wind": 1.32, "rest": 1.30, "shot": 0.80, "hero": 0.94, "atk": 1.12, "crowd": 0.7},
	{"n": "FAST", "foe": 1.0, "wind": 1.0, "rest": 1.0, "shot": 1.0, "hero": 1.0, "atk": 1.0, "crowd": 1.0},
]


static func v(key: String) -> float:
	return PRESETS[clampi(int(Settings.data.pace), 0, 2)][key]


static func label() -> String:
	return PRESETS[clampi(int(Settings.data.pace), 0, 2)].n
