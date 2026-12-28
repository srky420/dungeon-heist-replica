extends Control
## Who walked out, what they banked, and what everyone learned.

var t := 0.0
var r := {}
var winners: Array = []
var _thud := 0
var _said := {}


func _ready() -> void:
	Engine.time_scale = 1.0
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	Sfx.track("camp")
	if Session.result.is_empty():
		Session.result = {"outcome": "wipe", "winners": [], "pot": 0, "paid": 0, "bonus": 0.0, "clean": false, "xp": 0, "floor": 1, "trust_before": 0, "trust": 0, "traitor": -1}
	r = Session.result
	winners = r.winners


func headline() -> Array:
	var team := Session.players().size()
	var n := winners.size()
	var tr: Session.Slot = Session.slots[r.traitor] if r.get("traitor", -1) >= 0 else null
	match r.outcome:
		"buried": return ["BURIED", "YOU STAYED TOO LONG. THE DUNGEON KEEPS THE GOLD.", Art.RED]
		"wipe": return ["HEIST FAILED", "NOBODY LEFT LEVEL %d. YOU SCRAPE TOGETHER WHAT YOU CAN." % r.floor, Art.RED]
	if team == 1: return ["CLEAN GETAWAY", "NO PARTNERS. NO PROBLEMS.", Art.GOLD]
	if r.clean: return ["HONOR AMONG THIEVES", "EVERYONE LIVED. TRUST PAID %d%% EXTRA." % roundi(r.bonus * 100), Color("8fe89a")]
	if tr and not r.traitor in winners: return ["JUSTICE", "%s BROKE THE TRUCE, AND PAID FOR IT." % tr.name, Color("8fe89a")]
	if n == 1: return ["STOLEN", "%s KEPT EVERYTHING." % Session.slots[winners[0]].name, Art.RED]
	if tr: return ["BLOOD MONEY", "%s BROKE THE TRUCE. %d WALKED OUT." % [tr.name, n], Art.GOLD]
	return ["A SMALLER SPLIT", "%d WALKED OUT. %d DID NOT." % [n, team - n], Art.GOLD]


func _process(d: float) -> void:
	t += d
	if t > 0.5 and _thud == 0:
		_thud = 1
		Sfx.play("bell" if winners.is_empty() else "coins_big")
		Sfx.play("boom", 0.5)
	queue_redraw()


func _input(ev: InputEvent) -> void:
	if t < 1.4 or ev.is_echo() or not ev.is_pressed():
		return
	var k := (ev as InputEventKey).physical_keycode if ev is InputEventKey else KEY_NONE
	var b := (ev as InputEventJoypadButton).button_index if ev is InputEventJoypadButton else JOY_BUTTON_INVALID
	if k == KEY_R or b == JOY_BUTTON_X:
		Session.start_heist()
		get_tree().change_scene_to_file("res://scenes/game.tscn")
	elif k in [KEY_SPACE, KEY_ENTER, KEY_E, KEY_ESCAPE] or b in [JOY_BUTTON_A, JOY_BUTTON_START, JOY_BUTTON_B]:
		get_tree().change_scene_to_file("res://scenes/menu.tscn")


func _draw() -> void:
	var h := headline()
	var cx := size.x / 2
	draw_rect(Rect2(Vector2.ZERO, size), Art.VOID)
	var k := 1.0 + 1.2 * maxf(1.0 - t * 2.2, 0.0)
	draw_set_transform(Vector2(cx, 48), 0, Vector2(k, k))
	Art.text(self, Vector2.ZERO, h[0], Color(h[2], minf(t * 2.5, 1.0)), 40 if h[0].length() < 15 else 32, 1, 10, true)
	draw_set_transform(Vector2.ZERO)
	Art.text(self, Vector2(cx, 66), h[1], Art.CREAM, 8, 1)
	if not winners.is_empty():
		Art.text(self, Vector2(cx, 88), "POT  %d" % roundi(r.paid * clampf((t - 0.6) / 1.2, 0.0, 1.0)), Art.GOLD, 16, 1)
	var ps := Session.players()
	var w := 146.0
	var x0 := cx - (ps.size() * w - 6) / 2
	for i in ps.size():
		_card(ps[i], Vector2(x0 + i * w, 98 + (1.0 - (1.0 - pow(1.0 - clampf((t - 0.5 - i * 0.12) * 2.2, 0, 1), 3.0))) * 260))
	if t > 1.4:
		Art.text(self, Vector2(cx, size.y - 20), "SPACE / A   CREW AND STORE          R / X   RUN IT BACK", Art.CREAM, 8, 1)
		if ps.size() > 1:
			var tr := "TRUST: +%d%% NEXT TIME YOU ALL SPLIT" % roundi((0.15 + 0.07 * r.trust) * 100)
			if r.trust < r.trust_before: tr = "TRUST GONE. BACK TO +15% FOR A CLEAN SPLIT"
			Art.text(self, Vector2(cx, size.y - 7), tr, Color("8fe89a") if r.trust >= r.trust_before else Color("ff8a70"), 8, 1)


func _card(s: Session.Slot, o: Vector2) -> void:
	var won: bool = s.index in winners
	draw_rect(Rect2(o, Vector2(140, 232)), Color(0.10, 0.085, 0.14))
	draw_rect(Rect2(o, Vector2(140, 3)), s.color())
	if won:
		Art.hero(self, Heroes.LIST[s.hero].spr, o + Vector2(70, 72), 2.1, true, t * 10.0)
		for c in 5:
			draw_texture(Art.t("coin_anim_f%d" % ((int(t * 9) + c) % 4)), o + Vector2(20 + c * 23, 66 + absf(sin(t * 4.0 + c)) * -14))
	else:
		var f := Art.t("icon_skull")
		draw_texture_rect(f, Rect2(o + Vector2(70 - 25, 26), f.get_size() * 5.0), false, Color(0.7, 0.66, 0.72))
	Art.text(self, o + Vector2(70, 87), s.name, s.color(), 8, 1)
	var note := ""
	if not won and s.payout > 0: note = "INSURANCE" if s.supplies.has("cover") else "SCRAPS"
	Art.text(self, o + Vector2(70, 104), "+%d" % s.payout if s.payout > 0 else "NOTHING", Art.GOLD if s.payout > 0 else Color(0.6, 0.55, 0.62), 16, 1)
	if note != "": Art.text(self, o + Vector2(70, 114), note, Color(0.6, 0.55, 0.62), 8, 1)
	# experience: everyone earns the same, dead or alive
	if s.profile >= 0:
		var after: int = s.save().xp
		var shown: int = after - r.xp + roundi(r.xp * clampf((t - 1.2) / 1.6, 0.0, 1.0))
		var xp := Perks.progress(shown)
		var gained: int = xp[0] - Perks.progress(after - r.xp)[0]
		if gained > int(_said.get(s.index, 0)):
			_said[s.index] = gained
			Sfx.play("relic", 0.6, 1.0 + 0.1 * gained)
		Art.text(self, o + Vector2(8, 128), "LEVEL %d" % xp[0], Color("c9b0ff"))
		Art.text(self, o + Vector2(132, 128), "+%d XP" % r.xp, Color("c9b0ff"), 8, 2)
		draw_rect(Rect2(o + Vector2(8, 132), Vector2(124, 5)), Color(1, 1, 1, 0.1))
		draw_rect(Rect2(o + Vector2(8, 132), Vector2(124.0 * xp[1] / xp[2], 5)), Color("b48cff"))
		if gained > 0:
			Art.text(self, o + Vector2(70, 149), "%d PERK POINT%s TO SPEND" % [Save.points(s.save()), "" if Save.points(s.save()) == 1 else "S"], Color("c9b0ff", 0.7 + 0.3 * sin(t * 6.0)), 8, 1)
	else:
		Art.text(self, o + Vector2(70, 132), Heroes.CLASSES[Heroes.LIST[s.hero].cls].role, Color(1, 1, 1, 0.35), 8, 1)
	var rows := [["KILLS", s.kills], ["LOOTED", s.looted], ["DOWNS", s.downs], ["PARTNERS CUT DOWN", s.betrayals]]
	if s.kind > 0: rows.append(["GENEROUS DEALS", s.kind])
	if s.profile >= 0: rows.append(["GOLD IN THE BANK", s.save().gold])
	for i in rows.size():
		var y := o.y + 165 + i * 12
		Art.text(self, Vector2(o.x + 8, y), rows[i][0], Color(0.72, 0.68, 0.78))
		var v: int = rows[i][1]
		Art.text(self, Vector2(o.x + 132, y), str(v), Color("ff7a6a") if i == 3 and v > 0 else (Art.GOLD if rows[i][0] == "GOLD IN THE BANK" else Art.CREAM), 8, 2)
