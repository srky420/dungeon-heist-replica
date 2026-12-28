extends Control
## Who walked out, and with how much.

var t := 0.0
var winners: Array = []
var _thud := 0


func _ready() -> void:
	Engine.time_scale = 1.0
	if Session.result.is_empty():
		Session.result = {"outcome": "wipe", "winners": [], "pot": 0, "share": 0, "floor": 1}
	winners = Session.result.winners


func headline() -> Array:
	var team := Session.players().size()
	var n := winners.size()
	match Session.result.outcome:
		"buried": return ["BURIED", "YOU STAYED TOO LONG. THE DUNGEON KEEPS THE GOLD.", Art.RED]
		"wipe": return ["HEIST FAILED", "NOBODY LEFT FLOOR %d." % Session.result.floor, Art.RED]
	if team == 1: return ["CLEAN GETAWAY", "NO PARTNERS. NO PROBLEMS.", Art.GOLD]
	if n == team: return ["HONOR AMONG THIEVES", "EVERYONE LIVED. EVERYONE SPLIT.", Color("8fdc5a")]
	if n == 1: return ["STOLEN", "%s KEPT EVERYTHING." % Session.slots[winners[0]].label(), Art.RED]
	return ["A SMALLER SPLIT", "%d WALKED OUT. %d DID NOT." % [n, team - n], Art.GOLD]


func _process(d: float) -> void:
	t += d
	if t > 0.5 and _thud == 0:
		_thud = 1
		Sfx.play("bell" if winners.is_empty() else "coins_big")
		Sfx.play("boom", 0.6)
	queue_redraw()


func _input(ev: InputEvent) -> void:
	if t < 1.6 or ev.is_echo() or not ev.is_pressed():
		return
	var again := ev is InputEventKey and (ev as InputEventKey).physical_keycode in [KEY_SPACE, KEY_ENTER, KEY_E] or ev is InputEventJoypadButton and (ev as InputEventJoypadButton).button_index in [JOY_BUTTON_A, JOY_BUTTON_START]
	var back := ev is InputEventKey and (ev as InputEventKey).physical_keycode == KEY_ESCAPE or ev is InputEventJoypadButton and (ev as InputEventJoypadButton).button_index == JOY_BUTTON_B
	if again:
		Session.start_heist()
		get_tree().change_scene_to_file("res://scenes/game.tscn")
	elif back:
		get_tree().change_scene_to_file("res://scenes/menu.tscn")


func _draw() -> void:
	var h := headline()
	var cx := size.x / 2
	draw_rect(Rect2(Vector2.ZERO, size), Art.VOID)
	var k := 1.0 + 1.2 * maxf(1.0 - t * 2.2, 0.0)
	draw_set_transform(Vector2(cx, 58), 0, Vector2(k, k))
	Art.text(self, Vector2.ZERO, h[0], Color(h[2], minf(t * 2.5, 1.0)), 40, 1, 10, true)
	draw_set_transform(Vector2.ZERO)
	Art.text(self, Vector2(cx, 78), h[1], Art.CREAM, 8, 1)
	if not winners.is_empty():
		var roll := clampf((t - 0.6) / 1.2, 0.0, 1.0)
		Art.text(self, Vector2(cx, 104), "POT  %d" % roundi(Session.result.pot * roll), Art.GOLD, 16, 1)
	var ps := Session.players()
	var w := 140.0
	var x0 := cx - (ps.size() * w - 8) / 2
	for i in ps.size():
		var s: Session.Slot = ps[i]
		var rise := 1.0 - pow(1.0 - clampf((t - 0.5 - i * 0.12) * 2.2, 0, 1), 3.0)
		var o := Vector2(x0 + i * w, 118 + (1.0 - rise) * 260)
		var won: bool = s.index in winners
		draw_rect(Rect2(o, Vector2(132, 196)), Color(0.10, 0.085, 0.14))
		draw_rect(Rect2(o, Vector2(132, 3)), s.color())
		var f: Texture2D
		if won:
			f = Art.anim(Heroes.LIST[s.hero].spr + "_run_anim")[int(t * 10) % 4]
			for c in 5:
				draw_texture(Art.t("coin_anim_f%d" % ((int(t * 9) + c) % 4)), o + Vector2(20 + c * 21, 74 + absf(sin(t * 4.0 + c)) * -14))
		else:
			f = Art.t("icon_skull")
		var sc := 2.4 if won else 5.0
		draw_texture_rect(f, Rect2(o + Vector2(66 - f.get_width() * sc / 2, (82 if won else 88) - f.get_height() * sc), f.get_size() * sc), false, Color.WHITE if won else Color(0.7, 0.66, 0.72))
		Art.text(self, o + Vector2(66, 98), s.label(), s.color(), 8, 1)
		Art.text(self, o + Vector2(66, 114), "+%d" % Session.result.share if won else "NOTHING", Art.GOLD if won else Color(0.6, 0.55, 0.62), 16, 1)
		var rows := [["KILLS", s.kills], ["LOOTED", s.looted], ["DOWNS", s.downs], ["BETRAYALS", s.betrayals], ["BANKED", s.banked]]
		for r in rows.size():
			var y := o.y + 130 + r * 12
			Art.text(self, Vector2(o.x + 12, y), rows[r][0], Color(0.72, 0.68, 0.78))
			Art.text(self, Vector2(o.x + 120, y), str(rows[r][1]), Color("ff7a6a") if r == 3 and rows[r][1] > 0 else Art.CREAM, 8, 2)
	if t > 1.6:
		Art.text(self, Vector2(cx, size.y - 14), "SPACE / A   RUN IT BACK          ESC / B   LOBBY", Art.CREAM, 8, 1)
