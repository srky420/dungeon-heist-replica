extends Control
## Title screen and crew room. Each player drives their own card with their own controls:
## pick a crew member and hero, spend perk points, visit the store, then ready up.

const CARD := Vector2(150, 214)
const ROWS := ["CREW", "HERO", "WEAPON", "PERKS", "STORE", "READY"]
const LINES := 12

var lobby := false
var t := 0.0
var countdown := -1.0
var stick := {}
var ui := {} ## slot index -> {page, row, line, msg, msg_t}
var _parade := ["knight_m", "elf_f", "cleric", "dwarf_m", "wizzard_m", "lizard_m", "gold_knight", "gnoll", "wolf", "ent", "big_demon"]


func _ready() -> void:
	Engine.time_scale = 1.0
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	get_tree().paused = false
	Sfx.track("camp")
	Sfx.music(0.0)
	lobby = not Session.players().is_empty() # coming back from a heist
	for s: Session.Slot in Session.players():
		s.ready = s.device == "bot"


func state(s: Session.Slot) -> Dictionary:
	if not ui.has(s.index):
		ui[s.index] = {"page": "main", "row": 5, "line": 0, "msg": "", "msg_t": 0.0}
	return ui[s.index]


func _process(d: float) -> void:
	t += d
	for u: Dictionary in ui.values(): u.msg_t -= d
	for id in Input.get_connected_joypads(): # the stick works like the d-pad
		var v := Vector2(Input.get_joy_axis(id, JOY_AXIS_LEFT_X), Input.get_joy_axis(id, JOY_AXIS_LEFT_Y))
		if v.length() < 0.45: stick[id] = 0
		elif stick.get(id, 0) == 0:
			stick[id] = 1
			_act("pad%d" % id, ("right" if v.x > 0 else "left") if absf(v.x) > absf(v.y) else ("down" if v.y > 0 else "up"))
	if lobby:
		var h := Session.humans()
		var go := not h.is_empty() and h.all(func(s: Session.Slot) -> bool: return s.ready)
		if go and countdown < 0.0: countdown = 3.0
		elif not go: countdown = -1.0
		if countdown >= 0.0:
			var b := countdown
			countdown -= d
			if ceili(b) != ceili(countdown): Sfx.play("tick", 1.0, 1.0, 0.0)
			if countdown <= 0.0:
				Session.start_heist()
				Sfx.play("gate_open")
				get_tree().change_scene_to_file("res://scenes/game.tscn")
				set_process(false)
	queue_redraw()


# --- input ---------------------------------------------------------------------------

func _input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion and lobby:
		_mouse(false)
		return
	if ev.is_echo() or not ev.is_pressed():
		return
	if ev is InputEventJoypadButton:
		var a: String = {JOY_BUTTON_A: "ok", JOY_BUTTON_START: "ok", JOY_BUTTON_B: "back", JOY_BUTTON_DPAD_LEFT: "left", JOY_BUTTON_DPAD_RIGHT: "right",
			JOY_BUTTON_DPAD_UP: "up", JOY_BUTTON_DPAD_DOWN: "down", JOY_BUTTON_X: "bot", JOY_BUTTON_Y: "mode", JOY_BUTTON_RIGHT_SHOULDER: "length"}.get((ev as InputEventJoypadButton).button_index, "")
		if a != "": _act("pad%d" % ev.device, a)
	elif ev is InputEventKey:
		var k := (ev as InputEventKey).physical_keycode
		var kbm: String = {KEY_SPACE: "ok", KEY_E: "ok", KEY_ESCAPE: "back", KEY_A: "left", KEY_D: "right", KEY_W: "up", KEY_S: "down", KEY_B: "bot", KEY_T: "mode", KEY_L: "length"}.get(k, "")
		var kb2: String = {KEY_ENTER: "ok", KEY_KP_ENTER: "ok", KEY_BACKSPACE: "back", KEY_LEFT: "left", KEY_RIGHT: "right", KEY_UP: "up", KEY_DOWN: "down"}.get(k, "")
		if kbm != "": _act("kbm", kbm)
		elif kb2 != "": _act("kb2" if lobby else "kbm", kb2)
	elif ev is InputEventMouseButton:
		match (ev as InputEventMouseButton).button_index:
			MOUSE_BUTTON_LEFT:
				if not lobby: _act("kbm", "ok")
				else: _mouse(true)
			MOUSE_BUTTON_RIGHT: if lobby: _act("kbm", "back")
			MOUSE_BUTTON_WHEEL_UP: _act("kbm", "up")
			MOUSE_BUTTON_WHEEL_DOWN: _act("kbm", "down")


## The mouse works on the keyboard player's own card.
func _mouse(click: bool) -> void:
	var s := Session.by_device("kbm")
	var m := get_local_mouse_position()
	if s == null:
		if click:
			for i in 4:
				if Rect2(_card(i), CARD).has_point(m) and Session.slots[i] == null: _act("kbm", "ok")
		return
	var o := _card(s.index)
	if not Rect2(o, CARD).has_point(m) or s.ready and not click:
		return
	var u := state(s)
	if u.page == "main":
		var r := floori((m.y - o.y - 121.0) / 15.0)
		if r < 0 or r >= ROWS.size(): return
		if not s.ready and u.row != r:
			u.row = r
			Sfx.play("ui_move", 0.4)
		if click: _act("kbm", "ok" if r >= 3 else ("left" if m.x < o.x + CARD.x * 0.62 and r < 3 and m.x > o.x + 40 else "right"))
	else:
		var lines := _lines(s)
		var k := _top(u, lines) + floori((m.y - o.y - 30.0) / 11.0)
		if m.y < o.y + 30.0 or k >= mini(lines.size(), _top(u, lines) + LINES): return
		if k >= 0 and lines[k][0] != "head":
			if u.line != k:
				u.line = k
				Sfx.play("ui_move", 0.4)
			if click: _act("kbm", "ok")


func _act(dev: String, a: String) -> void:
	if not lobby:
		if a == "ok":
			lobby = true
			Sfx.play("ui_ok")
			Session.join(dev)
		elif a == "back" and dev == "kbm":
			get_tree().quit()
		return
	var s := Session.by_device(dev)
	match a:
		"bot":
			if Session.slots.has(null):
				Session.join("bot")
				Sfx.play("ui_ok", 0.6, 0.8)
			else: # table is full, so clear the bots
				for b: Session.Slot in Session.players():
					if b.device == "bot": Session.leave(b)
				Sfx.play("ui_back")
			return
		"mode":
			Session.betrayal_anytime = not Session.betrayal_anytime
			Sfx.play("ui_move", 1.0, 0.7)
			return
		"length":
			Settings.put("length", (Session.length + 1) % Session.PLANS.size())
			Sfx.play("ui_move", 1.0, 0.85)
			return
	if s == null:
		if a == "ok":
			if not Session.slots.has(null): # take a bot's seat
				for b: Session.Slot in Session.players():
					if b.device == "bot":
						Session.leave(b)
						break
			var j := Session.join(dev)
			if j:
				ui.erase(j.index)
				Sfx.play("ui_ok")
		elif a == "back" and Session.humans().is_empty(): _to_title()
		return
	var u := state(s)
	if s.ready:
		if a in ["back", "ok"]:
			s.ready = false
			Sfx.play("ui_back")
		return
	if u.page == "main": _main(s, u, a)
	else: _list(s, u, a)


func _to_title() -> void:
	Session.slots = [null, null, null, null]
	lobby = false


func _main(s: Session.Slot, u: Dictionary, a: String) -> void:
	match a:
		"up", "down":
			u.row = wrapi(u.row + (1 if a == "down" else -1), 0, ROWS.size())
			Sfx.play("ui_move", 0.6)
		"left", "right": _change(s, u.row, 1 if a == "right" else -1)
		"ok":
			match int(u.row):
				0, 1, 2: _change(s, u.row, 1)
				3, 4:
					u.page = "perks" if u.row == 3 else "store"
					u.line = 1
					u.msg_t = 0.0
					Sfx.play("ui_ok", 0.7)
				5:
					s.ready = true
					Sfx.play("equip")
		"back":
			Session.leave(s)
			ui.erase(s.index)
			Sfx.play("ui_back")
			if Session.humans().is_empty(): _to_title()


func _change(s: Session.Slot, row: int, n: int) -> void:
	var p := s.save()
	match row:
		0:
			var i := s.profile
			for k in Save.NAMES.size():
				i = wrapi(i + n, 0, Save.NAMES.size())
				if not Session.profile_taken(i): break
			if not Session.profile_taken(i): Session.use_profile(s, i)
		1:
			var opts := Heroes.available(p)
			s.hero = opts[wrapi(opts.find(s.hero) + n, 0, opts.size())]
			p.hero = Heroes.LIST[s.hero].spr
		2:
			var w: Array = [""] + p.weapons
			p.weapon = w[wrapi(w.find(p.weapon) + n, 0, w.size())]
			if w.size() == 1: _say(s, "BUY MORE IN THE STORE")
		_: return
	Save.write()
	Sfx.play("ui_move")


## Lines on the perk board or the store shelf: ["head", title, colour] or [kind, id]
func _lines(s: Session.Slot) -> Array:
	var out := []
	if state(s).page == "perks":
		for k: String in Perks.PATHS:
			out.append(["head", Perks.PATHS[k].n, Perks.PATHS[k].c, Perks.PATHS[k].d])
			for id: String in Perks.PATHS[k].perks: out.append(["perk", id])
	else:
		var last := ""
		for it: Array in Store.shelf():
			if it[0] != last:
				last = it[0]
				out.append(["head", {"supply": "FOR THE NEXT HEIST", "hero": "HEROES", "weapon": "STARTING WEAPONS"}[last], Art.GOLD, ""])
			out.append(it)
	return out


func _top(u: Dictionary, lines: Array) -> int:
	return clampi(int(u.line) - LINES / 2, 0, maxi(lines.size() - LINES, 0))


func _list(s: Session.Slot, u: Dictionary, a: String) -> void:
	var lines := _lines(s)
	var it: Array = lines[u.line]
	var p := s.save()
	match a:
		"up", "down":
			var n := 1 if a == "down" else -1
			u.msg_t = 0.0
			u.line = wrapi(u.line + n, 0, lines.size())
			if lines[u.line][0] == "head": u.line = wrapi(u.line + n, 0, lines.size())
			Sfx.play("ui_move", 0.5)
		"back":
			u.page = "main"
			u.msg_t = 0.0
			Sfx.play("ui_back", 0.7)
		"ok", "right":
			if a == "right" and it[0] != "perk": # jump to the next section
				for k in range(u.line + 1, lines.size()):
					if lines[k][0] == "head":
						u.line = k + 1
						return
				u.line = 1
				return
			var err := Save.add_perk(p, it[1]) if it[0] == "perk" else Store.buy(p, it)
			if err != "":
				_say(s, err)
				Sfx.play("ui_error", 0.6)
			else:
				if it[0] == "hero": s.hero = Heroes.index_of(it[1])
				_say(s, "")
				Sfx.play("relic" if it[0] == "perk" else "coins", 0.7)
		"left":
			if it[0] == "perk" and Save.drop_perk(p, it[1]): Sfx.play("ui_back", 0.6)


func _say(s: Session.Slot, m: String) -> void:
	state(s).msg = m
	state(s).msg_t = 1.8


# --- drawing ----------------------------------------------------------------------------

func _card(i: int) -> Vector2:
	return Vector2(size.x / 2 - CARD.x * 2 - 9 + i * (CARD.x + 6), 40)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Art.VOID)
	_backdrop()
	if lobby: _lobby()
	else: _title()


func _backdrop() -> void:
	var y := size.y - (18.0 if lobby else 60.0)
	var tile := Art.t("wall_mid")
	var floor_t := Art.t("floor_1")
	var off := fmod(t * 34.0, 32.0)
	for x in range(-1, int(size.x / 32) + 2):
		draw_texture_rect(tile, Rect2(x * 32 - off, y - 32, 32, 32), false, Color(0.42, 0.4, 0.5))
		for k in 2:
			draw_texture_rect(floor_t, Rect2(x * 32 - off, y + k * 32, 32, 32), false, Color(0.5, 0.47, 0.58))
	draw_rect(Rect2(0, y - 34, size.x, 3), Color("c8a48a", 0.5))
	if lobby:
		return
	for i in _parade.size():
		Art.hero(self, _parade[i], Vector2(size.x * 0.5 + 215 - i * 43.0 + sin(t + i) * 6.0, y + 34), 1.6, true, t * 11.0 + i)


func _title() -> void:
	var cx := size.x / 2
	var bob := sin(t * 2.0) * 3.0
	Art.text(self, Vector2(cx, 92 + bob), "DUNGEON", Art.CREAM, 56, 1, 12, true)
	Art.text(self, Vector2(cx, 144 + bob), "HEIST", Art.GOLD, 64, 1, 12, true)
	Art.text(self, Vector2(cx, 170), "ROB IT TOGETHER.  LEAVE IT ALONE.", Color("ff8a70"), 8, 1)
	if int(t * 1.6) % 2 == 0:
		Art.text(self, Vector2(cx, 200), "PRESS SPACE OR  A  ON A CONTROLLER", Art.CREAM, 8, 1)
	Art.text(self, Vector2(cx, 218), Net.status(), Color(0.5, 0.47, 0.58), 8, 1)
	Art.text(self, Vector2(cx, size.y - 6), "ART: 0X72, SUPERDARK, NIJIKOKUN   SOUND: KENNEY   MUSIC: JUHANI JUNKALA   F11 FULLSCREEN", Color(0.6, 0.56, 0.66), 8, 1)


func _lobby() -> void:
	var cx := size.x / 2
	Art.text(self, Vector2(cx, 28), "CHOOSE YOUR CREW", Art.GOLD, 24, 1, 6, true)
	for i in 4:
		var s: Session.Slot = Session.slots[i]
		var o := _card(i)
		var c: Color = Art.PCOL[i]
		draw_rect(Rect2(o, CARD), Color(0.10, 0.085, 0.14, 0.95))
		draw_rect(Rect2(o, Vector2(CARD.x, 3)), c if s else Color(c, 0.3))
		if s == null:
			Art.text(self, o + Vector2(CARD.x / 2, 100), "PRESS TO JOIN", Color(1, 1, 1, 0.4 + 0.25 * sin(t * 3.0 + i)), 8, 1)
			Art.text(self, o + Vector2(CARD.x / 2, 116), "SPACE / ENTER / PAD A", Color(1, 1, 1, 0.3), 8, 1)
		elif state(s).page == "main": _draw_main(s, o)
		else: _draw_list(s, o)
	var y := 268.0
	Art.text(self, Vector2(cx, y), "HEIST:  %s  (%s)     [L / PAD RB]" % [Session.plan().n, Session.plan().d], Art.GOLD, 8, 1)
	Art.text(self, Vector2(cx, y + 13), "BETRAYAL:  %s     [T / PAD Y]" % ("ANY TIME, ANYWHERE" if Session.betrayal_anytime else "ONLY AT THE VAULT DOOR"), Color("ff8a70"), 8, 1)
	Art.text(self, Vector2(cx, y + 26), "ADD BOT  [B / PAD X]     TRUST:  +%d%% IF YOU ALL SPLIT" % roundi(Session.trust_bonus() * 100), Color(0.75, 0.71, 0.8), 8, 1)
	if countdown >= 0.0:
		Art.text(self, Vector2(cx, 170), str(ceili(countdown)), Color.WHITE, 72, 1, 14, true)


func _draw_main(s: Session.Slot, o: Vector2) -> void:
	var c := s.color()
	var bot := s.device == "bot"
	var u := state(s)
	var h: Dictionary = Heroes.LIST[s.hero]
	var k: Dictionary = Heroes.CLASSES[h.cls]
	var mid := CARD.x / 2
	Art.text(self, o + Vector2(7, 14), s.name, c)
	if not bot:
		var p := s.save()
		Art.text(self, o + Vector2(CARD.x - 7, 14), "%d" % p.gold, Art.GOLD, 8, 2)
		draw_texture(Art.t("coin_anim_f0"), o + Vector2(CARD.x - 17 - Art.text_w(str(p.gold)), 7))
		var xp := Perks.progress(p.xp)
		Art.text(self, o + Vector2(7, 25), "LEVEL %d" % xp[0], Color("c9b0ff"))
		draw_rect(Rect2(o + Vector2(7, 28), Vector2(44, 2)), Color(1, 1, 1, 0.12))
		draw_rect(Rect2(o + Vector2(7, 28), Vector2(44.0 * xp[1] / xp[2], 2)), Color("b48cff"))
	draw_set_transform(o + Vector2(mid, 76), 0, Vector2(1, 0.35))
	draw_circle(Vector2.ZERO, 27, Color(c, 0.28))
	draw_set_transform(Vector2.ZERO)
	Art.hero(self, h.spr, o + Vector2(mid, 77), 2.1, s.ready, t * (10.0 if s.ready else 6.0))
	var wid: String = s.save().weapon if not bot and s.save().weapon != "" else k.weapon
	var w := Art.t("weapon_" + wid)
	draw_texture_rect(w, Rect2(o + Vector2(CARD.x - 32, 76 - w.get_height() * 1.4), w.get_size() * 1.4), false)
	Art.text(self, o + Vector2(CARD.x - 7, 25), k.role, c.lightened(0.25), 8, 2)
	Art.text(self, o + Vector2(mid, 93), h.n.to_upper(), Art.CREAM, 16, 1)
	Art.text(self, o + Vector2(mid, 104), k.desc, Color(0.8, 0.76, 0.84), 8, 1)
	Art.text(self, o + Vector2(mid, 115), k.special, c, 8, 1)
	if bot:
		for q in int(k.hp / 2.0):
			draw_texture_rect(Art.t("ui_heart_full"), Rect2(o + Vector2(mid - k.hp / 2 * 5.5 + q * 11, 124), Vector2(10, 9)), false)
		Art.text(self, o + Vector2(mid, 160), "COMPUTER", Color(1, 1, 1, 0.35), 8, 1)
		Art.text(self, o + Vector2(mid, 172), "MIGHT BETRAY YOU", Color(1, 1, 1, 0.35), 8, 1)
		return
	var p := s.save()
	var pts := Save.points(p)
	var vals := [p.name, h.n.to_upper(), Weapons.BASE[wid].n.to_upper(), "%d TO SPEND" % pts if pts > 0 else "", "", ""]
	var hearts := int(k.hp) / 2 + int(p.perks.get("tough", 0)) + (1 if p.supplies.has("plate") else 0)
	for q in hearts:
		draw_texture_rect(Art.t("ui_heart_full"), Rect2(o + Vector2(7 + (q % 2) * 10, 36 + q / 2 * 9), Vector2(9, 8)), false)
	for i in ROWS.size():
		var r := Rect2(o + Vector2(5, 121 + i * 15), Vector2(CARD.x - 10, 13))
		var on: bool = u.row == i and not s.ready
		if i == 5:
			draw_rect(r, Color(c, 0.95) if s.ready else (Color(c, 0.45) if on else Color(1, 1, 1, 0.08)))
			Art.text(self, r.position + Vector2(r.size.x / 2, 9.5), "READY!" if s.ready else "READY?", Art.INK if s.ready else Art.CREAM, 8, 1, 0 if s.ready else 4)
			continue
		if on: draw_rect(r, Color(1, 1, 1, 0.10))
		Art.text(self, r.position + Vector2(4, 9.5), ROWS[i], c if on else Color(0.68, 0.64, 0.74))
		if i < 3:
			Art.text(self, r.position + Vector2(r.size.x - 4, 9.5), ("< %s >" if on else "%s") % vals[i], Art.CREAM, 8, 2)
		elif i == 4 or pts == 0:
			Art.text(self, r.position + Vector2(r.size.x - 4, 9.5), "OPEN", Color(Art.CREAM, 0.9 if on else 0.35), 8, 2)
		else:
			Art.text(self, r.position + Vector2(r.size.x - 4, 9.5), vals[i], Color("c9b0ff", 0.7 + 0.3 * sin(t * 5.0)), 8, 2)
	if u.msg_t > 0.0 and u.msg != "":
		_message(o, u.msg)


func _draw_list(s: Session.Slot, o: Vector2) -> void:
	var u := state(s)
	var p := s.save()
	var c := s.color()
	var perks: bool = u.page == "perks"
	Art.text(self, o + Vector2(7, 15), "PERKS" if perks else "STORE", c)
	Art.text(self, o + Vector2(CARD.x - 7, 15), "%d POINTS" % Save.points(p) if perks else "%d GOLD" % p.gold, Color("c9b0ff") if perks else Art.GOLD, 8, 2)
	var lines := _lines(s)
	var top := _top(u, lines)
	for i in range(top, mini(top + LINES, lines.size())):
		var it: Array = lines[i]
		var r := Rect2(o + Vector2(4, 30 + (i - top) * 11), Vector2(CARD.x - 8, 10.5))
		if it[0] == "head":
			Art.text(self, r.position + Vector2(3, 8.5), it[1], it[2])
			draw_rect(Rect2(r.position + Vector2(Art.text_w(it[1]) + 8, 5), Vector2(r.size.x - Art.text_w(it[1]) - 10, 1)), Color(it[2], 0.35))
			continue
		var on: bool = i == int(u.line)
		if on: draw_rect(r, Color(1, 1, 1, 0.13))
		if it[0] == "perk":
			var pk: Dictionary = Perks.LIST[it[1]]
			var n := int(p.perks.get(it[1], 0))
			var path := Perks.path_of(it[1])
			var open: bool = not pk.has("cap") or Perks.spent_in(p.perks, path) >= Perks.CAP_COST
			Art.text(self, r.position + Vector2(6, 8.5), pk.n, Art.CREAM if n > 0 or on else (Color(0.66, 0.62, 0.72) if open else Color(0.42, 0.39, 0.48)))
			for q in int(pk.max):
				var b := Rect2(r.position + Vector2(r.size.x - 9 - (pk.max - 1 - q) * 8, 2), Vector2(6, 6))
				draw_rect(b, Perks.PATHS[path].c if q < n else Color(1, 1, 1, 0.14))
				if pk.has("cap"): draw_rect(b.grow(1), Color(Perks.PATHS[path].c, 0.6), false, 1.0)
		else:
			var inf := Store.info(it)
			var mine := Store.owned(p, it)
			Art.text(self, r.position + Vector2(6, 8.5), inf.n, Art.CREAM if on or mine else Color(0.7, 0.66, 0.76))
			var tag: String = ("PACKED" if it[0] == "supply" else "OWNED") if mine else str(inf.cost)
			Art.text(self, r.position + Vector2(r.size.x - 4, 8.5), tag, Color("8fe89a") if mine else (Art.GOLD if p.gold >= inf.cost else Color(0.55, 0.42, 0.38)), 8, 2)
	if lines.size() > LINES:
		var hh := LINES * 11.0
		draw_rect(Rect2(o + Vector2(CARD.x - 3, 30), Vector2(2, hh)), Color(1, 1, 1, 0.07))
		draw_rect(Rect2(o + Vector2(CARD.x - 3, 30 + hh * top / lines.size()), Vector2(2, hh * LINES / lines.size())), Color(1, 1, 1, 0.3))
	# details of whatever is selected
	var d := o + Vector2(4, 166)
	draw_rect(Rect2(d, Vector2(CARD.x - 8, 44)), Color(0, 0, 0, 0.3))
	var sel: Array = lines[u.line]
	if u.msg_t > 0.0 and u.msg != "":
		var k := 0
		for line: String in Art.wrap(u.msg, CARD.x - 20):
			Art.text(self, d + Vector2(CARD.x / 2 - 4, 16 + k * 10), line, Color("ff8a70"), 8, 1)
			k += 1
		return
	var text: String = ""
	var x := 5.0
	if sel[0] == "perk": text = Perks.LIST[sel[1]].d
	else:
		var inf := Store.info(sel)
		text = inf.d
		x = 32.0
		if sel[0] == "hero": Art.hero(self, sel[1], d + Vector2(17, 32), 1.0, false, t * 6.0)
		else:
			var tx := Art.t(inf.icon)
			var sc := minf(26.0 / tx.get_height(), 2.0)
			draw_texture_rect(tx, Rect2(d + Vector2(17, 18) - tx.get_size() * sc / 2, tx.get_size() * sc), false)
	var y := 11.0
	for line: String in Art.wrap(text, CARD.x - 14 - x):
		Art.text(self, d + Vector2(x, y), line, Color(0.86, 0.83, 0.9))
		y += 10
	var ok := InputSource.prompt(s.device, "ok")
	Art.text(self, d + Vector2(5, 40), ("%s ADD   %s REMOVE" % [ok, InputSource.prompt(s.device, "less")] if sel[0] == "perk" else "%s BUY" % ok), Color(0.55, 0.51, 0.62))
	if sel[0] != "perk": Art.text(self, d + Vector2(CARD.x - 13, 40), "%s BACK" % InputSource.prompt(s.device, "cancel"), Color(0.55, 0.51, 0.62), 8, 2)


func _message(o: Vector2, m: String) -> void:
	draw_rect(Rect2(o + Vector2(5, 60), Vector2(CARD.x - 10, 16)), Color(0, 0, 0, 0.85))
	Art.text(self, o + Vector2(CARD.x / 2, 71), m, Color("ff8a70"), 8, 1)
