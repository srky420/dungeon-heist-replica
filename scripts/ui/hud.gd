class_name Hud
extends Control
## Everything drawn on top of the action, plus the pause menu.

var game: Game
var _ban := {"a": "", "b": "", "c": Color.WHITE, "t": 9.0, "d": 1.0}
var _black := 1.0
var _black_to := 0.0
var _shown_gold := [0.0, 0.0, 0.0, 0.0]
var _bar := 0.0
var _pause_i := 0
var _t := 0.0

const OPTIONS := ["RESUME", "SCREEN SHAKE", "FLASHES", "SOUND", "MUSIC", "RUMBLE", "FULLSCREEN", "COMBAT SPEED", "QUIT TO LOBBY"]


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	process_mode = PROCESS_MODE_ALWAYS


func banner(a: String, b: String, c: Color, d: float) -> void:
	_ban = {"a": a, "b": b, "c": c, "t": 0.0, "d": d}


func fade(out: bool) -> void:
	_black_to = 1.0 if out else 0.0


func _process(d: float) -> void:
	var real := minf(d / maxf(Engine.time_scale, 0.03), 0.1)
	_t += real
	if not get_tree().paused:
		_ban.t += real
	_black = move_toward(_black, _black_to, real * 2.2)
	if game.boss:
		_bar = lerpf(_bar, game.boss.hp / game.boss.max_hp, minf(real * 5.0, 1.0))
	else:
		_bar = 0.0
	queue_redraw()


# --- pause ----------------------------------------------------------------------------

func _input(ev: InputEvent) -> void:
	if ev.is_echo() or not ev.is_pressed():
		return
	var key := (ev as InputEventKey).physical_keycode if ev is InputEventKey else KEY_NONE
	var btn := (ev as InputEventJoypadButton).button_index if ev is InputEventJoypadButton else JOY_BUTTON_INVALID
	if key == KEY_ESCAPE and not get_tree().paused and game.players.any(func(p: Player) -> bool: return p.locked and p.slot.device == "kbm"):
		return # that Esc means "let go of the door"
	if key == KEY_ESCAPE or btn == JOY_BUTTON_START:
		_toggle_pause()
		return
	if not get_tree().paused:
		return
	if key in [KEY_W, KEY_UP] or btn == JOY_BUTTON_DPAD_UP: _move(-1)
	elif key in [KEY_S, KEY_DOWN] or btn == JOY_BUTTON_DPAD_DOWN: _move(1)
	elif key in [KEY_A, KEY_LEFT] or btn == JOY_BUTTON_DPAD_LEFT: _change(-1)
	elif key in [KEY_D, KEY_RIGHT] or btn == JOY_BUTTON_DPAD_RIGHT: _change(1)
	elif key in [KEY_ENTER, KEY_SPACE, KEY_E] or btn == JOY_BUTTON_A: _pick()
	elif btn == JOY_BUTTON_B: _toggle_pause()


func _toggle_pause() -> void:
	if game.input_locked and not get_tree().paused: # between levels, or choosing a deal
		return
	get_tree().paused = not get_tree().paused
	_pause_i = 0
	Sfx.play("ui_ok" if get_tree().paused else "ui_back", 0.5)


func _move(n: int) -> void:
	_pause_i = wrapi(_pause_i + n, 0, OPTIONS.size())
	Sfx.play("ui_move", 0.6)


func _change(n: int) -> void:
	var k: String = ["", "shake", "flashes", "sfx", "music", "rumble", "fullscreen", "pace", ""][_pause_i]
	if k == "":
		return
	if k == "pace":
		Settings.put(k, wrapi(int(Settings.data.pace) + n, 0, Pace.PRESETS.size()))
		Sfx.play("ui_move", 0.8)
		return
	if Settings.data[k] is bool:
		Settings.put(k, not Settings.data[k])
		if k == "fullscreen": Settings.apply_fullscreen()
	else:
		Settings.put(k, clampf(snappedf(float(Settings.data[k]) + n * 0.1, 0.1), 0.0, 1.0))
	Sfx.play("ui_move", 0.8)


func _pick() -> void:
	match _pause_i:
		0: _toggle_pause()
		8:
			get_tree().paused = false
			if game.phase != Game.Phase.OVER: Session.settle("quit", [], game.floor_num) # keep the XP earned so far
			Juice.reset()
			Sfx.track("camp")
			get_tree().change_scene_to_file("res://scenes/menu.tscn")
		_: _change(1)


# --- drawing ------------------------------------------------------------------------------

func _draw() -> void:
	if size.x < 100.0:
		return
	for p in game.players:
		_panel(p)
		_prompt(p)
	_minimap()
	if game.boss:
		_boss_bar()
	if game.phase == Game.Phase.FINALE:
		_finale()
	if is_instance_valid(game.exit) and game.exit.open and game.phase != Game.Phase.OVER and not game.living().is_empty():
		_exit_cards()
	if not get_tree().paused:
		_banner()
	_offscreen()
	if _black > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(Art.VOID, _black))
	if get_tree().paused:
		_pause()


func _panel(p: Player) -> void:
	var s := p.slot
	var right := s.index % 2 == 1
	var bottom := s.index >= 2
	var o := Vector2(size.x - 134.0 if right else 6.0, size.y - 38.0 if bottom else 6.0)
	var c := s.color()
	draw_rect(Rect2(o, Vector2(128, 32)), Color(0.06, 0.05, 0.09, 0.72))
	draw_rect(Rect2(o, Vector2(2, 32)) if not right else Rect2(o + Vector2(126, 0), Vector2(2, 32)), c)
	var tex := Art.hero_frame(Heroes.LIST[s.hero].spr, false, 0.0)
	var top := maxi(tex.get_height() - 20, 0)
	draw_texture_rect_region(tex, Rect2(o + Vector2(5, 4), Vector2(16, 18)), Rect2(tex.get_width() / 2 - 8, top, 16, 18), Color.WHITE if s.alive else Color(0.35, 0.3, 0.35))
	Art.text(self, o + Vector2(13, 30), s.label(), c, 8, 1)
	if s.profile >= 0: # XP toward the next level
		var xp := Perks.progress(int(s.save().xp) + Session.run_xp)
		draw_rect(Rect2(o + Vector2(24, 29.5), Vector2(40, 1.5)), Color(1, 1, 1, 0.12))
		draw_rect(Rect2(o + Vector2(24, 29.5), Vector2(40.0 * xp[1] / xp[2], 1.5)), Color("b48cff"))
	for i in ceili(s.max_hp / 2.0):
		var v: int = s.hp - i * 2
		var n := "ui_heart_full" if v >= 2 else ("ui_heart_half" if v == 1 else "ui_heart_empty")
		var small := s.max_hp > 14
		draw_texture_rect(Art.t(n), Rect2(o + Vector2(24 + i * (7 if small else 11), 3), Vector2(10, 9)), false)
	_shown_gold[s.index] = move_toward(_shown_gold[s.index], s.gold, maxf(absf(s.gold - _shown_gold[s.index]) * 0.15, 0.5))
	draw_texture(Art.t("coin_anim_f0"), o + Vector2(25, 19))
	Art.text(self, o + Vector2(34, 26), str(roundi(_shown_gold[s.index])), Art.GOLD)
	# weapon slots
	for i in 2:
		var q := o + Vector2(66 + i * 15, 15)
		var on := i == s.active
		draw_rect(Rect2(q, Vector2(14, 14)), Color(1, 1, 1, 0.14 if on else 0.05))
		if i < s.weapons.size():
			var w := Art.t("weapon_" + s.weapons[i].id)
			var k := 13.0 / w.get_height()
			draw_texture_rect(w, Rect2(q + Vector2(7 - w.get_width() * k / 2, 0.5), w.get_size() * k), false, Color(1, 1, 1, 1.0 if on else 0.45))
			draw_rect(Rect2(q + Vector2(0, 13), Vector2(14, 1)), Weapons.RCOL[s.weapons[i].rarity])
	if s.weapons.is_empty() and s.alive:
		Art.text(self, o + Vector2(80, 25), "NONE", Color("ff7a6a"), 8, 1)
	# special and potion
	var sp := o + Vector2(96, 15)
	draw_rect(Rect2(sp, Vector2(14, 14)), Color(1, 1, 1, 0.08))
	var ready := 1.0 - p.special_cd / float(p.cls.cd)
	draw_rect(Rect2(sp + Vector2(0, 14.0 * (1.0 - ready)), Vector2(14, 14.0 * ready)), Color(c, 0.85 if ready >= 1.0 else 0.35))
	Art.text(self, sp + Vector2(7.5, 10), "S", Color.WHITE if ready >= 1.0 else Color(1, 1, 1, 0.4), 8, 1)
	if s.potion != "":
		draw_texture(Art.t(Relics.POTIONS[s.potion].spr), o + Vector2(110, 13))
	# relic row just outside the panel
	var i := 0
	for r: String in s.relics:
		var q := o + Vector2(2 + i * 12, 34) if not bottom else o + Vector2(2 + i * 12, -11)
		draw_texture(Art.t("icon_" + r), q)
		if s.relics[r] > 1:
			Art.text(self, q + Vector2(8, 10), str(s.relics[r]), Color.WHITE, 8)
		i += 1


func _to_screen(p: Vector2) -> Vector2:
	return game.get_canvas_transform() * p


func _prompt(p: Player) -> void:
	if p.slot.alive and p.slot.device != "bot" and (p.locked or p.at_exit()) and game.phase != Game.Phase.OVER and is_instance_valid(game.exit):
		return # the cards under the circle cover it
	if not p.slot.alive or not is_instance_valid(p.focus) or p.focus.is_queued_for_deletion() or p.slot.device == "bot" or game.phase == Game.Phase.OVER:
		return
	var key := InputSource.prompt(p.slot.device, "interact")
	var info: Array = ["Hold to revive", "", p.focus.slot.color()] if p.focus is Player else p.focus.prompt()
	if info.is_empty():
		return
	var q := _to_screen(p.focus.global_position + Vector2(0, -24))
	var w := maxf(Art.text_w(info[0]) + Art.text_w(key) + 16, Art.text_w(info[1])) + 10
	var h := 26.0 if info[1] != "" else 15.0
	q.x = clampf(q.x, w / 2 + 4, size.x - w / 2 - 4)
	q.y = clampf(q.y, 60, size.y - 50)
	draw_rect(Rect2(q - Vector2(w / 2, h), Vector2(w, h)), Color(0.06, 0.05, 0.09, 0.88))
	draw_rect(Rect2(q - Vector2(w / 2, h), Vector2(w, 1)), info[2])
	var kw := Art.text_w(key) + 5
	draw_rect(Rect2(q + Vector2(-w / 2 + 4, -h + 3), Vector2(kw, 10)), p.slot.color())
	Art.text(self, q + Vector2(-w / 2 + 7, -h + 11), key, Art.INK, 8, 0, 0)
	Art.text(self, q + Vector2(-w / 2 + 8 + kw, -h + 11), info[0], info[2])
	if info[1] != "":
		Art.text(self, q + Vector2(-w / 2 + 5, -4), info[1], Color(0.85, 0.82, 0.78))


## At the stairs and the vault: one small card per hero under the circle, so nobody's buttons cover anybody else's.
func _exit_cards() -> void:
	var ex := game.exit
	var crew := game.living()
	if not crew.any(func(p: Player) -> bool: return p.locked or ex.holds(p)):
		return
	const W := 86.0
	var w := crew.size() * (W + 4) - 4
	var deep := 40.0 if game.truce else 27.0
	var q := _to_screen(ex.global_position + Vector2(0, ex.radius + 8))
	q.x = clampf(q.x, w / 2 + 4, size.x - w / 2 - 4)
	q.y = clampf(q.y, 80, size.y - deep - 46)
	var n := crew.size()
	var r := ex.ready_count()
	var msg := "%d OF %d LOCKED IN" % [r, n]
	if r == n: msg = "LEAVING IN %d" % ceili(maxf(ex.wait() * (1.0 - ex.progress), 0.0)) if ex.final else "HERE WE GO"
	Art.text(self, q + Vector2(0, 7), msg, Color("8fe89a") if r == n else Art.CREAM, 8, 1)
	for i in n:
		var p: Player = crew[i]
		var o := q + Vector2(-w / 2 + i * (W + 4), 12)
		var here := p.locked or ex.holds(p)
		var human := p.slot.device != "bot"
		draw_rect(Rect2(o, Vector2(W, deep)), Color(0.06, 0.05, 0.09, 0.88 if here else 0.6))
		draw_rect(Rect2(o, Vector2(W, 2)), p.slot.color())
		Art.text(self, o + Vector2(4, 11), p.slot.label(), p.slot.color())
		var st := "READY" if p.locked else ("..." if here else "NOT HERE")
		Art.text(self, o + Vector2(W - 4, 11), st, Color("8fe89a") if p.locked else Color(0.62, 0.58, 0.68), 8, 2)
		if not human or not here:
			continue
		if p.locked: _key_row(p, o + Vector2(4, 15), "cancel", "BACK OUT", Color(0.8, 0.77, 0.86))
		else: _key_row(p, o + Vector2(4, 15), "interact", ("SPLIT IT" if game.truce else "LEAVE") if ex.final else "GO DOWN", Color("8fe89a"))
		if game.can_betray(p): _key_row(p, o + Vector2(4, 28), "swap", "BETRAY", Color("ff6a55"))


func _key_row(p: Player, o: Vector2, action: String, label: String, col: Color) -> void:
	var key := InputSource.prompt(p.slot.device, action)
	var kw := Art.text_w(key) + 5
	draw_rect(Rect2(o, Vector2(kw, 10)), p.slot.color())
	Art.text(self, o + Vector2(3, 8), key, Art.INK, 8, 0, 0)
	Art.text(self, o + Vector2(kw + 4, 8), label, col)


func _minimap() -> void:
	if game.active or game.phase != Game.Phase.EXPLORE:
		return
	var g := game.dungeon.gen
	var cs := Vector2(13, 9)
	var o := Vector2(size.x / 2 - DungeonGen.GRID.x * cs.x / 2, 6)
	draw_rect(Rect2(o - Vector2(3, 3), Vector2(DungeonGen.GRID) * cs + Vector2(5, 5)), Color(0.06, 0.05, 0.09, 0.6))
	for r in g.rooms:
		if not r.visited:
			continue
		for l in r.links:
			var a := o + (Vector2(r.cell) + Vector2(0.5, 0.5)) * cs - Vector2(1, 1)
			var b := o + (Vector2(g.rooms[l].cell) + Vector2(0.5, 0.5)) * cs - Vector2(1, 1)
			draw_line(a, b, Color(0.55, 0.5, 0.6), 1.0)
			if not g.rooms[l].visited:
				draw_rect(Rect2(b - Vector2(3, 2), Vector2(6, 4)), Color(0.4, 0.36, 0.45))
	for r in g.rooms:
		var known := r.visited or r.links.any(func(l: int) -> bool: return g.rooms[l].visited)
		if not known:
			continue
		var q := o + Vector2(r.cell) * cs
		var col := Color(0.4, 0.36, 0.45) if not r.visited else Color(0.78, 0.74, 0.8)
		match r.type:
			"boss": col = Art.RED
			"treasure": col = Art.GOLD
			"camp": col = Color("ffa04a")
			"shrine": col = Color("ff8a9a")
			"challenge": col = Color("d17bff") if not r.cleared else col
		draw_rect(Rect2(q + Vector2(1, 1), cs - Vector2(4, 3)), Color(col, 1.0 if r.visited else 0.6))
	var lead := game.living()
	if not lead.is_empty() and int(_t * 3.0) % 2 == 0:
		var rel: Vector2 = (lead[0].position / 16.0 - Vector2(3, 5)) / Vector2(DungeonGen.CELL)
		draw_rect(Rect2(o + rel * cs - Vector2(2, 2), Vector2(3, 3)), Color.WHITE)


func _boss_bar() -> void:
	var w := 300.0
	var o := Vector2(size.x / 2 - w / 2, size.y - 20)
	Art.text(self, Vector2(size.x / 2, o.y - 4), game.boss.e.n, Art.CREAM, 8, 1)
	draw_rect(Rect2(o - Vector2(1, 1), Vector2(w + 2, 8)), Art.INK)
	draw_rect(Rect2(o, Vector2(w * _bar, 6)), Color("ffe0a0"))
	draw_rect(Rect2(o, Vector2(w * clampf(game.boss.hp / game.boss.max_hp, 0, 1), 6)), Art.RED)
	draw_rect(Rect2(o, Vector2(w * clampf(game.boss.hp / game.boss.max_hp, 0, 1), 2)), Color("ff8a70"))


func _finale() -> void:
	var n := game.living().size()
	var pot := roundi(game.pot() * float(Session.plan().pay))
	var cx := size.x / 2
	if game.truce_t > 0.0:
		return
	draw_rect(Rect2(cx - 100, 5, 200, 56), Color(0.06, 0.05, 0.09, 0.6))
	Art.text(self, Vector2(cx, 20), "POT  %d" % pot, Art.GOLD, 16, 1)
	if game.truce:
		var bonus := Session.trust_bonus()
		Art.text(self, Vector2(cx, 32), "SPLIT:  %d EACH  (+%d%% TRUST)" % [roundi(pot * (1.0 + bonus) / n), roundi(bonus * 100)], Color("8fe89a"), 8, 1)
		Art.text(self, Vector2(cx, 43), "TAKE IT ALL:  %d" % pot, Color(1, 0.42, 0.34, 0.65 + 0.35 * sin(_t * 5.0)), 8, 1)
	elif n > 1:
		Art.text(self, Vector2(cx, 32), "%d STANDING = %d EACH" % [n, pot / n], Art.CREAM, 8, 1)
	var low := game.finale_t < 20.0
	Art.text(self, Vector2(cx, 58 if low else 54), "COLLAPSE IN %d" % ceili(game.finale_t), Art.RED if low else Color(0.7, 0.66, 0.76), 16 if low else 8, 1)


func _banner() -> void:
	var t: float = _ban.t
	if t > _ban.d:
		return
	var a := clampf((_ban.d - t) * 4.0, 0, 1) * clampf(t * 8.0, 0, 1)
	var y := size.y * 0.33
	var h := 34.0 * clampf(t * 7.0, 0, 1)
	draw_rect(Rect2(0, y - h / 2, size.x, h), Color(0.05, 0.04, 0.08, 0.66 * a))
	draw_rect(Rect2(0, y - h / 2, size.x, 1), Color(_ban.c, a))
	draw_rect(Rect2(0, y + h / 2 - 1, size.x, 1), Color(_ban.c, a))
	var k := 1.0 + 0.6 * maxf(1.0 - t * 7.0, 0.0)
	draw_set_transform(Vector2(size.x / 2, y + (4 if _ban.b == "" else 1)), 0, Vector2(k, k))
	Art.text(self, Vector2(0, 4 if _ban.b == "" else 0), _ban.a, Color(_ban.c, a), 24, 1, 6, true)
	draw_set_transform(Vector2.ZERO)
	if _ban.b != "":
		Art.text(self, Vector2(size.x / 2, y + 12), _ban.b, Color(Art.CREAM, a), 8, 1)


## A small arrow at the screen edge for anyone out of view.
func _offscreen() -> void:
	if game.players.size() < 2:
		return
	for p: Player in game.living():
		var q := _to_screen(p.center())
		var r := Rect2(Vector2.ZERO, size).grow(-4)
		if not r.has_point(q):
			var e := q.clamp(Vector2(10, 46), size - Vector2(10, 46))
			draw_circle(e, 5, p.slot.color())
			draw_line(e, e + (q - e).normalized() * 9, p.slot.color(), 2)


func _pause() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.03, 0.07, 0.8))
	var cx := size.x / 2
	Art.text(self, Vector2(cx, 46), "PAUSED", Art.GOLD, 32, 1, 6, true)
	for i in OPTIONS.size():
		var v := ""
		match i:
			1: v = "%d%%" % roundi(Settings.data.shake * 100)
			2: v = "ON" if Settings.data.flashes else "OFF"
			3: v = "%d%%" % roundi(Settings.data.sfx * 100)
			4: v = "%d%%" % roundi(Settings.data.music * 100)
			5: v = "ON" if Settings.data.rumble else "OFF"
			6: v = "ON" if Settings.data.fullscreen else "OFF"
			7: v = Pace.label()
		var y := 74 + i * 15
		var c := Art.GOLD if i == _pause_i else Art.CREAM
		if i == _pause_i:
			draw_rect(Rect2(cx - 110, y - 10, 220, 14), Color(1, 1, 1, 0.08))
		if v == "":
			Art.text(self, Vector2(cx, y), OPTIONS[i], c, 8, 1)
		else:
			Art.text(self, Vector2(cx - 100, y), OPTIONS[i], c)
			Art.text(self, Vector2(cx + 100, y), "< %s >" % v, c, 8, 2)
	var y0 := 224.0
	for s: Session.Slot in Session.players():
		if s.device == "bot":
			continue
		var f := func(a: String) -> String: return InputSource.prompt(s.device, a)
		Art.text(self, Vector2(cx, y0), "%s   ATTACK %s   DASH %s   SPECIAL %s   USE %s   POTION %s   SWAP %s   DROP %s" % [s.label(), f.call("attack"), f.call("dash"), f.call("special"), f.call("interact"), f.call("potion"), f.call("swap"), f.call("drop")], s.color(), 8, 1)
		y0 += 14
