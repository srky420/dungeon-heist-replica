extends Control
## Title screen and lobby. Any device can join by pressing its button.

const COL_W := 146.0
var lobby := false
var t := 0.0
var countdown := -1.0
var stick := {}
var _parade: Array = []


func _ready() -> void:
	Engine.time_scale = 1.0
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	get_tree().paused = false
	Sfx.music(0.0)
	lobby = not Session.players().is_empty() # coming back from a heist
	for s: Session.Slot in Session.players():
		s.ready = s.device == "bot"
	for i in 9:
		_parade.append(["knight_m", "elf_f", "dwarf_m", "wizzard_m", "lizard_m", "big_demon", "skelet", "orc_warrior", "chort"][i])


func _process(d: float) -> void:
	t += d
	for id in Input.get_connected_joypads(): # stick left/right acts like the d-pad
		var x := Input.get_joy_axis(id, JOY_AXIS_LEFT_X)
		if absf(x) < 0.4: stick[id] = 0
		elif stick.get(id, 0) == 0:
			stick[id] = 1
			_act("pad%d" % id, "right" if x > 0 else "left")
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


func _input(ev: InputEvent) -> void:
	if ev.is_echo() or not ev.is_pressed():
		return
	if ev is InputEventJoypadButton:
		var dev := "pad%d" % ev.device
		match (ev as InputEventJoypadButton).button_index:
			JOY_BUTTON_A, JOY_BUTTON_START: _act(dev, "ok")
			JOY_BUTTON_B: _act(dev, "back")
			JOY_BUTTON_DPAD_LEFT: _act(dev, "left")
			JOY_BUTTON_DPAD_RIGHT: _act(dev, "right")
			JOY_BUTTON_X: _act(dev, "bot")
			JOY_BUTTON_Y: _act(dev, "mode")
			JOY_BUTTON_RIGHT_SHOULDER: _act(dev, "length")
	elif ev is InputEventKey:
		match (ev as InputEventKey).physical_keycode:
			KEY_SPACE, KEY_E: _act("kbm", "ok")
			KEY_ENTER, KEY_KP_ENTER: _act("kb2" if lobby else "kbm", "ok")
			KEY_ESCAPE: _act("kbm", "back")
			KEY_BACKSPACE: _act("kb2", "back")
			KEY_A: _act("kbm", "left")
			KEY_D: _act("kbm", "right")
			KEY_LEFT: _act("kb2", "left")
			KEY_RIGHT: _act("kb2", "right")
			KEY_B: _act("kbm", "bot")
			KEY_T: _act("kbm", "mode")
			KEY_L: _act("kbm", "length")
	elif ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and not lobby:
		_act("kbm", "ok")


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
		"ok":
			if s == null:
				if Session.slots.all(func(x: Variant) -> bool: return x != null): # take a bot's seat
					for b: Session.Slot in Session.players():
						if b.device == "bot":
							Session.leave(b)
							break
				if Session.join(dev): Sfx.play("ui_ok")
			else:
				s.ready = not s.ready
				Sfx.play("equip" if s.ready else "ui_back")
		"back":
			if s == null:
				if Session.humans().is_empty():
					lobby = false
					Session.slots = [null, null, null, null]
			elif s.ready: s.ready = false
			else:
				Session.leave(s)
				if Session.humans().is_empty():
					Session.slots = [null, null, null, null]
					lobby = false
			Sfx.play("ui_back")
		"left", "right":
			if s and not s.ready:
				s.hero = wrapi(s.hero + (1 if a == "right" else -1), 0, Heroes.LIST.size())
				Sfx.play("ui_move")
		"bot":
			if Session.slots.has(null):
				Session.join("bot").hero = randi() % Heroes.LIST.size()
				Sfx.play("ui_ok", 0.6, 0.8)
			else: # table is full, so clear the bots
				for b: Session.Slot in Session.players():
					if b.device == "bot": Session.leave(b)
				Sfx.play("ui_back")
		"length":
			Settings.put("length", (Session.length + 1) % Session.PLANS.size())
			Sfx.play("ui_move", 1.0, 0.85)
		"mode":
			Session.betrayal_anytime = not Session.betrayal_anytime
			Sfx.play("ui_move", 1.0, 0.7)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Art.VOID)
	_backdrop()
	if lobby: _lobby()
	else: _title()


func _backdrop() -> void:
	var y := size.y - (24.0 if lobby else 60.0)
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
		var frames := Art.anim(_parade[i] + "_run_anim")
		var f: Texture2D = frames[int(t * 11.0 + i) % 4]
		var x: float = size.x * 0.5 + 170 - i * 44.0 + sin(t + i) * 6.0
		var k := 1.6
		draw_texture_rect(f, Rect2(x, y + 34 - f.get_height() * k, f.get_width() * k, f.get_height() * k), false)


func _title() -> void:
	var cx := size.x / 2
	var bob := sin(t * 2.0) * 3.0
	Art.text(self, Vector2(cx, 92 + bob), "DUNGEON", Art.CREAM, 56, 1, 12, true)
	Art.text(self, Vector2(cx, 144 + bob), "HEIST", Art.GOLD, 64, 1, 12, true)
	Art.text(self, Vector2(cx, 170), "ROB IT TOGETHER.  LEAVE IT ALONE.", Color("ff8a70"), 8, 1)
	if int(t * 1.6) % 2 == 0:
		Art.text(self, Vector2(cx, 206), "PRESS SPACE OR  A  ON A CONTROLLER", Art.CREAM, 8, 1)
	Art.text(self, Vector2(cx, size.y - 6), "ART: 0X72   SOUND: KENNEY   F11 FULLSCREEN", Color(0.6, 0.56, 0.66), 8, 1)


func _lobby() -> void:
	var cx := size.x / 2
	Art.text(self, Vector2(cx, 32), "CHOOSE YOUR CREW", Art.GOLD, 24, 1, 6, true)
	var x0 := cx - COL_W * 2 + 3
	for i in 4:
		var o := Vector2(x0 + i * COL_W, 48)
		var s: Session.Slot = Session.slots[i]
		var c: Color = Art.PCOL[i]
		draw_rect(Rect2(o, Vector2(140, 206)), Color(0.10, 0.085, 0.14, 0.94))
		draw_rect(Rect2(o, Vector2(140, 3)), c if s else Color(c, 0.3))
		if s == null:
			Art.text(self, o + Vector2(70, 92), "PRESS TO JOIN", Color(1, 1, 1, 0.4 + 0.25 * sin(t * 3.0 + i)), 8, 1)
			Art.text(self, o + Vector2(70, 110), "SPACE / ENTER / PAD A", Color(1, 1, 1, 0.3), 8, 1)
			continue
		var h: Dictionary = Heroes.LIST[s.hero]
		var k: Dictionary = Heroes.CLASSES[h.cls]
		var fr := Art.anim(h.spr + ("_run_anim" if s.ready else "_idle_anim"))
		var f: Texture2D = fr[int(t * (10.0 if s.ready else 6.0)) % 4]
		draw_set_transform(o + Vector2(70, 112), 0, Vector2(1, 0.35))
		draw_circle(Vector2.ZERO, 30, Color(c, 0.28))
		draw_set_transform(Vector2.ZERO)
		draw_texture_rect(f, Rect2(o + Vector2(70 - 24, 112 - 84), Vector2(48, 84)), false)
		var w := Art.t("weapon_" + k.weapon)
		draw_texture_rect(w, Rect2(o + Vector2(104, 108 - w.get_height() * 2), w.get_size() * 2), false)
		Art.text(self, o + Vector2(8, 16), s.label(), c, 8)
		if s.banked > 0:
			Art.text(self, o + Vector2(132, 16), "%dg" % s.banked, Art.GOLD, 8, 2)
		Art.text(self, o + Vector2(70, 136), h.n.to_upper(), Art.CREAM, 16, 1)
		Art.text(self, o + Vector2(70, 150), k.desc, Color(0.8, 0.76, 0.84), 8, 1)
		Art.text(self, o + Vector2(70, 162), k.special, c, 8, 1)
		for q in int(k.hp / 2):
			draw_texture_rect(Art.t("ui_heart_full"), Rect2(o + Vector2(70 - k.hp / 2 * 5.5 + q * 11, 168), Vector2(10, 9)), false)
		if not s.ready:
			Art.text(self, o + Vector2(8, 137), "<", c, 16)
			Art.text(self, o + Vector2(132, 137), ">", c, 16, 2)
		draw_rect(Rect2(o + Vector2(20, 184), Vector2(100, 15)), Color(c, 0.9) if s.ready else Color(1, 1, 1, 0.08))
		Art.text(self, o + Vector2(70, 194.5), "READY" if s.ready else ("PRESS %s" % {"kbm": "SPACE", "kb2": "ENTER"}.get(s.device, "A")), Art.INK if s.ready else Art.CREAM, 8, 1, 0 if s.ready else 4)
	var y := size.y - 92.0
	Art.text(self, Vector2(cx, y), "HEIST:  %s  (%s)     [L / PAD RB]" % [Session.plan().n, Session.plan().d], Art.GOLD, 8, 1)
	y += 13.0
	Art.text(self, Vector2(cx, y), "BETRAYAL:  %s     [T / PAD Y]" % ("ANY TIME, ANYWHERE" if Session.betrayal_anytime else "ONLY AT THE VAULT DOOR"), Color("ff8a70"), 8, 1)
	Art.text(self, Vector2(cx, y + 13), "ADD BOT  [B / PAD X]     CHANGE HERO  [A D / D-PAD]     LEAVE  [ESC / PAD B]", Color(0.75, 0.71, 0.8), 8, 1)
	if countdown >= 0.0:
		Art.text(self, Vector2(cx, 180), str(ceili(countdown)), Color.WHITE, 72, 1, 14, true)
