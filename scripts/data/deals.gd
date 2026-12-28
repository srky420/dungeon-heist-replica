class_name Deals
## Between levels everyone picks one of three deals: FAIR (a relic for you), GENEROUS (something for the whole crew)
## or SELFISH (more for you, and your friends pay for it). By the vault door, everybody remembers.

const CREW := {
	"war": {"n": "War Banner", "d": "Everyone: +10% damage", "icon": "icon_flag"},
	"feast": {"n": "Big Feast", "d": "Everyone: +1 heart, full heal", "icon": "icon_feast"},
	"wind": {"n": "Tailwind", "d": "Everyone: +8% speed", "icon": "icon_wing"},
	"mercy": {"n": "Shared Prayer", "d": "Everyone: heal after fights", "icon": "icon_cross"},
}
const SELFISH := {
	"shake": {"n": "Shakedown", "d": "Take 20 gold from each friend", "solo": "Next level is tougher"},
	"pact": {"n": "Blood Pact", "d": "+25% damage. Friends lose a heart", "solo": "+25% damage, you lose a heart"},
	"hoard": {"n": "Hoarder", "d": "2 relics. Next level is tougher", "solo": "2 relics. Next level is tougher"},
}


static func offer(rng: RandomNumberGenerator, solo: bool) -> Array:
	var r1 := Relics.roll(rng)
	var out := [{"kind": "fair", "relic": r1}]
	if solo:
		var r2 := Relics.roll(rng)
		while r2 == r1: r2 = Relics.roll(rng)
		out.append({"kind": "fair", "relic": r2})
	else:
		out.append({"kind": "crew", "id": CREW.keys()[rng.randi() % CREW.size()]})
	var s: String = SELFISH.keys()[rng.randi() % SELFISH.size()]
	out.append({"kind": "selfish", "id": s, "relic": Relics.roll(rng), "relic2": Relics.roll(rng)})
	return out


## [title, line 1, line 2, icon, colour]
static func describe(o: Dictionary, solo: bool) -> Array:
	match o.kind:
		"fair": return ["FAIR", Relics.LIST[o.relic].n, Relics.LIST[o.relic].d, "icon_" + o.relic, Color("d8d2e0")]
		"crew": return ["GENEROUS", CREW[o.id].n, CREW[o.id].d, CREW[o.id].icon, Color("7ee08a")]
		_:
			var s: Dictionary = SELFISH[o.id]
			return ["SELFISH" if not solo else "RISKY", s.n, s.solo if solo else s.d, "icon_skullking", Color("ff7a5c")]


static func give_relic(s: Session.Slot, id: String) -> void:
	s.relics[id] = s.relics.get(id, 0) + 1
	if id == "heart":
		s.max_hp += 2
		s.hp += 2
	elif id == "dagger":
		s.max_hp = maxi(s.max_hp - 2, 2)
		s.hp = mini(s.hp, s.max_hp)


static func take(s: Session.Slot, o: Dictionary) -> void:
	var friends := Session.players().filter(func(x: Session.Slot) -> bool: return x != s)
	match o.kind:
		"fair": give_relic(s, o.relic)
		"crew":
			s.kind += 1
			Session.crew[o.id] = Session.crew.get(o.id, 0) + 1
			if o.id == "feast":
				for x: Session.Slot in Session.players():
					x.max_hp += 2
					x.hp = x.max_hp
		"selfish":
			match o.id:
				"shake":
					give_relic(s, o.relic)
					for x: Session.Slot in friends:
						var n := mini(20, x.gold)
						x.gold -= n
						s.gold += n
					if friends.is_empty(): Session.curse += 1
				"pact":
					s.pact += 1
					for x: Session.Slot in friends if not friends.is_empty() else [s]:
						x.max_hp = maxi(x.max_hp - 2, 4)
						x.hp = mini(x.hp, x.max_hp)
				"hoard":
					give_relic(s, o.relic)
					give_relic(s, o.relic2)
					Session.curse += 1
